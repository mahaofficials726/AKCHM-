// Demo data for the admin portal: one administrator per default role, member
// accounts, ~30 registrations spread over every workflow state, onboarding in
// every state, drafts, announcements, services, support requests and outbox
// rows. Registrations go through the real services (submitRegistration,
// verify/approve/reject/requestCorrection/resubmit), so IDs, review history,
// audit entries and notifications are exactly what the application produces.
//
// Idempotent: every row is looked up by a stable key first, so running it
// again adds nothing. Requires `npm run db:seed` to have run.
//
//   npm run db:demo
import "dotenv/config";
import type { Prisma } from "@prisma/client";
import { prisma } from "../src/db.js";
import { isValidAadhaar } from "../src/lib/aadhaar.js";
import type { AdminCtx } from "../src/lib/auth.js";
import { hashPassword } from "../src/lib/crypto.js";
import { issueTicketNo } from "../src/lib/ids.js";
import { sendTemplate } from "../src/lib/notify.js";
import type { Perm } from "../src/lib/permissions.js";
import { resubmitRegistration, submitRegistration, type MemberInput } from "../src/services/registration.js";
import {
  addNote, approveRegistration, recomputeOnboardingStatus, refreshOnboarding, rejectRegistration, requestCorrection, verifyRegistration,
} from "../src/services/review.js";

const log = (s: string) => console.info(`[demo] ${s}`);
const DAY = 86400_000;
const NOW = Date.now();
const ADMIN_PASSWORD = process.env.SUPERADMIN_PASSWORD ?? "ChangeMe@2026";
const MEMBER_PASSWORD = "Member@2026";

// ───────────── Administrators ─────────────

const ADMINS = [
  { role: "ORG_ADMIN", name: "Anitha Krishnamurthy", email: "orgadmin@dmst.local", phone: "9900010001" },
  { role: "APPROVAL_OFFICER", name: "Suresh Babu", email: "approvals@dmst.local", phone: "9900010002" },
  { role: "REGISTRATION_OFFICER", name: "Deepa Narayan", email: "registration@dmst.local", phone: "9900010003" },
  { role: "ONBOARDING_OFFICER", name: "Vinay Prasad", email: "onboarding@dmst.local", phone: "9900010004" },
  { role: "REPORT_VIEWER", name: "Padma Iyengar", email: "reports@dmst.local", phone: "9900010005" },
];

async function seedAdmins() {
  for (const a of ADMINS) {
    if (await prisma.adminUser.findUnique({ where: { email: a.email } })) continue;
    const role = await prisma.role.findUniqueOrThrow({ where: { key: a.role } });
    await prisma.adminUser.create({ data: { name: a.name, email: a.email, phone: a.phone, passwordHash: await hashPassword(ADMIN_PASSWORD), roleId: role.id } });
  }
  log(`administrators: ${ADMINS.map((a) => a.email).join(", ")}`);
}

async function ctxFor(email: string): Promise<AdminCtx> {
  const a = await prisma.adminUser.findUniqueOrThrow({ where: { email }, include: { role: { include: { permissions: true } } } });
  return {
    id: a.id, name: a.name, email: a.email, isSuperAdmin: a.isSuperAdmin, roleName: a.role?.name ?? null,
    perms: new Set((a.role?.permissions.map((p) => p.permissionCode) ?? []) as Perm[]),
    sid: "demo-data", actor: { type: "ADMIN", id: a.id, name: a.name },
  };
}

// ───────────── Member accounts ─────────────

const ACCOUNTS = [
  { key: "A0", displayName: "Ramesh Gowda", mobile: "9845012301", email: "ramesh.gowda@example.com", acknowledged: true },
  { key: "A1", displayName: "Lakshmi Devi", mobile: "9845012302", email: "lakshmi.devi@example.com", acknowledged: true },
  { key: "A2", displayName: "Manjunath Hegde", mobile: "9845012303", email: null, acknowledged: false },
  { key: "A3", displayName: "Savitha Rao", mobile: "9845012304", email: "savitha.rao@example.com", acknowledged: false },
  { key: "A4", displayName: "Prakash Shetty", mobile: "9845012305", email: null, acknowledged: true },
  { key: "A5", displayName: "Nagaraj Naik", mobile: "9845012306", email: null, acknowledged: false },
  { key: "A6", displayName: "Shobha Patil", mobile: "9845012307", email: "shobha.patil@example.com", acknowledged: false },
  { key: "A7", displayName: "Kiran Kumar", mobile: "9845012308", email: null, acknowledged: false },
];

async function seedAccounts() {
  const ids: Record<string, string> = {};
  const required = await prisma.policyPage.findMany({ where: { requiresAcknowledgement: true, status: "PUBLISHED", currentVersionId: { not: null } } });
  for (const [i, a] of ACCOUNTS.entries()) {
    let acc = await prisma.memberAccount.findUnique({ where: { mobile: a.mobile } });
    if (!acc) {
      const created = new Date(NOW - (45 - i) * DAY);
      acc = await prisma.memberAccount.create({
        data: {
          displayName: a.displayName, mobile: a.mobile, email: a.email, passwordHash: await hashPassword(MEMBER_PASSWORD),
          mobileVerifiedAt: created, lastLoginAt: new Date(NOW - (i + 1) * 3600_000), createdAt: created, preferences: { create: {} },
        },
      });
    }
    ids[a.key] = acc.id;
    if (a.acknowledged)
      for (const p of required)
        await prisma.policyAcknowledgement.upsert({
          where: { accountId_policyVersionId: { accountId: acc.id, policyVersionId: p.currentVersionId! } },
          create: { accountId: acc.id, policyVersionId: p.currentVersionId!, ip: "127.0.0.1", userAgent: "demo-data" },
          update: {},
        });
  }
  log(`member accounts: ${ACCOUNTS.length} (password ${MEMBER_PASSWORD})`);
  return ids;
}

// ───────────── Registrations ─────────────

type Outcome =
  | "approved-complete" // approved, welcome sent, every onboarding step done
  | "approved" // approved, onboarding in progress
  | "approved-failed" // approved, welcome delivery failed
  | "approved-skipped" // approved, some steps skipped with a note
  | "verified"
  | "pending" // SUBMITTED, contact verified: waiting in the approval queue
  | "contact" // SUBMITTED, mobile not verified yet
  | "correction"
  | "resubmitted" // sent back, corrected by the member, SUBMITTED again
  | "rejected";

interface Person {
  key: string;
  name: string;
  g: "MALE" | "FEMALE";
  dob: string;
  rel?: string;
  out: Outcome;
  ago: number; // days since submission
  mobile?: string;
  email?: string;
  self?: boolean;
  father?: string;
  reason?: string;
  fix?: { name?: string; dob?: string };
  intoFamilyOf?: string; // person key: join that person's family instead of the enclosing one
}
interface Fam {
  via: string; // account key or "admin"
  loc: [district: string, taluk: string, gp: string, village: string]; // present place, by name
  address: string;
  people: Person[];
}

const FAMILIES: Fam[] = [
  { via: "A0", loc: ["Mysuru", "Hunsur", "Bilikere", "Bilikere"], address: "12, Temple Street", people: [
    { key: "p01", name: "Ramesh Gowda", g: "MALE", dob: "1974-03-12", out: "approved-complete", ago: 40, self: true, mobile: "9845012301", father: "Thimme Gowda" },
    { key: "p02", name: "Sunitha Ramesh", g: "FEMALE", dob: "1979-08-25", rel: "SPOUSE", out: "approved-complete", ago: 38 },
    { key: "p03", name: "Arjun Ramesh", g: "MALE", dob: "2001-11-04", rel: "SON", out: "approved-complete", ago: 38, father: "Ramesh Gowda" },
    { key: "p04", name: "Kavya Ramesh", g: "FEMALE", dob: "2005-06-17", rel: "DAUGHTER", out: "approved", ago: 20, father: "Ramesh Gowda" },
  ] },
  { via: "A1", loc: ["Mysuru", "Nanjangud", "Hullahalli", "Hullahalli"], address: "4-27, Main Road", people: [
    { key: "p05", name: "Lakshmi Devi", g: "FEMALE", dob: "1968-01-30", out: "approved-complete", ago: 35, self: true, mobile: "9845012302", email: "lakshmi.devi@example.com" },
    { key: "p06", name: "Venkatesh Murthy", g: "MALE", dob: "1964-09-09", rel: "SPOUSE", out: "approved-complete", ago: 34 },
    { key: "p07", name: "Divya Venkatesh", g: "FEMALE", dob: "1995-04-21", rel: "DAUGHTER", out: "verified", ago: 6, father: "Venkatesh Murthy" },
    { key: "p08", name: "Rohan Venkatesh", g: "MALE", dob: "1998-12-02", rel: "SON", out: "pending", ago: 2, father: "Venkatesh Murthy" },
  ] },
  { via: "A2", loc: ["Mandya", "Maddur", "Besagarahalli", "Koppa"], address: "Near Government School", people: [
    { key: "p09", name: "Manjunath Hegde", g: "MALE", dob: "1971-07-19", out: "approved", ago: 30, self: true, mobile: "9845012303", father: "Subraya Hegde" },
    { key: "p10", name: "Geetha Manjunath", g: "FEMALE", dob: "1976-02-14", rel: "SPOUSE", out: "approved", ago: 28 },
    { key: "p11", name: "Sanjay Manjunath", g: "MALE", dob: "2003-10-08", rel: "SON", out: "correction", ago: 9, father: "Manjunath Hegde", reason: "The date of birth does not match the school certificate. Please check the year and resubmit." },
    { key: "p12", name: "Pooja Manjunath", g: "FEMALE", dob: "2010-05-29", rel: "DAUGHTER", out: "rejected", ago: 12, father: "Manjunath Hegde", reason: "This person is already registered in her maternal grandfather's family in Hassan district." },
  ] },
  { via: "A3", loc: ["Mandya", "Srirangapatna", "Belagola", "Belagola"], address: "88, Canal Road", people: [
    { key: "p13", name: "Savitha Rao", g: "FEMALE", dob: "1982-11-11", out: "approved", ago: 25, self: true, mobile: "9845012304", email: "savitha.rao@example.com" },
    { key: "p14", name: "Anand Rao", g: "MALE", dob: "1978-04-03", rel: "SPOUSE", out: "approved-failed", ago: 24 },
    { key: "p15", name: "Meghana Rao", g: "FEMALE", dob: "2006-09-15", rel: "DAUGHTER", out: "pending", ago: 1, father: "Anand Rao" },
  ] },
  { via: "A4", loc: ["Hassan", "Arsikere", "Banavara", "Banavara"], address: "2nd Cross, Bazaar Street", people: [
    { key: "p16", name: "Prakash Shetty", g: "MALE", dob: "1985-06-06", out: "verified", ago: 5, self: true, mobile: "9845012305" },
    { key: "p17", name: "Usha Prakash", g: "FEMALE", dob: "1989-03-22", rel: "SPOUSE", out: "contact", ago: 4, mobile: "9741155620" },
  ] },
  { via: "A5", loc: ["Hassan", "Channarayapatna", "Shravanabelagola", "Shravanabelagola"], address: "Behind Bus Stand", people: [
    { key: "p18", name: "Nagaraj Naik", g: "MALE", dob: "1969-12-24", out: "pending", ago: 3, self: true, mobile: "9845012306", father: "Hanumantha Naik" },
    { key: "p19", name: "Shantha Nagaraj", g: "FEMALE", dob: "1973-07-01", rel: "SPOUSE", out: "pending", ago: 3 },
  ] },
  { via: "A6", loc: ["Tumakuru", "Tiptur", "Nonavinakere", "Nonavinakere"], address: "Kere Beedi", people: [
    { key: "p20", name: "Shobha Patil", g: "FEMALE", dob: "1990-10-10", out: "correction", ago: 7, self: true, mobile: "9845012307", reason: "The village selected does not belong to the address given. Please choose the correct gram panchayat and village." },
  ] },
  { via: "admin", loc: ["Tumakuru", "Gubbi", "Nittur", "Kadaba"], address: "Kumbara Beedi", people: [
    { key: "p21", name: "Basavaraj Kumbar", g: "MALE", dob: "1960-02-02", out: "approved", ago: 18, mobile: "9880123411", father: "Shivappa Kumbar" },
    { key: "p22", name: "Renuka Basavaraj", g: "FEMALE", dob: "1965-08-18", rel: "SPOUSE", out: "approved-skipped", ago: 17, mobile: "9880123411" },
    { key: "p23", name: "Mahesh Basavaraj", g: "MALE", dob: "1992-01-27", rel: "SON", out: "contact", ago: 3, mobile: "9880123499", father: "Basavaraj Kumbar" },
  ] },
  { via: "admin", loc: ["Mysuru", "T. Narasipura", "Bannur", "Bannur"], address: "Harijan Colony", people: [
    { key: "p24", name: "Siddappa Madar", g: "MALE", dob: "1957-05-05", out: "contact", ago: 2, mobile: "9902233445" },
    // Same name and date of birth as p03, and Ramesh Gowda's number: shows the duplicate and shared-mobile warnings.
    { key: "p25", name: "Arjun Ramesh", g: "MALE", dob: "2001-11-04", rel: "GRANDSON", out: "contact", ago: 2, mobile: "9845012301" },
  ] },
  { via: "admin", loc: ["Mysuru", "Hunsur", "Gavadagere", "Chilkunda"], address: "Achari Street", people: [
    { key: "p26", name: "Chandrashekar Achar", g: "MALE", dob: "1980-09-30", out: "verified", ago: 8, mobile: "9916677881" },
    { key: "p27", name: "Jayamma Chandrashekar", g: "FEMALE", dob: "1955-03-08", rel: "MOTHER", out: "pending", ago: 6, mobile: "9916677881" },
  ] },
  { via: "A6", loc: ["Mandya", "Maddur", "Keregodu", "Keregodu"], address: "Patel Beedi", people: [
    { key: "p28", name: "Girish Patil", g: "MALE", dob: "1987-12-12", out: "rejected", ago: 15, reason: "The applicant lives outside the organisation's area of operation and could not be reached to confirm the address." },
  ] },
  { via: "A4", loc: ["Hassan", "Arsikere", "Gandasi", "Gandasi"], address: "Agrahara", people: [
    { key: "p29", name: "Raghavendra Bhatt", g: "MALE", dob: "1975-01-15", out: "resubmitted", ago: 10, reason: "The spelling of the name differs from the ration card. Please correct the name and the year of birth.", fix: { name: "Raghavendra Bhat", dob: "1976-01-15" } },
    { key: "p30", name: "Vidya Raghavendra", g: "FEMALE", dob: "1981-06-20", rel: "SPOUSE", out: "correction", ago: 5, reason: "Please add the father's or guardian's name as it appears on the Aadhaar card." },
  ] },
  { via: "A5", loc: ["Mysuru", "Nanjangud", "Tagadur", "Tagadur"], address: "Dasara Beedi", people: [
    { key: "p31", name: "Mohan Das", g: "MALE", dob: "1993-04-04", out: "rejected", ago: 22, reason: "Duplicate of an existing registration submitted by the same family at the field camp." },
  ] },
  // Submitted by an account that is not linked to the family: FAMILY_LINK_UNVERIFIED warning.
  { via: "A1", loc: ["Mysuru", "Hunsur", "Bilikere", "Bilikere"], address: "", people: [
    { key: "p32", name: "Suresh Gowda", g: "MALE", dob: "1977-10-23", rel: "BROTHER", out: "pending", ago: 1, intoFamilyOf: "p01", father: "Thimme Gowda" },
  ] },
];

const EDU = ["HIGH_SCHOOL", "PUC", "GRADUATE", "PRIMARY", "DIPLOMA", "POST_GRADUATE", "NONE"];
const OCC_M = ["AGRICULTURIST", "PRIVATE_SECTOR", "GOVT", "PUBLIC_SECTOR", "OTHERS", "AGRICULTURIST"];
const OCC_F = ["OTHERS", "AGRICULTURIST", "PRIVATE_SECTOR", "GOVT", "PUBLIC_SECTOR"];
const CASTE = ["CHANNA_DASAR", "BOLEYA_DASAR", "MALA_DASARI", "HOLEYA_DASARI"];
const GOTRA_BEDAGU = ["Kashyapa", "Bharadwaja", "Hanumantha bedagu", "Gautama", "Atri", "Tirumala bedagu"];
const FATHERS = ["Thimmaiah", "Krishnappa", "Nanjundaiah", "Siddaiah", "Chikkanna", "Ramaiah", "Hanumanthappa"];
// Native place [district, taluk] by family; every other family's native place
// is its present village.
const NATIVE: [string, string][] = [["Chamarajanagara", "Kollegala"], ["Mandya", "K.R. Pete"], ["Hassan", "Holenarasipura"], ["Mysuru", "H.D. Kote"], ["Tumakuru", "Sira"], ["Bengaluru Urban", "Anekal"], ["Chitradurga", "Hiriyur"]];
const REMARKS: Record<string, string> = {
  "approved-skipped": "No smartphone in the household; member card printed at the office.",
  rejected: "See the rejection reason in the review history.",
};

// A well-formed (Verhoeff-checked) Aadhaar number that belongs to nobody.
function demoAadhaar(n: number) {
  const base = `9${1_000_000_000 + n * 7919}`;
  for (let d = 0; d < 10; d++) if (isValidAadhaar(base + d)) return base + d;
  throw new Error("no check digit");
}

async function seedRegistrations(accounts: Record<string, string>) {
  const options = await prisma.masterOption.findMany();
  const opt = (cat: string, code: string) => {
    const o = options.find((x) => x.categoryKey === cat && x.code === code);
    if (!o) throw new Error(`Missing option ${cat}/${code} — run npm run db:seed first`);
    return o.id;
  };
  const officer = await ctxFor("registration@dmst.local");
  const approver = await ctxFor("approvals@dmst.local");
  const onboarder = await ctxFor("onboarding@dmst.local");

  const flat = FAMILIES.flatMap((f, fi) => f.people.map((p, pi) => ({ f, fi, p, head: pi === 0 && !p.intoFamilyOf, order: fi * 100 + pi })));
  // Oldest first, so registration numbers rise with the submission date.
  flat.sort((a, b) => b.p.ago - a.p.ago || a.order - b.order);

  const findByKey = (key: string) =>
    prisma.member.findFirst({ where: { extra: { path: ["demoKey"], equals: key } }, include: { family: true, registration: true } });

  // Present place of a family, looked up by name (codes differ between
  // databases seeded before and after the 4-letter location codes).
  const place = async (dName: string, tName: string, gpName?: string, vName?: string) => {
    const district = await prisma.district.findFirstOrThrow({ where: { name: { equals: dName, mode: "insensitive" } } });
    const taluk = await prisma.taluk.findFirstOrThrow({ where: { districtId: district.id, name: { equals: tName, mode: "insensitive" } } });
    const gp = gpName ? await prisma.gramPanchayat.findFirstOrThrow({ where: { talukId: taluk.id, name: gpName } }) : null;
    const village = gp && vName ? await prisma.village.findFirstOrThrow({ where: { gramPanchayatId: gp.id, name: vName } }) : null;
    return { district, taluk, gp, village };
  };

  let created = 0;
  for (const [n, { f, fi, p, head }] of flat.entries()) {
    if (await findByKey(p.key)) continue;
    const age = new Date().getFullYear() - Number(p.dob.slice(0, 4));
    const present = await place(...f.loc);
    const native = fi % 2 === 0 ? present : await place(...NATIVE[fi % NATIVE.length]);
    const headPerson = f.people[0];
    const married = age >= 24;
    const marriedAt = (dob: string) => {
      const years = Math.min(p.g === "FEMALE" ? 21 : 25, age - 1);
      return `${Number(dob.slice(0, 4)) + years}-${dob.slice(5, 7)}-${String(Math.min(28, Number(dob.slice(8, 10)) + 3)).padStart(2, "0")}`;
    };
    const input = (over: { name?: string; dob?: string } = {}): MemberInput => ({
      isSelf: !!p.self,
      fullName: over.name ?? p.name,
      genderId: opt("GENDER", p.g),
      dateOfBirth: over.dob ?? p.dob,
      relationshipId: head ? null : opt("RELATIONSHIP", p.rel ?? "OTHER"),
      // Father / Husband name is required: a wife's husband, else a father.
      fatherOrGuardianName: p.father ?? (p.g === "FEMALE" && p.rel === "SPOUSE" && headPerson.g === "MALE" ? headPerson.name : FATHERS[n % FATHERS.length]),
      maritalStatusId: opt("MARITAL_STATUS", married ? "MARRIED" : "UNMARRIED"),
      dateOfMarriage: married ? marriedAt(over.dob ?? p.dob) : null,
      mobile: p.mobile ?? null,
      email: p.email ?? null,
      aadhaar: n % 5 === 4 ? null : demoAadhaar(Number(p.key.slice(1))),
      educationId: opt("EDUCATION", age < 18 ? "HIGH_SCHOOL" : EDU[n % EDU.length]),
      occupationId: opt("OCCUPATION", age < 23 ? "OTHERS" : age > 62 ? "RETIRED" : p.g === "MALE" ? OCC_M[n % OCC_M.length] : OCC_F[n % OCC_F.length]),
      casteCategoryId: opt("CASTE_CATEGORY", CASTE[fi % CASTE.length]),
      gotraId: null,
      landHoldingId: null,
      propertyOwnershipId: null,
      nativeDistrictId: native.district.id,
      nativeTalukId: native.taluk.id,
      nativeGramPanchayatId: native.gp?.id ?? null,
      nativeVillageId: native.village?.id ?? null,
      gotraBedagu: GOTRA_BEDAGU[fi % GOTRA_BEDAGU.length],
      agricultureLand: fi % 3 !== 2,
      ownSite: fi % 2 === 0,
      ownBuilding: fi % 4 !== 3,
      rdNumber: head ? `RD${String(2_512_345_678_901 + n * 7919).padStart(13, "0")}` : null,
      postalAddress: [f.address, f.loc[3], `${f.loc[1]} Tq`, `${f.loc[0]} Dist`].filter(Boolean).join(", ") + (present.village?.pincode ? ` - ${present.village.pincode}` : ""),
      remarks: REMARKS[p.out] ?? null,
      extra: { demoKey: p.key },
    });

    const accountId = f.via === "admin" ? undefined : accounts[f.via];
    const accountName = ACCOUNTS.find((a) => a.key === f.via)?.displayName;
    const by = accountId
      ? { accountId, actor: { type: "MEMBER" as const, id: accountId, name: accountName! } }
      : { adminId: officer.id, actor: officer.actor };

    let res: Awaited<ReturnType<typeof submitRegistration>>;
    if (head) {
      const { district, taluk, gp, village } = present;
      res = await submitRegistration(
        { mode: "NEW_FAMILY", declaration: true, member: input(), family: { districtId: district.id, talukId: taluk.id, gramPanchayatId: gp!.id, villageId: village!.id, addressLine: f.address, pincode: village!.pincode } },
        by,
      );
    } else {
      const anchor = await findByKey(p.intoFamilyOf ?? f.people[0].key);
      if (!anchor) throw new Error(`Family of ${p.key} was not created`);
      res = await submitRegistration({ mode: "EXISTING_FAMILY", declaration: true, familyCode: anchor.family.familyCode, member: input() }, by);
    }
    const regId = res.registrationId;
    const member = await prisma.member.findUniqueOrThrow({ where: { memberCode: res.memberCode } });

    // Officer-entered records start with an unverified mobile. Where the demo
    // needs them further along, record the officer-assisted OTP check the way
    // POST /approvals/:id/contact/confirm does.
    if (p.out !== "contact" && member.contactVerification !== "VERIFIED") {
      await prisma.member.update({ where: { id: member.id }, data: { contactVerification: "VERIFIED" } });
      await prisma.reviewAction.create({ data: { registrationId: regId, action: "CONTACT_VERIFIED", adminId: approver.id, actorLabel: approver.name, reason: "Mobile verified by OTP (officer-assisted)" } });
    }

    switch (p.out) {
      case "verified":
        await verifyRegistration(regId, approver, "Documents checked against the ration card.");
        break;
      case "approved":
      case "approved-complete":
      case "approved-failed":
      case "approved-skipped":
        if (n % 2 === 0) await verifyRegistration(regId, approver, "Details match the documents produced.");
        if (n % 3 === 0) await addNote(regId, approver, "Spoke to the head of the family on the phone; details confirmed.");
        await approveRegistration(regId, approver, n % 2 ? "Approved after field verification." : undefined);
        break;
      case "rejected":
        if (n % 2) await addNote(regId, approver, "Called the applicant twice; no response.");
        await rejectRegistration(regId, approver, p.reason!);
        break;
      case "correction":
        await requestCorrection(regId, approver, p.reason!);
        break;
      case "resubmitted":
        await requestCorrection(regId, approver, p.reason!);
        await resubmitRegistration(regId, accountId!, input(p.fix), by.actor);
        break;
    }

    if (p.out === "approved-complete") {
      // What POST /onboardings/:memberId/welcome does.
      const acc = await prisma.memberAccount.findUniqueOrThrow({ where: { id: accountId! } });
      await sendTemplate("ONBOARDING_WELCOME", { mobile: acc.mobile, email: acc.email, accountId: acc.id }, { name: member.fullName, memberId: member.memberCode, familyId: res.familyCode });
      await setItem(member.id, "WELCOME_SENT", "DONE", null, onboarder.id);
    }
    if (p.out === "approved-failed") await setItem(member.id, "WELCOME_SENT", "FAILED", "SMS could not be delivered: the number is switched off. Retry next week.", onboarder.id);
    if (p.out === "approved-skipped") {
      await setItem(member.id, "ACCOUNT_ACCESS", "SKIPPED", "No smartphone in the household; the member card was printed at the office.", onboarder.id);
      await setItem(member.id, "POLICIES_ACKNOWLEDGED", "SKIPPED", "Terms explained in person at the field camp.", onboarder.id);
    }
    if (p.out.startsWith("approved")) await refreshOnboarding(member.id);

    await backdate(regId, member.id, head ? member.familyId : null, p.ago, n);
    created++;
  }
  log(`registrations: ${created} created, ${flat.length - created} already present`);
}

async function setItem(memberId: string, key: string, status: "DONE" | "FAILED" | "SKIPPED", note: string | null, adminId: string) {
  await prisma.onboardingItem.upsert({
    where: { memberId_key: { memberId, key } },
    create: { memberId, key, status, note, updatedById: adminId, completedAt: status === "DONE" ? new Date() : null },
    update: { status, note, updatedById: adminId, completedAt: status === "DONE" ? new Date() : null },
  });
  await recomputeOnboardingStatus(memberId);
}

// Everything above happened "now". Spread it over the last few weeks so the
// dashboard trend, date filters and review timelines have something to show.
async function backdate(regId: string, memberId: string, familyId: string | null, ago: number, n: number) {
  const base = NOW - ago * DAY - ((n * 37) % 9) * 3600_000;
  const actions = await prisma.reviewAction.findMany({ where: { registrationId: regId }, orderBy: { createdAt: "asc" } });
  const step = Math.min(20 * 3600_000, (NOW - 60_000 - base) / (actions.length + 1));
  let last = base;
  let decided: number | null = null;
  for (const [i, a] of actions.entries()) {
    last = base + i * step;
    if (a.action === "APPROVED" || a.action === "REJECTED") decided = last;
    await prisma.reviewAction.update({ where: { id: a.id }, data: { createdAt: new Date(last) } });
  }
  await prisma.registration.update({
    where: { id: regId },
    data: { submittedAt: new Date(base), updatedAt: new Date(last), ...(decided ? { decidedAt: new Date(decided) } : {}) },
  });
  await prisma.member.update({ where: { id: memberId }, data: { createdAt: new Date(base), updatedAt: new Date(last) } });
  if (familyId) await prisma.family.update({ where: { id: familyId }, data: { createdAt: new Date(base) } });
  const logs = await prisma.auditLog.findMany({ where: { entityId: { in: [regId, memberId] } }, orderBy: { createdAt: "asc" } });
  for (const [i, l] of logs.entries())
    await prisma.auditLog.update({ where: { id: l.id }, data: { createdAt: new Date(Math.min(base + i * step, NOW - 60_000)) } });
}

// ───────────── Drafts, support, content ─────────────

async function seedDrafts(accounts: Record<string, string>) {
  if (await prisma.registrationDraft.count()) return log("drafts: already present");
  const mys = await prisma.district.findFirstOrThrow({ where: { name: "Mysuru" } });
  const head = await prisma.member.findFirst({ where: { extra: { path: ["demoKey"], equals: "p18" } }, include: { family: true } });
  const rows: Prisma.RegistrationDraftUncheckedCreateInput[] = [
    { accountId: accounts.A7, mode: "NEW_FAMILY", step: 1, data: { family: { districtId: mys.id }, member: { fullName: "Kiran Kumar", dateOfBirth: "1991-02-19", isSelf: true } }, createdAt: new Date(NOW - 2 * DAY), updatedAt: new Date(NOW - 1 * DAY) },
    { accountId: accounts.A7, mode: "NEW_FAMILY", step: 0, data: { family: {}, member: { fullName: "Kiran" } }, createdAt: new Date(NOW - 16 * DAY), updatedAt: new Date(NOW - 15 * DAY) },
    { accountId: accounts.A5, mode: "EXISTING_FAMILY", familyCode: head?.family.familyCode ?? null, step: 2, data: { member: { fullName: "Ravi Nagaraj", dateOfBirth: "2000-08-08", mobile: "9845012306" } }, createdAt: new Date(NOW - 11 * DAY), updatedAt: new Date(NOW - 10 * DAY) },
  ];
  for (const data of rows) await prisma.registrationDraft.create({ data });
  log(`drafts: ${rows.length}`);
}

async function seedSupport(accounts: Record<string, string>) {
  const tickets: { acc: string; category: string; subject: string; message: string; status: "OPEN" | "IN_PROGRESS" | "RESOLVED" | "CLOSED"; reply?: string; ago: number }[] = [
    { acc: "A2", category: "DATA_CORRECTION", subject: "Wrong date of birth for my son", message: "My son Sanjay's year of birth was entered as 2003. It should be 2004. How do I change it?", status: "OPEN", ago: 1 },
    { acc: "A6", category: "REGISTRATION", subject: "Cannot find my village in the list", message: "Our hamlet is not listed under Nonavinakere gram panchayat. Please add it so that I can resubmit.", status: "OPEN", ago: 2 },
    { acc: "A3", category: "ACCOUNT", subject: "Husband is not receiving the welcome SMS", message: "My husband Anand Rao has been approved but did not receive any message on his phone.", status: "IN_PROGRESS", reply: "We are checking with the SMS provider. We will resend the welcome message this week.", ago: 4 },
    { acc: "A0", category: "GENERAL", subject: "How do I download the member card?", message: "Where can I download the member card for my wife and children?", status: "RESOLVED", reply: "Open My Family, choose the member, then tap Member card. The card can be shared or saved as an image.", ago: 12 },
    { acc: "A1", category: "TECHNICAL", subject: "App closes when I open notifications", message: "On my phone the app closes when I tap the bell icon.", status: "CLOSED", reply: "This was fixed in the latest version. Please update the app from the store.", ago: 20 },
    { acc: "A4", category: "PRIVACY", subject: "Who can see my mobile number?", message: "I want to know which officers can see my mobile number and Aadhaar.", status: "RESOLVED", reply: "Only officers who verify registrations see the full mobile number. The Aadhaar number is never stored in full; only the last four digits are kept.", ago: 6 },
  ];
  let n = 0;
  for (const t of tickets) {
    const accountId = accounts[t.acc];
    if (await prisma.supportTicket.findFirst({ where: { accountId, subject: t.subject } })) continue;
    const at = new Date(NOW - t.ago * DAY);
    await prisma.$transaction(async (tx) =>
      tx.supportTicket.create({ data: { ticketNo: await issueTicketNo(tx), accountId, category: t.category, subject: t.subject, message: t.message, status: t.status, adminReply: t.reply ?? null, createdAt: at } }),
    );
    n++;
  }
  log(`support requests: ${n} created`);
}

async function seedContent() {
  const anns: { title: string; body: string; pinned?: boolean; status: "DRAFT" | "PUBLISHED" | "ARCHIVED"; ago: number; expiresIn?: number }[] = [
    { title: "Membership drive in Hunsur taluk", body: "Field camps will be held in **Bilikere** and **Gavadagere** every Sunday this month, 10 am to 4 pm. Bring one identity document for each family member.", pinned: true, status: "PUBLISHED", ago: 3, expiresIn: 25 },
    { title: "Scholarship applications are open", body: "Students who passed SSLC or PUC this year may apply for the merit scholarship. See **Services → Education scholarship** for eligibility and documents.", status: "PUBLISHED", ago: 8 },
    { title: "Office closed for Sankranti", body: "The office will remain closed on 14 and 15 January. Support requests raised in the app will be answered from 16 January.", status: "DRAFT", ago: 1 },
    { title: "Annual general meeting — minutes", body: "The minutes of the annual general meeting are available at the office.", status: "ARCHIVED", ago: 60 },
  ];
  for (const a of anns) {
    if (await prisma.announcement.findFirst({ where: { title: a.title } })) continue;
    const at = new Date(NOW - a.ago * DAY);
    await prisma.announcement.create({
      data: { title: a.title, body: a.body, pinned: !!a.pinned, status: a.status, createdAt: at, publishedAt: a.status === "DRAFT" ? null : at, expiresAt: a.expiresIn ? new Date(NOW + a.expiresIn * DAY) : null },
    });
  }

  const cats = [
    { slug: "education", name: "Education", icon: "school" },
    { slug: "health", name: "Health", icon: "local_hospital" },
    { slug: "welfare", name: "Welfare", icon: "volunteer_activism" },
  ];
  const catId: Record<string, string> = {};
  for (const [i, c] of cats.entries())
    catId[c.slug] = (await prisma.serviceCategory.upsert({ where: { slug: c.slug }, create: { ...c, sortOrder: i }, update: {} })).id;

  const services: (Omit<Prisma.ServiceUncheckedCreateInput, "faqs"> & { faqs: [string, string][] })[] = [
    {
      slug: "education-scholarship", title: "Education scholarship", categoryId: catId.education, icon: "school", isFeatured: true, status: "PUBLISHED", sortOrder: 0,
      shortDescription: "Merit scholarship for students of member families who passed SSLC or PUC this year.",
      description: "## About the scholarship\n\nEvery year the Trust awards scholarships to students of member families on the basis of marks.",
      benefits: ["₹5,000 for SSLC students scoring 85% or more", "₹10,000 for PUC students scoring 85% or more"],
      eligibility: ["The student is an approved member", "Family registered for at least six months"],
      documents: ["Marks card", "Bank passbook (first page)", "Member ID"],
      instructions: "Submit the documents at the office or hand them to your taluk volunteer.",
      contactName: "Education desk", contactPhone: "+91 821 400 0102", contactEmail: "education@dmst.local",
      actionType: "PHONE", actionLabel: "Call the education desk", actionTarget: "+91 821 400 0102",
      faqs: [["When is the last date?", "Applications close on 31 July every year."], ["Is there an income limit?", "No. The scholarship is awarded on marks."]],
    },
    {
      slug: "health-camp", title: "Free health camp", categoryId: catId.health, icon: "local_hospital", isFeatured: true, status: "PUBLISHED", sortOrder: 1,
      shortDescription: "Quarterly general health check-up and eye screening for members in every taluk.",
      description: "Doctors from partner hospitals conduct a general check-up, blood sugar and blood pressure tests and eye screening.",
      benefits: ["Free consultation", "Free spectacles for senior members"], eligibility: ["Any approved member"], documents: ["Member card"],
      actionType: "NONE", faqs: [["Do I need to register in advance?", "No. Walk in with your member card."]],
    },
    {
      slug: "marriage-assistance", title: "Marriage assistance", categoryId: catId.welfare, icon: "favorite", status: "PUBLISHED", sortOrder: 2,
      shortDescription: "One-time assistance for the marriage of a daughter of a member family in need.",
      description: "A one-time grant decided by the welfare committee after a home visit.",
      benefits: ["Grant of up to ₹25,000"], eligibility: ["Family is an approved member family", "Annual family income below ₹2,00,000"], documents: ["Income certificate", "Wedding invitation", "Member IDs of the parents"],
      actionType: "EMAIL", actionLabel: "Write to the welfare committee", actionTarget: "welfare@dmst.local", faqs: [],
    },
    {
      slug: "new-member-registration", title: "Register a family member", categoryId: catId.welfare, icon: "person_add", status: "PUBLISHED", sortOrder: 3,
      shortDescription: "Add a new member to your family or register a new family from the app.",
      description: "Use the registration form to add a member. An officer reviews every registration.",
      benefits: [], eligibility: [], documents: [], actionType: "REGISTRATION", actionLabel: "Start registration", faqs: [],
    },
    {
      slug: "skill-training", title: "Skill training for youth", categoryId: catId.education, icon: "engineering", status: "DRAFT", sortOrder: 4,
      shortDescription: "Three-month tailoring, electrician and computer courses for members aged 18 to 30.",
      description: "Course details are being finalised with the training partner.",
      benefits: [], eligibility: ["Approved member aged 18 to 30"], documents: [], actionType: "NONE", faqs: [],
    },
  ];
  for (const { faqs, ...s } of services) {
    if (await prisma.service.findUnique({ where: { slug: s.slug } })) continue;
    await prisma.service.create({
      data: { ...s, publishedAt: s.status === "PUBLISHED" ? new Date(NOW - 10 * DAY) : null, faqs: { create: faqs.map(([question, answer], i) => ({ question, answer, sortOrder: i })) } },
    });
  }

  // Feature the two featured services on the home screen if nothing is featured yet.
  const home = await prisma.contentDocument.findUnique({ where: { key: "home" } });
  const draft = home?.draft as { featuredServiceIds?: string[] } | undefined;
  if (home && draft && !draft.featuredServiceIds?.length) {
    const ids = (await prisma.service.findMany({ where: { isFeatured: true, status: "PUBLISHED" }, orderBy: { sortOrder: "asc" }, take: 2 })).map((s) => s.id);
    const patch = (v: unknown) => ({ ...(v as object), featuredServiceIds: ids }) as Prisma.InputJsonValue;
    await prisma.contentDocument.update({ where: { key: "home" }, data: { draft: patch(home.draft), ...(home.published ? { published: patch(home.published) } : {}) } });
  }
  log(`content: ${anns.length} announcements, ${cats.length} service categories, ${services.length} services`);
}

async function seedOutboxFailures() {
  if (await prisma.outboundMessage.count({ where: { status: "FAILED" } })) return;
  await prisma.outboundMessage.createMany({
    data: [
      { channel: "sms", recipient: "••••••3411", templateKey: "ONBOARDING_WELCOME", body: "Welcome to DMST Community Trust, Anand Rao! Your Member ID is ready.", status: "FAILED", provider: "console", error: "Handset unreachable (demo)", createdAt: new Date(NOW - 3 * DAY) },
      { channel: "email", recipient: "sa•••••••••@example.com", templateKey: "REGISTRATION_APPROVED", subject: "Membership approved", body: "The registration has been approved.", status: "FAILED", provider: "console", error: "Mailbox full (demo)", createdAt: new Date(NOW - 5 * DAY) },
    ],
  });
}

async function main() {
  if (!(await prisma.idFormatConfig.count()) || !(await prisma.role.count())) throw new Error("Run `npm run db:seed` first.");
  await seedAdmins();
  const accounts = await seedAccounts();
  await seedRegistrations(accounts);
  await seedDrafts(accounts);
  await seedSupport(accounts);
  await seedContent();
  await seedOutboxFailures();

  const byStatus = await prisma.registration.groupBy({ by: ["status"], _count: true });
  const onb = await prisma.member.groupBy({ by: ["onboardingStatus"], where: { lifecycle: "ACTIVE" }, _count: true });
  log(`registrations by status: ${byStatus.map((s) => `${s.status}=${s._count}`).join(", ")}`);
  log(`onboarding (approved members): ${onb.map((s) => `${s.onboardingStatus}=${s._count}`).join(", ")}`);
  log(`families=${await prisma.family.count()} members=${await prisma.member.count()} audit=${await prisma.auditLog.count()} outbox=${await prisma.outboundMessage.count()}`);
  log("done");
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());

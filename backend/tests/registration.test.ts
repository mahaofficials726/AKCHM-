import type { FastifyInstance } from "fastify";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { prisma } from "../src/db.js";
import { api, ensureAdmin, login, resetData, startApp } from "./helpers.js";

let app: FastifyInstance;
let officer: ReturnType<typeof api>;
let approver: ReturnType<typeof api>;
let family: Record<string, string>;
let male: string;
let son: string;
let regId: string;
let familyCode: string;
// Fields every member now needs: native place, Father / Husband name, Caste.
let required: Record<string, string>;
const opt = async (categoryKey: string, code: string) => (await prisma.masterOption.findFirstOrThrow({ where: { categoryKey, code } })).id;
const placeOf = async (district: string, taluk: string) => {
  const d = await prisma.district.findFirstOrThrow({ where: { name: district } });
  const t = await prisma.taluk.findFirstOrThrow({ where: { districtId: d.id, name: taluk } });
  return { districtId: d.id, talukId: t.id };
};

beforeAll(async () => {
  app = await startApp();
  await resetData();
  await ensureAdmin("officer@test.local", "REGISTRATION_OFFICER");
  await ensureAdmin("approver@test.local", "APPROVAL_OFFICER");
  officer = api(app, (await login(app, "officer@test.local")).body.accessToken);
  approver = api(app, (await login(app, "approver@test.local")).body.accessToken);

  family = await placeOf("Mysuru", "Hunsur");
  male = await opt("GENDER", "MALE");
  son = await opt("RELATIONSHIP", "SON");
  required = {
    nativeDistrictId: family.districtId, nativeTalukId: family.talukId,
    fatherOrGuardianName: "Test Father", casteCategoryId: await opt("CASTE_CATEGORY", "CHANNA_DASAR"),
  };
});
afterAll(async () => {
  await app.close();
  await prisma.$disconnect();
});

describe("registration and review workflow", () => {
  it("issues Family, Member and Registration IDs for a new family", async () => {
    const r = await officer("POST", "/registrations", {
      mode: "NEW_FAMILY", declaration: true, family,
      member: { ...required, fullName: "Test Head", genderId: male, dateOfBirth: "1980-01-01", mobile: "9876543210" },
    });
    expect(r.status).toBe(200);
    expect(r.body.familyCode).toBe("MYSU-HUNS-0001");
    expect(r.body.memberCode).toBe("MYSU-HUNS-0001-01");
    expect(r.body.regNo).toMatch(/^REG-\d{4}-000001$/);
    regId = r.body.registrationId;
    familyCode = r.body.familyCode;
  });

  it("validates against field settings and refuses a duplicate in the same family", async () => {
    const missing = await officer("POST", "/registrations", {
      mode: "EXISTING_FAMILY", declaration: true, familyCode,
      member: { ...required, fullName: "No Relationship", genderId: male, dateOfBirth: "2005-05-05" },
    });
    expect(missing.status).toBe(422);
    expect(missing.body.error.details.fields.relationshipId).toBeTruthy();

    const dup = await officer("POST", "/registrations", {
      mode: "EXISTING_FAMILY", declaration: true, familyCode,
      member: { ...required, fullName: "test  HEAD", genderId: male, dateOfBirth: "1980-01-01", relationshipId: son },
    });
    expect(dup.status).toBe(409);
  });

  it("numbers the next member inside the family", async () => {
    const r = await officer("POST", "/registrations", {
      mode: "EXISTING_FAMILY", declaration: true, familyCode,
      member: { ...required, fullName: "Test Son", genderId: male, dateOfBirth: "2005-05-05", relationshipId: son },
    });
    expect(r.status).toBe(200);
    expect(r.body.memberCode).toBe("MYSU-HUNS-0001-02");
  });

  it("does not let an officer without the permission decide", async () => {
    expect((await officer("POST", `/approvals/${regId}/approve`, {})).status).toBe(403);
  });

  it("blocks verification until the mobile number is verified, then walks SUBMITTED → VERIFIED → APPROVED", async () => {
    const blocked = await approver("POST", `/approvals/${regId}/verify`, {});
    expect(blocked.status).toBe(409);

    const otp = await approver("POST", `/approvals/${regId}/contact/request`);
    expect(otp.status).toBe(200);
    const confirmed = await approver("POST", `/approvals/${regId}/contact/confirm`, { code: otp.body.otp.devCode });
    expect(confirmed.body.member.contactVerification).toBe("VERIFIED");

    const verified = await approver("POST", `/approvals/${regId}/verify`, { note: "Checked." });
    expect(verified.body.status).toBe("VERIFIED");

    const approved = await approver("POST", `/approvals/${regId}/approve`);
    expect(approved.status).toBe(200);
    expect(approved.body.status).toBe("APPROVED");
    expect(approved.body.member.lifecycle).toBe("ACTIVE");
    expect(approved.body.history.map((h: { action: string }) => h.action)).toEqual(["APPROVED", "VERIFIED", "CONTACT_VERIFIED", "SUBMITTED"]);

    const again = await approver("POST", `/approvals/${regId}/approve`);
    expect(again.status).toBe(409);

    const onboarding = await prisma.onboardingItem.count({ where: { memberId: approved.body.member.id } });
    expect(onboarding).toBe(5);
  });

  it("needs a reason of at least 10 characters to reject", async () => {
    const list = await approver("GET", "/approvals?queue=contact");
    const pending = list.body.items.find((i: { memberName: string }) => i.memberName === "Test Son");
    expect(pending).toBeTruthy();
    expect((await approver("POST", `/approvals/${pending.id}/reject`, { reason: "short" })).status).toBe(400);
    const rejected = await approver("POST", `/approvals/${pending.id}/reject`, { reason: "Entered twice by mistake at the camp." });
    expect(rejected.body.status).toBe("REJECTED");
    expect(rejected.body.member.lifecycle).toBe("REJECTED");
  });

  it("paginates and filters the registration list", async () => {
    const all = await approver("GET", "/registrations?pageSize=1&page=2&sort=regNo&dir=asc");
    expect(all.status).toBe(200);
    expect(all.body).toMatchObject({ total: 2, page: 2, pageSize: 1 });
    expect(all.body.items).toHaveLength(1);
    const approved = await approver("GET", "/registrations?status=APPROVED");
    expect(approved.body.total).toBe(1);
    expect((await approver("GET", "/registrations?status=NOPE")).status).toBe(422);
  });
});

describe("22-field member register (member app)", () => {
  const PASSWORD = "Member@2026";
  const MOBILE = "9123456780";
  let token: string;
  let memberCode: string;
  let newFamilyCode: string;
  let full: Record<string, unknown>;
  const call = async (method: "GET" | "POST" | "PUT", url: string, payload?: unknown, auth = token) => {
    const res = await app.inject({ method, url: `/api/v1${url}`, headers: auth ? { authorization: `Bearer ${auth}` } : {}, ...(payload === undefined ? {} : { payload: payload as object }) });
    return { status: res.statusCode, body: res.json() };
  };

  beforeAll(async () => {
    const reg = await call("POST", "/auth/register", { displayName: "Register Tester", mobile: MOBILE, password: PASSWORD }, "");
    expect(reg.status).toBe(200);
    const session = reg.body.requiresVerification
      ? (await call("POST", "/auth/verify-account", { mobile: MOBILE, code: reg.body.otp.devCode }, "")).body
      : reg.body.session;
    token = session.accessToken;
    expect(token).toBeTruthy();

    const native = await placeOf("Mysuru", "Hunsur");
    const gp = await prisma.gramPanchayat.findFirstOrThrow({ where: { talukId: native.talukId, name: "Bilikere" } });
    const village = await prisma.village.findFirstOrThrow({ where: { gramPanchayatId: gp.id, name: "Bilikere" } });
    full = {
      isSelf: true, fullName: "Register Tester", genderId: male, dateOfBirth: "1980-02-02", mobile: MOBILE,
      fatherOrGuardianName: "Ramaiah", casteCategoryId: await opt("CASTE_CATEGORY", "BOLEYA_DASAR"),
      maritalStatusId: await opt("MARITAL_STATUS", "MARRIED"), dateOfMarriage: "2005-06-10",
      educationId: await opt("EDUCATION", "GRADUATE"), occupationId: await opt("OCCUPATION", "GOVT"),
      nativeDistrictId: native.districtId, nativeTalukId: native.talukId, nativeGramPanchayatId: gp.id, nativeVillageId: village.id,
      gotraBedagu: "Kashyapa", agricultureLand: true, ownSite: false, ownBuilding: true,
      rdNumber: "RD0012345678901", postalAddress: "12, Temple Street, Anekal - 562106", remarks: "Registered from the member app.",
    };
  });

  it("stores every field of a NEW_FAMILY submit and returns it to the member and to admins", async () => {
    const present = await placeOf("Bengaluru Urban", "Anekal");
    const r = await call("POST", "/registrations", { mode: "NEW_FAMILY", declaration: true, family: present, member: full });
    expect(r.status).toBe(200);
    expect(r.body.familyCode).toMatch(/^[A-Z]{4}-[A-Z]{4}-\d{4}$/);
    expect(r.body.familyCode).toBe("BENG-ANEK-0001");
    expect(r.body.memberCode).toMatch(/^[A-Z]{4}-[A-Z]{4}-\d{4}-\d{2}$/);
    memberCode = r.body.memberCode;
    newFamilyCode = r.body.familyCode;

    const expected = {
      fatherOrGuardianName: "Ramaiah", casteCategory: "Boleya Dasar", maritalStatus: "Married", dateOfMarriage: "2005-06-10",
      education: "Graduate", occupation: "Government", nativeDistrictId: full.nativeDistrictId, nativeTalukId: full.nativeTalukId,
      nativeGramPanchayatId: full.nativeGramPanchayatId, nativeVillageId: full.nativeVillageId,
      nativePlace: { district: "Mysuru", taluk: "Hunsur", gramPanchayat: "Bilikere", village: "Bilikere" },
      gotraBedagu: "Kashyapa", agricultureLand: true, ownSite: false, ownBuilding: true,
      rdNumber: "RD0012345678901", postalAddress: "12, Temple Street, Anekal - 562106", remarks: "Registered from the member app.",
      location: expect.objectContaining({ district: "Bengaluru Urban", taluk: "Anekal" }),
    };
    const mine = await call("GET", `/me/registrations/${r.body.registrationId}`);
    expect(mine.status).toBe(200);
    expect(mine.body.member).toMatchObject(expected);
    expect(mine.body.member.serialNo).toEqual(expect.any(Number));
    expect(mine.body.member.age).toBeGreaterThanOrEqual(45);

    const admin = await approver("GET", `/registrations/${r.body.registrationId}`);
    expect(admin.status).toBe(200);
    expect(admin.body.member).toMatchObject(expected);
    expect(admin.body.member.serialNo).toBe(mine.body.member.serialNo);
  });

  it("requires the date of marriage for a married member and checks it", async () => {
    const add = (member: Record<string, unknown>) =>
      call("POST", "/registrations", { mode: "EXISTING_FAMILY", declaration: true, familyCode: newFamilyCode, member: { ...full, isSelf: false, aadhaar: null, mobile: null, relationshipId: son, ...member } });
    const missing = await add({ fullName: "Married Son", dateOfBirth: "1999-01-01", dateOfMarriage: null });
    expect(missing.status).toBe(422);
    expect(missing.body.error.details.fields.dateOfMarriage).toBeTruthy();
    const early = await add({ fullName: "Married Son", dateOfBirth: "1999-01-01", dateOfMarriage: "1998-01-01" });
    expect(early.status).toBe(422);
    expect(early.body.error.details.fields.dateOfMarriage).toBeTruthy();

    // Not married: any date sent is dropped.
    const single = await add({ fullName: "Unmarried Son", dateOfBirth: "2004-01-01", maritalStatusId: await opt("MARITAL_STATUS", "UNMARRIED"), dateOfMarriage: "2020-01-01" });
    expect(single.status).toBe(200);
    expect((await call("GET", `/me/members/${single.body.memberCode}`)).body.dateOfMarriage).toBeNull();
  });

  it("rejects a native place that does not cascade", async () => {
    const other = await placeOf("Mandya", "Maddur");
    const base = { mode: "EXISTING_FAMILY", declaration: true, familyCode: newFamilyCode };
    const member = { ...full, isSelf: false, aadhaar: null, mobile: null, relationshipId: son, fullName: "Cascade Son", dateOfBirth: "2001-01-01" };
    const wrongTaluk = await call("POST", "/registrations", { ...base, member: { ...member, nativeTalukId: other.talukId, nativeGramPanchayatId: null, nativeVillageId: null } });
    expect(wrongTaluk.status).toBe(422);
    expect(wrongTaluk.body.error.details.fields.nativeTalukId).toBeTruthy();
    const noGp = await call("POST", "/registrations", { ...base, member: { ...member, nativeGramPanchayatId: null } });
    expect(noGp.status).toBe(422);
    expect(noGp.body.error.details.fields.nativeVillageId).toBeTruthy();
    const missing = await call("POST", "/registrations", { ...base, member: { ...member, nativeDistrictId: null, nativeTalukId: null, nativeGramPanchayatId: null, nativeVillageId: null } });
    expect(missing.status).toBe(422);
    expect(missing.body.error.details.fields).toMatchObject({ nativeDistrictId: expect.any(String), nativeTalukId: expect.any(String) });
  });

  it("signs in with the Member ID instead of the mobile number", async () => {
    const ok = await call("POST", "/auth/login", { identifier: memberCode.toLowerCase(), password: PASSWORD }, "");
    expect(ok.status).toBe(200);
    expect(ok.body.accessToken).toBeTruthy();
    expect(ok.body.account.mobile).toBe(MOBILE);
    const unknown = await call("POST", "/auth/login", { identifier: "BENG-ANEK-9999-01", password: PASSWORD }, "");
    expect(unknown.status).toBe(401);
    expect(unknown.body.error.code).toBe("INVALID_CREDENTIALS");
  });

  it("serves only active options and the new fields in the registration config", async () => {
    const r = await call("GET", "/public/registration-config", undefined, "");
    expect(r.status).toBe(200);
    expect(r.body.options.CASTE_CATEGORY.map((o: { code: string }) => o.code)).toEqual(["CHANNA_DASAR", "BOLEYA_DASAR", "MALA_DASARI", "HOLEYA_DASARI"]);
    expect(r.body.options.MARITAL_STATUS.map((o: { code: string }) => o.code)).toEqual(["MARRIED", "UNMARRIED"]);
    const keys = r.body.fields.map((f: { key: string }) => f.key);
    for (const k of ["nativeDistrictId", "nativeTalukId", "gotraBedagu", "dateOfMarriage", "agricultureLand", "ownSite", "ownBuilding", "rdNumber", "postalAddress", "remarks"]) expect(keys).toContain(k);
    expect(r.body.idFormat.memberExample).toBe("BENG-ANEK-0001-01");
  });
});

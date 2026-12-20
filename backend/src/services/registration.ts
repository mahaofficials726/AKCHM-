import { Prisma, type Member, type RegistrationType } from "@prisma/client";
import { z } from "zod";
import { prisma, type Tx } from "../db.js";
import { aadhaarFingerprint, isValidAadhaar } from "../lib/aadhaar.js";
import { audit, type Actor } from "../lib/audit.js";
import { ApiError, badRequest, conflict, notFound } from "../lib/errors.js";
import { issueFamilyCode, issueMemberNumber, issueRegNo } from "../lib/ids.js";
import { maskAadhaar, maskEmail, maskMobile, maskName } from "../lib/mask.js";
import { sendTemplate } from "../lib/notify.js";
import { getWorkflow } from "../lib/settings.js";
import { emailSchema, mobileSchema, nameSchema, parse } from "../lib/validate.js";

// ───────────── Field catalogue ─────────────
// fieldKey → master category for dropdown fields. Field visibility/required
// flags come from FieldSetting; `locked` fields are always required.
export const OPTION_FIELDS: Record<string, string> = {
  genderId: "GENDER",
  relationshipId: "RELATIONSHIP",
  maritalStatusId: "MARITAL_STATUS",
  educationId: "EDUCATION",
  occupationId: "OCCUPATION",
  casteCategoryId: "CASTE_CATEGORY",
  gotraId: "GOTRA",
  landHoldingId: "LAND_HOLDING",
  propertyOwnershipId: "PROPERTY_OWNERSHIP",
};

export const MEMBER_FIELDS = [
  "fullName", "genderId", "dateOfBirth", "relationshipId", "fatherOrGuardianName", "maritalStatusId",
  "mobile", "email", "aadhaar", "educationId", "occupationId", "casteCategoryId", "gotraId",
  "landHoldingId", "propertyOwnershipId",
  // Native place (the family's district/taluk/... is the PRESENT place).
  "nativeDistrictId", "nativeTalukId", "nativeGramPanchayatId", "nativeVillageId",
  "gotraBedagu", "dateOfMarriage", "agricultureLand", "ownSite", "ownBuilding", "rdNumber", "postalAddress", "remarks",
] as const;
export const FAMILY_FIELDS = ["districtId", "talukId", "gramPanchayatId", "villageId", "addressLine", "pincode"] as const;

const optStr = z.string().trim().max(200).optional().nullable().transform((v) => (v ? v : null));
const optText = (max: number) => z.string().trim().max(max, `Use at most ${max} characters.`).optional().nullable().transform((v) => (v ? v : null));
const optBool = z.boolean().optional().nullable().transform((v) => v ?? null);
const isEmpty = (v: unknown) => v === null || v === undefined || v === "";

export const memberInput = z.object({
  isSelf: z.boolean().default(false),
  fullName: nameSchema,
  genderId: optStr,
  dateOfBirth: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Use the date picker."),
  relationshipId: optStr,
  fatherOrGuardianName: z.union([nameSchema, z.literal(""), z.null()]).optional().transform((v) => (v ? v : null)),
  maritalStatusId: optStr,
  mobile: z.union([mobileSchema, z.literal(""), z.null()]).optional().transform((v) => (v ? v : null)),
  email: z.union([emailSchema, z.literal(""), z.null()]).optional().transform((v) => (v ? v : null)),
  aadhaar: z.string().trim().optional().nullable().transform((v) => (v ? v.replace(/[\s-]/g, "") : null)),
  educationId: optStr,
  occupationId: optStr,
  casteCategoryId: optStr,
  gotraId: optStr,
  landHoldingId: optStr,
  propertyOwnershipId: optStr,
  nativeDistrictId: optStr,
  nativeTalukId: optStr,
  nativeGramPanchayatId: optStr,
  nativeVillageId: optStr,
  gotraBedagu: optText(120),
  dateOfMarriage: z
    .union([z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Use the date picker."), z.literal(""), z.null()])
    .optional()
    .transform((v) => (v ? v : null)),
  agricultureLand: optBool,
  ownSite: optBool,
  ownBuilding: optBool,
  rdNumber: optText(60),
  postalAddress: optText(500),
  remarks: optText(1000),
  extra: z.record(z.string().max(60), z.string().max(500)).optional().nullable(),
});
export type MemberInput = z.infer<typeof memberInput>;

export const familyInput = z.object({
  districtId: z.string().min(1, "Select a district."),
  talukId: z.string().min(1, "Select a taluk."),
  gramPanchayatId: optStr,
  villageId: optStr,
  addressLine: z.string().trim().max(300).optional().nullable().transform((v) => (v ? v : null)),
  pincode: z
    .string()
    .trim()
    .optional()
    .nullable()
    .transform((v) => (v ? v : null))
    .refine((v) => v === null || /^[1-9]\d{5}$/.test(v), "Enter a valid 6-digit PIN code."),
});

export const submitInput = z.discriminatedUnion("mode", [
  z.object({ mode: z.literal("NEW_FAMILY"), family: familyInput, member: memberInput, declaration: z.literal(true, { errorMap: () => ({ message: "Please confirm the declaration." }) }), draftId: z.string().optional() }),
  z.object({ mode: z.literal("EXISTING_FAMILY"), familyCode: z.string().trim().min(3), member: memberInput, declaration: z.literal(true, { errorMap: () => ({ message: "Please confirm the declaration." }) }), draftId: z.string().optional() }),
]);
export type SubmitInput = z.infer<typeof submitInput>;

export interface Warning {
  code: string;
  message: string;
  refs?: string[];
}

const normName = (s: string) => s.toLowerCase().replace(/[^\p{L}]/gu, "");

function ageOn(dob: Date, at = new Date()) {
  let a = at.getFullYear() - dob.getFullYear();
  const m = at.getMonth() - dob.getMonth();
  if (m < 0 || (m === 0 && at.getDate() < dob.getDate())) a--;
  return a;
}

// Whole years today for a @db.Date value (stored as UTC midnight).
function ageYears(dob: Date, at = new Date()) {
  let a = at.getFullYear() - dob.getUTCFullYear();
  const m = at.getMonth() - dob.getUTCMonth();
  if (m < 0 || (m === 0 && at.getDate() < dob.getUTCDate())) a--;
  return a;
}

const todayIso = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};

// ───────────── Validation ─────────────

export async function validateMemberAgainstSettings(tx: Tx, m: MemberInput, isHead: boolean) {
  const settings = await tx.fieldSetting.findMany();
  const byKey = new Map(settings.map((s) => [s.fieldKey, s]));
  const fields: Record<string, string> = {};
  const wf = await getWorkflow();
  const rec = m as Record<string, unknown>;
  const visibleOf = (key: string) => {
    const s = byKey.get(key);
    return s ? s.visible || s.locked : true;
  };

  for (const key of MEMBER_FIELDS) {
    const s = byKey.get(key);
    const visible = visibleOf(key);
    const required = s ? s.locked || (s.visible && s.required) : false;
    // Booleans: `false` is an answer ("No"), only null/undefined is missing.
    if (!visible && !isEmpty(rec[key])) rec[key] = null;
    if (required && isEmpty(rec[key]) && !(key === "relationshipId" && isHead)) fields[key] = `${s?.label ?? key} is required.`;
  }

  const dob = new Date(`${m.dateOfBirth}T00:00:00Z`);
  const dobOk = !(Number.isNaN(dob.getTime()) || dob > new Date());
  if (!dobOk) fields.dateOfBirth = "Enter a valid date of birth.";
  else if (ageOn(dob) > 120) fields.dateOfBirth = "Check the year of birth.";
  else if (ageOn(dob) < wf.minimumAgeYears) fields.dateOfBirth = `Members must be at least ${wf.minimumAgeYears} years old.`;

  if (m.aadhaar && !isValidAadhaar(m.aadhaar)) fields.aadhaar = "This is not a valid Aadhaar number.";

  const chosen = new Map<string, { code: string }>();
  for (const [key, cat] of Object.entries(OPTION_FIELDS)) {
    const id = rec[key] as string | null;
    if (!id) continue;
    const opt = await tx.masterOption.findFirst({ where: { id, categoryKey: cat, isActive: true } });
    if (!opt) fields[key] = "Select a valid option.";
    else chosen.set(key, opt);
  }

  // Native place: same cascade rules as the family (present) location.
  if (m.nativeDistrictId && !(await tx.district.findFirst({ where: { id: m.nativeDistrictId, isActive: true } })))
    fields.nativeDistrictId = "Select an approved district.";
  if (m.nativeTalukId && !fields.nativeDistrictId) {
    if (!m.nativeDistrictId) fields.nativeTalukId = "Select the native district first.";
    else if (!(await tx.taluk.findFirst({ where: { id: m.nativeTalukId, districtId: m.nativeDistrictId, isActive: true } })))
      fields.nativeTalukId = "Select an approved taluk in this district.";
  }
  if (m.nativeGramPanchayatId) {
    if (!m.nativeTalukId) fields.nativeGramPanchayatId = "Select the native taluk first.";
    else if (!(await tx.gramPanchayat.findFirst({ where: { id: m.nativeGramPanchayatId, talukId: m.nativeTalukId, isActive: true } })))
      fields.nativeGramPanchayatId = "Select a gram panchayat in this taluk.";
  }
  if (m.nativeVillageId) {
    if (!m.nativeGramPanchayatId) fields.nativeVillageId = "Select the gram panchayat first.";
    else if (!(await tx.village.findFirst({ where: { id: m.nativeVillageId, gramPanchayatId: m.nativeGramPanchayatId, isActive: true } })))
      fields.nativeVillageId = "Select a village in this gram panchayat.";
  }

  // Date of marriage: asked (and required) only for a married member.
  if (chosen.get("maritalStatusId")?.code !== "MARRIED") m.dateOfMarriage = null;
  else if (visibleOf("dateOfMarriage") && !fields.dateOfMarriage) {
    if (!m.dateOfMarriage) fields.dateOfMarriage = `${byKey.get("dateOfMarriage")?.label ?? "Date of marriage"} is required for a married member.`;
    else {
      const dm = new Date(`${m.dateOfMarriage}T00:00:00Z`);
      if (Number.isNaN(dm.getTime()) || dm.toISOString().slice(0, 10) !== m.dateOfMarriage || m.dateOfMarriage > todayIso())
        fields.dateOfMarriage = "Enter a valid date of marriage (not in the future).";
      else if (dobOk && dm < dob) fields.dateOfMarriage = "The date of marriage cannot be before the date of birth.";
    }
  }
  if (Object.keys(fields).length) throw new ApiError(422, "VALIDATION_FAILED", "Please correct the highlighted fields.", { fields });
}

export async function validateLocation(tx: Tx, f: z.infer<typeof familyInput>) {
  const fields: Record<string, string> = {};
  const district = await tx.district.findFirst({ where: { id: f.districtId, isActive: true } });
  if (!district) fields.districtId = "Select an approved district.";
  const taluk = await tx.taluk.findFirst({ where: { id: f.talukId, districtId: f.districtId, isActive: true } });
  if (!taluk) fields.talukId = "Select an approved taluk in this district.";
  if (f.gramPanchayatId) {
    const gp = await tx.gramPanchayat.findFirst({ where: { id: f.gramPanchayatId, talukId: f.talukId, isActive: true } });
    if (!gp) fields.gramPanchayatId = "Select a gram panchayat in this taluk.";
  }
  if (f.villageId) {
    if (!f.gramPanchayatId) fields.villageId = "Select the gram panchayat first.";
    else {
      const v = await tx.village.findFirst({ where: { id: f.villageId, gramPanchayatId: f.gramPanchayatId, isActive: true } });
      if (!v) fields.villageId = "Select a village in this gram panchayat.";
    }
  }
  const settings = await tx.fieldSetting.findMany({ where: { fieldKey: { in: [...FAMILY_FIELDS] } } });
  for (const s of settings) {
    const value = (f as Record<string, unknown>)[s.fieldKey];
    if ((s.locked || (s.visible && s.required)) && !value && !fields[s.fieldKey]) fields[s.fieldKey] = `${s.label} is required.`;
  }
  if (Object.keys(fields).length) throw new ApiError(422, "VALIDATION_FAILED", "Please correct the highlighted fields.", { fields });
  return { district: district!, taluk: taluk! };
}

// ───────────── Duplicate rules ─────────────
//  Hard stops: same Aadhaar on any live member; same name + DOB inside one family.
//  Reviewer warnings: same name + DOB in another family; heavily shared mobile;
//  adding to a family the submitting account is not linked to.

export async function duplicateChecks(
  tx: Tx,
  m: MemberInput,
  familyId: string | null,
  excludeMemberId: string | null,
): Promise<{ warnings: Warning[]; aadhaar: { hash: string; last4: string } | null }> {
  const warnings: Warning[] = [];
  let fp: { hash: string; last4: string } | null = null;
  const notSelf = excludeMemberId ? { id: { not: excludeMemberId } } : {};

  if (m.aadhaar) {
    fp = aadhaarFingerprint(m.aadhaar);
    // Serialise concurrent submissions carrying the same Aadhaar.
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${fp.hash}))`;
    const clash = await tx.member.findFirst({ where: { aadhaarHash: fp.hash, lifecycle: { not: "REJECTED" }, ...notSelf } });
    if (clash)
      throw conflict(
        "A member with this Aadhaar number is already registered. If you believe this is a mistake, contact support.",
        { fields: { aadhaar: "Already registered." } },
      );
  }

  const dob = new Date(`${m.dateOfBirth}T00:00:00Z`);
  const sameDob = await tx.member.findMany({
    where: { dateOfBirth: dob, lifecycle: { not: "REJECTED" }, ...notSelf },
    select: { id: true, fullName: true, familyId: true, memberCode: true },
  });
  const sameName = sameDob.filter((x) => normName(x.fullName) === normName(m.fullName));
  if (familyId && sameName.some((x) => x.familyId === familyId))
    throw conflict("This person is already registered in this family.", { fields: { fullName: "Already a member of this family." } });
  const elsewhere = sameName.filter((x) => x.familyId !== familyId);
  if (elsewhere.length)
    warnings.push({ code: "POSSIBLE_DUPLICATE", message: "A member with the same name and date of birth exists in another family.", refs: elsewhere.map((x) => x.memberCode) });

  if (m.mobile) {
    const wf = await getWorkflow();
    const users = await tx.member.findMany({
      where: { mobile: m.mobile, lifecycle: { not: "REJECTED" }, ...notSelf },
      select: { familyId: true, memberCode: true },
    });
    if (users.length + 1 >= wf.sharedMobileWarnThreshold)
      warnings.push({ code: "SHARED_MOBILE_HIGH_USE", message: `This mobile number is used by ${users.length + 1} members.` });
    const otherFamilies = [...new Set(users.filter((u) => u.familyId !== familyId).map((u) => u.familyId))];
    if (otherFamilies.length)
      warnings.push({
        code: "MOBILE_IN_OTHER_FAMILY",
        message: "This mobile number is also recorded in another family.",
        refs: users.filter((u) => u.familyId !== familyId).map((u) => u.memberCode),
      });
  }
  return { warnings, aadhaar: fp };
}

// ───────────── Submission ─────────────

interface Submitter {
  accountId?: string;
  adminId?: string;
  actor: Actor;
}

// Columns written from a validated MemberInput (submit, resubmit, admin edit).
export function memberData(m: MemberInput) {
  return {
    fullName: m.fullName.replace(/\s+/g, " "),
    genderId: m.genderId!,
    dateOfBirth: new Date(`${m.dateOfBirth}T00:00:00Z`),
    relationshipId: m.relationshipId,
    fatherOrGuardianName: m.fatherOrGuardianName,
    maritalStatusId: m.maritalStatusId,
    mobile: m.mobile,
    email: m.email,
    educationId: m.educationId,
    occupationId: m.occupationId,
    casteCategoryId: m.casteCategoryId,
    gotraId: m.gotraId,
    landHoldingId: m.landHoldingId,
    propertyOwnershipId: m.propertyOwnershipId,
    nativeDistrictId: m.nativeDistrictId,
    nativeTalukId: m.nativeTalukId,
    nativeGramPanchayatId: m.nativeGramPanchayatId,
    nativeVillageId: m.nativeVillageId,
    gotraBedagu: m.gotraBedagu,
    dateOfMarriage: m.dateOfMarriage ? new Date(`${m.dateOfMarriage}T00:00:00Z`) : null,
    agricultureLand: m.agricultureLand,
    ownSite: m.ownSite,
    ownBuilding: m.ownBuilding,
    rdNumber: m.rdNumber,
    postalAddress: m.postalAddress,
    remarks: m.remarks,
    extra: (m.extra ?? undefined) as Prisma.InputJsonValue | undefined,
  };
}

async function contactStatusFor(tx: Tx, mobile: string | null, accountId?: string) {
  if (!accountId) return "UNVERIFIED" as const;
  const acc = await tx.memberAccount.findUnique({ where: { id: accountId } });
  if (!acc?.mobileVerifiedAt) return "UNVERIFIED" as const;
  // A member with no mobile of their own is reached through the submitting
  // account's verified number; a different number must be verified itself.
  return !mobile || mobile === acc.mobile ? ("VERIFIED" as const) : ("UNVERIFIED" as const);
}

export async function submitRegistration(input: SubmitInput, by: Submitter) {
  const wf = await getWorkflow();
  if (by.accountId && !wf.allowMemberSelfRegistration)
    throw new ApiError(403, "REGISTRATION_CLOSED", "Registration through the app is currently closed.");

  const result = await prisma.$transaction(
    async (tx) => {
      let family: { id: string; familyCode: string };
      let type: RegistrationType;
      const warnings: Warning[] = [];
      let isHead = false;

      if (input.mode === "NEW_FAMILY") {
        const { district, taluk } = await validateLocation(tx, input.family);
        await validateMemberAgainstSettings(tx, input.member, true);
        const dup = await duplicateChecks(tx, input.member, null, null);
        warnings.push(...dup.warnings);
        const { code, version } = await issueFamilyCode(tx, district, taluk);
        family = await tx.family.create({
          data: {
            familyCode: code,
            idConfigVersion: version,
            districtId: input.family.districtId,
            talukId: input.family.talukId,
            gramPanchayatId: input.family.gramPanchayatId,
            villageId: input.family.villageId,
            addressLine: input.family.addressLine,
            pincode: input.family.pincode,
            createdByAccountId: by.accountId,
            createdByAdminId: by.adminId,
          },
        });
        if (by.accountId) await tx.accountFamilyLink.create({ data: { accountId: by.accountId, familyId: family.id, role: "OWNER" } });
        type = "NEW_FAMILY";
        isHead = true;
        return finish(dup.aadhaar);
      } else {
        const f = await tx.family.findUnique({
          where: { familyCode: input.familyCode.toUpperCase() },
          include: { _count: { select: { members: { where: { lifecycle: { not: "REJECTED" } } } } } },
        });
        if (!f) throw notFound("Family");
        if (f._count.members >= wf.maxMembersPerFamily)
          throw conflict(`A family can have at most ${wf.maxMembersPerFamily} members.`);
        await validateMemberAgainstSettings(tx, input.member, false);
        const dup = await duplicateChecks(tx, input.member, f.id, null);
        warnings.push(...dup.warnings);
        if (by.accountId) {
          const link = await tx.accountFamilyLink.findUnique({ where: { accountId_familyId: { accountId: by.accountId, familyId: f.id } } });
          if (!link)
            warnings.push({ code: "FAMILY_LINK_UNVERIFIED", message: "Submitted by an account that is not yet linked to this family. Confirm the relationship before approving." });
        }
        family = f;
        type = "EXISTING_FAMILY";
        return finish(dup.aadhaar);
      }

      async function finish(fp: { hash: string; last4: string } | null) {
        if (input.member.isSelf && by.accountId) {
          const acc = await tx.memberAccount.findUnique({ where: { id: by.accountId }, include: { selfMember: true } });
          if (acc?.selfMember && acc.selfMember.lifecycle !== "REJECTED")
            throw conflict("Your account is already linked to your own member record. Register this person as a family member instead.", {
              fields: { isSelf: "Already linked." },
            });
        }
        const { memberNumber, memberCode } = await issueMemberNumber(tx, family.id, family.familyCode);
        const contact = await contactStatusFor(tx, input.member.mobile, by.accountId);
        const member = await tx.member.create({
          data: {
            ...memberData(input.member),
            familyId: family.id,
            memberNumber,
            memberCode,
            isHead,
            aadhaarHash: fp?.hash ?? null,
            aadhaarLast4: fp?.last4 ?? null,
            contactVerification: contact,
            identityVerification: wf.identityVerificationEnabled ? "PENDING" : "NOT_REQUIRED",
            // Linked only when the applicant said "this is me": a shared phone
            // never makes every family member the account holder.
            accountId: input.member.isSelf && by.accountId ? by.accountId : null,
          },
        });
        const regNo = await issueRegNo(tx);
        const reg = await tx.registration.create({
          data: {
            regNo,
            memberId: member.id,
            type,
            channel: by.adminId ? "ADMIN" : "APP",
            warnings: warnings as unknown as Prisma.InputJsonValue,
            submittedByAccountId: by.accountId,
            submittedByAdminId: by.adminId,
          },
        });
        await tx.reviewAction.create({
          data: { registrationId: reg.id, action: "SUBMITTED", adminId: by.adminId, actorLabel: by.actor.name, toStatus: "SUBMITTED" },
        });
        if (input.draftId && by.accountId) await tx.registrationDraft.deleteMany({ where: { id: input.draftId, accountId: by.accountId } });
        await audit(by.actor, "registration.submit", "Registration", reg.id, `Submitted ${regNo} for ${memberCode} (${type === "NEW_FAMILY" ? "new family " + family.familyCode : "family " + family.familyCode})`, {}, tx);
        return { registrationId: reg.id, regNo, memberCode, familyCode: family.familyCode, memberNumber, warnings };
      }
    },
    { isolationLevel: Prisma.TransactionIsolationLevel.ReadCommitted, timeout: 20000 },
  );

  if (by.accountId) {
    const acc = await prisma.memberAccount.findUnique({ where: { id: by.accountId } });
    await sendTemplate(
      "REGISTRATION_CONFIRMATION",
      { mobile: acc?.mobile, email: acc?.email, accountId: by.accountId },
      { name: input.member.fullName, memberId: result.memberCode, familyId: result.familyCode, regNo: result.regNo },
    );
  }
  return result;
}

// Member edits a registration that was sent back for correction, then resubmits.
export async function resubmitRegistration(registrationId: string, accountId: string, m: MemberInput, actor: Actor) {
  return prisma.$transaction(async (tx) => {
    const reg = await tx.registration.findUnique({ where: { id: registrationId }, include: { member: true } });
    if (!reg || reg.submittedByAccountId !== accountId) throw notFound("Registration");
    if (reg.status !== "CORRECTION_REQUESTED") throw conflict("Only registrations sent back for correction can be edited.");
    await validateMemberAgainstSettings(tx, m, reg.member.isHead);
    const dup = await duplicateChecks(tx, m, reg.member.familyId, reg.memberId);
    const before = snapshot(reg.member);
    const contact = await contactStatusFor(tx, m.mobile, accountId);
    const updated = await tx.member.update({
      where: { id: reg.memberId },
      data: {
        ...memberData(m),
        ...(dup.aadhaar ? { aadhaarHash: dup.aadhaar.hash, aadhaarLast4: dup.aadhaar.last4 } : {}),
        contactVerification: contact,
      },
    });
    await tx.registration.update({
      where: { id: reg.id },
      data: { status: "SUBMITTED", warnings: dup.warnings as unknown as Prisma.InputJsonValue, correctionReason: null },
    });
    await tx.reviewAction.create({
      data: {
        registrationId: reg.id,
        action: "RESUBMITTED",
        actorLabel: actor.name,
        fromStatus: "CORRECTION_REQUESTED",
        toStatus: "SUBMITTED",
        changes: diff(before, snapshot(updated)) as Prisma.InputJsonValue,
      },
    });
    await audit(actor, "registration.resubmit", "Registration", reg.id, `Resubmitted ${reg.regNo}`, {}, tx);
    return { ok: true };
  });
}

// ───────────── Serialisation ─────────────

export function snapshot(m: Member) {
  return {
    fullName: m.fullName,
    genderId: m.genderId,
    dateOfBirth: m.dateOfBirth.toISOString().slice(0, 10),
    relationshipId: m.relationshipId,
    fatherOrGuardianName: m.fatherOrGuardianName,
    maritalStatusId: m.maritalStatusId,
    mobile: m.mobile,
    email: m.email,
    aadhaarLast4: m.aadhaarLast4,
    educationId: m.educationId,
    occupationId: m.occupationId,
    casteCategoryId: m.casteCategoryId,
    gotraId: m.gotraId,
    landHoldingId: m.landHoldingId,
    propertyOwnershipId: m.propertyOwnershipId,
    nativeDistrictId: m.nativeDistrictId,
    nativeTalukId: m.nativeTalukId,
    nativeGramPanchayatId: m.nativeGramPanchayatId,
    nativeVillageId: m.nativeVillageId,
    gotraBedagu: m.gotraBedagu,
    dateOfMarriage: m.dateOfMarriage ? m.dateOfMarriage.toISOString().slice(0, 10) : null,
    agricultureLand: m.agricultureLand,
    ownSite: m.ownSite,
    ownBuilding: m.ownBuilding,
    rdNumber: m.rdNumber,
    postalAddress: m.postalAddress,
    remarks: m.remarks,
  };
}

export function diff(a: Record<string, unknown>, b: Record<string, unknown>) {
  const out: Record<string, { from: unknown; to: unknown }> = {};
  for (const k of Object.keys(b)) if (JSON.stringify(a[k]) !== JSON.stringify(b[k])) {
    // Contact values are recorded as changed, not with their values.
    const sensitive = k === "mobile" || k === "email" || k === "aadhaarLast4";
    out[k] = sensitive ? { from: a[k] ? "(previous)" : null, to: b[k] ? "(updated)" : null } : { from: a[k], to: b[k] };
  }
  return out;
}

export async function optionLabels(): Promise<Map<string, string>> {
  const all = await prisma.masterOption.findMany({ select: { id: true, label: true } });
  return new Map(all.map((o) => [o.id, o.label]));
}

type Named = { name: string } | null | undefined;
type MemberWithFamily = Member & {
  family: { familyCode: string; district: { name: string }; taluk: { name: string }; gramPanchayat?: { name: string } | null; village?: { name: string } | null; addressLine: string | null; pincode: string | null };
  nativeDistrict?: Named;
  nativeTaluk?: Named;
  nativeGramPanchayat?: Named;
  nativeVillage?: Named;
};

export function memberDto(m: MemberWithFamily, labels: Map<string, string>, opts: { showContact: boolean }) {
  const l = (id: string | null) => (id ? labels.get(id) ?? null : null);
  return {
    id: m.id,
    serialNo: m.serialNo,
    memberCode: m.memberCode,
    memberNumber: m.memberNumber,
    familyCode: m.family.familyCode,
    isHead: m.isHead,
    isAccountHolder: !!m.accountId,
    fullName: m.fullName,
    gender: l(m.genderId),
    genderId: m.genderId,
    dateOfBirth: m.dateOfBirth.toISOString().slice(0, 10),
    age: ageYears(m.dateOfBirth),
    relationship: l(m.relationshipId),
    relationshipId: m.relationshipId,
    fatherOrGuardianName: m.fatherOrGuardianName,
    maritalStatus: l(m.maritalStatusId),
    maritalStatusId: m.maritalStatusId,
    education: l(m.educationId),
    educationId: m.educationId,
    occupation: l(m.occupationId),
    occupationId: m.occupationId,
    casteCategory: l(m.casteCategoryId),
    casteCategoryId: m.casteCategoryId,
    gotra: l(m.gotraId),
    gotraId: m.gotraId,
    landHolding: l(m.landHoldingId),
    landHoldingId: m.landHoldingId,
    propertyOwnership: l(m.propertyOwnershipId),
    propertyOwnershipId: m.propertyOwnershipId,
    nativeDistrictId: m.nativeDistrictId,
    nativeTalukId: m.nativeTalukId,
    nativeGramPanchayatId: m.nativeGramPanchayatId,
    nativeVillageId: m.nativeVillageId,
    nativePlace: {
      district: m.nativeDistrict?.name ?? null,
      taluk: m.nativeTaluk?.name ?? null,
      gramPanchayat: m.nativeGramPanchayat?.name ?? null,
      village: m.nativeVillage?.name ?? null,
    },
    gotraBedagu: m.gotraBedagu,
    dateOfMarriage: m.dateOfMarriage ? m.dateOfMarriage.toISOString().slice(0, 10) : null,
    agricultureLand: m.agricultureLand,
    ownSite: m.ownSite,
    ownBuilding: m.ownBuilding,
    rdNumber: m.rdNumber,
    postalAddress: m.postalAddress,
    remarks: m.remarks,
    mobile: opts.showContact ? m.mobile : maskMobile(m.mobile),
    email: opts.showContact ? m.email : maskEmail(m.email),
    aadhaar: maskAadhaar(m.aadhaarLast4),
    extra: m.extra,
    lifecycle: m.lifecycle,
    contactVerification: m.contactVerification,
    identityVerification: m.identityVerification,
    onboardingStatus: m.onboardingStatus,
    location: {
      district: m.family.district.name,
      taluk: m.family.taluk.name,
      gramPanchayat: m.family.gramPanchayat?.name ?? null,
      village: m.family.village?.name ?? null,
      addressLine: m.family.addressLine,
      pincode: m.family.pincode,
    },
    createdAt: m.createdAt,
  };
}

export const memberInclude = {
  family: { include: { district: true, taluk: true, gramPanchayat: true, village: true } },
  nativeDistrict: true,
  nativeTaluk: true,
  nativeGramPanchayat: true,
  nativeVillage: true,
} as const;

export function familyPreview(f: { familyCode: string; district: { name: string }; taluk: { name: string }; village?: { name: string } | null; members: { fullName: string; isHead: boolean; lifecycle: string }[] }) {
  const head = f.members.find((m) => m.isHead);
  return {
    familyCode: f.familyCode,
    district: f.district.name,
    taluk: f.taluk.name,
    village: f.village?.name ?? null,
    headName: head ? maskName(head.fullName) : null,
    memberCount: f.members.filter((m) => m.lifecycle !== "REJECTED").length,
  };
}

export { badRequest };

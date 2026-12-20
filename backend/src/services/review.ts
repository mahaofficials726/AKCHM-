import type { Prisma, RegistrationStatus, ReviewActionType } from "@prisma/client";
import { prisma, type Tx } from "../db.js";
import { audit } from "../lib/audit.js";
import type { AdminCtx } from "../lib/auth.js";
import { badRequest, conflict, forbidden, notFound } from "../lib/errors.js";
import { sendTemplate } from "../lib/notify.js";
import { getWorkflow } from "../lib/settings.js";

// The review state machine.
//
//   SUBMITTED ──verify──▶ VERIFIED ──approve──▶ APPROVED
//       │  └────────────approve──────────────▶ APPROVED
//       ├──request correction──▶ CORRECTION_REQUESTED ──member resubmits──▶ SUBMITTED
//       └──reject──▶ REJECTED            (VERIFIED may also be rejected or sent back)
//
// OTP confirms only that a phone number is reachable; it is never identity
// verification. Identity is a separate, manual outcome recorded by an officer.

const TRANSITIONS: Record<string, RegistrationStatus[]> = {
  verify: ["SUBMITTED"],
  approve: ["SUBMITTED", "VERIFIED"],
  reject: ["SUBMITTED", "VERIFIED", "CORRECTION_REQUESTED"],
  correction: ["SUBMITTED", "VERIFIED"],
};

export const ONBOARDING_KEYS = [
  { key: "ACCOUNT_ACCESS", label: "Account access" },
  { key: "WELCOME_SENT", label: "Welcome communication" },
  { key: "FIRST_LOGIN", label: "First sign-in" },
  { key: "PROFILE_COMPLETED", label: "Profile completed" },
  { key: "POLICIES_ACKNOWLEDGED", label: "Terms & privacy acknowledged" },
] as const;

const STATUS_PHRASE: Record<RegistrationStatus, string> = {
  SUBMITTED: "A submitted registration",
  CORRECTION_REQUESTED: "A registration that is waiting for correction",
  VERIFIED: "A verified registration",
  APPROVED: "An approved registration",
  REJECTED: "A rejected registration",
};
const describe = (s: RegistrationStatus) => STATUS_PHRASE[s];

async function load(tx: Tx, id: string) {
  const reg = await tx.registration.findUnique({ where: { id }, include: { member: { include: { family: true } } } });
  if (!reg) throw notFound("Registration");
  return reg;
}

function guardOwnSubmission(reg: { submittedByAdminId: string | null }, admin: AdminCtx) {
  // Four-eyes rule: an officer may not decide a registration they entered.
  if (reg.submittedByAdminId === admin.id && !admin.isSuperAdmin)
    throw forbidden("You entered this registration, so another officer must decide it.");
}

async function record(
  tx: Tx,
  regId: string,
  admin: AdminCtx,
  action: ReviewActionType,
  from: RegistrationStatus | null,
  to: RegistrationStatus | null,
  reason?: string | null,
  internal = false,
) {
  await tx.reviewAction.create({
    data: { registrationId: regId, action, adminId: admin.id, actorLabel: admin.name, fromStatus: from, toStatus: to, reason, internal },
  });
}

export async function verifyRegistration(id: string, admin: AdminCtx, note?: string) {
  const wf = await getWorkflow();
  await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    if (!TRANSITIONS.verify.includes(reg.status)) throw conflict(`${describe(reg.status)} cannot be verified.`);
    guardOwnSubmission(reg, admin);
    if (wf.requireContactVerification && reg.member.contactVerification !== "VERIFIED")
      throw conflict("Contact details are not verified yet. Verify the mobile number first.");
    await tx.registration.update({ where: { id }, data: { status: "VERIFIED" } });
    await record(tx, id, admin, "VERIFIED", reg.status, "VERIFIED", note);
    await audit(admin.actor, "approval.verify", "Registration", id, `Verified ${reg.regNo}`, {}, tx);
  });
}

export async function approveRegistration(id: string, admin: AdminCtx, note?: string) {
  const wf = await getWorkflow();
  const reg = await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    if (!TRANSITIONS.approve.includes(reg.status)) throw conflict(`${describe(reg.status)} cannot be approved.`);
    guardOwnSubmission(reg, admin);
    if (wf.requireContactVerification && reg.member.contactVerification !== "VERIFIED")
      throw conflict("Contact details are not verified. Approval needs a verified mobile number.");
    if (wf.identityVerificationEnabled && reg.member.identityVerification !== "VERIFIED")
      throw conflict("Identity verification is enabled and has not been completed for this member.");
    await tx.registration.update({ where: { id }, data: { status: "APPROVED", decidedAt: new Date(), decidedById: admin.id, correctionReason: null } });
    await tx.member.update({ where: { id: reg.memberId }, data: { lifecycle: "ACTIVE" } });
    if (reg.submittedByAccountId) {
      await tx.accountFamilyLink.upsert({
        where: { accountId_familyId: { accountId: reg.submittedByAccountId, familyId: reg.member.familyId } },
        create: { accountId: reg.submittedByAccountId, familyId: reg.member.familyId, role: "MANAGER" },
        update: {},
      });
    }
    for (const k of ONBOARDING_KEYS)
      await tx.onboardingItem.upsert({ where: { memberId_key: { memberId: reg.memberId, key: k.key } }, create: { memberId: reg.memberId, key: k.key }, update: {} });
    await record(tx, id, admin, "APPROVED", reg.status, "APPROVED", note);
    await audit(admin.actor, "approval.approve", "Registration", id, `Approved ${reg.regNo} (${reg.member.memberCode})`, {}, tx);
    return reg;
  });
  await refreshOnboarding(reg.memberId);
  await notifySubmitter(reg.submittedByAccountId, "REGISTRATION_APPROVED", { name: reg.member.fullName, memberId: reg.member.memberCode, familyId: reg.member.family.familyCode, regNo: reg.regNo });
}

export async function rejectRegistration(id: string, admin: AdminCtx, reason: string) {
  if (!reason || reason.trim().length < 10) throw badRequest("Give a reason of at least 10 characters.", { fields: { reason: "Required (10+ characters)." } });
  const reg = await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    if (!TRANSITIONS.reject.includes(reg.status)) throw conflict(`${describe(reg.status)} cannot be rejected.`);
    guardOwnSubmission(reg, admin);
    await tx.registration.update({ where: { id }, data: { status: "REJECTED", rejectionReason: reason.trim(), decidedAt: new Date(), decidedById: admin.id } });
    await tx.member.update({ where: { id: reg.memberId }, data: { lifecycle: "REJECTED" } });
    await record(tx, id, admin, "REJECTED", reg.status, "REJECTED", reason.trim());
    await audit(admin.actor, "approval.reject", "Registration", id, `Rejected ${reg.regNo}: ${reason.trim()}`, {}, tx);
    return reg;
  });
  await notifySubmitter(reg.submittedByAccountId, "REGISTRATION_REJECTED", { name: reg.member.fullName, regNo: reg.regNo, reason: reason.trim() });
}

export async function requestCorrection(id: string, admin: AdminCtx, reason: string) {
  if (!reason || reason.trim().length < 10) throw badRequest("Describe what needs correcting (10+ characters).", { fields: { reason: "Required (10+ characters)." } });
  const reg = await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    if (!TRANSITIONS.correction.includes(reg.status)) throw conflict(`${describe(reg.status)} cannot be sent back.`);
    if (!reg.submittedByAccountId)
      throw conflict("This registration was entered by an officer; correct it directly with Edit instead.");
    await tx.registration.update({ where: { id }, data: { status: "CORRECTION_REQUESTED", correctionReason: reason.trim() } });
    await record(tx, id, admin, "CORRECTION_REQUESTED", reg.status, "CORRECTION_REQUESTED", reason.trim());
    await audit(admin.actor, "approval.correction", "Registration", id, `Requested correction on ${reg.regNo}`, {}, tx);
    return reg;
  });
  await notifySubmitter(reg.submittedByAccountId, "CORRECTION_REQUESTED", { name: reg.member.fullName, regNo: reg.regNo, reason: reason.trim() });
}

export async function addNote(id: string, admin: AdminCtx, note: string) {
  if (!note?.trim()) throw badRequest("Write a note.", { fields: { note: "Required." } });
  await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    await record(tx, id, admin, "NOTE", null, null, note.trim(), true);
    await audit(admin.actor, "approval.note", "Registration", id, `Added a review note on ${reg.regNo}`, {}, tx);
  });
}

export async function setIdentity(id: string, admin: AdminCtx, status: "VERIFIED" | "FAILED" | "PENDING", note: string) {
  const wf = await getWorkflow();
  if (!wf.identityVerificationEnabled) throw conflict("Identity verification is not enabled in workflow settings.");
  if (!note?.trim()) throw badRequest("Record how identity was checked.", { fields: { note: "Required." } });
  await prisma.$transaction(async (tx) => {
    const reg = await load(tx, id);
    await tx.member.update({ where: { id: reg.memberId }, data: { identityVerification: status } });
    await record(tx, id, admin, "IDENTITY_UPDATED", null, null, `${status}: ${note.trim()}`);
    await audit(admin.actor, "approval.identity", "Member", reg.memberId, `Identity ${status.toLowerCase()} for ${reg.member.memberCode}`, {}, tx);
  });
}

async function notifySubmitter(accountId: string | null, key: string, vars: Record<string, string>) {
  if (!accountId) return;
  const acc = await prisma.memberAccount.findUnique({ where: { id: accountId } });
  if (acc) await sendTemplate(key, { mobile: acc.mobile, email: acc.email, accountId }, vars);
}

// ───────────── Onboarding ─────────────

export async function refreshOnboarding(memberId: string) {
  const m = await prisma.member.findUnique({
    where: { id: memberId },
    include: { onboardingItems: true, family: { include: { accounts: { include: { account: true } } } } },
  });
  if (!m || m.lifecycle !== "ACTIVE") return;
  const accounts = [
    ...(m.accountId ? [m.accountId] : []),
    ...m.family.accounts.map((a) => a.accountId),
  ];
  const auto: Record<string, boolean> = {};
  auto.ACCOUNT_ACCESS = accounts.length > 0;
  if (accounts.length) {
    const firstLogin = await prisma.memberAccount.findFirst({ where: { id: { in: accounts }, lastLoginAt: { not: null } } });
    auto.FIRST_LOGIN = !!firstLogin;
    const required = await prisma.policyPage.findMany({
      where: { requiresAcknowledgement: true, status: "PUBLISHED", currentVersionId: { not: null } },
      select: { currentVersionId: true },
    });
    if (required.length) {
      const acks = await prisma.policyAcknowledgement.findMany({
        where: { accountId: { in: accounts }, policyVersionId: { in: required.map((r) => r.currentVersionId!) } },
        select: { policyVersionId: true },
      });
      auto.POLICIES_ACKNOWLEDGED = required.every((r) => acks.some((a) => a.policyVersionId === r.currentVersionId));
    } else auto.POLICIES_ACKNOWLEDGED = true;
  }
  const requiredFields = await prisma.fieldSetting.findMany({ where: { OR: [{ locked: true }, { visible: true, required: true }] } });
  auto.PROFILE_COMPLETED = requiredFields
    .filter((f) => !["districtId", "talukId", "gramPanchayatId", "villageId", "addressLine", "pincode", "aadhaar"].includes(f.fieldKey))
    .every((f) => (f.fieldKey === "relationshipId" && m.isHead) || !!(m as unknown as Record<string, unknown>)[f.fieldKey]);

  for (const item of m.onboardingItems) {
    const want = auto[item.key];
    // Automatic checks only promote PENDING → DONE; manual FAILED/SKIPPED stand.
    if (want && item.status === "PENDING")
      await prisma.onboardingItem.update({ where: { id: item.id }, data: { status: "DONE", completedAt: new Date() } });
  }
  await recomputeOnboardingStatus(memberId);
}

export async function recomputeOnboardingStatus(memberId: string, tx: Tx = prisma) {
  const items = await tx.onboardingItem.findMany({ where: { memberId } });
  if (!items.length) return;
  const status = items.some((i) => i.status === "FAILED")
    ? "FAILED"
    : items.every((i) => i.status === "DONE" || i.status === "SKIPPED")
      ? "COMPLETED"
      : items.some((i) => i.status === "DONE")
        ? "IN_PROGRESS"
        : "NOT_STARTED";
  await tx.member.update({ where: { id: memberId }, data: { onboardingStatus: status } });
}

export async function refreshOnboardingForAccount(accountId: string) {
  const members = await prisma.member.findMany({
    where: { lifecycle: "ACTIVE", OR: [{ accountId }, { family: { accounts: { some: { accountId } } } }] },
    select: { id: true },
  });
  for (const m of members) await refreshOnboarding(m.id);
}

export type JsonValue = Prisma.InputJsonValue;

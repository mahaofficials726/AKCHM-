import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../db.js";
import { audit } from "../lib/audit.js";
import { requireMember } from "../lib/auth.js";
import { hashPassword, verifyPassword } from "../lib/crypto.js";
import { ApiError, badRequest, conflict, forbidden, notFound } from "../lib/errors.js";
import { issueTicketNo } from "../lib/ids.js";
import { fileUrl } from "../lib/content.js";
import { consumeOtp, issueOtp } from "../lib/otp.js";
import { emailSchema, nameSchema, pageQuery, parse, passwordSchema } from "../lib/validate.js";
import {
  familyPreview,
  memberDto,
  memberInclude,
  memberInput,
  optionLabels,
  resubmitRegistration,
  submitInput,
  submitRegistration,
} from "../services/registration.js";
import { refreshOnboardingForAccount } from "../services/review.js";
import { accountDto, acknowledgePolicies } from "./auth.js";
import { saveUpload } from "./files.js";

async function linkedFamilyIds(accountId: string) {
  const links = await prisma.accountFamilyLink.findMany({ where: { accountId }, select: { familyId: true } });
  return links.map((l) => l.familyId);
}

async function pendingPolicies(accountId: string) {
  const required = await prisma.policyPage.findMany({
    where: { requiresAcknowledgement: true, status: "PUBLISHED", currentVersionId: { not: null } },
    include: { currentVersion: true },
  });
  const acks = await prisma.policyAcknowledgement.findMany({ where: { accountId }, select: { policyVersionId: true, policyVersion: { select: { policyId: true } } } });
  return required
    .filter((p) => {
      if (acks.some((a) => a.policyVersionId === p.currentVersionId)) return false;
      // Policy configured not to require re-acknowledgement: any earlier version counts.
      if (!p.reacknowledgeOnNewVersion && acks.some((a) => a.policyVersion.policyId === p.id)) return false;
      return true;
    })
    .map((p) => ({ slug: p.slug, title: p.currentVersion!.title, versionId: p.currentVersion!.id, version: p.currentVersion!.version, effectiveDate: p.currentVersion!.effectiveDate }));
}

const draftBody = z.object({
  mode: z.enum(["NEW_FAMILY", "EXISTING_FAMILY"]),
  familyCode: z.string().trim().max(40).optional().nullable(),
  step: z.number().int().min(0).max(20),
  // The wizard's own form state. Never contains a full Aadhaar number: the
  // app strips it before saving a draft.
  data: z.record(z.string(), z.unknown()).refine((d) => JSON.stringify(d).length < 20000, "Draft is too large."),
});

function stripAadhaar(data: Record<string, unknown>) {
  const s = JSON.stringify(data);
  return JSON.parse(s.replace(/"aadhaar"\s*:\s*"[^"]*"/g, '"aadhaar":""'));
}

export async function memberRoutes(app: FastifyInstance) {
  // ───── Account ─────
  app.get("/me", async (req) => {
    const me = await requireMember(req);
    const acc = await prisma.memberAccount.findUniqueOrThrow({
      where: { id: me.id },
      include: {
        selfMember: { include: { ...memberInclude, registration: true } },
        families: { include: { family: { include: { district: true, taluk: true, village: true, members: { select: { id: true, lifecycle: true } } } } } },
      },
    });
    const labels = await optionLabels();
    const [regCounts, unread, pending] = await Promise.all([
      prisma.registration.groupBy({ by: ["status"], where: { submittedByAccountId: me.id }, _count: true }),
      prisma.notification.count({ where: { accountId: me.id, readAt: null } }),
      pendingPolicies(me.id),
    ]);
    // A primary family: the self member's family, else the first linked family.
    const self = acc.selfMember ? { ...memberDto(acc.selfMember, labels, { showContact: true }), registrationStatus: acc.selfMember.registration?.status ?? null, regNo: acc.selfMember.registration?.regNo ?? null } : null;
    return {
      account: accountDto(acc),
      profileImageUrl: await fileUrl(acc.avatarUploadId),
      self,
      families: acc.families.map((l) => ({
        familyCode: l.family.familyCode,
        role: l.role,
        district: l.family.district.name,
        taluk: l.family.taluk.name,
        village: l.family.village?.name ?? null,
        memberCount: l.family.members.filter((m) => m.lifecycle !== "REJECTED").length,
      })),
      registrations: Object.fromEntries(regCounts.map((r) => [r.status, r._count])),
      unreadNotifications: unread,
      pendingPolicies: pending,
    };
  });

  app.post("/me/avatar", async (req) => {
    const me = await requireMember(req);
    const upload = await saveUpload(req, "MEMBER_AVATAR", me.id);
    await prisma.memberAccount.update({ where: { id: me.id }, data: { avatarUploadId: upload.id } });
    return { url: await fileUrl(upload.id), id: upload.id };
  });

  app.patch("/me", async (req) => {
    const me = await requireMember(req);
    const body = parse(
      z.object({ displayName: nameSchema.optional(), email: z.union([emailSchema, z.literal(""), z.null()]).optional() }),
      req.body,
    );
    const acc = await prisma.memberAccount.findUniqueOrThrow({ where: { id: me.id } });
    const email = body.email === undefined ? acc.email : body.email || null;
    if (email && email !== acc.email && (await prisma.memberAccount.findFirst({ where: { email, id: { not: me.id } } })))
      throw conflict("This email is already used by another account.", { fields: { email: "Already in use." } });
    const updated = await prisma.memberAccount.update({
      where: { id: me.id },
      data: { displayName: body.displayName ?? acc.displayName, email, emailVerifiedAt: email === acc.email ? acc.emailVerifiedAt : null },
    });
    await audit(me.actor, "account.update", "MemberAccount", me.id, "Updated account details");
    return { account: accountDto(updated) };
  });

  app.post("/me/change-password", async (req) => {
    const me = await requireMember(req);
    const body = parse(z.object({ currentPassword: z.string().min(1, "Enter your current password."), newPassword: passwordSchema, signOutOtherDevices: z.boolean().default(false) }), req.body);
    const acc = await prisma.memberAccount.findUniqueOrThrow({ where: { id: me.id } });
    if (!(await verifyPassword(body.currentPassword, acc.passwordHash)))
      throw badRequest("Your current password is incorrect.", { fields: { currentPassword: "Incorrect password." } });
    if (body.currentPassword === body.newPassword) throw badRequest("Choose a password you have not used here.", { fields: { newPassword: "Must differ from current." } });
    await prisma.memberAccount.update({ where: { id: me.id }, data: { passwordHash: await hashPassword(body.newPassword) } });
    if (body.signOutOtherDevices)
      await prisma.memberSession.updateMany({ where: { accountId: me.id, revokedAt: null, id: { not: me.sid } }, data: { revokedAt: new Date() } });
    await audit(me.actor, "account.changePassword", "MemberAccount", me.id, "Changed password");
    return { ok: true };
  });

  app.get("/me/sessions", async (req) => {
    const me = await requireMember(req);
    const rows = await prisma.memberSession.findMany({
      where: { accountId: me.id, revokedAt: null, expiresAt: { gt: new Date() } },
      orderBy: { lastUsedAt: "desc" },
    });
    return { items: rows.map((s) => ({ id: s.id, deviceName: s.deviceName, platform: s.platform, ip: s.ip, createdAt: s.createdAt, lastUsedAt: s.lastUsedAt, current: s.id === me.sid })) };
  });

  app.delete<{ Params: { id: string } }>("/me/sessions/:id", async (req) => {
    const me = await requireMember(req);
    const r = await prisma.memberSession.updateMany({ where: { id: req.params.id, accountId: me.id, revokedAt: null }, data: { revokedAt: new Date() } });
    if (!r.count) throw notFound("Session");
    await audit(me.actor, "account.revokeSession", "MemberSession", req.params.id, "Signed out a device");
    return { ok: true };
  });

  // ───── Families & members ─────
  app.get<{ Params: { code: string } }>("/me/families/:code", async (req) => {
    const me = await requireMember(req);
    const fam = await prisma.family.findUnique({
      where: { familyCode: req.params.code.toUpperCase() },
      include: { district: true, taluk: true, gramPanchayat: true, village: true, accounts: { where: { accountId: me.id } } },
    });
    if (!fam || !fam.accounts.length) throw notFound("Family");
    const members = await prisma.member.findMany({
      where: { familyId: fam.id, lifecycle: { not: "REJECTED" } },
      include: { ...memberInclude, registration: { select: { status: true, regNo: true, id: true } } },
      orderBy: { memberNumber: "asc" },
    });
    const labels = await optionLabels();
    return {
      familyCode: fam.familyCode,
      role: fam.accounts[0].role,
      location: { district: fam.district.name, taluk: fam.taluk.name, gramPanchayat: fam.gramPanchayat?.name ?? null, village: fam.village?.name ?? null, addressLine: fam.addressLine, pincode: fam.pincode },
      createdAt: fam.createdAt,
      members: members.map((m) => ({ ...memberDto(m, labels, { showContact: true }), registrationStatus: m.registration?.status ?? null, regNo: m.registration?.regNo ?? null, registrationId: m.registration?.id ?? null })),
    };
  });

  app.get<{ Params: { code: string } }>("/me/members/:code", async (req) => {
    const me = await requireMember(req);
    const m = await prisma.member.findUnique({ where: { memberCode: req.params.code.toUpperCase() }, include: { ...memberInclude, registration: true } });
    const families = await linkedFamilyIds(me.id);
    if (!m || (m.accountId !== me.id && !families.includes(m.familyId) && m.registration?.submittedByAccountId !== me.id)) throw notFound("Member");
    return { ...memberDto(m, await optionLabels(), { showContact: true }), registrationStatus: m.registration?.status ?? null, regNo: m.registration?.regNo ?? null };
  });

  // Verify a member's own mobile number (one that differs from the account's).
  app.post<{ Params: { code: string } }>("/me/members/:code/contact/request", { config: { rateLimit: { max: 6, timeWindow: "15 minutes" } } }, async (req) => {
    const me = await requireMember(req);
    const m = await prisma.member.findUnique({ where: { memberCode: req.params.code.toUpperCase() }, include: { registration: true } });
    if (!m || m.registration?.submittedByAccountId !== me.id) throw notFound("Member");
    if (!m.mobile) throw badRequest("This member has no mobile number to verify.");
    if (m.contactVerification === "VERIFIED") return { alreadyVerified: true };
    return { otp: await issueOtp("CONTACT_VERIFY", m.mobile, m.id) };
  });

  app.post<{ Params: { code: string } }>("/me/members/:code/contact/confirm", async (req) => {
    const me = await requireMember(req);
    const { code } = parse(z.object({ code: z.string().regex(/^\d{6}$/, "Enter the 6-digit code.") }), req.body);
    const m = await prisma.member.findUnique({ where: { memberCode: req.params.code.toUpperCase() }, include: { registration: true } });
    if (!m || !m.mobile || m.registration?.submittedByAccountId !== me.id) throw notFound("Member");
    const ch = await consumeOtp("CONTACT_VERIFY", m.mobile, code);
    if (ch.subjectId !== m.id) throw badRequest("This code was issued for a different member.");
    await prisma.member.update({ where: { id: m.id }, data: { contactVerification: "VERIFIED" } });
    if (m.registration)
      await prisma.reviewAction.create({ data: { registrationId: m.registration.id, action: "CONTACT_VERIFIED", actorLabel: me.name, reason: "Mobile verified by OTP" } });
    await audit(me.actor, "member.contactVerified", "Member", m.id, `Mobile verified for ${m.memberCode}`);
    return { ok: true };
  });

  // ───── Registration ─────
  app.post("/registrations/family-lookup", { config: { rateLimit: { max: 30, timeWindow: "15 minutes" } } }, async (req) => {
    const me = await requireMember(req);
    const { familyCode } = parse(z.object({ familyCode: z.string().trim().min(3, "Enter a Family ID.") }), req.body);
    const fam = await prisma.family.findUnique({
      where: { familyCode: familyCode.toUpperCase() },
      include: { district: true, taluk: true, village: true, members: { select: { fullName: true, isHead: true, lifecycle: true } }, accounts: { where: { accountId: me.id } } },
    });
    if (!fam) throw new ApiError(404, "FAMILY_NOT_FOUND", "No family matches this Family ID. Check the ID and try again.", { fields: { familyCode: "Not found." } });
    // Masked preview only; full details are visible to linked accounts.
    return { ...familyPreview(fam), linked: fam.accounts.length > 0 };
  });

  app.post("/registrations", { config: { rateLimit: { max: 30, timeWindow: "15 minutes" } } }, async (req) => {
    const me = await requireMember(req);
    const input = parse(submitInput, req.body);
    return submitRegistration(input, { accountId: me.id, actor: me.actor });
  });

  app.get("/me/registrations", async (req) => {
    const me = await requireMember(req);
    const rows = await prisma.registration.findMany({
      where: { submittedByAccountId: me.id },
      include: { member: { include: { family: true } } },
      orderBy: { submittedAt: "desc" },
    });
    return {
      items: rows.map((r) => ({
        id: r.id,
        regNo: r.regNo,
        type: r.type,
        status: r.status,
        submittedAt: r.submittedAt,
        updatedAt: r.updatedAt,
        memberName: r.member.fullName,
        memberCode: r.member.memberCode,
        familyCode: r.member.family.familyCode,
        contactVerification: r.member.contactVerification,
        correctionReason: r.status === "CORRECTION_REQUESTED" ? r.correctionReason : null,
        rejectionReason: r.status === "REJECTED" ? r.rejectionReason : null,
      })),
    };
  });

  app.get<{ Params: { id: string } }>("/me/registrations/:id", async (req) => {
    const me = await requireMember(req);
    const r = await prisma.registration.findUnique({
      where: { id: req.params.id },
      include: { member: { include: memberInclude }, actions: { where: { internal: false }, orderBy: { createdAt: "asc" } } },
    });
    if (!r || r.submittedByAccountId !== me.id) throw notFound("Registration");
    return {
      id: r.id,
      regNo: r.regNo,
      type: r.type,
      status: r.status,
      submittedAt: r.submittedAt,
      correctionReason: r.status === "CORRECTION_REQUESTED" ? r.correctionReason : null,
      rejectionReason: r.status === "REJECTED" ? r.rejectionReason : null,
      member: memberDto(r.member, await optionLabels(), { showContact: true }),
      // Members see what happened and when; officers' names stay internal.
      timeline: r.actions.map((a) => ({
        action: a.action,
        at: a.createdAt,
        reason: ["CORRECTION_REQUESTED", "REJECTED"].includes(a.action) ? a.reason : null,
      })),
    };
  });

  app.put<{ Params: { id: string } }>("/me/registrations/:id", async (req) => {
    const me = await requireMember(req);
    const { member } = parse(z.object({ member: memberInput }), req.body);
    return resubmitRegistration(req.params.id, me.id, member, me.actor);
  });

  // ───── Drafts ─────
  app.get("/me/drafts", async (req) => {
    const me = await requireMember(req);
    return { items: await prisma.registrationDraft.findMany({ where: { accountId: me.id }, orderBy: { updatedAt: "desc" } }) };
  });
  app.post("/me/drafts", async (req) => {
    const me = await requireMember(req);
    const body = parse(draftBody, req.body);
    if ((await prisma.registrationDraft.count({ where: { accountId: me.id } })) >= 10)
      throw conflict("You have 10 saved drafts. Submit or discard one first.");
    return prisma.registrationDraft.create({ data: { accountId: me.id, mode: body.mode, familyCode: body.familyCode ?? null, step: body.step, data: stripAadhaar(body.data) } });
  });
  app.put<{ Params: { id: string } }>("/me/drafts/:id", async (req) => {
    const me = await requireMember(req);
    const body = parse(draftBody, req.body);
    const r = await prisma.registrationDraft.updateMany({
      where: { id: req.params.id, accountId: me.id },
      data: { mode: body.mode, familyCode: body.familyCode ?? null, step: body.step, data: stripAadhaar(body.data) },
    });
    if (!r.count) throw notFound("Draft");
    return prisma.registrationDraft.findUnique({ where: { id: req.params.id } });
  });
  app.delete<{ Params: { id: string } }>("/me/drafts/:id", async (req) => {
    const me = await requireMember(req);
    const r = await prisma.registrationDraft.deleteMany({ where: { id: req.params.id, accountId: me.id } });
    if (!r.count) throw notFound("Draft");
    return { ok: true };
  });

  // ───── Notifications ─────
  app.get("/me/notifications", async (req) => {
    const me = await requireMember(req);
    const { page, pageSize } = parse(pageQuery, req.query);
    const where = { accountId: me.id };
    const [total, items, unread] = await Promise.all([
      prisma.notification.count({ where }),
      prisma.notification.findMany({ where, orderBy: { createdAt: "desc" }, skip: (page - 1) * pageSize, take: pageSize }),
      prisma.notification.count({ where: { ...where, readAt: null } }),
    ]);
    return { items, total, page, pageSize, unread };
  });
  app.post<{ Params: { id: string } }>("/me/notifications/:id/read", async (req) => {
    const me = await requireMember(req);
    await prisma.notification.updateMany({ where: { id: req.params.id, accountId: me.id, readAt: null }, data: { readAt: new Date() } });
    return { ok: true };
  });
  app.post("/me/notifications/read-all", async (req) => {
    const me = await requireMember(req);
    await prisma.notification.updateMany({ where: { accountId: me.id, readAt: null }, data: { readAt: new Date() } });
    return { ok: true };
  });
  app.get("/me/notification-preferences", async (req) => {
    const me = await requireMember(req);
    return prisma.notificationPreference.upsert({ where: { accountId: me.id }, create: { accountId: me.id }, update: {} });
  });
  app.put("/me/notification-preferences", async (req) => {
    const me = await requireMember(req);
    const body = parse(z.object({ push: z.boolean(), email: z.boolean(), sms: z.boolean(), announcements: z.boolean() }), req.body);
    const r = await prisma.notificationPreference.upsert({ where: { accountId: me.id }, create: { accountId: me.id, ...body }, update: body });
    await audit(me.actor, "account.preferences", "MemberAccount", me.id, "Updated notification preferences");
    return r;
  });
  app.post("/me/device-tokens", async (req) => {
    const me = await requireMember(req);
    const body = parse(z.object({ token: z.string().min(10).max(4096), platform: z.enum(["android", "ios", "web"]) }), req.body);
    await prisma.deviceToken.upsert({ where: { token: body.token }, create: { ...body, accountId: me.id }, update: { accountId: me.id } });
    return { ok: true };
  });

  // ───── Policies ─────
  app.get("/me/policies/pending", async (req) => {
    const me = await requireMember(req);
    return { items: await pendingPolicies(me.id) };
  });
  app.get("/me/policies/acknowledgements", async (req) => {
    const me = await requireMember(req);
    const rows = await prisma.policyAcknowledgement.findMany({
      where: { accountId: me.id },
      include: { policyVersion: { include: { policy: true } } },
      orderBy: { acknowledgedAt: "desc" },
    });
    return { items: rows.map((r) => ({ policy: r.policyVersion.policy.slug, title: r.policyVersion.title, version: r.policyVersion.version, acknowledgedAt: r.acknowledgedAt })) };
  });
  app.post("/me/policies/acknowledge", async (req) => {
    const me = await requireMember(req);
    const { policyVersionIds } = parse(z.object({ policyVersionIds: z.array(z.string()).min(1) }), req.body);
    const recorded = await acknowledgePolicies(me.id, policyVersionIds, req);
    if (!recorded.length) throw badRequest("These policy versions are no longer current. Refresh and try again.");
    await audit(me.actor, "policy.acknowledge", "MemberAccount", me.id, `Acknowledged ${recorded.length} policy version(s)`);
    await refreshOnboardingForAccount(me.id);
    return { recorded };
  });

  // ───── Support ─────
  app.get("/me/support", async (req) => {
    const me = await requireMember(req);
    return { items: await prisma.supportTicket.findMany({ where: { accountId: me.id }, orderBy: { createdAt: "desc" } }) };
  });
  app.post("/me/support", { config: { rateLimit: { max: 10, timeWindow: "1 hour" } } }, async (req) => {
    const me = await requireMember(req);
    const body = parse(
      z.object({
        category: z.enum(["GENERAL", "REGISTRATION", "ACCOUNT", "TECHNICAL", "DATA_CORRECTION", "PRIVACY", "OTHER"]),
        subject: z.string().trim().min(4, "Add a short subject.").max(120),
        message: z.string().trim().min(10, "Describe the issue (10+ characters).").max(4000),
      }),
      req.body,
    );
    const t = await prisma.$transaction(async (tx) => tx.supportTicket.create({ data: { ...body, accountId: me.id, ticketNo: await issueTicketNo(tx) } }));
    await audit(me.actor, "support.create", "SupportTicket", t.id, `Raised ${t.ticketNo}`);
    return t;
  });

  void forbidden;
}

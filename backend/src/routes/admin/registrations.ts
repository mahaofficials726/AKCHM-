import { Prisma } from "@prisma/client";
import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin, type AdminCtx } from "../../lib/auth.js";
import { conflict, notFound } from "../../lib/errors.js";
import { maskMobile } from "../../lib/mask.js";
import { getWorkflow } from "../../lib/settings.js";
import { parse } from "../../lib/validate.js";
import {
  diff,
  duplicateChecks,
  memberData,
  memberDto,
  memberInclude,
  memberInput,
  optionLabels,
  snapshot,
  submitInput,
  submitRegistration,
  validateMemberAgainstSettings,
} from "../../services/registration.js";
import { dateRange, familyWhere, locationFilter } from "./filters.js";

export const listQuery = locationFilter.extend({
  q: z.string().trim().max(100).optional(),
  status: z.enum(["SUBMITTED", "CORRECTION_REQUESTED", "VERIFIED", "APPROVED", "REJECTED"]).optional(),
  type: z.enum(["NEW_FAMILY", "EXISTING_FAMILY"]).optional(),
  channel: z.enum(["APP", "ADMIN"]).optional(),
  view: z.enum(["all", "new", "incomplete", "families", "members"]).default("all"),
  queue: z.enum(["pending", "contact", "correction", "verified", "approved", "rejected"]).optional(),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
  sort: z.enum(["submittedAt", "regNo", "memberName", "status", "updatedAt"]).default("submittedAt"),
  dir: z.enum(["asc", "desc"]).default("desc"),
});

export async function registrationWhere(q: z.infer<typeof listQuery>): Promise<Prisma.RegistrationWhereInput> {
  const wf = await getWorkflow();
  const and: Prisma.RegistrationWhereInput[] = [];
  const range = dateRange(q);
  and.push({ member: { family: familyWhere(q) } });
  if (range) and.push({ submittedAt: range });
  if (q.status) and.push({ status: q.status });
  if (q.type) and.push({ type: q.type });
  if (q.channel) and.push({ channel: q.channel });
  if (q.view === "new") and.push({ status: "SUBMITTED", submittedAt: { gte: new Date(Date.now() - 7 * 86400_000) } });
  if (q.view === "incomplete")
    and.push({ OR: [{ status: "CORRECTION_REQUESTED" }, { status: { in: ["SUBMITTED", "VERIFIED"] }, member: { contactVerification: "UNVERIFIED" } }] });
  if (q.view === "families") and.push({ type: "NEW_FAMILY" });
  if (q.view === "members") and.push({ type: "EXISTING_FAMILY" });
  switch (q.queue) {
    case "pending":
      and.push({ status: "SUBMITTED", ...(wf.requireContactVerification ? { member: { contactVerification: "VERIFIED" } } : {}) });
      break;
    case "contact":
      and.push({ status: { in: ["SUBMITTED", "VERIFIED"] }, member: { contactVerification: "UNVERIFIED" } });
      break;
    case "correction":
      and.push({ status: "CORRECTION_REQUESTED" });
      break;
    case "verified":
      and.push({ status: "VERIFIED" });
      break;
    case "approved":
      and.push({ status: "APPROVED" });
      break;
    case "rejected":
      and.push({ status: "REJECTED" });
      break;
  }
  if (q.q) {
    const term = q.q;
    const digits = term.replace(/\D/g, "");
    and.push({
      OR: [
        { regNo: { contains: term, mode: "insensitive" } },
        { member: { fullName: { contains: term, mode: "insensitive" } } },
        { member: { memberCode: { contains: term, mode: "insensitive" } } },
        { member: { family: { familyCode: { contains: term, mode: "insensitive" } } } },
        ...(digits.length >= 4 ? [{ member: { mobile: { contains: digits } } }] : []),
      ],
    });
  }
  return { AND: and };
}

const orderBy = (sort: string, dir: "asc" | "desc"): Prisma.RegistrationOrderByWithRelationInput =>
  sort === "memberName" ? { member: { fullName: dir } } : { [sort]: dir };

export async function listRegistrations(q: z.infer<typeof listQuery>, admin: AdminCtx) {
  const where = await registrationWhere(q);
  const [total, rows] = await Promise.all([
    prisma.registration.count({ where }),
    prisma.registration.findMany({
      where,
      orderBy: orderBy(q.sort, q.dir),
      skip: (q.page - 1) * q.pageSize,
      take: q.pageSize,
      include: { member: { include: { family: { include: { district: true, taluk: true, village: true } } } } },
    }),
  ]);
  const showContact = admin.perms.has("registrations.viewContact");
  return {
    items: rows.map((r) => ({
      id: r.id,
      regNo: r.regNo,
      familyCode: r.member.family.familyCode,
      memberCode: r.member.memberCode,
      memberName: r.member.fullName,
      isHead: r.member.isHead,
      mobile: showContact ? r.member.mobile : maskMobile(r.member.mobile),
      location: { district: r.member.family.district.name, taluk: r.member.family.taluk.name, village: r.member.family.village?.name ?? null },
      submittedAt: r.submittedAt,
      updatedAt: r.updatedAt,
      status: r.status,
      type: r.type,
      channel: r.channel,
      contactVerification: r.member.contactVerification,
      identityVerification: r.member.identityVerification,
      warningCount: Array.isArray(r.warnings) ? r.warnings.length : 0,
    })),
    total,
    page: q.page,
    pageSize: q.pageSize,
  };
}

export async function registrationDetail(id: string, admin: AdminCtx) {
  const r = await prisma.registration.findUnique({
    where: { id },
    include: {
      member: { include: memberInclude },
      submittedByAccount: true,
      actions: { orderBy: { createdAt: "desc" } },
    },
  });
  if (!r) throw notFound("Registration");
  const labels = await optionLabels();
  const showContact = admin.perms.has("registrations.viewContact");
  const familyMembers = await prisma.member.findMany({
    where: { familyId: r.member.familyId },
    orderBy: { memberNumber: "asc" },
    include: { registration: { select: { id: true, status: true, regNo: true } } },
  });
  const submittedByAdmin = r.submittedByAdminId ? await prisma.adminUser.findUnique({ where: { id: r.submittedByAdminId }, select: { name: true } }) : null;
  const wf = await getWorkflow();
  return {
    id: r.id,
    regNo: r.regNo,
    status: r.status,
    type: r.type,
    channel: r.channel,
    submittedAt: r.submittedAt,
    updatedAt: r.updatedAt,
    decidedAt: r.decidedAt,
    correctionReason: r.correctionReason,
    rejectionReason: r.rejectionReason,
    warnings: r.warnings,
    submittedBy: r.submittedByAccount
      ? { kind: "MEMBER_ACCOUNT", name: r.submittedByAccount.displayName, mobile: showContact ? r.submittedByAccount.mobile : maskMobile(r.submittedByAccount.mobile) }
      : { kind: "ADMIN", name: submittedByAdmin?.name ?? "Officer" },
    member: memberDto(r.member, labels, { showContact }),
    family: {
      familyCode: r.member.family.familyCode,
      createdAt: r.member.family.createdAt,
      members: familyMembers.map((m) => ({
        memberCode: m.memberCode, fullName: m.fullName, isHead: m.isHead, relationship: m.relationshipId ? labels.get(m.relationshipId) ?? null : null,
        lifecycle: m.lifecycle, registrationId: m.registration?.id ?? null, registrationStatus: m.registration?.status ?? null,
      })),
    },
    history: r.actions.map((a) => ({
      id: a.id, action: a.action, by: a.actorLabel, at: a.createdAt, reason: a.reason, internal: a.internal, fromStatus: a.fromStatus, toStatus: a.toStatus, changes: a.changes,
    })),
    workflow: { requireContactVerification: wf.requireContactVerification, identityVerificationEnabled: wf.identityVerificationEnabled },
    canDecide: !(r.submittedByAdminId === admin.id && !admin.isSuperAdmin),
  };
}

export async function registrationRoutes(app: FastifyInstance) {
  app.get("/registrations", async (req) => {
    const admin = await requireAdmin(req, "registrations.view");
    return listRegistrations(parse(listQuery, req.query), admin);
  });

  app.get("/registrations/counts", async (req) => {
    await requireAdmin(req, "registrations.view");
    const base = parse(locationFilter, req.query);
    const views = ["all", "new", "incomplete", "families", "members"] as const;
    const out: Record<string, number> = {};
    for (const v of views) out[v] = await prisma.registration.count({ where: await registrationWhere({ ...parse(listQuery, {}), ...base, view: v }) });
    out.drafts = await prisma.registrationDraft.count();
    return out;
  });

  app.get<{ Params: { id: string } }>("/registrations/:id", async (req) => {
    const admin = await requireAdmin(req, "registrations.view");
    return registrationDetail(req.params.id, admin);
  });

  // Officer-assisted registration (walk-in or field camp).
  app.post("/registrations", async (req) => {
    const admin = await requireAdmin(req, "registrations.create");
    const input = parse(submitInput, req.body);
    return submitRegistration(input, { adminId: admin.id, actor: admin.actor });
  });

  app.patch<{ Params: { id: string } }>("/registrations/:id", async (req) => {
    const admin = await requireAdmin(req, "registrations.edit");
    const { member: m, reason } = parse(z.object({ member: memberInput, reason: z.string().trim().min(5, "Say why the record is being changed.").max(500) }), req.body);
    await prisma.$transaction(async (tx) => {
      const r = await tx.registration.findUnique({ where: { id: req.params.id }, include: { member: true } });
      if (!r) throw notFound("Registration");
      if (r.status === "REJECTED") throw conflict("Rejected registrations cannot be edited.");
      await validateMemberAgainstSettings(tx, m, r.member.isHead);
      const dup = await duplicateChecks(tx, m, r.member.familyId, r.memberId);
      const before = snapshot(r.member);
      const updated = await tx.member.update({
        where: { id: r.memberId },
        data: {
          // Same columns as submit/resubmit, including the native place and the
          // other register fields. `extra` is left as it is unless sent.
          ...memberData(m),
          ...(dup.aadhaar ? { aadhaarHash: dup.aadhaar.hash, aadhaarLast4: dup.aadhaar.last4 } : {}),
          // A changed number must be verified again.
          ...(m.mobile !== r.member.mobile ? { contactVerification: "UNVERIFIED" as const } : {}),
        },
      });
      const changes = diff(before, snapshot(updated));
      await tx.registration.update({ where: { id: r.id }, data: { warnings: dup.warnings as unknown as Prisma.InputJsonValue } });
      await tx.reviewAction.create({
        data: { registrationId: r.id, action: "EDITED", adminId: admin.id, actorLabel: admin.name, reason, changes: changes as Prisma.InputJsonValue },
      });
      await audit(admin.actor, "registration.edit", "Registration", r.id, `Edited ${r.regNo}: ${Object.keys(changes).join(", ") || "no changes"}`, { before, after: changes }, tx);
    });
    return registrationDetail(req.params.id, admin);
  });

  app.get<{ Params: { id: string } }>("/registrations/:id/history", async (req) => {
    await requireAdmin(req, "registrations.view");
    const rows = await prisma.reviewAction.findMany({ where: { registrationId: req.params.id }, orderBy: { createdAt: "desc" } });
    return { items: rows };
  });

  // ── Families ──
  app.get("/families", async (req) => {
    const admin = await requireAdmin(req, "registrations.view");
    const q = parse(locationFilter.extend({ q: z.string().trim().max(100).optional(), page: z.coerce.number().int().min(1).default(1), pageSize: z.coerce.number().int().min(1).max(100).default(20) }), req.query);
    const where: Prisma.FamilyWhereInput = {
      ...familyWhere(q),
      ...(dateRange(q) ? { createdAt: dateRange(q) } : {}),
      ...(q.q ? { OR: [{ familyCode: { contains: q.q, mode: "insensitive" } }, { members: { some: { fullName: { contains: q.q, mode: "insensitive" } } } }] } : {}),
    };
    const [total, rows] = await Promise.all([
      prisma.family.count({ where }),
      prisma.family.findMany({
        where, orderBy: { createdAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize,
        include: { district: true, taluk: true, village: true, members: { select: { fullName: true, isHead: true, lifecycle: true, mobile: true } } },
      }),
    ]);
    const showContact = admin.perms.has("registrations.viewContact");
    return {
      items: rows.map((f) => {
        const head = f.members.find((m) => m.isHead);
        return {
          familyCode: f.familyCode, headName: head?.fullName ?? null, headMobile: showContact ? head?.mobile ?? null : maskMobile(head?.mobile),
          district: f.district.name, taluk: f.taluk.name, village: f.village?.name ?? null,
          memberCount: f.members.filter((m) => m.lifecycle !== "REJECTED").length,
          activeCount: f.members.filter((m) => m.lifecycle === "ACTIVE").length,
          createdAt: f.createdAt,
        };
      }),
      total, page: q.page, pageSize: q.pageSize,
    };
  });

  app.get<{ Params: { code: string } }>("/families/:code", async (req) => {
    const admin = await requireAdmin(req, "registrations.view");
    const f = await prisma.family.findUnique({
      where: { familyCode: req.params.code.toUpperCase() },
      include: { district: true, taluk: true, gramPanchayat: true, village: true, accounts: { include: { account: true } } },
    });
    if (!f) throw notFound("Family");
    const members = await prisma.member.findMany({ where: { familyId: f.id }, include: { ...memberInclude, registration: { select: { id: true, status: true, regNo: true } } }, orderBy: { memberNumber: "asc" } });
    const labels = await optionLabels();
    const showContact = admin.perms.has("registrations.viewContact");
    return {
      familyCode: f.familyCode,
      idConfigVersion: f.idConfigVersion,
      location: { district: f.district.name, taluk: f.taluk.name, gramPanchayat: f.gramPanchayat?.name ?? null, village: f.village?.name ?? null, addressLine: f.addressLine, pincode: f.pincode },
      createdAt: f.createdAt,
      accounts: f.accounts.map((a) => ({ name: a.account.displayName, mobile: showContact ? a.account.mobile : maskMobile(a.account.mobile), role: a.role })),
      members: members.map((m) => ({ ...memberDto(m, labels, { showContact }), registrationId: m.registration?.id ?? null, registrationStatus: m.registration?.status ?? null, regNo: m.registration?.regNo ?? null })),
    };
  });

  app.get<{ Params: { code: string } }>("/members/:code", async (req) => {
    const admin = await requireAdmin(req, "registrations.view");
    const m = await prisma.member.findUnique({ where: { memberCode: req.params.code.toUpperCase() }, include: { ...memberInclude, registration: true } });
    if (!m) throw notFound("Member");
    return { ...memberDto(m, await optionLabels(), { showContact: admin.perms.has("registrations.viewContact") }), registrationId: m.registration?.id ?? null, registrationStatus: m.registration?.status ?? null };
  });

  // ── Drafts (unsubmitted) ──
  app.get("/drafts", async (req) => {
    const admin = await requireAdmin(req, "registrations.viewDrafts");
    const q = parse(z.object({ page: z.coerce.number().int().min(1).default(1), pageSize: z.coerce.number().int().min(1).max(100).default(20) }), req.query);
    const wf = await getWorkflow();
    const [total, rows] = await Promise.all([
      prisma.registrationDraft.count(),
      prisma.registrationDraft.findMany({ orderBy: { updatedAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize, include: { account: true } }),
    ]);
    const showContact = admin.perms.has("registrations.viewContact");
    const staleBefore = Date.now() - wf.incompleteAfterDays * 86400_000;
    return {
      items: rows.map((d) => {
        const data = d.data as { member?: { fullName?: string } };
        return {
          id: d.id, mode: d.mode, familyCode: d.familyCode, step: d.step, memberName: data.member?.fullName ?? null,
          accountName: d.account.displayName, accountMobile: showContact ? d.account.mobile : maskMobile(d.account.mobile),
          createdAt: d.createdAt, updatedAt: d.updatedAt, stale: d.updatedAt.getTime() < staleBefore,
        };
      }),
      total, page: q.page, pageSize: q.pageSize,
    };
  });

  // ── Global search (top bar) ──
  app.get("/search", async (req) => {
    await requireAdmin(req, "registrations.view");
    const { q } = parse(z.object({ q: z.string().trim().min(2).max(100) }), req.query);
    const [regs, fams] = await Promise.all([
      prisma.registration.findMany({
        where: { OR: [{ regNo: { contains: q, mode: "insensitive" } }, { member: { fullName: { contains: q, mode: "insensitive" } } }, { member: { memberCode: { contains: q, mode: "insensitive" } } }] },
        take: 6, include: { member: true }, orderBy: { submittedAt: "desc" },
      }),
      prisma.family.findMany({ where: { familyCode: { contains: q, mode: "insensitive" } }, take: 4, include: { district: true, taluk: true } }),
    ]);
    return {
      registrations: regs.map((r) => ({ id: r.id, regNo: r.regNo, memberName: r.member.fullName, memberCode: r.member.memberCode, status: r.status })),
      families: fams.map((f) => ({ familyCode: f.familyCode, location: `${f.taluk.name}, ${f.district.name}` })),
    };
  });
}

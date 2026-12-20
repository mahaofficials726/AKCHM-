import type { Prisma } from "@prisma/client";
import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin } from "../../lib/auth.js";
import { hashPassword, randomToken } from "../../lib/crypto.js";
import { badRequest, conflict, notFound } from "../../lib/errors.js";
import { maskMobile } from "../../lib/mask.js";
import { sendTemplate } from "../../lib/notify.js";
import { parse } from "../../lib/validate.js";
import { memberDto, memberInclude, optionLabels } from "../../services/registration.js";
import { ONBOARDING_KEYS, recomputeOnboardingStatus, refreshOnboarding } from "../../services/review.js";
import { familyWhere, locationFilter } from "./filters.js";

async function detail(memberId: string, showContact: boolean) {
  const m = await prisma.member.findUnique({
    where: { id: memberId },
    include: { ...memberInclude, onboardingItems: true, account: true, registration: true },
  });
  if (!m) throw notFound("Member");
  const links = await prisma.accountFamilyLink.findMany({ where: { familyId: m.familyId }, include: { account: true } });
  const family = await prisma.member.findMany({
    where: { familyId: m.familyId, lifecycle: "ACTIVE" },
    select: { id: true, memberCode: true, fullName: true, onboardingStatus: true, isHead: true },
    orderBy: { memberNumber: "asc" },
  });
  return {
    member: memberDto(m, await optionLabels(), { showContact }),
    registrationId: m.registration?.id ?? null,
    approvedAt: m.registration?.decidedAt ?? null,
    items: ONBOARDING_KEYS.map((k) => {
      const it = m.onboardingItems.find((i) => i.key === k.key);
      return { key: k.key, label: k.label, status: it?.status ?? "PENDING", note: it?.note ?? null, completedAt: it?.completedAt ?? null, updatedAt: it?.updatedAt ?? null };
    }),
    accounts: [
      ...(m.account ? [{ name: m.account.displayName, mobile: showContact ? m.account.mobile : maskMobile(m.account.mobile), access: "SELF", lastLoginAt: m.account.lastLoginAt }] : []),
      ...links.filter((l) => l.accountId !== m.accountId).map((l) => ({ name: l.account.displayName, mobile: showContact ? l.account.mobile : maskMobile(l.account.mobile), access: l.role, lastLoginAt: l.account.lastLoginAt })),
    ],
    familyProgress: family,
  };
}

export async function onboardingRoutes(app: FastifyInstance) {
  app.get("/onboardings", async (req) => {
    await requireAdmin(req, "onboarding.view");
    const q = parse(
      locationFilter.extend({
        q: z.string().trim().max(100).optional(),
        status: z.enum(["NOT_STARTED", "IN_PROGRESS", "COMPLETED", "FAILED"]).optional(),
        view: z.enum(["all", "awaiting", "completed", "failed"]).default("all"),
        page: z.coerce.number().int().min(1).default(1),
        pageSize: z.coerce.number().int().min(1).max(100).default(20),
      }),
      req.query,
    );
    const where: Prisma.MemberWhereInput = {
      lifecycle: "ACTIVE",
      family: familyWhere(q),
      ...(q.status ? { onboardingStatus: q.status } : {}),
      ...(q.view === "awaiting" ? { onboardingStatus: { in: ["NOT_STARTED", "IN_PROGRESS"] } } : {}),
      ...(q.view === "completed" ? { onboardingStatus: "COMPLETED" } : {}),
      ...(q.view === "failed" ? { onboardingStatus: "FAILED" } : {}),
      ...(q.q ? { OR: [{ fullName: { contains: q.q, mode: "insensitive" } }, { memberCode: { contains: q.q, mode: "insensitive" } }, { family: { familyCode: { contains: q.q, mode: "insensitive" } } }] } : {}),
    };
    const [total, rows, counts] = await Promise.all([
      prisma.member.count({ where }),
      prisma.member.findMany({
        where, skip: (q.page - 1) * q.pageSize, take: q.pageSize, orderBy: { updatedAt: "desc" },
        include: { family: { include: { district: true, taluk: true } }, onboardingItems: true, registration: { select: { decidedAt: true } } },
      }),
      prisma.member.groupBy({ by: ["onboardingStatus"], where: { lifecycle: "ACTIVE" }, _count: true }),
    ]);
    return {
      items: rows.map((m) => ({
        memberId: m.id, memberCode: m.memberCode, familyCode: m.family.familyCode, fullName: m.fullName,
        location: `${m.family.taluk.name}, ${m.family.district.name}`, status: m.onboardingStatus,
        done: m.onboardingItems.filter((i) => i.status === "DONE" || i.status === "SKIPPED").length, totalSteps: ONBOARDING_KEYS.length,
        approvedAt: m.registration?.decidedAt ?? null, updatedAt: m.updatedAt,
      })),
      total, page: q.page, pageSize: q.pageSize,
      counts: Object.fromEntries(counts.map((c) => [c.onboardingStatus, c._count])),
    };
  });

  app.get<{ Params: { memberId: string } }>("/onboardings/:memberId", async (req) => {
    const admin = await requireAdmin(req, "onboarding.view");
    await refreshOnboarding(req.params.memberId);
    return detail(req.params.memberId, admin.perms.has("registrations.viewContact"));
  });

  app.get<{ Params: { code: string } }>("/onboardings/families/:code", async (req) => {
    await requireAdmin(req, "onboarding.view");
    const f = await prisma.family.findUnique({ where: { familyCode: req.params.code.toUpperCase() } });
    if (!f) throw notFound("Family");
    const members = await prisma.member.findMany({ where: { familyId: f.id, lifecycle: "ACTIVE" }, include: { onboardingItems: true }, orderBy: { memberNumber: "asc" } });
    return {
      familyCode: f.familyCode,
      members: members.map((m) => ({
        memberId: m.id, memberCode: m.memberCode, fullName: m.fullName, status: m.onboardingStatus,
        items: m.onboardingItems.map((i) => ({ key: i.key, status: i.status })),
      })),
    };
  });

  app.post<{ Params: { memberId: string; key: string } }>("/onboardings/:memberId/items/:key", async (req) => {
    const admin = await requireAdmin(req, "onboarding.manage");
    const body = parse(z.object({ status: z.enum(["PENDING", "DONE", "FAILED", "SKIPPED"]), note: z.string().trim().max(500).optional() }), req.body);
    if (!ONBOARDING_KEYS.some((k) => k.key === req.params.key)) throw notFound("Checklist item");
    if ((body.status === "FAILED" || body.status === "SKIPPED") && !body.note) throw badRequest("Add a note explaining why.", { fields: { note: "Required." } });
    const m = await prisma.member.findUnique({ where: { id: req.params.memberId } });
    if (!m || m.lifecycle !== "ACTIVE") throw notFound("Approved member");
    await prisma.onboardingItem.upsert({
      where: { memberId_key: { memberId: m.id, key: req.params.key } },
      create: { memberId: m.id, key: req.params.key, status: body.status, note: body.note, updatedById: admin.id, completedAt: body.status === "DONE" ? new Date() : null },
      update: { status: body.status, note: body.note ?? null, updatedById: admin.id, completedAt: body.status === "DONE" ? new Date() : null },
    });
    await recomputeOnboardingStatus(m.id);
    await audit(admin.actor, "onboarding.item", "Member", m.id, `${req.params.key} → ${body.status} for ${m.memberCode}`);
    return detail(m.id, admin.perms.has("registrations.viewContact"));
  });

  app.post<{ Params: { memberId: string } }>("/onboardings/:memberId/welcome", async (req) => {
    const admin = await requireAdmin(req, "onboarding.manage");
    const m = await prisma.member.findUnique({ where: { id: req.params.memberId }, include: { family: { include: { accounts: { include: { account: true } } } }, account: true } });
    if (!m || m.lifecycle !== "ACTIVE") throw notFound("Approved member");
    const vars = { name: m.fullName, memberId: m.memberCode, familyId: m.family.familyCode };
    const targets = new Map<string, { mobile: string; email: string | null; accountId: string }>();
    if (m.account) targets.set(m.account.id, { mobile: m.account.mobile, email: m.account.email, accountId: m.account.id });
    for (const l of m.family.accounts) targets.set(l.accountId, { mobile: l.account.mobile, email: l.account.email, accountId: l.accountId });
    if (!targets.size && !m.mobile) throw conflict("This member has no account and no mobile number. Create account access first.");
    if (targets.size) for (const t of targets.values()) await sendTemplate("ONBOARDING_WELCOME", t, vars);
    else await sendTemplate("ONBOARDING_WELCOME", { mobile: m.mobile, email: m.email }, vars);
    await prisma.onboardingItem.upsert({
      where: { memberId_key: { memberId: m.id, key: "WELCOME_SENT" } },
      create: { memberId: m.id, key: "WELCOME_SENT", status: "DONE", completedAt: new Date(), updatedById: admin.id },
      update: { status: "DONE", completedAt: new Date(), updatedById: admin.id },
    });
    await recomputeOnboardingStatus(m.id);
    await audit(admin.actor, "onboarding.welcome", "Member", m.id, `Sent welcome to ${m.memberCode}`);
    return detail(m.id, admin.perms.has("registrations.viewContact"));
  });

  // Gives an approved member app access. If an account already uses the
  // member's mobile (a shared family phone), that account is linked to the
  // family instead of creating a duplicate login.
  app.post<{ Params: { memberId: string } }>("/onboardings/:memberId/account", async (req) => {
    const admin = await requireAdmin(req, "onboarding.manage");
    const m = await prisma.member.findUnique({ where: { id: req.params.memberId }, include: { family: true } });
    if (!m || m.lifecycle !== "ACTIVE") throw notFound("Approved member");
    if (m.accountId) throw conflict("This member already has their own account.");
    if (!m.mobile) throw badRequest("Add a mobile number to the member record first.");
    const existing = await prisma.memberAccount.findUnique({ where: { mobile: m.mobile } });
    let summary: string;
    if (existing) {
      await prisma.accountFamilyLink.upsert({
        where: { accountId_familyId: { accountId: existing.id, familyId: m.familyId } },
        create: { accountId: existing.id, familyId: m.familyId, role: "MANAGER" },
        update: {},
      });
      summary = `Linked existing account ${maskMobile(existing.mobile)} to family ${m.family.familyCode}`;
    } else {
      // No usable password is set: the member chooses one with Forgot Password,
      // which also proves they hold the phone.
      const acc = await prisma.memberAccount.create({
        data: {
          displayName: m.fullName, mobile: m.mobile, email: m.email && !(await prisma.memberAccount.findUnique({ where: { email: m.email } })) ? m.email : null,
          passwordHash: await hashPassword(randomToken(24)), preferences: { create: {} },
          families: { create: { familyId: m.familyId, role: "MANAGER" } },
        },
      });
      await prisma.member.update({ where: { id: m.id }, data: { accountId: acc.id } });
      summary = `Created account ${maskMobile(acc.mobile)} for ${m.memberCode}`;
    }
    await audit(admin.actor, "onboarding.account", "Member", m.id, summary);
    await refreshOnboarding(m.id);
    return { ...(await detail(m.id, admin.perms.has("registrations.viewContact"))), message: summary };
  });
}

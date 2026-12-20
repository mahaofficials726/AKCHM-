import { Prisma } from "@prisma/client";
import type { FastifyInstance } from "fastify";
import { prisma } from "../../db.js";
import { requireAdmin } from "../../lib/auth.js";
import { getWorkflow } from "../../lib/settings.js";
import { parse } from "../../lib/validate.js";
import { dateRange, familyWhere, locationFilter, sqlConds } from "./filters.js";

export async function pendingSummary() {
  const wf = await getWorkflow();
  const [review, contact, correction, verified, onboardingPending, openTickets] = await Promise.all([
    prisma.registration.count({ where: { status: "SUBMITTED", ...(wf.requireContactVerification ? { member: { contactVerification: "VERIFIED" } } : {}) } }),
    prisma.registration.count({ where: { status: { in: ["SUBMITTED", "VERIFIED"] }, member: { contactVerification: "UNVERIFIED" } } }),
    prisma.registration.count({ where: { status: "CORRECTION_REQUESTED" } }),
    prisma.registration.count({ where: { status: "VERIFIED" } }),
    prisma.member.count({ where: { lifecycle: "ACTIVE", onboardingStatus: { in: ["NOT_STARTED", "IN_PROGRESS", "FAILED"] } } }),
    prisma.supportTicket.count({ where: { status: { in: ["OPEN", "IN_PROGRESS"] } } }),
  ]);
  return { review, contact, correction, verified, onboardingPending, openTickets };
}

const localYmd = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

export async function dashboardRoutes(app: FastifyInstance) {
  app.get("/alerts", async (req) => {
    await requireAdmin(req);
    return pendingSummary();
  });

  app.get("/dashboard", async (req) => {
    await requireAdmin(req, "dashboard.view");
    const f = parse(locationFilter, req.query);
    const fam = familyWhere(f);
    const range = dateRange(f);
    const memberWhere: Prisma.MemberWhereInput = { family: fam };
    const regWhere: Prisma.RegistrationWhereInput = { member: { family: fam }, ...(range ? { submittedAt: range } : {}) };

    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const month = new Date(now.getFullYear(), now.getMonth(), 1);

    const [
      totalMembers, totalFamilies, todayRegs, monthRegs, pending, approved, rejected, onbDone, onbPending,
    ] = await Promise.all([
      prisma.member.count({ where: { ...memberWhere, lifecycle: "ACTIVE" } }),
      prisma.family.count({ where: { ...fam, members: { some: { lifecycle: "ACTIVE" } } } }),
      prisma.registration.count({ where: { member: { family: fam }, submittedAt: { gte: today } } }),
      prisma.registration.count({ where: { member: { family: fam }, submittedAt: { gte: month } } }),
      prisma.registration.count({ where: { ...regWhere, status: { in: ["SUBMITTED", "VERIFIED"] } } }),
      prisma.registration.count({ where: { ...regWhere, status: "APPROVED" } }),
      prisma.registration.count({ where: { ...regWhere, status: "REJECTED" } }),
      prisma.member.count({ where: { ...memberWhere, lifecycle: "ACTIVE", onboardingStatus: "COMPLETED" } }),
      prisma.member.count({ where: { ...memberWhere, lifecycle: "ACTIVE", onboardingStatus: { not: "COMPLETED" } } }),
    ]);

    // Growth: daily submissions over the chosen range (default: last 30 days).
    // Days are the server's local calendar days, the same boundary the from/to
    // filters use; timestamps are stored in UTC, so shift before truncating.
    const from = f.from ?? localYmd(new Date(Date.now() - 29 * 86400_000));
    const to = f.to ?? localYmd(now);
    const offsetMinutes = -now.getTimezoneOffset();
    const conds = sqlConds({ ...f, from, to }, Prisma.sql`r."submittedAt"`);
    const growth = await prisma.$queryRaw<{ day: string; count: bigint }[]>`
      SELECT to_char(r."submittedAt" + make_interval(mins => ${offsetMinutes}::int), 'YYYY-MM-DD') AS day, count(*) AS count
      FROM "Registration" r JOIN "Member" m ON m.id = r."memberId" JOIN "Family" f ON f.id = m."familyId"
      WHERE ${conds} GROUP BY 1 ORDER BY 1`;
    const byDay = new Map(growth.map((g) => [g.day, Number(g.count)]));
    const series: { date: string; count: number }[] = [];
    const end = Date.parse(`${to}T00:00:00Z`);
    // At most two years of points, however wide the filter is.
    for (let t = Math.max(Date.parse(`${from}T00:00:00Z`), end - 730 * 86400_000); t <= end; t += 86400_000) {
      const key = new Date(t).toISOString().slice(0, 10);
      series.push({ date: key, count: byDay.get(key) ?? 0 });
    }

    const mConds = sqlConds({ ...f, from: undefined, to: undefined });
    const byDistrict = await prisma.$queryRaw<{ id: string; name: string; count: bigint }[]>`
      SELECT d.id, d.name, count(m.id) AS count FROM "Member" m JOIN "Family" f ON f.id = m."familyId" JOIN "District" d ON d.id = f."districtId"
      WHERE m.lifecycle = 'ACTIVE' AND ${mConds} GROUP BY d.id, d.name ORDER BY count DESC LIMIT 15`;
    const byTaluk = await prisma.$queryRaw<{ id: string; name: string; district: string; count: bigint }[]>`
      SELECT t.id, t.name, d.name AS district, count(m.id) AS count FROM "Member" m JOIN "Family" f ON f.id = m."familyId"
      JOIN "Taluk" t ON t.id = f."talukId" JOIN "District" d ON d.id = f."districtId"
      WHERE m.lifecycle = 'ACTIVE' AND ${mConds} GROUP BY t.id, t.name, d.name ORDER BY count DESC LIMIT 15`;

    const latest = await prisma.registration.findMany({
      where: regWhere,
      orderBy: { submittedAt: "desc" },
      take: 6,
      include: { member: { include: { family: { include: { district: true, taluk: true } } } } },
    });
    const decisions = await prisma.reviewAction.findMany({
      where: { action: { in: ["APPROVED", "REJECTED", "CORRECTION_REQUESTED", "VERIFIED"] }, registration: { member: { family: fam } } },
      orderBy: { createdAt: "desc" },
      take: 6,
      include: { registration: { include: { member: true } } },
    });
    const activity = await prisma.auditLog.findMany({ where: { actorType: "ADMIN" }, orderBy: { createdAt: "desc" }, take: 8 });

    return {
      filters: { from, to, districtId: f.districtId ?? null, talukId: f.talukId ?? null },
      kpis: {
        totalMembers, totalFamilies, todayRegistrations: todayRegs, monthlyRegistrations: monthRegs,
        pendingApprovals: pending, approvedRegistrations: approved, rejectedRegistrations: rejected,
        onboardingCompleted: onbDone, onboardingPending: onbPending,
      },
      growth: series,
      byDistrict: byDistrict.map((r) => ({ id: r.id, name: r.name, count: Number(r.count) })),
      byTaluk: byTaluk.map((r) => ({ id: r.id, name: r.name, district: r.district, count: Number(r.count) })),
      latestRegistrations: latest.map((r) => ({
        id: r.id, regNo: r.regNo, memberName: r.member.fullName, memberCode: r.member.memberCode, familyCode: r.member.family.familyCode,
        location: `${r.member.family.taluk.name}, ${r.member.family.district.name}`, status: r.status, submittedAt: r.submittedAt,
      })),
      latestApprovalActivity: decisions.map((a) => ({
        id: a.id, registrationId: a.registrationId, regNo: a.registration.regNo, memberName: a.registration.member.fullName,
        action: a.action, by: a.actorLabel, reason: a.reason, at: a.createdAt,
      })),
      pendingActions: await pendingSummary(),
      recentAdminActivity: activity.map((a) => ({ id: a.id, actor: a.actorName, action: a.action, summary: a.summary, at: a.createdAt })),
    };
  });
}

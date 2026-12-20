import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { requireAdmin } from "../../lib/auth.js";
import { parse, pageQuery } from "../../lib/validate.js";
import { dayEnd, dayStart } from "./filters.js";

const DAY = /^\d{4}-\d{2}-\d{2}$/;
const when = (edge: (d: string) => Date) =>
  z
    .string()
    .trim()
    .refine((s) => DAY.test(s) || !Number.isNaN(Date.parse(s)), "Use a date like 2026-01-31.")
    .transform((s) => (DAY.test(s) ? edge(s) : new Date(s)))
    .optional();

const query = pageQuery.extend({
  q: z.string().trim().max(120).optional(),
  actorType: z.enum(["ADMIN", "MEMBER", "SYSTEM"]).optional(),
  action: z.string().trim().max(80).optional(),
  entityType: z.string().trim().max(80).optional(),
  from: when(dayStart),
  to: when(dayEnd),
});

export async function auditRoutes(app: FastifyInstance) {
  app.get("/audit", async (req) => {
    await requireAdmin(req, "audit.view");
    const q = parse(query, req.query);
    const where = {
      ...(q.actorType ? { actorType: q.actorType } : {}),
      ...(q.action ? { action: { contains: q.action, mode: "insensitive" as const } } : {}),
      ...(q.entityType ? { entityType: q.entityType } : {}),
      ...(q.q ? { summary: { contains: q.q, mode: "insensitive" as const } } : {}),
      ...(q.from || q.to ? { createdAt: { ...(q.from ? { gte: q.from } : {}), ...(q.to ? { lte: q.to } : {}) } } : {}),
    };
    const [items, total] = await Promise.all([
      prisma.auditLog.findMany({ where, orderBy: { createdAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize }),
      prisma.auditLog.count({ where }),
    ]);
    return { items, page: q.page, pageSize: q.pageSize, total, pages: Math.ceil(total / q.pageSize) };
  });

  app.get<{ Params: { id: string } }>("/audit/:id", async (req) => {
    await requireAdmin(req, "audit.view");
    const item = await prisma.auditLog.findUnique({ where: { id: req.params.id } });
    if (!item) return { item: null };
    return { item };
  });
}

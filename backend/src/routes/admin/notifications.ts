import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin } from "../../lib/auth.js";
import { notFound } from "../../lib/errors.js";
import { parse, pageQuery } from "../../lib/validate.js";

const template = z.object({
  name: z.string().trim().min(2).max(120), description: z.string().trim().max(500).optional().nullable(),
  variables: z.array(z.string().trim().min(1).max(40)).max(30),
  smsEnabled: z.boolean(), smsBody: z.string().max(4000).optional().nullable(),
  emailEnabled: z.boolean(), emailSubject: z.string().max(200).optional().nullable(), emailBody: z.string().max(10000).optional().nullable(),
  pushEnabled: z.boolean(), pushTitle: z.string().max(200).optional().nullable(), pushBody: z.string().max(4000).optional().nullable(),
});

export async function notificationRoutes(app: FastifyInstance) {
  app.get("/notifications/templates", async (req) => {
    await requireAdmin(req, "notifications.view");
    return { items: await prisma.notificationTemplate.findMany({ orderBy: { name: "asc" } }) };
  });

  app.put<{ Params: { key: string } }>("/notifications/templates/:key", async (req) => {
    const admin = await requireAdmin(req, "notifications.templates");
    const body = parse(template, req.body);
    const before = await prisma.notificationTemplate.findUnique({ where: { key: req.params.key } });
    if (!before) throw notFound("Notification template");
    const item = await prisma.notificationTemplate.update({ where: { key: req.params.key }, data: body });
    await audit(admin.actor, "notification.template.update", "NotificationTemplate", item.key, `Updated notification template ${item.key}`, { before, after: item });
    return item;
  });

  app.get("/notifications/outbox", async (req) => {
    await requireAdmin(req, "notifications.view");
    const q = parse(pageQuery.extend({ channel: z.string().optional(), status: z.string().optional() }), req.query);
    const where = { ...(q.channel ? { channel: q.channel } : {}), ...(q.status ? { status: q.status } : {}) };
    const [items, total] = await Promise.all([
      prisma.outboundMessage.findMany({ where, orderBy: { createdAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize }),
      prisma.outboundMessage.count({ where }),
    ]);
    return { items, page: q.page, pageSize: q.pageSize, total, pages: Math.ceil(total / q.pageSize) };
  });

  app.get("/notifications/support", async (req) => {
    await requireAdmin(req, "notifications.view");
    const q = parse(pageQuery.extend({ status: z.enum(["OPEN", "IN_PROGRESS", "RESOLVED", "CLOSED"]).optional() }), req.query);
    const where = q.status ? { status: q.status } : {};
    const [items, total] = await Promise.all([
      prisma.supportTicket.findMany({ where, include: { account: { select: { id: true, displayName: true, mobile: true, email: true } } }, orderBy: { createdAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize }),
      prisma.supportTicket.count({ where }),
    ]);
    return { items, page: q.page, pageSize: q.pageSize, total, pages: Math.ceil(total / q.pageSize) };
  });

  app.patch<{ Params: { id: string } }>("/notifications/support/:id", async (req) => {
    const admin = await requireAdmin(req, "notifications.support");
    const body = parse(z.object({ status: z.enum(["OPEN", "IN_PROGRESS", "RESOLVED", "CLOSED"]), adminReply: z.string().trim().max(5000).optional().nullable() }), req.body);
    const before = await prisma.supportTicket.findUnique({ where: { id: req.params.id } });
    if (!before) throw notFound("Support ticket");
    const item = await prisma.supportTicket.update({ where: { id: before.id }, data: body });
    await audit(admin.actor, "support.update", "SupportTicket", item.id, `Updated support ticket ${item.ticketNo} → ${item.status}`);
    return item;
  });
}

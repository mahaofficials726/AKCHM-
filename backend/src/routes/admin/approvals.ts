import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin } from "../../lib/auth.js";
import { badRequest, notFound } from "../../lib/errors.js";
import { consumeOtp, issueOtp } from "../../lib/otp.js";
import { parse } from "../../lib/validate.js";
import { addNote, approveRegistration, rejectRegistration, requestCorrection, setIdentity, verifyRegistration } from "../../services/review.js";
import { listQuery, listRegistrations, registrationDetail, registrationWhere } from "./registrations.js";

const reasonBody = z.object({ reason: z.string().trim().max(1000).default("") });
const noteBody = z.object({ note: z.string().trim().max(1000).optional() });

export async function approvalRoutes(app: FastifyInstance) {
  app.get("/approvals", async (req) => {
    const admin = await requireAdmin(req, "approvals.view");
    const q = parse(listQuery, req.query);
    return listRegistrations({ ...q, queue: q.queue ?? "pending", sort: q.sort, dir: req.query && (req.query as { dir?: string }).dir ? q.dir : "asc" }, admin);
  });

  app.get("/approvals/counts", async (req) => {
    await requireAdmin(req, "approvals.view");
    const queues = ["pending", "contact", "correction", "verified", "approved", "rejected"] as const;
    const out: Record<string, number> = {};
    for (const queue of queues) out[queue] = await prisma.registration.count({ where: await registrationWhere({ ...parse(listQuery, {}), queue }) });
    return out;
  });

  app.get<{ Params: { id: string } }>("/approvals/:id", async (req) => {
    const admin = await requireAdmin(req, "approvals.view");
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/verify", async (req) => {
    const admin = await requireAdmin(req, "approvals.verify");
    await verifyRegistration(req.params.id, admin, parse(noteBody, req.body ?? {}).note);
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/approve", async (req) => {
    const admin = await requireAdmin(req, "approvals.approve");
    await approveRegistration(req.params.id, admin, parse(noteBody, req.body ?? {}).note);
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/reject", async (req) => {
    const admin = await requireAdmin(req, "approvals.reject");
    await rejectRegistration(req.params.id, admin, parse(reasonBody, req.body ?? {}).reason);
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/request-correction", async (req) => {
    const admin = await requireAdmin(req, "approvals.requestCorrection");
    await requestCorrection(req.params.id, admin, parse(reasonBody, req.body ?? {}).reason);
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/note", async (req) => {
    const admin = await requireAdmin(req, "approvals.note");
    await addNote(req.params.id, admin, parse(z.object({ note: z.string().trim().min(1, "Write a note.").max(2000) }), req.body).note);
    return registrationDetail(req.params.id, admin);
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/identity", async (req) => {
    const admin = await requireAdmin(req, "approvals.identity");
    const body = parse(z.object({ status: z.enum(["VERIFIED", "FAILED", "PENDING"]), note: z.string().trim().min(5, "Record how identity was checked.").max(1000) }), req.body);
    await setIdentity(req.params.id, admin, body.status, body.note);
    return registrationDetail(req.params.id, admin);
  });

  // Officer-assisted contact verification: a code is sent to the member's
  // number and the officer enters what the member reads back.
  app.post<{ Params: { id: string } }>("/approvals/:id/contact/request", { config: { rateLimit: { max: 10, timeWindow: "15 minutes" } } }, async (req) => {
    await requireAdmin(req, "approvals.verify");
    const r = await prisma.registration.findUnique({ where: { id: req.params.id }, include: { member: true } });
    if (!r) throw notFound("Registration");
    if (!r.member.mobile) throw badRequest("This member has no mobile number. Edit the registration to add one.");
    return { otp: await issueOtp("CONTACT_VERIFY", r.member.mobile, r.member.id) };
  });

  app.post<{ Params: { id: string } }>("/approvals/:id/contact/confirm", async (req) => {
    const admin = await requireAdmin(req, "approvals.verify");
    const { code } = parse(z.object({ code: z.string().regex(/^\d{6}$/, "Enter the 6-digit code.") }), req.body);
    const r = await prisma.registration.findUnique({ where: { id: req.params.id }, include: { member: true } });
    if (!r || !r.member.mobile) throw notFound("Registration");
    const ch = await consumeOtp("CONTACT_VERIFY", r.member.mobile, code);
    if (ch.subjectId !== r.member.id) throw badRequest("This code was issued for a different member.");
    await prisma.member.update({ where: { id: r.memberId }, data: { contactVerification: "VERIFIED" } });
    await prisma.reviewAction.create({ data: { registrationId: r.id, action: "CONTACT_VERIFIED", adminId: admin.id, actorLabel: admin.name, reason: "Mobile verified by OTP (officer-assisted)" } });
    await audit(admin.actor, "approval.contactVerified", "Member", r.memberId, `Mobile verified for ${r.member.memberCode}`);
    return registrationDetail(req.params.id, admin);
  });
}

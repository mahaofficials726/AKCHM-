import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { config } from "../../config.js";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { adminFromRequest, daysFromNow, newRefreshToken, signAccess, type AdminCtx } from "../../lib/auth.js";
import { hashPassword, sha256, verifyPassword } from "../../lib/crypto.js";
import { ApiError, badRequest, unauthorized } from "../../lib/errors.js";
import { parse, passwordSchema } from "../../lib/validate.js";

export function adminProfile(ctx: AdminCtx) {
  return { id: ctx.id, name: ctx.name, email: ctx.email, isSuperAdmin: ctx.isSuperAdmin, role: ctx.roleName, permissions: [...ctx.perms].sort() };
}

export async function adminAuthRoutes(app: FastifyInstance) {
  app.post("/auth/login", { config: { rateLimit: { max: config.isProd ? 10 : 300, timeWindow: "15 minutes" } } }, async (req) => {
    const body = parse(z.object({ email: z.string().trim().toLowerCase().email("Enter a valid email."), password: z.string().min(1, "Enter your password.") }), req.body);
    const admin = await prisma.adminUser.findUnique({ where: { email: body.email } });
    if (!admin || !(await verifyPassword(body.password, admin.passwordHash))) {
      await audit({ type: "SYSTEM", name: "Admin sign-in", ip: req.ip }, "admin.loginFailed", "AdminUser", admin?.id, `Failed sign-in for ${body.email}`);
      throw new ApiError(401, "INVALID_CREDENTIALS", "The email or password is incorrect.");
    }
    if (admin.status !== "ACTIVE") throw new ApiError(403, "ACCOUNT_DISABLED", "This administrator account is disabled.");
    const { token, hash } = newRefreshToken();
    const s = await prisma.adminSession.create({
      data: { adminId: admin.id, refreshHash: hash, userAgent: (req.headers["user-agent"] ?? "").slice(0, 200), ip: req.ip, expiresAt: daysFromNow(config.adminRefreshDays) },
    });
    await prisma.adminUser.update({ where: { id: admin.id }, data: { lastLoginAt: new Date() } });
    await audit({ type: "ADMIN", id: admin.id, name: admin.name, ip: req.ip }, "admin.login", "AdminUser", admin.id, "Signed in");
    const accessToken = await signAccess("admin", admin.id, s.id);
    req.headers.authorization = `Bearer ${accessToken}`;
    const ctx = await adminFromRequest(req);
    return { accessToken, refreshToken: token, expiresIn: config.accessTtlSeconds, admin: adminProfile(ctx) };
  });

  app.post("/auth/refresh", { config: { rateLimit: { max: 60, timeWindow: "15 minutes" } } }, async (req) => {
    const { refreshToken } = parse(z.object({ refreshToken: z.string().min(20) }), req.body);
    const s = await prisma.adminSession.findUnique({ where: { refreshHash: sha256(refreshToken) } });
    if (!s || s.revokedAt || s.expiresAt < new Date()) throw unauthorized("Your session has ended. Please sign in again.");
    const { token, hash } = newRefreshToken();
    await prisma.adminSession.update({ where: { id: s.id }, data: { refreshHash: hash, lastUsedAt: new Date(), expiresAt: daysFromNow(config.adminRefreshDays) } });
    const accessToken = await signAccess("admin", s.adminId, s.id);
    req.headers.authorization = `Bearer ${accessToken}`;
    const ctx = await adminFromRequest(req);
    return { accessToken, refreshToken: token, expiresIn: config.accessTtlSeconds, admin: adminProfile(ctx) };
  });

  app.post("/auth/logout", async (req) => {
    const ctx = await adminFromRequest(req);
    await prisma.adminSession.update({ where: { id: ctx.sid }, data: { revokedAt: new Date() } });
    await audit(ctx.actor, "admin.logout", "AdminUser", ctx.id, "Signed out");
    return { ok: true };
  });

  app.get("/me", async (req) => adminProfile(await adminFromRequest(req)));

  app.post("/me/change-password", async (req) => {
    const ctx = await adminFromRequest(req);
    const body = parse(z.object({ currentPassword: z.string().min(1), newPassword: passwordSchema }), req.body);
    const admin = await prisma.adminUser.findUniqueOrThrow({ where: { id: ctx.id } });
    if (!(await verifyPassword(body.currentPassword, admin.passwordHash)))
      throw badRequest("Your current password is incorrect.", { fields: { currentPassword: "Incorrect password." } });
    await prisma.adminUser.update({ where: { id: ctx.id }, data: { passwordHash: await hashPassword(body.newPassword) } });
    await prisma.adminSession.updateMany({ where: { adminId: ctx.id, revokedAt: null, id: { not: ctx.sid } }, data: { revokedAt: new Date() } });
    await audit(ctx.actor, "admin.changePassword", "AdminUser", ctx.id, "Changed password; other sessions signed out");
    return { ok: true };
  });
}

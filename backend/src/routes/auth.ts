import type { FastifyInstance, FastifyRequest } from "fastify";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { z } from "zod";
import { config } from "../config.js";
import { prisma } from "../db.js";
import { audit } from "../lib/audit.js";
import { daysFromNow, newRefreshToken, requireMember, signAccess } from "../lib/auth.js";
import { hashPassword, sha256, verifyPassword } from "../lib/crypto.js";
import { ApiError, badRequest, conflict, unauthorized } from "../lib/errors.js";
import { maskMobile } from "../lib/mask.js";
import { consumeOtp, issueOtp } from "../lib/otp.js";
import { getWorkflow } from "../lib/settings.js";
import { emailSchema, mobileSchema, nameSchema, parse, passwordSchema } from "../lib/validate.js";
import { refreshOnboardingForAccount } from "../services/review.js";

const limit = (max: number) => ({ config: { rateLimit: { max, timeWindow: "15 minutes" } } });

const device = z.object({ deviceName: z.string().max(100).optional(), platform: z.string().max(30).optional() }).optional();

export function accountDto(a: { id: string; displayName: string; mobile: string; email: string | null; mobileVerifiedAt: Date | null; emailVerifiedAt: Date | null; createdAt: Date }) {
  return {
    id: a.id,
    displayName: a.displayName,
    mobile: a.mobile,
    email: a.email,
    mobileVerified: !!a.mobileVerifiedAt,
    emailVerified: !!a.emailVerifiedAt,
    createdAt: a.createdAt,
  };
}

export async function startMemberSession(req: FastifyRequest, accountId: string, dev?: { deviceName?: string; platform?: string }) {
  const { token, hash } = newRefreshToken();
  const s = await prisma.memberSession.create({
    data: {
      accountId,
      refreshHash: hash,
      deviceName: dev?.deviceName ?? (req.headers["user-agent"] ?? "").slice(0, 100),
      platform: dev?.platform,
      ip: req.ip,
      expiresAt: daysFromNow(config.memberRefreshDays),
    },
  });
  const acc = await prisma.memberAccount.update({ where: { id: accountId }, data: { lastLoginAt: new Date() } });
  await refreshOnboardingForAccount(accountId);
  return {
    accessToken: await signAccess("member", accountId, s.id),
    refreshToken: token,
    expiresIn: config.accessTtlSeconds,
    account: accountDto(acc),
  };
}

// Records acknowledgement only for currently published policy versions the
// member explicitly ticked. Opening a policy never records consent.
export async function acknowledgePolicies(accountId: string, versionIds: string[] | undefined, req: FastifyRequest) {
  if (!versionIds?.length) return [];
  const live = await prisma.policyVersion.findMany({
    where: { id: { in: versionIds }, status: "PUBLISHED", currentOf: { isNot: null } },
    select: { id: true },
  });
  for (const v of live)
    await prisma.policyAcknowledgement.upsert({
      where: { accountId_policyVersionId: { accountId, policyVersionId: v.id } },
      create: { accountId, policyVersionId: v.id, ip: req.ip, userAgent: (req.headers["user-agent"] ?? "").slice(0, 200) },
      update: {},
    });
  return live.map((v) => v.id);
}

const googleJwks = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));

async function verifyGoogle(idToken: string) {
  const audiences = (process.env.GOOGLE_CLIENT_IDS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  if (!audiences.length) throw new ApiError(400, "GOOGLE_DISABLED", "Google sign-in is not enabled.");
  try {
    const { payload } = await jwtVerify(idToken, googleJwks, { issuer: ["https://accounts.google.com", "accounts.google.com"], audience: audiences });
    if (!payload.email || payload.email_verified !== true) throw new Error("unverified");
    return { email: String(payload.email).toLowerCase(), name: String(payload.name ?? "") };
  } catch {
    throw unauthorized("Google sign-in could not be verified. Please try again.");
  }
}

export async function authRoutes(app: FastifyInstance) {
  app.post("/register", limit(10), async (req) => {
    const body = parse(
      z.object({
        displayName: nameSchema,
        mobile: mobileSchema,
        email: z.union([emailSchema, z.literal(""), z.null()]).optional().transform((v) => (v ? v : null)),
        password: passwordSchema,
        acknowledgePolicyVersionIds: z.array(z.string()).optional(),
        googleIdToken: z.string().optional(),
        device,
      }),
      req.body,
    );
    const wf = await getWorkflow();
    // One login per mobile number. A family sharing a phone uses one account
    // and registers each person as a separate member under it.
    if (await prisma.memberAccount.findUnique({ where: { mobile: body.mobile } }))
      throw conflict("An account already exists for this mobile number. Sign in, or use Forgot Password.", { fields: { mobile: "Already registered — sign in instead." } });
    if (body.email && (await prisma.memberAccount.findUnique({ where: { email: body.email } })))
      throw conflict("This email is already used by another account.", { fields: { email: "Already in use." } });

    let emailVerifiedAt: Date | null = null;
    if (body.googleIdToken) {
      const g = await verifyGoogle(body.googleIdToken);
      if (body.email && g.email !== body.email) throw badRequest("The email must match your Google account.", { fields: { email: "Must match Google." } });
      body.email = g.email;
      emailVerifiedAt = new Date();
    }
    const acc = await prisma.memberAccount.create({
      data: {
        displayName: body.displayName,
        mobile: body.mobile,
        email: body.email,
        emailVerifiedAt,
        passwordHash: await hashPassword(body.password),
        preferences: { create: {} },
      },
    });
    await acknowledgePolicies(acc.id, body.acknowledgePolicyVersionIds, req);
    await audit({ type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip }, "account.register", "MemberAccount", acc.id, `Account created for ${maskMobile(acc.mobile)}`);
    if (wf.otpEnabled) {
      const otp = await issueOtp("ACCOUNT_VERIFY", acc.mobile, acc.id);
      return { requiresVerification: true, mobile: acc.mobile, otp };
    }
    return { requiresVerification: false, session: await startMemberSession(req, acc.id, body.device) };
  });

  app.post("/verify-account", limit(15), async (req) => {
    const body = parse(z.object({ mobile: mobileSchema, code: z.string().regex(/^\d{6}$/, "Enter the 6-digit code."), device }), req.body);
    await consumeOtp("ACCOUNT_VERIFY", body.mobile, body.code);
    const acc = await prisma.memberAccount.update({ where: { mobile: body.mobile }, data: { mobileVerifiedAt: new Date() } });
    await audit({ type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip }, "account.verify", "MemberAccount", acc.id, "Mobile number verified by OTP");
    return startMemberSession(req, acc.id, body.device);
  });

  app.post("/resend-otp", limit(6), async (req) => {
    const body = parse(z.object({ mobile: mobileSchema, purpose: z.enum(["ACCOUNT_VERIFY", "PASSWORD_RESET"]) }), req.body);
    const acc = await prisma.memberAccount.findUnique({ where: { mobile: body.mobile } });
    // Same response whether or not the account exists.
    if (!acc || (body.purpose === "ACCOUNT_VERIFY" && acc.mobileVerifiedAt)) return { sent: true };
    return { sent: true, otp: await issueOtp(body.purpose, body.mobile, acc.id) };
  });

  app.post("/login", limit(20), async (req) => {
    const body = parse(
      z.object({
        identifier: z.string().trim().min(3, "Enter your mobile number, email or Member ID."),
        password: z.string().min(1, "Enter your password."),
        acknowledgePolicyVersionIds: z.array(z.string()).optional(),
        device,
      }),
      req.body,
    );
    // Email, mobile number, or a Member ID (e.g. BENG-ANEK-0001-01, any case):
    // a Member ID signs in the account whose own (self) member record has it.
    const ident = body.identifier;
    const id = ident.includes("@")
      ? { email: ident.toLowerCase() }
      : /[A-Za-z]/.test(ident)
        ? { selfMember: { is: { memberCode: ident.toUpperCase() } } }
        : { mobile: ident.replace(/[\s-]/g, "").replace(/^\+?91(?=\d{10}$)/, "") };
    const acc = await prisma.memberAccount.findFirst({ where: id });
    if (!acc || !(await verifyPassword(body.password, acc.passwordHash)))
      throw new ApiError(401, "INVALID_CREDENTIALS", "The mobile number or password is incorrect.");
    if (acc.status !== "ACTIVE") throw new ApiError(403, "ACCOUNT_DISABLED", "This account is disabled. Contact support.");
    const wf = await getWorkflow();
    if (wf.otpEnabled && !acc.mobileVerifiedAt) {
      const otp = await issueOtp("ACCOUNT_VERIFY", acc.mobile, acc.id).catch(() => null);
      throw new ApiError(403, "ACCOUNT_NOT_VERIFIED", "Verify your mobile number to continue. We have sent you a code.", { mobile: acc.mobile, otp });
    }
    await acknowledgePolicies(acc.id, body.acknowledgePolicyVersionIds, req);
    await audit({ type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip }, "account.login", "MemberAccount", acc.id, "Signed in");
    return startMemberSession(req, acc.id, body.device);
  });

  app.post("/google", limit(20), async (req) => {
    const body = parse(z.object({ idToken: z.string().min(10), acknowledgePolicyVersionIds: z.array(z.string()).optional(), device }), req.body);
    const g = await verifyGoogle(body.idToken);
    const acc = await prisma.memberAccount.findUnique({ where: { email: g.email } });
    if (!acc)
      // No account yet: the app continues to Create Account with these details
      // prefilled; a mobile number is still required.
      throw new ApiError(404, "GOOGLE_ACCOUNT_NOT_LINKED", "No account uses this Google email yet. Create an account to continue.", { email: g.email, name: g.name });
    if (acc.status !== "ACTIVE") throw new ApiError(403, "ACCOUNT_DISABLED", "This account is disabled. Contact support.");
    if (!acc.emailVerifiedAt) await prisma.memberAccount.update({ where: { id: acc.id }, data: { emailVerifiedAt: new Date() } });
    await acknowledgePolicies(acc.id, body.acknowledgePolicyVersionIds, req);
    await audit({ type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip }, "account.login", "MemberAccount", acc.id, "Signed in with Google");
    return startMemberSession(req, acc.id, body.device);
  });

  app.post("/forgot-password", limit(6), async (req) => {
    const body = parse(z.object({ email: emailSchema }), req.body);
    const acc = await prisma.memberAccount.findUnique({ where: { email: body.email } });
    if (!acc) return { sent: true };
    return { sent: true, email: acc.email, otp: await issueOtp("PASSWORD_RESET", acc.email!, acc.id, "email") };
  });

  app.post("/reset-password", limit(10), async (req) => {
    const body = parse(z.object({ email: emailSchema, code: z.string().regex(/^\d{6}$/, "Enter the 6-digit code."), newPassword: passwordSchema }), req.body);
    await consumeOtp("PASSWORD_RESET", body.email, body.code);
    const acc = await prisma.memberAccount.update({
      where: { email: body.email },
      data: { passwordHash: await hashPassword(body.newPassword), emailVerifiedAt: new Date() },
    });
    await prisma.memberSession.updateMany({ where: { accountId: acc.id, revokedAt: null }, data: { revokedAt: new Date() } });
    await audit({ type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip }, "account.passwordReset", "MemberAccount", acc.id, "Password reset by email OTP; all sessions signed out");
    return { ok: true };
  });

  app.post("/refresh", limit(60), async (req) => {
    const { refreshToken } = parse(z.object({ refreshToken: z.string().min(20) }), req.body);
    const s = await prisma.memberSession.findUnique({ where: { refreshHash: sha256(refreshToken) } });
    if (!s) throw unauthorized("Your session has ended. Please sign in again.");
    if (s.revokedAt) throw unauthorized("Your session has ended. Please sign in again.");
    if (s.expiresAt < new Date()) throw unauthorized("Your session has expired. Please sign in again.");
    const acc = await prisma.memberAccount.findUnique({ where: { id: s.accountId } });
    if (!acc || acc.status !== "ACTIVE") throw unauthorized("This account is disabled.");
    const { token, hash } = newRefreshToken();
    // Rotate in place: the session id (and "this device" in Active Sessions) stays the same.
    await prisma.memberSession.update({ where: { id: s.id }, data: { refreshHash: hash, lastUsedAt: new Date(), expiresAt: daysFromNow(config.memberRefreshDays) } });
    return { accessToken: await signAccess("member", acc.id, s.id), refreshToken: token, expiresIn: config.accessTtlSeconds, account: accountDto(acc) };
  });

  app.post("/logout", async (req) => {
    const me = await requireMember(req);
    await prisma.memberSession.update({ where: { id: me.sid }, data: { revokedAt: new Date() } });
    return { ok: true };
  });

  app.post("/logout-all", async (req) => {
    const me = await requireMember(req);
    const r = await prisma.memberSession.updateMany({ where: { accountId: me.id, revokedAt: null }, data: { revokedAt: new Date() } });
    await audit(me.actor, "account.logoutAll", "MemberAccount", me.id, `Signed out of ${r.count} session(s)`);
    return { ok: true, count: r.count };
  });
}

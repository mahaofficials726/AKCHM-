import type { OtpPurpose } from "@prisma/client";
import { config } from "../config.js";
import { prisma } from "../db.js";
import { hmac, otpCode, safeEqual } from "./crypto.js";
import { ApiError, badRequest } from "./errors.js";
import { sendTemplate } from "./notify.js";

const TTL_MS = 10 * 60_000;
const MAX_ATTEMPTS = 5;
const RESEND_GAP_MS = 30_000;

export async function issueOtp(purpose: OtpPurpose, target: string, subjectId?: string, channel: "sms" | "email" = "sms") {
  const recent = await prisma.otpChallenge.findFirst({
    where: { target, purpose, createdAt: { gt: new Date(Date.now() - RESEND_GAP_MS) } },
  });
  if (recent) throw new ApiError(429, "OTP_COOLDOWN", "Please wait 30 seconds before requesting another code.");
  await prisma.otpChallenge.updateMany({ where: { target, purpose, consumedAt: null }, data: { consumedAt: new Date() } });
  const code = otpCode();
  const ch = await prisma.otpChallenge.create({
    data: { purpose, target, subjectId, codeHash: hmac(config.otpPepper, `${target}:${code}`), expiresAt: new Date(Date.now() + TTL_MS) },
  });
  await sendTemplate("OTP", channel === "email" ? { email: target } : { mobile: target }, { otp: code, minutes: "10" }, { secrets: [code] });
  return { challengeId: ch.id, expiresInSeconds: TTL_MS / 1000, ...(config.otpDevEcho ? { devCode: code } : {}) };
}

export async function consumeOtp(purpose: OtpPurpose, target: string, code: string) {
  const ch = await prisma.otpChallenge.findFirst({
    where: { target, purpose, consumedAt: null },
    orderBy: { createdAt: "desc" },
  });
  if (!ch || ch.expiresAt < new Date()) throw badRequest("This code has expired. Request a new one.");
  if (ch.attempts >= MAX_ATTEMPTS) throw badRequest("Too many attempts. Request a new code.");
  const ok = safeEqual(ch.codeHash, hmac(config.otpPepper, `${target}:${code.trim()}`));
  if (!ok) {
    await prisma.otpChallenge.update({ where: { id: ch.id }, data: { attempts: { increment: 1 } } });
    throw badRequest("The code you entered is incorrect.");
  }
  await prisma.otpChallenge.update({ where: { id: ch.id }, data: { consumedAt: new Date() } });
  return ch;
}

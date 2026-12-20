import type { FastifyInstance } from "fastify";
import { buildApp } from "../src/app.js";
import { prisma } from "../src/db.js";
import { hashPassword } from "../src/lib/crypto.js";

export const PASSWORD = "Test@12345";

export async function startApp() {
  const app = await buildApp();
  await app.ready();
  return app;
}

// Clears everything the tests create; reference data from the seed stays.
export async function resetData() {
  await prisma.$executeRawUnsafe(
    `TRUNCATE "Registration","ReviewAction","OnboardingItem","Member","Family","IdSequence","OtpChallenge","AuditLog","OutboundMessage","Notification","MemberAccount","AdminSession" CASCADE`,
  );
}

export async function ensureAdmin(email: string, roleKey: string | null, isSuperAdmin = false) {
  const role = roleKey ? await prisma.role.findUniqueOrThrow({ where: { key: roleKey } }) : null;
  const passwordHash = await hashPassword(PASSWORD);
  return prisma.adminUser.upsert({
    where: { email },
    create: { name: email.split("@")[0], email, passwordHash, isSuperAdmin, roleId: role?.id },
    update: { passwordHash, isSuperAdmin, roleId: role?.id ?? null, status: "ACTIVE" },
  });
}

export async function login(app: FastifyInstance, email: string, password = PASSWORD) {
  const res = await app.inject({ method: "POST", url: "/api/v1/admin/auth/login", payload: { email, password } });
  return { res, body: res.json() as { accessToken: string; refreshToken: string; admin: { permissions: string[] } } };
}

export function api(app: FastifyInstance, token: string) {
  return async (method: "GET" | "POST" | "PUT" | "PATCH" | "DELETE", url: string, payload?: unknown) => {
    const res = await app.inject({ method, url: `/api/v1/admin${url}`, headers: { authorization: `Bearer ${token}` }, ...(payload === undefined ? {} : { payload: payload as object }) });
    return { status: res.statusCode, body: res.json() };
  };
}

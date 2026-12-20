import type { FastifyRequest } from "fastify";
import { jwtVerify, SignJWT } from "jose";
import { config } from "../config.js";
import { prisma } from "../db.js";
import type { Actor } from "./audit.js";
import { randomToken, sha256 } from "./crypto.js";
import { forbidden, unauthorized } from "./errors.js";
import { ALL_PERMS, type Perm } from "./permissions.js";

type Kind = "admin" | "member";

export async function signAccess(kind: Kind, sub: string, sid: string) {
  return new SignJWT({ kind, sid })
    .setProtectedHeader({ alg: "HS256" })
    .setSubject(sub)
    .setIssuedAt()
    .setExpirationTime(`${config.accessTtlSeconds}s`)
    .sign(config.jwtSecret);
}

async function readToken(req: FastifyRequest, kind: Kind) {
  const h = req.headers.authorization;
  if (!h?.startsWith("Bearer ")) throw unauthorized();
  try {
    const { payload } = await jwtVerify(h.slice(7), config.jwtSecret);
    if (payload.kind !== kind || !payload.sub || typeof payload.sid !== "string") throw unauthorized();
    return { sub: payload.sub, sid: payload.sid };
  } catch {
    throw unauthorized("Your session has expired. Please sign in again.");
  }
}

export interface AdminCtx {
  id: string;
  name: string;
  email: string;
  isSuperAdmin: boolean;
  roleName: string | null;
  perms: Set<Perm>;
  sid: string;
  actor: Actor;
}

export interface MemberCtx {
  id: string;
  name: string;
  sid: string;
  actor: Actor;
}

export async function adminFromRequest(req: FastifyRequest): Promise<AdminCtx> {
  const { sub, sid } = await readToken(req, "admin");
  const session = await prisma.adminSession.findUnique({ where: { id: sid } });
  if (!session || session.revokedAt || session.adminId !== sub) throw unauthorized("Your session has ended. Please sign in again.");
  const admin = await prisma.adminUser.findUnique({
    where: { id: sub },
    include: { role: { include: { permissions: true } } },
  });
  if (!admin || admin.status !== "ACTIVE") throw unauthorized("This administrator account is disabled.");
  const perms = new Set<Perm>(
    admin.isSuperAdmin ? ALL_PERMS : ((admin.role?.permissions.map((p) => p.permissionCode) ?? []) as Perm[]),
  );
  return {
    id: admin.id,
    name: admin.name,
    email: admin.email,
    isSuperAdmin: admin.isSuperAdmin,
    roleName: admin.isSuperAdmin ? "Super Admin" : admin.role?.name ?? null,
    perms,
    sid,
    actor: { type: "ADMIN", id: admin.id, name: admin.name, ip: req.ip },
  };
}

export async function requireAdmin(req: FastifyRequest, ...need: Perm[]): Promise<AdminCtx> {
  const ctx = await adminFromRequest(req);
  for (const p of need) if (!ctx.perms.has(p)) throw forbidden();
  return ctx;
}

export async function requireMember(req: FastifyRequest): Promise<MemberCtx> {
  const { sub, sid } = await readToken(req, "member");
  const session = await prisma.memberSession.findUnique({ where: { id: sid } });
  if (!session || session.revokedAt || session.accountId !== sub || session.expiresAt < new Date())
    throw unauthorized("Your session has ended. Please sign in again.");
  const acc = await prisma.memberAccount.findUnique({ where: { id: sub } });
  if (!acc || acc.status !== "ACTIVE") throw unauthorized("This account is disabled.");
  return { id: acc.id, name: acc.displayName, sid, actor: { type: "MEMBER", id: acc.id, name: acc.displayName, ip: req.ip } };
}

export function newRefreshToken() {
  const token = randomToken(48);
  return { token, hash: sha256(token) };
}

export const daysFromNow = (d: number) => new Date(Date.now() + d * 86400_000);

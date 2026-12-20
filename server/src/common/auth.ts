import { CanActivate, createParamDecorator, ExecutionContext, Injectable, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';
import { config } from './config';
import { forbidden, unauthorized } from './errors';
import { ALL_PERMS, SUPER_ADMIN_KEY, type Perm } from './permissions';
import { PrismaService } from './prisma.service';

export interface Actor { type: 'ADMIN' | 'SYSTEM'; id?: string; name: string; ip?: string }

export interface AuthUser {
  id: string;
  name: string;
  email: string;
  role: { id: string; key: string; name: string };
  isSuperAdmin: boolean;
  perms: Set<string>;
  sid: string;
  actor: Actor;
}

export const PERMS_KEY = 'perms';
export const ANY_PERMS_KEY = 'anyPerms';
export const PUBLIC_KEY = 'public';
export const AUTHENTICATED_KEY = 'authenticated';

/** Caller must hold ALL listed codes. */
export const RequirePermission = (...codes: Perm[]) => SetMetadata(PERMS_KEY, codes);
/** Caller must hold at least ONE listed code. */
export const RequireAnyPermission = (...codes: Perm[]) => SetMetadata(ANY_PERMS_KEY, codes);
export const Public = () => SetMetadata(PUBLIC_KEY, true);
/** Signed-in, no specific permission (auth/me only). */
export const Authenticated = () => SetMetadata(AUTHENTICATED_KEY, true);

export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext) => ctx.switchToHttp().getRequest().user as AuthUser);

export function userDto(u: AuthUser) {
  return { id: u.id, name: u.name, email: u.email, role: u.role, isSuperAdmin: u.isSuperAdmin, permissions: [...u.perms].sort() };
}

@Injectable()
export class AuthService {
  constructor(private prisma: PrismaService, private jwt: JwtService) {}

  sign(sub: string, sid: string) {
    return this.jwt.signAsync({ sid }, { subject: sub, expiresIn: config.accessTtlSeconds, secret: config.jwtSecret });
  }

  async loadUser(adminId: string, sid: string, ip?: string): Promise<AuthUser> {
    const session = await this.prisma.adminSession.findUnique({ where: { id: sid } });
    if (!session || session.revokedAt || session.adminId !== adminId) throw unauthorized('Your session has ended. Please sign in again.');
    const admin = await this.prisma.adminUser.findUnique({ where: { id: adminId }, include: { role: { include: { permissions: true } } } });
    if (!admin || admin.status !== 'ACTIVE') throw unauthorized('This administrator account is disabled.');
    const isSuperAdmin = admin.role.key === SUPER_ADMIN_KEY;
    const perms = new Set<string>(isSuperAdmin ? ALL_PERMS : admin.role.permissions.map((p) => p.permissionCode));
    return {
      id: admin.id, name: admin.name, email: admin.email,
      role: { id: admin.role.id, key: admin.role.key, name: admin.role.name },
      isSuperAdmin, perms, sid, actor: { type: 'ADMIN', id: admin.id, name: admin.name, ip },
    };
  }

  async fromRequest(req: Request): Promise<AuthUser> {
    const h = req.headers.authorization;
    if (!h?.startsWith('Bearer ')) throw unauthorized();
    let payload: { sub?: string; sid?: string };
    try {
      payload = await this.jwt.verifyAsync(h.slice(7), { secret: config.jwtSecret });
    } catch {
      throw unauthorized('Your session has expired. Please sign in again.');
    }
    if (!payload.sub || typeof payload.sid !== 'string') throw unauthorized();
    return this.loadUser(payload.sub, payload.sid, req.ip);
  }
}

/** Global guard: every route must be @Public, @Authenticated or carry a permission decorator. */
@Injectable()
export class PermissionGuard implements CanActivate {
  constructor(private reflector: Reflector, private auth: AuthService) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const targets = [ctx.getHandler(), ctx.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(PUBLIC_KEY, targets)) return true;
    const all = this.reflector.getAllAndOverride<Perm[]>(PERMS_KEY, targets);
    const any = this.reflector.getAllAndOverride<Perm[]>(ANY_PERMS_KEY, targets);
    const authOnly = this.reflector.getAllAndOverride<boolean>(AUTHENTICATED_KEY, targets);
    const req = ctx.switchToHttp().getRequest<Request & { user?: AuthUser }>();
    const user = await this.auth.fromRequest(req);
    req.user = user;
    if (!all && !any && !authOnly) throw forbidden('This route has no permission rule.');
    if (all) {
      const missing = all.filter((p) => !user.perms.has(p));
      if (missing.length) throw forbidden(undefined, { required: missing });
    }
    if (any && !any.some((p) => user.perms.has(p))) throw forbidden(undefined, { required: any, mode: 'any' });
    return true;
  }
}

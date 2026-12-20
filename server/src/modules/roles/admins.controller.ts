import { Body, Controller, Get, HttpCode, Param, Patch, Post, Put, Query } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Transform } from 'class-transformer';
import { IsEmail, IsIn, IsOptional, IsString, Matches, MaxLength, MinLength } from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { hashPassword } from '../../common/crypto';
import { conflict, forbidden, notFound } from '../../common/errors';
import { ListQuery, listResult, pageArgs } from '../../common/list';
import { ALL_PERMS, SUPER_ADMIN_KEY } from '../../common/permissions';
import { PrismaService } from '../../common/prisma.service';
import { PasswordRule } from '../auth/auth.controller';
import { assertDelegable } from './roles.controller';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);
const lower = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().toLowerCase() : value);
class CreateAdminDto {
  @Transform(trim) @IsString() @MinLength(2) @MaxLength(100) name: string;
  @Transform(lower) @IsEmail({}, { message: 'Enter a valid email.' }) email: string;
  @IsOptional() @Matches(/^[6-9]\d{9}$/, { message: 'Enter a 10-digit mobile number.' }) phone?: string;
  @IsString() @Matches(PasswordRule.re, { message: PasswordRule.msg }) password: string;
  @IsString() roleId: string;
}
class UpdateAdminDto {
  @IsOptional() @Transform(trim) @IsString() @MinLength(2) @MaxLength(100) name?: string;
  @IsOptional() @Transform(lower) @IsEmail({}, { message: 'Enter a valid email.' }) email?: string;
  @IsOptional() @Matches(/^[6-9]\d{9}$/, { message: 'Enter a 10-digit mobile number.' }) phone?: string;
}
class RoleDto { @IsString() roleId: string }
class PasswordDto { @IsString() @Matches(PasswordRule.re, { message: PasswordRule.msg }) password: string }
class AdminQuery extends ListQuery { @IsOptional() @IsString() roleId?: string; @IsOptional() @IsIn(['ACTIVE', 'DISABLED']) status?: 'ACTIVE' | 'DISABLED' }

const select = { id: true, name: true, email: true, phone: true, status: true, lastLoginAt: true, createdAt: true, updatedAt: true, role: { select: { id: true, key: true, name: true } } } as const;
type AdminRow = Prisma.AdminUserGetPayload<{ select: typeof select }>;
const view = (a: AdminRow) => ({ ...a, isSuperAdmin: a.role.key === SUPER_ADMIN_KEY });

@Controller('admins')
export class AdminsController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  private async target(id: string, u: AuthUser) {
    const a = await this.prisma.adminUser.findUnique({ where: { id }, select });
    if (!a) throw notFound('Administrator');
    if (a.role.key === SUPER_ADMIN_KEY && !u.isSuperAdmin) throw forbidden('Only a Super Admin can change a Super Admin account.');
    return a;
  }

  /** Caller must hold every permission of the role being assigned. */
  private async assignable(roleId: string, u: AuthUser) {
    const role = await this.prisma.role.findUnique({ where: { id: roleId }, include: { permissions: true } });
    if (!role) throw notFound('Role');
    if (role.key === SUPER_ADMIN_KEY) { if (!u.isSuperAdmin) throw forbidden('Only a Super Admin can assign the Super Admin role.'); return role; }
    assertDelegable(u, role.permissions.map((p) => p.permissionCode));
    return role;
  }

  private async assertNotLastSuperAdmin(a: AdminRow) {
    if (a.role.key !== SUPER_ADMIN_KEY || a.status !== 'ACTIVE') return;
    const n = await this.prisma.adminUser.count({ where: { status: 'ACTIVE', role: { key: SUPER_ADMIN_KEY } } });
    if (n <= 1) throw conflict('This is the last active Super Admin. Make another administrator Super Admin first.');
  }

  @Get() @RequirePermission('roles.read')
  async list(@Query() q: AdminQuery) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where: Prisma.AdminUserWhereInput = {
      ...(q.q ? { OR: [{ name: { contains: q.q, mode: 'insensitive' } }, { email: { contains: q.q, mode: 'insensitive' } }] } : {}),
      ...(q.roleId ? { roleId: q.roleId } : {}), ...(q.status ? { status: q.status } : {}),
    };
    const [rows, total] = await Promise.all([this.prisma.adminUser.findMany({ where, skip, take, select, orderBy: { [q.sort === 'name' || q.sort === 'email' || q.sort === 'lastLoginAt' ? q.sort : 'createdAt']: q.dir ?? 'asc' } }), this.prisma.adminUser.count({ where })]);
    return listResult(rows.map(view), total, page, pageSize);
  }

  @Get(':id') @RequirePermission('roles.read')
  async get(@Param('id') id: string) {
    const a = await this.prisma.adminUser.findUnique({ where: { id }, select });
    if (!a) throw notFound('Administrator');
    return view(a);
  }

  @Post() @RequirePermission('roles.create')
  async create(@Body() b: CreateAdminDto, @CurrentUser() u: AuthUser) {
    await this.assignable(b.roleId, u);
    if (await this.prisma.adminUser.findUnique({ where: { email: b.email } })) throw conflict('An administrator with this email already exists.', { fields: { email: 'Already used.' } });
    const a = await this.prisma.adminUser.create({ data: { name: b.name, email: b.email, phone: b.phone, roleId: b.roleId, passwordHash: await hashPassword(b.password) }, select });
    await this.audit.log(u.actor, 'admins.create', 'AdminUser', a.id, `Created administrator ${a.email} (${a.role.name})`, { after: { name: a.name, email: a.email, role: a.role.key } });
    return view(a);
  }

  @Patch(':id') @RequirePermission('roles.update')
  async update(@Param('id') id: string, @Body() b: UpdateAdminDto, @CurrentUser() u: AuthUser) {
    const a = await this.target(id, u);
    if (b.email && b.email !== a.email && (await this.prisma.adminUser.findUnique({ where: { email: b.email } }))) throw conflict('An administrator with this email already exists.', { fields: { email: 'Already used.' } });
    const n = await this.prisma.adminUser.update({ where: { id }, data: { name: b.name, email: b.email, phone: b.phone }, select });
    await this.audit.log(u.actor, 'admins.update', 'AdminUser', id, `Updated administrator ${n.email}`, { before: { name: a.name, email: a.email, phone: a.phone }, after: { name: n.name, email: n.email, phone: n.phone } });
    return view(n);
  }

  @Put(':id/role') @RequirePermission('roles.update')
  async role(@Param('id') id: string, @Body() b: RoleDto, @CurrentUser() u: AuthUser) {
    const a = await this.target(id, u);
    const role = await this.assignable(b.roleId, u);
    if (a.role.key === SUPER_ADMIN_KEY && role.key !== SUPER_ADMIN_KEY) await this.assertNotLastSuperAdmin(a);
    const n = await this.prisma.adminUser.update({ where: { id }, data: { roleId: role.id }, select });
    await this.audit.log(u.actor, 'admins.role', 'AdminUser', id, `Changed role of ${a.email}: ${a.role.name} → ${role.name}`, { before: { role: a.role.key }, after: { role: role.key } });
    return view(n);
  }

  @Post(':id/disable') @HttpCode(200) @RequirePermission('roles.update')
  async disable(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    if (id === u.id) throw conflict('You cannot disable your own account.');
    const a = await this.target(id, u);
    await this.assertNotLastSuperAdmin(a);
    const n = await this.prisma.adminUser.update({ where: { id }, data: { status: 'DISABLED' }, select });
    await this.prisma.adminSession.updateMany({ where: { adminId: id, revokedAt: null }, data: { revokedAt: new Date() } });
    await this.audit.log(u.actor, 'admins.disable', 'AdminUser', id, `Disabled ${a.email}`, { before: { status: a.status }, after: { status: 'DISABLED' } });
    return view(n);
  }

  @Post(':id/enable') @HttpCode(200) @RequirePermission('roles.update')
  async enable(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const a = await this.target(id, u);
    const n = await this.prisma.adminUser.update({ where: { id }, data: { status: 'ACTIVE' }, select });
    await this.audit.log(u.actor, 'admins.enable', 'AdminUser', id, `Enabled ${a.email}`, { before: { status: a.status }, after: { status: 'ACTIVE' } });
    return view(n);
  }

  @Post(':id/reset-password') @HttpCode(200) @RequirePermission('roles.update')
  async reset(@Param('id') id: string, @Body() b: PasswordDto, @CurrentUser() u: AuthUser) {
    const a = await this.target(id, u);
    await this.prisma.adminUser.update({ where: { id }, data: { passwordHash: await hashPassword(b.password) } });
    await this.prisma.adminSession.updateMany({ where: { adminId: id, revokedAt: null }, data: { revokedAt: new Date() } });
    await this.audit.log(u.actor, 'admins.resetPassword', 'AdminUser', id, `Reset password of ${a.email}; sessions revoked`);
    return { ok: true };
  }
}
void ALL_PERMS;

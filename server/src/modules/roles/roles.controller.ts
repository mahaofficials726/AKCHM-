import { Body, Controller, Delete, Get, Param, Patch, Post, Put, Query } from '@nestjs/common';
import { Transform } from 'class-transformer';
import { ArrayMaxSize, IsArray, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { conflict, forbidden, invalid, notFound } from '../../common/errors';
import { ListQuery, listResult, pageArgs } from '../../common/list';
import { ACTIONS, ALL_PERMS, isPerm, MEANINGFUL, MODULES, SUPER_ADMIN_KEY } from '../../common/permissions';
import { PrismaService } from '../../common/prisma.service';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);
class CreateRoleDto {
  @Transform(trim) @IsString() @MinLength(2) @MaxLength(60) name: string;
  @IsOptional() @IsString() @MaxLength(300) description?: string;
  @IsOptional() @IsArray() @ArrayMaxSize(80) @IsString({ each: true }) permissions?: string[];
}
class UpdateRoleDto {
  @IsOptional() @Transform(trim) @IsString() @MinLength(2) @MaxLength(60) name?: string;
  @IsOptional() @IsString() @MaxLength(300) description?: string;
}
class MatrixDto { @IsArray() @ArrayMaxSize(80) @IsString({ each: true }) permissions: string[] }

/** Delegation rule: the caller may add or remove only codes they hold. */
export function assertDelegable(u: AuthUser, codes: string[]) {
  const notDelegable = codes.filter((c) => !u.perms.has(c));
  if (notDelegable.length) throw forbidden('You can only grant or remove permissions that you hold yourself.', { notDelegable });
}

@Controller()
export class RolesController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  private async view(id: string) {
    const r = await this.prisma.role.findUnique({ where: { id }, include: { permissions: true, _count: { select: { admins: true } } } });
    if (!r) throw notFound('Role');
    return {
      id: r.id, key: r.key, name: r.name, description: r.description, isSystem: r.isSystem, isProtected: r.key === SUPER_ADMIN_KEY,
      permissions: r.key === SUPER_ADMIN_KEY ? [...ALL_PERMS] : r.permissions.map((p) => p.permissionCode).sort(), adminCount: r._count.admins, createdAt: r.createdAt, updatedAt: r.updatedAt,
    };
  }

  private validCodes(codes: string[]) {
    const bad = codes.filter((c) => !isPerm(c));
    if (bad.length) throw invalid({ permissions: `Unknown permission code(s): ${bad.join(', ')}` });
    return [...new Set(codes)];
  }

  @Get('permissions') @RequirePermission('roles.read')
  catalogue() {
    return {
      actions: ACTIONS,
      modules: MODULES.map((m) => ({ key: m.key, label: m.label, permissions: ACTIONS.map((a) => ({ code: `${m.key}.${a.key}`, action: a.key, label: a.label, meaningful: (MEANINGFUL as string[]).includes(`${m.key}.${a.key}`) })) })),
    };
  }

  @Get('roles') @RequirePermission('roles.read')
  async list(@Query() q: ListQuery) {
    const { page, pageSize, skip, take } = pageArgs({ ...q, pageSize: q.pageSize ?? 100 });
    const where = q.q ? { name: { contains: q.q, mode: 'insensitive' as const } } : {};
    const [rows, total] = await Promise.all([this.prisma.role.findMany({ where, skip, take, orderBy: [{ isSystem: 'desc' }, { createdAt: 'asc' }], select: { id: true } }), this.prisma.role.count({ where })]);
    return listResult(await Promise.all(rows.map((r) => this.view(r.id))), total, page, pageSize);
  }

  @Get('roles/:id') @RequirePermission('roles.read')
  get(@Param('id') id: string) { return this.view(id); }

  @Post('roles') @RequirePermission('roles.create')
  async create(@Body() b: CreateRoleDto, @CurrentUser() u: AuthUser) {
    const codes = this.validCodes(b.permissions ?? []);
    assertDelegable(u, codes);
    let key = b.name.toUpperCase().replace(/[^A-Z0-9]+/g, '_').replace(/^_|_$/g, '').slice(0, 40) || 'ROLE';
    if (await this.prisma.role.findUnique({ where: { key } })) key = `${key}_${Date.now().toString(36).toUpperCase()}`;
    if (await this.prisma.role.findUnique({ where: { name: b.name } })) throw conflict('A role with this name already exists.', { fields: { name: 'Already used.' } });
    const r = await this.prisma.role.create({ data: { key, name: b.name, description: b.description, permissions: { create: codes.map((permissionCode) => ({ permissionCode })) } } });
    const v = await this.view(r.id);
    await this.audit.log(u.actor, 'roles.create', 'Role', r.id, `Created role ${r.name}`, { after: { name: v.name, permissions: v.permissions } });
    return v;
  }

  private async editable(id: string) {
    const r = await this.prisma.role.findUnique({ where: { id }, include: { permissions: true } });
    if (!r) throw notFound('Role');
    if (r.key === SUPER_ADMIN_KEY) throw forbidden('The Super Admin role is protected and cannot be changed.');
    return r;
  }

  @Patch('roles/:id') @RequirePermission('roles.update')
  async update(@Param('id') id: string, @Body() b: UpdateRoleDto, @CurrentUser() u: AuthUser) {
    const r = await this.editable(id);
    if (b.name && b.name !== r.name && (await this.prisma.role.findUnique({ where: { name: b.name } }))) throw conflict('A role with this name already exists.', { fields: { name: 'Already used.' } });
    await this.prisma.role.update({ where: { id }, data: { name: b.name, description: b.description } });
    await this.audit.log(u.actor, 'roles.update', 'Role', id, `Updated role ${b.name ?? r.name}`, { before: { name: r.name, description: r.description }, after: { name: b.name ?? r.name, description: b.description ?? r.description } });
    return this.view(id);
  }

  @Put('roles/:id/permissions') @RequirePermission('roles.update')
  async matrix(@Param('id') id: string, @Body() b: MatrixDto, @CurrentUser() u: AuthUser) {
    const r = await this.editable(id);
    const next = this.validCodes(b.permissions);
    const before = r.permissions.map((p) => p.permissionCode);
    const added = next.filter((c) => !before.includes(c));
    const removed = before.filter((c) => !next.includes(c));
    assertDelegable(u, [...added, ...removed]);
    await this.prisma.$transaction([
      this.prisma.rolePermission.deleteMany({ where: { roleId: id, permissionCode: { in: removed } } }),
      this.prisma.rolePermission.createMany({ data: added.map((permissionCode) => ({ roleId: id, permissionCode })), skipDuplicates: true }),
      this.prisma.role.update({ where: { id }, data: { updatedAt: new Date() } }),
    ]);
    await this.audit.log(u.actor, 'roles.permissions', 'Role', id, `Changed permissions of ${r.name}: +${added.length} −${removed.length}`, { before: { permissions: before.sort() }, after: { permissions: [...next].sort(), added, removed } });
    return this.view(id);
  }

  @Delete('roles/:id') @RequirePermission('roles.delete')
  async remove(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const r = await this.editable(id);
    if (r.isSystem) throw forbidden('Seeded system roles cannot be deleted.');
    const n = await this.prisma.adminUser.count({ where: { roleId: id } });
    if (n) throw conflict(`This role is assigned to ${n} administrator(s). Move them to another role first.`);
    await this.prisma.role.delete({ where: { id } });
    await this.audit.log(u.actor, 'roles.delete', 'Role', id, `Deleted role ${r.name}`, { before: { name: r.name, permissions: r.permissions.map((p) => p.permissionCode) } });
    return { ok: true };
  }
}

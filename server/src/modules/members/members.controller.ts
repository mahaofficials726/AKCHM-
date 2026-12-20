import { Body, Controller, Get, HttpCode, Param, Patch, Post, Query, Res } from '@nestjs/common';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import type { Response } from 'express';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { conflict, forbidden, notFound } from '../../common/errors';
import { listResult, pageArgs } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';
import { ExportService, flattenMember, Format, MEMBER_EXPORT_COLS } from '../../domain/export.service';
import { MemberFilterQuery, memberOrder, memberWhere, pickMemberFilters } from '../../domain/member-filter';
import { MemberInputDto } from '../../domain/member-input.dto';
import { MemberReadService } from '../../domain/member-read.service';
import { RegistrationService } from '../../domain/registration.service';
import { historyView } from '../approvals/approvals.controller';

class AuthorizedStatusDto { @IsIn(['ACTIVE', 'INACTIVE']) authorizedStatus: 'ACTIVE' | 'INACTIVE'; @IsOptional() @IsString() @MaxLength(500) reason?: string }
class ReasonOptDto { @IsOptional() @IsString() @MaxLength(500) reason?: string }
export class ExportQuery extends MemberFilterQuery { @IsIn(['csv', 'xlsx', 'pdf']) format: Format }

@Controller('members')
export class MembersController {
  constructor(private prisma: PrismaService, private read: MemberReadService, private reg: RegistrationService, private exp: ExportService, private audit: AuditService) {}

  @Get() @RequirePermission('members.read')
  async list(@Query() q: MemberFilterQuery, @CurrentUser() u: AuthUser) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const sens = u.perms.has('members.viewSensitive');
    const where = memberWhere(pickMemberFilters(q as never), sens, { status: 'APPROVED' });
    const { items, total } = await this.read.list(where, memberOrder(q.sort, q.dir, ['serialNo', 'asc']), skip, take, sens);
    return listResult(items, total, page, pageSize);
  }

  @Get('export') @RequirePermission('members.export')
  async export(@Query() q: ExportQuery, @CurrentUser() u: AuthUser, @Res() res: Response) {
    const sens = u.perms.has('members.viewSensitive');
    const include = q.includeSensitive === 'true';
    if (include && !sens) throw forbidden('Including Aadhaar numbers needs the "view sensitive fields" permission.', { required: ['members.viewSensitive'] });
    const where = memberWhere(pickMemberFilters(q as never), sens, { status: 'APPROVED' });
    const items = await this.read.many(where, memberOrder(q.sort, q.dir, ['serialNo', 'asc']), include);
    await this.audit.log(u.actor, 'members.export', 'Member', null, `Exported ${items.length} members as ${q.format}${include ? ' (with Aadhaar)' : ''}`, { after: { filters: pickMemberFilters(q as never) } });
    await this.exp.send(res, q.format, 'members', 'Members', `${items.length} records · exported by ${u.name}`, MEMBER_EXPORT_COLS, items.map((m) => flattenMember(m, include)));
  }

  @Get(':id') @RequirePermission('members.read')
  async detail(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const m = await this.read.one(id, u.perms.has('members.viewSensitive'), { status: { not: 'DRAFT' } });
    const fam = await this.prisma.member.findMany({
      where: { familyId: m.family.id }, orderBy: { serialNo: 'asc' },
      select: { id: true, fullName: true, memberCode: true, isHead: true, status: true, mobile: true, relationship: { select: { label: true } } },
    });
    return { ...m, family: { ...m.family, members: fam.map((f) => ({ ...f, relationship: f.relationship?.label ?? null })) } };
  }

  @Patch(':id') @RequirePermission('members.update')
  async update(@Param('id') id: string, @Body() body: MemberInputDto, @CurrentUser() u: AuthUser) {
    const r = await this.prisma.$transaction((tx) => this.reg.applyEdit(tx, id, body, u.actor), { timeout: 20000 });
    if (r.changed) await this.audit.log(u.actor, 'members.update', 'Member', id, `Edited ${r.changed} field(s)`, { after: { fields: r.changes?.map((c) => c.field) } });
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }

  @Patch(':id/authorized-status') @RequirePermission('members.update')
  async authorized(@Param('id') id: string, @Body() b: AuthorizedStatusDto, @CurrentUser() u: AuthUser) {
    const m = await this.prisma.member.findUnique({ where: { id } });
    if (!m) throw notFound('Member');
    if (m.status !== 'APPROVED') throw conflict('Only approved members have an authorized status.');
    if (m.authorizedStatus !== b.authorizedStatus) {
      await this.prisma.$transaction([
        this.prisma.member.update({ where: { id }, data: { authorizedStatus: b.authorizedStatus } }),
        this.prisma.memberHistory.create({ data: { memberId: id, action: 'AUTHORIZED_STATUS', field: 'authorizedStatus', oldValue: m.authorizedStatus, newValue: b.authorizedStatus, reason: b.reason, actorId: u.id, actorName: u.name } }),
      ]);
      await this.audit.log(u.actor, 'members.authorizedStatus', 'Member', id, `${m.memberCode}: ${m.authorizedStatus} → ${b.authorizedStatus}`, { before: { authorizedStatus: m.authorizedStatus }, after: { authorizedStatus: b.authorizedStatus } });
    }
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }

  @Post(':id/archive') @HttpCode(200) @RequirePermission('members.archive')
  archive(@Param('id') id: string, @Body() b: ReasonOptDto, @CurrentUser() u: AuthUser) { return this.setArchived(id, true, b.reason, u); }

  @Post(':id/unarchive') @HttpCode(200) @RequirePermission('members.archive')
  unarchive(@Param('id') id: string, @Body() b: ReasonOptDto, @CurrentUser() u: AuthUser) { return this.setArchived(id, false, b.reason, u); }

  private async setArchived(id: string, on: boolean, reason: string | undefined, u: AuthUser) {
    const m = await this.prisma.member.findUnique({ where: { id } });
    if (!m) throw notFound('Member');
    if (on === !!m.archivedAt) throw conflict(on ? 'This member is already archived.' : 'This member is not archived.');
    await this.prisma.$transaction([
      this.prisma.member.update({ where: { id }, data: { archivedAt: on ? new Date() : null, archiveReason: on ? reason ?? null : null } }),
      this.prisma.memberHistory.create({ data: { memberId: id, action: on ? 'ARCHIVED' : 'UNARCHIVED', reason, actorId: u.id, actorName: u.name } }),
    ]);
    await this.audit.log(u.actor, on ? 'members.archive' : 'members.unarchive', 'Member', id, `${on ? 'Archived' : 'Unarchived'} ${m.memberCode ?? m.applicationNo}`);
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }

  @Get(':id/history') @RequirePermission('members.read')
  async history(@Param('id') id: string) {
    if (!(await this.prisma.member.findUnique({ where: { id }, select: { id: true } }))) throw notFound('Member');
    const [h, a] = await Promise.all([
      this.prisma.memberHistory.findMany({ where: { memberId: id } }),
      this.prisma.approvalHistory.findMany({ where: { memberId: id } }),
    ]);
    const rows = [
      ...h.map((x) => ({ id: x.id, kind: 'record', action: x.action, field: x.field, oldValue: x.oldValue, newValue: x.newValue, reason: x.reason, actor: { id: x.actorId, name: x.actorName }, createdAt: x.createdAt })),
      ...a.map((x) => { const v = historyView(x); return { id: v.id, kind: 'approval', action: v.action, field: 'status', oldValue: v.fromStatus, newValue: v.toStatus, reason: v.reason, actor: v.reviewer, createdAt: v.createdAt }; }),
    ];
    return rows.sort((x, y) => y.createdAt.getTime() - x.createdAt.getTime());
  }

  @Get(':id/print') @RequirePermission('members.read')
  async print(@Param('id') id: string, @Query('includeSensitive') inc: string | undefined, @CurrentUser() u: AuthUser, @Res() res: Response) {
    const include = inc === 'true' && u.perms.has('members.viewSensitive');
    const m = await this.read.one(id, include);
    const org = await this.prisma.organizationSettings.findUnique({ where: { id: 'default' } });
    const buf = await this.exp.memberPdf(m, include, org ?? undefined);
    await this.audit.log(u.actor, 'members.print', 'Member', id, `Printed profile ${m.memberCode ?? m.applicationNo}`);
    this.exp.sendBuffer(res, buf, 'application/pdf', `member-${m.memberCode ?? m.applicationNo}.pdf`, true);
  }
}

import { Body, Controller, Delete, Get, HttpCode, Param, Post, Put, Query } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Type } from 'class-transformer';
import { ArrayMaxSize, IsArray, IsBoolean, IsObject, IsOptional, IsString, MaxLength, ValidateNested } from 'class-validator';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { forbidden, invalid, notFound } from '../../common/errors';
import { ListQuery, listResult, pageArgs } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';
import { MemberFilterQuery, memberOrder, memberWhere, pickMemberFilters } from '../../domain/member-filter';
import { MemberInputDto } from '../../domain/member-input.dto';
import { MemberReadService } from '../../domain/member-read.service';
import { RegistrationService } from '../../domain/registration.service';
import { validationPipe } from '../../common/validation';

class AddMembersDto {
  @IsArray() @ArrayMaxSize(30) @ValidateNested({ each: true }) @Type(() => MemberInputDto) members: MemberInputDto[];
  @IsOptional() @IsBoolean() directApproval?: boolean;
  @IsOptional() @IsString() draftId?: string;
}
class RegisterDto extends AddMembersDto { @IsOptional() @IsString() familyId?: string | null }
class DraftDto {
  @IsOptional() @IsString() @MaxLength(200) title?: string;
  @IsOptional() @IsString() familyId?: string | null;
  @IsOptional() @IsArray() @ArrayMaxSize(30) @IsObject({ each: true }) members?: Record<string, unknown>[];
}
class SubmitDraftDto { @IsOptional() @IsBoolean() directApproval?: boolean }

@Controller()
export class RegistrationsController {
  constructor(private prisma: PrismaService, private reg: RegistrationService, private read: MemberReadService) {}

  private async created(r: { family: { id: string; familyCode: string | null; familySerial: number | null }; memberIds: string[]; directlyApproved: boolean }, u: AuthUser) {
    const members = await this.read.many({ id: { in: r.memberIds } }, [{ serialNo: 'asc' }], u.perms.has('members.viewSensitive'));
    return { family: r.family, members, directlyApproved: r.directlyApproved };
  }

  private submitter(u: AuthUser) {
    return { actor: u.actor, adminId: u.id, canDirectApprove: u.perms.has('registrations.directApproval'), channel: 'ADMIN' as const };
  }

  @Post('registrations') @RequirePermission('registrations.create')
  async create(@Body() b: RegisterDto, @CurrentUser() u: AuthUser) {
    return this.created(await this.reg.register(b, this.submitter(u)), u);
  }

  @Post('registrations/families/:familyId/members') @RequirePermission('registrations.create')
  async addToFamily(@Param('familyId') familyId: string, @Body() b: AddMembersDto, @CurrentUser() u: AuthUser) {
    return this.created(await this.reg.register({ ...b, familyId }, this.submitter(u)), u);
  }

  @Get('registrations') @RequirePermission('registrations.read')
  async history(@Query() q: MemberFilterQuery, @CurrentUser() u: AuthUser) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where = memberWhere(pickMemberFilters(q as never), u.perms.has('members.viewSensitive'), { status: 'PENDING,APPROVED,REJECTED,CORRECTION_REQUESTED' });
    const { items, total } = await this.read.list(where, memberOrder(q.sort, q.dir, ['submittedAt', 'desc']), skip, take, false);
    return listResult(items, total, page, pageSize);
  }

  @Get('registrations/families/search') @RequirePermission('registrations.read')
  async familySearch(@Query() q: ListQuery) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const s = q.q?.trim();
    const where: Prisma.FamilyWhereInput = s ? {
      OR: [
        { familyCode: { contains: s, mode: 'insensitive' } },
        { members: { some: { OR: [{ fullName: { contains: s, mode: 'insensitive' } }, { mobile: { contains: s } }, { memberCode: { contains: s, mode: 'insensitive' } }, { applicationNo: { contains: s, mode: 'insensitive' } }] } } },
      ],
    } : {};
    const [rows, total] = await Promise.all([
      this.prisma.family.findMany({
        where: { ...where, status: { not: 'REJECTED' } }, skip, take, orderBy: [{ familySerial: 'asc' }, { createdAt: 'desc' }],
        include: { district: true, taluk: true, gramPanchayat: true, village: true, members: { where: { status: { not: 'REJECTED' } }, select: { fullName: true, isHead: true } } },
      }),
      this.prisma.family.count({ where: { ...where, status: { not: 'REJECTED' } } }),
    ]);
    return listResult(rows.map((f) => ({
      id: f.id, familyCode: f.familyCode, familySerial: f.familySerial, headName: f.members.find((m) => m.isHead)?.fullName ?? null, memberCount: f.members.length,
      district: f.district.name, taluk: f.taluk.name, gramPanchayat: f.gramPanchayat?.name ?? null, village: f.village?.name ?? null, status: f.status,
    })), total, page, pageSize);
  }

  // ───── drafts ─────
  private draftView(d: { id: string; title: string | null; familyId: string | null; payload: Prisma.JsonValue; createdById: string; createdAt: Date; updatedAt: Date }, names?: Map<string, string>) {
    const p = (d.payload ?? {}) as { members?: unknown[] };
    return { id: d.id, title: d.title, familyId: d.familyId, memberCount: p.members?.length ?? 0, payload: d.payload, createdBy: { id: d.createdById, name: names?.get(d.createdById) ?? null }, createdAt: d.createdAt, updatedAt: d.updatedAt };
  }

  private async loadDraft(id: string, u: AuthUser) {
    const d = await this.prisma.registrationDraft.findUnique({ where: { id } });
    if (!d || (d.createdById !== u.id && !u.perms.has('registrations.update'))) throw notFound('Draft');
    return d;
  }

  @Get('registrations/drafts') @RequirePermission('registrations.read')
  async drafts(@Query() q: ListQuery, @CurrentUser() u: AuthUser) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where: Prisma.RegistrationDraftWhereInput = {
      ...(u.perms.has('registrations.update') ? {} : { createdById: u.id }),
      ...(q.q ? { title: { contains: q.q, mode: 'insensitive' } } : {}),
    };
    const [rows, total] = await Promise.all([this.prisma.registrationDraft.findMany({ where, skip, take, orderBy: { updatedAt: 'desc' } }), this.prisma.registrationDraft.count({ where })]);
    const names = new Map((await this.prisma.adminUser.findMany({ where: { id: { in: rows.map((r) => r.createdById) } }, select: { id: true, name: true } })).map((a) => [a.id, a.name]));
    return listResult(rows.map((r) => this.draftView(r, names)), total, page, pageSize);
  }

  @Post('registrations/drafts') @RequirePermission('registrations.create')
  async createDraft(@Body() b: DraftDto, @CurrentUser() u: AuthUser) {
    const d = await this.prisma.registrationDraft.create({ data: { title: b.title ?? null, familyId: b.familyId ?? null, payload: { familyId: b.familyId ?? null, members: (b.members ?? []) as Prisma.InputJsonValue[] }, createdById: u.id } });
    return this.draftView(d, new Map([[u.id, u.name]]));
  }

  @Get('registrations/drafts/:id') @RequirePermission('registrations.read')
  async getDraft(@Param('id') id: string, @CurrentUser() u: AuthUser) { return this.draftView(await this.loadDraft(id, u)); }

  @Put('registrations/drafts/:id') @RequirePermission('registrations.create')
  async updateDraft(@Param('id') id: string, @Body() b: DraftDto, @CurrentUser() u: AuthUser) {
    await this.loadDraft(id, u);
    const d = await this.prisma.registrationDraft.update({ where: { id }, data: { title: b.title ?? null, familyId: b.familyId ?? null, payload: { familyId: b.familyId ?? null, members: (b.members ?? []) as Prisma.InputJsonValue[] } } });
    return this.draftView(d);
  }

  @Delete('registrations/drafts/:id') @RequirePermission('registrations.create')
  async deleteDraft(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const d = await this.loadDraft(id, u);
    if (d.createdById !== u.id && !u.perms.has('registrations.delete')) throw forbidden(undefined, { required: ['registrations.delete'] });
    await this.prisma.registrationDraft.delete({ where: { id } });
    return { ok: true };
  }

  @Post('registrations/drafts/:id/submit') @HttpCode(201) @RequirePermission('registrations.create')
  async submitDraft(@Param('id') id: string, @Body() b: SubmitDraftDto, @CurrentUser() u: AuthUser) {
    const d = await this.loadDraft(id, u);
    const p = (d.payload ?? {}) as { familyId?: string | null; members?: unknown[] };
    // Drafts are stored loosely; validate them exactly like a fresh registration now.
    let dto: RegisterDto;
    try {
      dto = await validationPipe.transform({ familyId: p.familyId ?? d.familyId ?? undefined, members: p.members ?? [], directApproval: b.directApproval, draftId: d.id }, { type: 'body', metatype: RegisterDto });
    } catch (e) { throw e; }
    if (!dto.members.length) throw invalid({ members: 'Add at least one person.' });
    return this.created(await this.reg.register(dto, this.submitter(u)), u);
  }

  @Post('registrations/:memberId/resubmit') @HttpCode(200) @RequirePermission('registrations.update')
  async resubmit(@Param('memberId') id: string, @Body() b: MemberInputDto, @CurrentUser() u: AuthUser) {
    await this.reg.resubmit(id, b, u.actor);
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }
}

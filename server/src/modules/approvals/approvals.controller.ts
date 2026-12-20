import { Body, Controller, Get, HttpCode, Param, Post, Query } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsIn, IsOptional, IsString, Matches, MaxLength } from 'class-validator';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { notFound } from '../../common/errors';
import { ListQuery, listResult, pageArgs, parseYmd } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';
import { MemberReadService } from '../../domain/member-read.service';
import { MemberFilterQuery, memberOrder, memberWhere, pickMemberFilters } from '../../domain/member-filter';
import { ReviewService } from '../../domain/review.service';

class NoteDto { @IsOptional() @IsString() @MaxLength(1000) note?: string }
class ReasonDto { @IsString({ message: 'Give a reason.' }) @MaxLength(1000) reason: string }
class HistoryQuery extends ListQuery {
  @IsOptional() @IsIn(['SUBMITTED', 'RESUBMITTED', 'APPROVED', 'DIRECT_APPROVED', 'REJECTED', 'CORRECTION_REQUESTED']) action?: string;
  @IsOptional() @IsString() reviewerId?: string;
  @IsOptional() @Matches(/^\d{4}-\d{2}-\d{2}$/) from?: string;
  @IsOptional() @Matches(/^\d{4}-\d{2}-\d{2}$/) to?: string;
}
void Type;

export const historyView = (h: { id: string; action: string; fromStatus: string | null; toStatus: string | null; reason: string | null; reviewerId: string | null; reviewerName: string; createdAt: Date }) => ({
  id: h.id, action: h.action, fromStatus: h.fromStatus, toStatus: h.toStatus, reason: h.reason, reviewer: { id: h.reviewerId, name: h.reviewerName }, createdAt: h.createdAt,
});

@Controller('approvals')
export class ApprovalsController {
  constructor(private prisma: PrismaService, private read: MemberReadService, private review: ReviewService) {}

  @Get() @RequirePermission('approvals.read')
  async queue(@Query() q: MemberFilterQuery, @CurrentUser() u: AuthUser) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where = memberWhere(pickMemberFilters(q as never), u.perms.has('members.viewSensitive'), { status: 'PENDING' });
    const { items, total } = await this.read.list(where, memberOrder(q.sort, q.dir, ['submittedAt', 'asc']), skip, take, false);
    return listResult(items, total, page, pageSize);
  }

  @Get('history') @RequirePermission('approvals.read')
  async allHistory(@Query() q: HistoryQuery) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where: Prisma.ApprovalHistoryWhereInput = {
      ...(q.action ? { action: q.action as never } : {}),
      ...(q.reviewerId ? { reviewerId: q.reviewerId } : {}),
      ...(q.from || q.to ? { createdAt: { ...(q.from ? { gte: parseYmd(q.from) } : {}), ...(q.to ? { lt: new Date(parseYmd(q.to).getTime() + 86400000) } : {}) } } : {}),
      ...(q.q ? { member: { OR: [{ fullName: { contains: q.q, mode: 'insensitive' } }, { applicationNo: { contains: q.q, mode: 'insensitive' } }, { memberCode: { contains: q.q, mode: 'insensitive' } }] } } : {}),
    };
    const [rows, total] = await Promise.all([
      this.prisma.approvalHistory.findMany({ where, orderBy: { createdAt: q.dir ?? 'desc' }, skip, take, include: { member: { select: { id: true, fullName: true, applicationNo: true, memberCode: true, serialNo: true } } } }),
      this.prisma.approvalHistory.count({ where }),
    ]);
    return listResult(rows.map((h) => ({ ...historyView(h), member: h.member })), total, page, pageSize);
  }

  @Get(':id') @RequirePermission('approvals.read')
  async detail(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const m = await this.read.one(id, u.perms.has('members.viewSensitive'), { status: { not: 'DRAFT' } });
    const [history, siblings] = await Promise.all([
      this.prisma.approvalHistory.findMany({ where: { memberId: id }, orderBy: { createdAt: 'asc' } }),
      this.prisma.member.findMany({ where: { familyId: m.family.id, id: { not: id } }, orderBy: { serialNo: 'asc' }, select: { id: true, fullName: true, memberCode: true, status: true, isHead: true, relationship: { select: { label: true } } } }),
    ]);
    const raw = await this.prisma.member.findUniqueOrThrow({ where: { id }, select: { aadhaarHash: true, fullName: true, dateOfBirth: true, mobile: true, familyId: true } });
    const duplicates: { code: string; message: string; refs: string[] }[] = [];
    const sameNameDob = await this.prisma.member.findMany({ where: { id: { not: id }, dateOfBirth: raw.dateOfBirth, fullName: { equals: raw.fullName, mode: 'insensitive' }, status: { not: 'REJECTED' } }, select: { applicationNo: true, memberCode: true } });
    if (sameNameDob.length) duplicates.push({ code: 'POSSIBLE_DUPLICATE', message: 'Another member has the same name and date of birth.', refs: sameNameDob.map((x) => x.memberCode ?? x.applicationNo) });
    if (raw.mobile) {
      const sameMobile = await this.prisma.member.findMany({ where: { id: { not: id }, mobile: raw.mobile, familyId: { not: raw.familyId }, status: { not: 'REJECTED' } }, select: { applicationNo: true, memberCode: true } });
      if (sameMobile.length) duplicates.push({ code: 'MOBILE_IN_OTHER_FAMILY', message: 'This mobile number is also recorded in another family.', refs: sameMobile.map((x) => x.memberCode ?? x.applicationNo) });
    }
    return {
      ...m,
      history: history.map(historyView),
      familyMembers: siblings.map((s) => ({ id: s.id, fullName: s.fullName, memberCode: s.memberCode, status: s.status, isHead: s.isHead, relationship: s.relationship?.label ?? null })),
      duplicates,
    };
  }

  @Get(':id/history') @RequirePermission('approvals.read')
  async history(@Param('id') id: string) {
    if (!(await this.prisma.member.findUnique({ where: { id }, select: { id: true } }))) throw notFound('Application');
    return (await this.prisma.approvalHistory.findMany({ where: { memberId: id }, orderBy: { createdAt: 'asc' } })).map(historyView);
  }

  @Post(':id/approve') @HttpCode(200) @RequirePermission('approvals.approve')
  async approve(@Param('id') id: string, @Body() b: NoteDto, @CurrentUser() u: AuthUser) {
    await this.review.approve(id, u.actor, b.note);
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }

  @Post(':id/reject') @HttpCode(200) @RequirePermission('approvals.reject')
  async reject(@Param('id') id: string, @Body() b: ReasonDto, @CurrentUser() u: AuthUser) {
    await this.review.reject(id, u.actor, b.reason);
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }

  @Post(':id/return') @HttpCode(200) @RequirePermission('approvals.update')
  async returnForCorrection(@Param('id') id: string, @Body() b: ReasonDto, @CurrentUser() u: AuthUser) {
    await this.review.returnForCorrection(id, u.actor, b.reason);
    return this.read.one(id, u.perms.has('members.viewSensitive'));
  }
}

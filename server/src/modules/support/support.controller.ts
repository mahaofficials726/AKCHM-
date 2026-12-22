import { Body, Controller, Get, Param, Patch, Query } from '@nestjs/common';
import { Prisma, SupportStatus } from '@prisma/client';
import { Transform } from 'class-transformer';
import { IsEnum, IsOptional, IsString, MaxLength, ValidateIf } from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { notFound } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';

/**
 * Help & Support requests raised from the member app (`POST /me/support`).
 * Administrators read them here, change their status and write a reply that
 * the person sees under Help & Support in the app.
 */

const trimNull = ({ value }: { value: unknown }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim()) : value);

class SupportPatchDto {
  @IsOptional() @IsEnum(SupportStatus, { message: 'Choose a valid status.' }) status?: SupportStatus;
  @IsOptional() @Transform(trimNull) @ValidateIf((_, v) => v !== null) @IsString() @MaxLength(4000) adminReply?: string | null;
}

const include = { account: { select: { id: true, displayName: true, mobile: true, email: true } } } satisfies Prisma.SupportTicketInclude;
type Row = Prisma.SupportTicketGetPayload<{ include: typeof include }>;

const view = (t: Row) => ({
  id: t.id, ticketNo: t.ticketNo, category: t.category, subject: t.subject, message: t.message, status: t.status,
  adminReply: t.adminReply, repliedAt: t.repliedAt, createdAt: t.createdAt, updatedAt: t.updatedAt,
  account: { id: t.account.id, name: t.account.displayName, mobile: t.account.mobile, email: t.account.email },
});

@Controller('support')
export class SupportController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  @Get() @RequirePermission('settings.read')
  async list(@Query('status') status?: string, @Query('q') q?: string, @Query('page') page?: string, @Query('pageSize') pageSize?: string) {
    const size = Math.min(Math.max(Number(pageSize) || 25, 1), 100);
    const p = Math.max(Number(page) || 1, 1);
    const term = q?.trim();
    const where: Prisma.SupportTicketWhereInput = {
      ...(status && (Object.values(SupportStatus) as string[]).includes(status) ? { status: status as SupportStatus } : {}),
      ...(term
        ? {
          OR: [
            { ticketNo: { contains: term, mode: 'insensitive' } },
            { subject: { contains: term, mode: 'insensitive' } },
            { message: { contains: term, mode: 'insensitive' } },
            { account: { displayName: { contains: term, mode: 'insensitive' } } },
            { account: { mobile: { contains: term } } },
          ],
        }
        : {}),
    };
    const [rows, total, open] = await Promise.all([
      this.prisma.supportTicket.findMany({ where, include, orderBy: { createdAt: 'desc' }, skip: (p - 1) * size, take: size }),
      this.prisma.supportTicket.count({ where }),
      this.prisma.supportTicket.count({ where: { status: { in: ['OPEN', 'IN_PROGRESS'] } } }),
    ]);
    return { items: rows.map(view), page: p, pageSize: size, total, open };
  }

  @Get(':id') @RequirePermission('settings.read')
  async one(@Param('id') id: string) {
    const t = await this.prisma.supportTicket.findUnique({ where: { id }, include });
    if (!t) throw notFound('Support request');
    return view(t);
  }

  @Patch(':id') @RequirePermission('settings.update')
  async update(@Param('id') id: string, @Body() b: SupportPatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.supportTicket.findUnique({ where: { id } });
    if (!before) throw notFound('Support request');
    const replyChanged = b.adminReply !== undefined && b.adminReply !== before.adminReply;
    const t = await this.prisma.supportTicket.update({
      where: { id },
      data: {
        status: b.status,
        ...(replyChanged ? { adminReply: b.adminReply, repliedAt: b.adminReply ? new Date() : null, repliedById: b.adminReply ? u.id : null } : {}),
      },
      include,
    });
    await this.audit.log(u.actor, 'support.update', 'SupportTicket', id, `Updated support request ${t.ticketNo}`, {
      before: { status: before.status, adminReply: before.adminReply }, after: { status: t.status, adminReply: t.adminReply },
    });
    return view(t);
  }
}

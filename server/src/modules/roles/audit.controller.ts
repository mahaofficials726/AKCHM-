import { Controller, Get, Query } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { IsOptional, IsString, Matches } from 'class-validator';
import { RequirePermission } from '../../common/auth';
import { ListQuery, listResult, pageArgs, parseYmd } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';

class AuditQuery extends ListQuery {
  @IsOptional() @IsString() action?: string;
  @IsOptional() @IsString() entityType?: string;
  @IsOptional() @IsString() entityId?: string;
  @IsOptional() @IsString() actorId?: string;
  @IsOptional() @Matches(/^\d{4}-\d{2}-\d{2}$/) from?: string;
  @IsOptional() @Matches(/^\d{4}-\d{2}-\d{2}$/) to?: string;
}

@Controller('audit-logs')
export class AuditLogsController {
  constructor(private prisma: PrismaService) {}

  @Get() @RequirePermission('roles.read')
  async list(@Query() q: AuditQuery) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where: Prisma.AuditLogWhereInput = {
      ...(q.action ? { action: { startsWith: q.action } } : {}), ...(q.entityType ? { entityType: q.entityType } : {}),
      ...(q.entityId ? { entityId: q.entityId } : {}), ...(q.actorId ? { actorId: q.actorId } : {}),
      ...(q.from || q.to ? { createdAt: { ...(q.from ? { gte: parseYmd(q.from) } : {}), ...(q.to ? { lt: new Date(parseYmd(q.to).getTime() + 86400000) } : {}) } } : {}),
      ...(q.q ? { OR: [{ summary: { contains: q.q, mode: 'insensitive' } }, { actorName: { contains: q.q, mode: 'insensitive' } }] } : {}),
    };
    const [items, total] = await Promise.all([this.prisma.auditLog.findMany({ where, skip, take, orderBy: { createdAt: q.dir ?? 'desc' } }), this.prisma.auditLog.count({ where })]);
    return listResult(items, total, page, pageSize);
  }
}

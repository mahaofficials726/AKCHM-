import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { notFound } from '../common/errors';
import { PrismaService } from '../common/prisma.service';
import { adminNames, memberInclude, memberView, type MemberView } from './member-view';

@Injectable()
export class MemberReadService {
  constructor(private prisma: PrismaService) {}

  async list(where: Prisma.MemberWhereInput, orderBy: Prisma.MemberOrderByWithRelationInput[], skip: number, take: number, showSensitive: boolean) {
    const [rows, total] = await Promise.all([
      this.prisma.member.findMany({ where, orderBy, skip, take, include: memberInclude }),
      this.prisma.member.count({ where }),
    ]);
    const admins = await adminNames(this.prisma, rows);
    return { items: rows.map((r) => memberView(r, { showSensitive, admins })), total };
  }

  async many(where: Prisma.MemberWhereInput, orderBy: Prisma.MemberOrderByWithRelationInput[], showSensitive: boolean, take = 50000): Promise<MemberView[]> {
    const rows = await this.prisma.member.findMany({ where, orderBy, take, include: memberInclude });
    const admins = await adminNames(this.prisma, rows);
    return rows.map((r) => memberView(r, { showSensitive, admins }));
  }

  async one(id: string, showSensitive: boolean, where: Prisma.MemberWhereInput = {}) {
    const r = await this.prisma.member.findFirst({ where: { id, ...where }, include: memberInclude });
    if (!r) throw notFound('Member');
    const admins = await adminNames(this.prisma, [r]);
    return memberView(r, { showSensitive, admins });
  }
}

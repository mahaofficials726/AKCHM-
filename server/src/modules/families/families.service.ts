import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../common/prisma.service';
import { MemberFilters, memberWhere, pickMemberFilters } from '../../domain/member-filter';

export const familyInclude = {
  district: { select: { id: true, name: true, code: true } }, taluk: { select: { id: true, name: true, code: true } },
  gramPanchayat: { select: { id: true, name: true } }, village: { select: { id: true, name: true } },
  members: { where: { status: { not: 'REJECTED' as const } }, orderBy: { serialNo: 'asc' as const }, select: { id: true, fullName: true, memberCode: true, mobile: true, isHead: true, status: true } },
} satisfies Prisma.FamilyInclude;
export type FamilyRow = Prisma.FamilyGetPayload<{ include: typeof familyInclude }>;

export function familyView(f: FamilyRow) {
  const head = f.members.find((m) => m.isHead);
  return {
    id: f.id, familyCode: f.familyCode, familySerial: f.familySerial,
    head: head ? { id: head.id, fullName: head.fullName, memberCode: head.memberCode, mobile: head.mobile } : null,
    memberCount: f.members.length, approvedCount: f.members.filter((m) => m.status === 'APPROVED').length,
    district: f.district, taluk: f.taluk, gramPanchayat: f.gramPanchayat, village: f.village,
    status: f.status, isTestData: f.isTestData, createdAt: f.createdAt,
  };
}
export type FamilyView = ReturnType<typeof familyView>;

export interface FamilyFilters extends MemberFilters {
  familySerial?: number; familyStatus?: string; memberCountMin?: number; memberCountMax?: number;
}

const FAMILY_LOC = ['districtId', 'talukId', 'gramPanchayatId', 'villageId'] as const;

@Injectable()
export class FamiliesService {
  constructor(private prisma: PrismaService) {}

  async where(f: FamilyFilters & { q?: string; status?: string }, canSensitive: boolean): Promise<Prisma.FamilyWhereInput> {
    const and: Prisma.FamilyWhereInput[] = [];
    const mf = pickMemberFilters(f as Record<string, unknown>);
    for (const k of FAMILY_LOC) { if (mf[k]) and.push({ [k]: mf[k] }); delete mf[k]; }
    // `status` on families means the family status; member status filter is `memberStatus`.
    const famStatus = f.familyStatus ?? (f.status && ['PENDING', 'APPROVED', 'REJECTED'].includes(f.status) ? f.status : undefined);
    delete mf.status;
    if (famStatus) and.push({ status: famStatus as never });
    const memberStatus = (f as Record<string, unknown>).memberStatus as string | undefined;
    if (mf.q) {
      const q = mf.q.trim();
      delete mf.q;
      const or: Prisma.FamilyWhereInput[] = [
        { familyCode: { contains: q, mode: 'insensitive' } },
        { members: { some: memberWhere({ q, archived: 'include' }, canSensitive) } },
      ];
      if (/^\d{1,4}$/.test(q)) or.push({ familySerial: Number(q) });
      and.push({ OR: or });
    }
    if (mf.familyCode) { and.push({ familyCode: { contains: mf.familyCode, mode: 'insensitive' } }); delete mf.familyCode; }
    if (f.familySerial !== undefined) and.push({ familySerial: Number(f.familySerial) });
    const hasMemberFilter = Object.keys(mf).some((k) => k !== 'archived') || !!memberStatus;
    if (hasMemberFilter) and.push({ members: { some: memberWhere({ ...mf, status: memberStatus ?? 'ALL' }, canSensitive) } });
    if (f.memberCountMin !== undefined || f.memberCountMax !== undefined) {
      const groups = await this.prisma.member.groupBy({ by: ['familyId'], where: { status: { not: 'REJECTED' } }, _count: { _all: true } });
      const ids = groups.filter((g) => (f.memberCountMin === undefined || g._count._all >= Number(f.memberCountMin)) && (f.memberCountMax === undefined || g._count._all <= Number(f.memberCountMax))).map((g) => g.familyId);
      and.push({ id: { in: ids } });
    }
    return and.length ? { AND: and } : {};
  }

  order(sort?: string, dir?: 'asc' | 'desc'): Prisma.FamilyOrderByWithRelationInput[] {
    const d = dir ?? 'asc';
    switch (sort) {
      case 'familyCode': return [{ familyCode: { sort: d, nulls: 'last' } }];
      case 'createdAt': return [{ createdAt: d }];
      case 'memberCount': return [{ members: { _count: d } }];
      default: return [{ familySerial: { sort: d, nulls: 'last' } }, { createdAt: 'asc' }];
    }
  }
}

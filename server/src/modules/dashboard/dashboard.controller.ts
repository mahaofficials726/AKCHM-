import { Controller, Get, Query } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { RequirePermission } from '../../common/auth';
import { ageOn } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';

const BANDS: [string, number, number][] = [['0-17', 0, 17], ['18-25', 18, 25], ['26-35', 26, 35], ['36-45', 36, 45], ['46-60', 46, 60], ['61+', 61, 200]];

@Controller('dashboard')
export class DashboardController {
  constructor(private prisma: PrismaService) {}

  @Get('summary') @RequirePermission('dashboard.read')
  async summary(@Query('districtId') districtId?: string, @Query('talukId') talukId?: string, @Query('scope') scope?: string) {
    const loc: Prisma.MemberWhereInput = { archivedAt: null, status: { not: 'DRAFT' }, ...(districtId ? { presentDistrictId: districtId } : {}), ...(talukId ? { presentTalukId: talukId } : {}) };
    const dist: Prisma.MemberWhereInput = scope === 'all' ? loc : { ...loc, status: 'APPROVED' };
    const famWhere: Prisma.FamilyWhereInput = { ...(districtId ? { districtId } : {}), ...(talukId ? { talukId } : {}), members: { some: { archivedAt: null } } };

    const [byStatus, totalFamilies, approvedFamilies, g, c, e, o, d, t, dobs, recent] = await Promise.all([
      this.prisma.member.groupBy({ by: ['status'], where: loc, _count: { _all: true } }),
      this.prisma.family.count({ where: famWhere }),
      this.prisma.family.count({ where: { ...famWhere, status: 'APPROVED' } }),
      this.prisma.member.groupBy({ by: ['genderId'], where: dist, _count: { _all: true } }),
      this.prisma.member.groupBy({ by: ['casteId'], where: dist, _count: { _all: true } }),
      this.prisma.member.groupBy({ by: ['educationId'], where: dist, _count: { _all: true } }),
      this.prisma.member.groupBy({ by: ['occupationId'], where: dist, _count: { _all: true } }),
      this.prisma.member.groupBy({ by: ['presentDistrictId'], where: dist, _count: { _all: true } }),
      this.prisma.member.groupBy({ by: ['presentTalukId'], where: dist, _count: { _all: true } }),
      this.prisma.member.findMany({ where: dist, select: { dateOfBirth: true } }),
      this.prisma.member.findMany({
        where: loc, orderBy: { submittedAt: 'desc' }, take: 10,
        select: { id: true, serialNo: true, applicationNo: true, memberCode: true, fullName: true, status: true, channel: true, submittedAt: true, family: { select: { familyCode: true } }, presentDistrict: { select: { name: true } }, presentTaluk: { select: { name: true } } },
      }),
    ]);
    const count = (s: string) => byStatus.find((x) => x.status === s)?._count._all ?? 0;
    const opts = new Map((await this.prisma.masterOption.findMany()).map((x) => [x.id, x]));
    const optList = (rows: { _count: { _all: number } }[], key: string, cat: string) => {
      const counts = new Map(rows.map((r) => [(r as unknown as Record<string, string | null>)[key], r._count._all]));
      const known = [...opts.values()].filter((x) => x.categoryKey === cat).sort((a, b) => a.sortOrder - b.sortOrder)
        .map((x) => ({ code: x.code, label: x.label, count: counts.get(x.id) ?? 0 }));
      const none = counts.get(null) ?? 0;
      return none ? [...known, { code: null, label: 'Not specified', count: none }] : known;
    };
    const districts = await this.prisma.district.findMany({ where: { id: { in: d.map((x) => x.presentDistrictId) } } });
    const taluks = await this.prisma.taluk.findMany({ where: { id: { in: t.map((x) => x.presentTalukId) } }, include: { district: true } });
    const ages = dobs.map((x) => ageOn(x.dateOfBirth));
    return {
      totals: {
        totalMembers: byStatus.reduce((s, x) => s + x._count._all, 0),
        approvedMembers: count('APPROVED'), pendingApprovals: count('PENDING'), rejectedApplications: count('REJECTED'),
        correctionRequested: count('CORRECTION_REQUESTED'), totalFamilies, approvedFamilies,
      },
      byDistrict: d.map((x) => { const r = districts.find((y) => y.id === x.presentDistrictId)!; return { id: r.id, name: r.name, code: r.code, count: x._count._all }; }).sort((a, b) => b.count - a.count),
      byTaluk: t.map((x) => { const r = taluks.find((y) => y.id === x.presentTalukId)!; return { id: r.id, name: r.name, code: r.code, districtName: r.district.name, count: x._count._all }; }).sort((a, b) => b.count - a.count),
      byGender: optList(g, 'genderId', 'GENDER'),
      byAgeBand: BANDS.map(([band, lo, hi]) => ({ band, count: ages.filter((a) => a >= lo && a <= hi).length })),
      byCaste: optList(c, 'casteId', 'CASTE'),
      byEducation: optList(e, 'educationId', 'EDUCATION'),
      byOccupation: optList(o, 'occupationId', 'OCCUPATION'),
      recentRegistrations: recent.map((r) => ({
        id: r.id, serialNo: r.serialNo, applicationNo: r.applicationNo, memberCode: r.memberCode, fullName: r.fullName, familyCode: r.family.familyCode,
        status: r.status, channel: r.channel, district: r.presentDistrict.name, taluk: r.presentTaluk.name, submittedAt: r.submittedAt,
      })),
    };
  }
}

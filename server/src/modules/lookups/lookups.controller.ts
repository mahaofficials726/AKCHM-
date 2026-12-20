import { Controller, Get, Query } from '@nestjs/common';
import { RequireAnyPermission } from '../../common/auth';
import { PrismaService } from '../../common/prisma.service';

const ANY_READ = ['dashboard.read', 'approvals.read', 'members.read', 'registrations.read', 'families.read', 'reports.read', 'roles.read', 'settings.read'] as const;

@Controller('lookups')
@RequireAnyPermission(...ANY_READ)
export class LookupsController {
  constructor(private prisma: PrismaService) {}

  @Get('options')
  async options() {
    const all = await this.prisma.masterOption.findMany({ where: { isActive: true }, orderBy: [{ categoryKey: 'asc' }, { sortOrder: 'asc' }] });
    const out: Record<string, { id: string; code: string; label: string }[]> = { GENDER: [], CASTE: [], EDUCATION: [], OCCUPATION: [], MARITAL_STATUS: [], RELATIONSHIP: [] };
    for (const o of all) (out[o.categoryKey] ??= []).push({ id: o.id, code: o.code, label: o.label });
    return out;
  }

  @Get('districts')
  districts() {
    return this.prisma.district.findMany({ where: { isActive: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, code: true } });
  }

  @Get('taluks')
  taluks(@Query('districtId') districtId?: string) {
    return this.prisma.taluk.findMany({ where: { isActive: true, ...(districtId ? { districtId } : {}) }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, code: true, districtId: true } });
  }

  @Get('gram-panchayats')
  gps(@Query('talukId') talukId?: string) {
    return this.prisma.gramPanchayat.findMany({ where: { isActive: true, ...(talukId ? { talukId } : {}) }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, talukId: true } });
  }

  @Get('villages')
  villages(@Query('gramPanchayatId') gramPanchayatId?: string) {
    return this.prisma.village.findMany({ where: { isActive: true, ...(gramPanchayatId ? { gramPanchayatId } : {}) }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, pincode: true, gramPanchayatId: true } });
  }
}

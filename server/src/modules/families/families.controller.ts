import { Body, Controller, Get, Param, Patch, Query, Res } from '@nestjs/common';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Min } from 'class-validator';
import type { Response } from 'express';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { conflict, forbidden, invalid, notFound } from '../../common/errors';
import { listResult, pageArgs } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';
import { Col, ExportService, flattenMember, Format, MEMBER_EXPORT_COLS, Row } from '../../domain/export.service';
import { MemberFilterQuery } from '../../domain/member-filter';
import { MemberReadService } from '../../domain/member-read.service';
import { familyInclude, FamiliesService, familyView, FamilyView } from './families.service';

class FamilyQuery extends MemberFilterQuery {
  @IsOptional() @Type(() => Number) @IsInt() familySerial?: number;
  @IsOptional() @IsIn(['PENDING', 'APPROVED', 'REJECTED']) familyStatus?: string;
  @IsOptional() @IsString() memberStatus?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) memberCountMin?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) memberCountMax?: number;
}
class FamilyExportQuery extends FamilyQuery {
  @IsIn(['csv', 'xlsx', 'pdf']) format: Format;
  @IsOptional() @IsIn(['families', 'members']) scope?: 'families' | 'members';
}
class OneExportQuery { @IsIn(['csv', 'xlsx', 'pdf']) format: Format; @IsOptional() @IsIn(['true', 'false']) includeSensitive?: string }
class FamilyLocationDto {
  @IsString() districtId: string; @IsString() talukId: string;
  @IsOptional() @IsString() gramPanchayatId?: string | null; @IsOptional() @IsString() villageId?: string | null;
}

export const FAMILY_COLS: Col[] = [
  { key: 'familyCode', label: 'Family ID', width: 16 }, { key: 'familySerial', label: 'Family serial', width: 9 }, { key: 'headName', label: 'Family head', width: 22 },
  { key: 'headMobile', label: 'Head mobile', width: 12 }, { key: 'memberCount', label: 'Total members', width: 9 }, { key: 'district', label: 'District', width: 15 },
  { key: 'taluk', label: 'Taluk', width: 14 }, { key: 'gramPanchayat', label: 'Gram panchayat', width: 15 }, { key: 'village', label: 'Village', width: 15 }, { key: 'status', label: 'Status', width: 10 },
];
export const familyRow = (f: FamilyView): Row => ({
  familyCode: f.familyCode ?? '(pending)', familySerial: f.familySerial, headName: f.head?.fullName, headMobile: f.head?.mobile, memberCount: f.memberCount,
  district: f.district.name, taluk: f.taluk.name, gramPanchayat: f.gramPanchayat?.name, village: f.village?.name, status: f.status, createdAt: f.createdAt,
});

@Controller('families')
export class FamiliesController {
  constructor(private prisma: PrismaService, private svc: FamiliesService, private read: MemberReadService, private exp: ExportService, private audit: AuditService) {}

  @Get() @RequirePermission('families.read')
  async list(@Query() q: FamilyQuery, @CurrentUser() u: AuthUser) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const where = await this.svc.where(q as never, u.perms.has('families.viewSensitive'));
    const [rows, total] = await Promise.all([
      this.prisma.family.findMany({ where, skip, take, orderBy: this.svc.order(q.sort, q.dir), include: familyInclude }),
      this.prisma.family.count({ where }),
    ]);
    return listResult(rows.map(familyView), total, page, pageSize);
  }

  @Get('export') @RequirePermission('families.export')
  async export(@Query() q: FamilyExportQuery, @CurrentUser() u: AuthUser, @Res() res: Response) {
    const sens = u.perms.has('families.viewSensitive');
    const include = q.includeSensitive === 'true';
    if (include && !sens) throw forbidden('Including Aadhaar numbers needs the "view sensitive fields" permission.', { required: ['families.viewSensitive'] });
    const where = await this.svc.where(q as never, sens);
    const fams = await this.prisma.family.findMany({ where, orderBy: this.svc.order(q.sort, q.dir), include: familyInclude, take: 50000 });
    if ((q.scope ?? 'families') === 'families') {
      await this.audit.log(u.actor, 'families.export', 'Family', null, `Exported ${fams.length} families as ${q.format}`);
      return this.exp.send(res, q.format, 'families', 'Families', `${fams.length} families · exported by ${u.name}`, FAMILY_COLS, fams.map((f) => familyRow(familyView(f))));
    }
    const members = await this.read.many({ familyId: { in: fams.map((f) => f.id) }, status: { not: 'REJECTED' } }, [{ familyId: 'asc' }, { serialNo: 'asc' }], include);
    await this.audit.log(u.actor, 'families.export', 'Family', null, `Exported ${members.length} members of ${fams.length} families as ${q.format}${include ? ' (with Aadhaar)' : ''}`);
    return this.exp.send(res, q.format, 'family-members', 'Family members', `${fams.length} families, ${members.length} members`, MEMBER_EXPORT_COLS, members.map((m) => flattenMember(m, include)));
  }

  @Get(':id') @RequirePermission('families.read')
  async detail(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const f = await this.prisma.family.findUnique({ where: { id }, include: familyInclude });
    if (!f) throw notFound('Family');
    const members = await this.read.many({ familyId: id }, [{ isHead: 'desc' }, { serialNo: 'asc' }], u.perms.has('families.viewSensitive'));
    const creator = f.createdById ? await this.prisma.adminUser.findUnique({ where: { id: f.createdById }, select: { id: true, name: true } }) : null;
    const head = members.find((m) => m.isHead);
    return {
      ...familyView(f), postalAddress: head?.postalAddress ?? null, createdBy: creator, members,
      registration: { firstSubmittedAt: members.reduce<Date | null>((a, m) => (!a || m.submittedAt < a ? m.submittedAt : a), null), approvedAt: f.codeIssuedAt, channel: head?.channel ?? members[0]?.channel ?? null },
    };
  }

  @Patch(':id') @RequirePermission('families.update')
  async update(@Param('id') id: string, @Body() b: FamilyLocationDto, @CurrentUser() u: AuthUser) {
    const f = await this.prisma.family.findUnique({ where: { id } });
    if (!f) throw notFound('Family');
    if (f.familyCode) throw conflict('The Family ID has been issued; its location can no longer change.');
    const t = await this.prisma.taluk.findFirst({ where: { id: b.talukId, districtId: b.districtId } });
    if (!t) throw invalid({ talukId: 'Select a taluk in the chosen district.' });
    if (b.gramPanchayatId && !(await this.prisma.gramPanchayat.findFirst({ where: { id: b.gramPanchayatId, talukId: b.talukId } }))) throw invalid({ gramPanchayatId: 'Select a gram panchayat in the chosen taluk.' });
    if (b.villageId && !(await this.prisma.village.findFirst({ where: { id: b.villageId, gramPanchayatId: b.gramPanchayatId ?? '' } }))) throw invalid({ villageId: 'Select a village in the chosen gram panchayat.' });
    await this.prisma.family.update({ where: { id }, data: { districtId: b.districtId, talukId: b.talukId, gramPanchayatId: b.gramPanchayatId ?? null, villageId: b.villageId ?? null } });
    await this.audit.log(u.actor, 'families.update', 'Family', id, 'Changed family location', { before: { districtId: f.districtId, talukId: f.talukId, gramPanchayatId: f.gramPanchayatId, villageId: f.villageId }, after: b });
    return this.detail(id, u);
  }

  @Get(':id/export') @RequirePermission('families.export')
  async exportOne(@Param('id') id: string, @Query() q: OneExportQuery, @CurrentUser() u: AuthUser, @Res() res: Response) {
    const include = q.includeSensitive === 'true';
    if (include && !u.perms.has('families.viewSensitive')) throw forbidden(undefined, { required: ['families.viewSensitive'] });
    const f = await this.prisma.family.findUnique({ where: { id }, include: familyInclude });
    if (!f) throw notFound('Family');
    const v = familyView(f);
    const members = await this.read.many({ familyId: id }, [{ isHead: 'desc' }, { serialNo: 'asc' }], include);
    await this.audit.log(u.actor, 'families.exportOne', 'Family', id, `Exported family ${f.familyCode ?? f.id} as ${q.format}`);
    const cols: Col[] = q.format === 'pdf'
      ? MEMBER_EXPORT_COLS.filter((c) => ['memberCode', 'fullName', 'relationship', 'mobile', 'gender', 'dateOfBirth', 'age', 'caste', 'education', 'occupation', 'maritalStatus', 'status', ...(include ? ['aadhaar'] : [])].includes(c.key))
      : MEMBER_EXPORT_COLS;
    const sub = `Family ${v.familyCode ?? '(ID pending)'} · head ${v.head?.fullName ?? '—'} · ${v.memberCount} members · ${[v.village?.name, v.gramPanchayat?.name, v.taluk.name, v.district.name].filter(Boolean).join(', ')}`;
    return this.exp.send(res, q.format, `family-${v.familyCode ?? f.id}`, 'Family report', sub, cols, members.map((m) => flattenMember(m, include)));
  }
}

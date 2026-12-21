import { Controller, Get, Query, Res } from '@nestjs/common';
import { IsIn, IsOptional } from 'class-validator';
import type { Response } from 'express';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { ageOn, listResult, pageArgs } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';
import { Col, ExportService, Group, Row } from '../../domain/export.service';
import { MemberFilterQuery, memberOrder, memberWhere, pickMemberFilters } from '../../domain/member-filter';
import { MemberReadService } from '../../domain/member-read.service';
import type { MemberView } from '../../domain/member-view';

/**
 * Reports & analytics over registered persons.
 *
 * Every endpoint takes the same person filters as Person Management (all 22
 * registration fields, native and present place, age range, …), so the
 * summary cards, charts, table and exports always describe the same set.
 * Registration status defaults to Approved; pass `status=ALL_SUBMITTED` (or a
 * comma list) to widen it.
 *
 * Aadhaar is never part of these reports: not as a column, not in exports,
 * and searching by Aadhaar is refused here.
 *
 *   reports.create  summary and person list (running a report)
 *   reports.export  Excel, CSV and PDF downloads, and print
 */

const SUBMITTED = 'APPROVED,PENDING,CORRECTION_REQUESTED,REJECTED';
const BANDS: [string, number, number][] = [['0–17', 0, 17], ['18–25', 18, 25], ['26–35', 26, 35], ['36–45', 36, 45], ['46–60', 46, 60], ['61+', 61, 200]];

/** Breakdowns offered as "…-wise" reports. */
const BREAKDOWNS = {
  district: { label: 'District', title: 'District-wise report' },
  taluk: { label: 'Taluk', title: 'Taluk-wise report' },
  caste: { label: 'Caste', title: 'Caste-wise report' },
  occupation: { label: 'Occupation', title: 'Occupation-wise report' },
  education: { label: 'Qualification', title: 'Qualification-wise report' },
  gender: { label: 'Gender', title: 'Gender-wise report' },
  marital: { label: 'Marital status', title: 'Marital status-wise report' },
} as const;
type Breakdown = keyof typeof BREAKDOWNS;

export class AnalyticsQuery extends MemberFilterQuery {}

export class AnalyticsExportQuery extends MemberFilterQuery {
  @IsIn(['xlsx', 'csv', 'pdf']) format: 'xlsx' | 'csv' | 'pdf';
  @IsOptional() @IsIn(['none', ...Object.keys(BREAKDOWNS)]) breakdown?: 'none' | Breakdown;
  /** Open the PDF in the browser (for printing) instead of downloading it. */
  @IsOptional() @IsIn(['true', 'false']) inline?: string;
}

/** The detailed report's columns, in order. No Aadhaar, by design. */
export const ANALYTICS_COLS: Col[] = [
  { key: 'serialNo', label: 'Sl No.', width: 7 }, { key: 'fullName', label: 'Name', width: 22 }, { key: 'fatherOrHusbandName', label: 'Father / Husband name', width: 22 },
  { key: 'mobile', label: 'Mobile', width: 12 }, { key: 'gender', label: 'Gender', width: 8 }, { key: 'caste', label: 'Caste', width: 14 }, { key: 'age', label: 'Age', width: 5 },
  { key: 'nativeDistrict', label: 'Native district', width: 15 }, { key: 'nativeTaluk', label: 'Native taluk', width: 14 },
  { key: 'presentDistrict', label: 'Present district', width: 15 }, { key: 'presentTaluk', label: 'Present taluk', width: 14 },
  { key: 'education', label: 'Qualification', width: 16 }, { key: 'occupation', label: 'Occupation', width: 14 }, { key: 'maritalStatus', label: 'Marital status', width: 11 },
  { key: 'familyCode', label: 'Family ID', width: 16 }, { key: 'memberCode', label: 'Person ID', width: 18 },
];

/** One row of the detailed report (also the API list item). */
export function analyticsRow(m: MemberView) {
  return {
    id: m.id, serialNo: m.serialNo, memberCode: m.memberCode, applicationNo: m.applicationNo, fullName: m.fullName,
    fatherOrHusbandName: m.fatherOrHusbandName, mobile: m.mobile, gender: m.gender?.label ?? null, caste: m.caste?.label ?? null, age: m.age,
    nativeDistrict: m.nativePlace.district?.name ?? null, nativeTaluk: m.nativePlace.taluk?.name ?? null,
    presentDistrict: m.presentPlace.district?.name ?? null, presentTaluk: m.presentPlace.taluk?.name ?? null,
    education: m.education?.code === 'OTHER' && m.educationOther ? `Other: ${m.educationOther}` : m.education?.label ?? null,
    occupation: m.occupation?.label ?? null, maritalStatus: m.maritalStatus?.label ?? null,
    familyCode: m.family.familyCode, isHead: m.isHead, status: m.status,
  };
}
type AnalyticsRow = ReturnType<typeof analyticsRow>;

const BREAKDOWN_OF: Record<Breakdown, (r: AnalyticsRow) => string | null> = {
  district: (r) => r.presentDistrict, taluk: (r) => (r.presentTaluk ? `${r.presentTaluk}${r.presentDistrict ? `, ${r.presentDistrict}` : ''}` : null),
  caste: (r) => r.caste, occupation: (r) => r.occupation, education: (r) => r.education, gender: (r) => r.gender, marital: (r) => r.maritalStatus,
};

/** Sort keys the table offers (age sorts by date of birth, reversed). */
function order(sort: string | undefined, dir: 'asc' | 'desc' | undefined) {
  if (sort === 'age') return memberOrder('dateOfBirth', dir === 'desc' ? 'asc' : 'desc', ['serialNo', 'asc']);
  return memberOrder(sort, dir, ['serialNo', 'asc']);
}

@Controller('reports/analytics')
export class AnalyticsController {
  constructor(private prisma: PrismaService, private read: MemberReadService, private exp: ExportService, private audit: AuditService) {}

  /** The person filter shared by every endpoint. Aadhaar search is refused (canSensitive=false). */
  private where(q: MemberFilterQuery) {
    const f = pickMemberFilters(q as never);
    if (f.status === 'ALL_SUBMITTED') f.status = SUBMITTED;
    return memberWhere(f, false, { status: 'APPROVED' });
  }

  @Get('summary') @RequirePermission('reports.create')
  async summary(@Query() q: AnalyticsQuery) {
    const where = this.where(q);
    const by = (field: 'genderId' | 'casteId' | 'educationId' | 'occupationId' | 'maritalStatusId' | 'presentDistrictId' | 'presentTalukId') =>
      this.prisma.member.groupBy({ by: [field], where, _count: { _all: true } });
    const [persons, familyHeads, families, g, c, e, o, ms, d, t, dobs] = await Promise.all([
      this.prisma.member.count({ where }),
      this.prisma.member.count({ where: { AND: [where, { isHead: true }] } }),
      this.prisma.member.groupBy({ by: ['familyId'], where }),
      by('genderId'), by('casteId'), by('educationId'), by('occupationId'), by('maritalStatusId'), by('presentDistrictId'), by('presentTalukId'),
      this.prisma.member.findMany({ where, select: { dateOfBirth: true } }),
    ]);
    const opts = await this.prisma.masterOption.findMany({ orderBy: { sortOrder: 'asc' } });
    // Master lists keep their admin order and show zero counts, so the cards
    // never jump around when a filter empties a category.
    const optList = (rows: { _count: { _all: number } }[], key: string, cat: string) => {
      const counts = new Map(rows.map((r) => [(r as unknown as Record<string, string | null>)[key], r._count._all]));
      const known = opts.filter((x) => x.categoryKey === cat && (x.isActive || counts.has(x.id)))
        .map((x) => ({ id: x.id, code: x.code, label: x.label, count: counts.get(x.id) ?? 0 }));
      const none = counts.get(null) ?? 0;
      return none ? [...known, { id: null, code: null, label: 'Not specified', count: none }] : known;
    };
    const [districts, taluks] = await Promise.all([
      this.prisma.district.findMany({ where: { id: { in: d.map((x) => x.presentDistrictId) } }, select: { id: true, name: true } }),
      this.prisma.taluk.findMany({ where: { id: { in: t.map((x) => x.presentTalukId) } }, select: { id: true, name: true, district: { select: { id: true, name: true } } } }),
    ]);
    const ages = dobs.map((x) => ageOn(x.dateOfBirth));
    return {
      totals: { persons, familyHeads, families: families.length },
      byGender: optList(g, 'genderId', 'GENDER'),
      byCaste: optList(c, 'casteId', 'CASTE'),
      byEducation: optList(e, 'educationId', 'EDUCATION'),
      byOccupation: optList(o, 'occupationId', 'OCCUPATION'),
      byMaritalStatus: optList(ms, 'maritalStatusId', 'MARITAL_STATUS'),
      byDistrict: d.map((x) => ({ id: x.presentDistrictId, label: districts.find((y) => y.id === x.presentDistrictId)?.name ?? '—', count: x._count._all })).sort((a, b) => b.count - a.count || a.label.localeCompare(b.label)),
      byTaluk: t.map((x) => { const r = taluks.find((y) => y.id === x.presentTalukId); return { id: x.presentTalukId, label: r?.name ?? '—', district: r?.district.name ?? null, districtId: r?.district.id ?? null, count: x._count._all }; })
        .sort((a, b) => b.count - a.count || a.label.localeCompare(b.label)),
      byAgeBand: BANDS.map(([label, lo, hi]) => ({ id: `${lo}-${hi}`, label, ageMin: lo, ageMax: hi >= 200 ? null : hi, count: ages.filter((a) => a >= lo && a <= hi).length })),
    };
  }

  @Get('persons') @RequirePermission('reports.create')
  async persons(@Query() q: AnalyticsQuery) {
    const { page, pageSize, skip, take } = pageArgs(q);
    const { items, total } = await this.read.list(this.where(q), order(q.sort, q.dir), skip, take, false);
    return listResult(items.map(analyticsRow), total, page, pageSize);
  }

  @Get('export') @RequirePermission('reports.export')
  async export(@Query() q: AnalyticsExportQuery, @CurrentUser() u: AuthUser, @Res() res: Response) {
    const breakdown = q.breakdown && q.breakdown !== 'none' ? q.breakdown : null;
    // Every matching person, not just the page on screen. Aadhaar is never decrypted.
    const rows = (await this.read.many(this.where(q), order(q.sort, q.dir), false)).map(analyticsRow);
    let groups: { by: string; items: Group[] } | undefined;
    if (breakdown) {
      const key = BREAKDOWN_OF[breakdown];
      const counts = new Map<string, number>();
      for (const r of rows) { const k = key(r) ?? 'Not specified'; counts.set(k, (counts.get(k) ?? 0) + 1); }
      groups = { by: BREAKDOWNS[breakdown].label, items: [...counts].map(([label, count]) => ({ label, count })).sort((a, b) => b.count - a.count || a.label.localeCompare(b.label)) };
      // Group the persons by the breakdown (largest group first), keeping the chosen order inside each group.
      const rank = new Map(groups.items.map((g, i) => [g.label, i]));
      rows.sort((a, b) => rank.get(key(a) ?? 'Not specified')! - rank.get(key(b) ?? 'Not specified')!);
    }
    const title = breakdown ? BREAKDOWNS[breakdown].title : 'Registered persons report';
    const cols: Col[] = breakdown ? [{ key: 'group', label: BREAKDOWNS[breakdown].label, width: 16 }, ...ANALYTICS_COLS] : ANALYTICS_COLS;
    const out: Row[] = breakdown ? rows.map((r) => ({ ...r, group: BREAKDOWN_OF[breakdown](r) ?? 'Not specified' })) : rows;
    const filters = this.describe(q);
    const subtitle = `${rows.length.toLocaleString('en-IN')} persons · ${filters} · generated ${new Date().toISOString().slice(0, 16).replace('T', ' ')} UTC by ${u.name}`;

    await this.audit.log(u.actor, 'reports.export', 'Report', null, `Exported ${title.toLowerCase()} (${rows.length} persons) as ${q.format.toUpperCase()}${q.inline === 'true' ? ' for printing' : ''}`, {
      after: { breakdown, format: q.format, total: rows.length, filters: pickMemberFilters(q as never) },
    });

    const base = `${breakdown ? `${breakdown}-wise` : 'registered-persons'}-report-${new Date().toISOString().slice(0, 10)}`;
    if (q.format === 'csv') return this.exp.sendBuffer(res, this.exp.csv(cols, out), 'text/csv; charset=utf-8', `${base}.csv`);
    if (q.format === 'xlsx') return this.exp.sendBuffer(res, await this.exp.xlsx(title, cols, out, groups), 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', `${base}.xlsx`);
    const pdf = await this.exp.pdfTable(title, subtitle, cols.filter((c) => c.key !== 'memberCode'), out, groups);
    return this.exp.sendBuffer(res, pdf, 'application/pdf', `${base}.pdf`, q.inline === 'true');
  }

  /** "Status: Approved · 3 filters" style text for the report header. */
  private describe(q: MemberFilterQuery) {
    const f = pickMemberFilters(q as never);
    const status = !f.status ? 'Approved persons' : f.status === 'ALL_SUBMITTED' ? 'All submitted registrations' : `Status ${f.status.split(',').join(', ').toLowerCase().replace(/_/g, ' ')}`;
    const n = Object.keys(f).filter((k) => k !== 'status').length;
    return `${status} · ${n ? `${n} filter${n === 1 ? '' : 's'} applied` : 'no other filters'}`;
  }
}


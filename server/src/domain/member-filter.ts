import { Prisma } from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Matches, Max, MaxLength, Min } from 'class-validator';
import { aadhaarHash } from '../common/aadhaar';
import { forbidden } from '../common/errors';
import { ListQuery, parseYmd } from '../common/list';

const bool = ({ value }: { value: unknown }) => (value === 'true' || value === true ? true : value === 'false' || value === false ? false : value);
const DATE = /^\d{4}-\d{2}-\d{2}$/;

/** Filters shared by members, approvals, registrations, families and reports. */
export class MemberFilterQuery extends ListQuery {
  @IsOptional() @Type(() => Number) @IsInt() serialNo?: number;
  @IsOptional() @IsString() @MaxLength(40) memberCode?: string;
  @IsOptional() @IsString() @MaxLength(40) familyCode?: string;
  @IsOptional() @IsString() @MaxLength(40) applicationNo?: string;
  @IsOptional() @IsString() @MaxLength(120) fullName?: string;
  @IsOptional() @IsString() @MaxLength(120) fatherOrHusbandName?: string;
  @IsOptional() @IsString() @MaxLength(15) mobile?: string;
  @IsOptional() @IsString() @MaxLength(20) aadhaar?: string;
  @IsOptional() @IsString() genderId?: string;
  @IsOptional() @IsString() casteId?: string;
  @IsOptional() @IsString() educationId?: string;
  @IsOptional() @IsString() occupationId?: string;
  @IsOptional() @IsString() maritalStatusId?: string;
  @IsOptional() @IsString() relationshipId?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(150) ageMin?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(150) ageMax?: number;
  @IsOptional() @Matches(DATE) dobFrom?: string;
  @IsOptional() @Matches(DATE) dobTo?: string;
  @IsOptional() @IsString() @MaxLength(120) gotraBedagu?: string;
  @IsOptional() @Matches(DATE) dateOfMarriageFrom?: string;
  @IsOptional() @Matches(DATE) dateOfMarriageTo?: string;
  @IsOptional() @Transform(bool) @IsIn([true, false]) agricultureLand?: boolean;
  @IsOptional() @Transform(bool) @IsIn([true, false]) ownSite?: boolean;
  @IsOptional() @Transform(bool) @IsIn([true, false]) ownBuilding?: boolean;
  @IsOptional() @Transform(bool) @IsIn([true, false]) isHead?: boolean;
  @IsOptional() @Transform(bool) @IsIn([true, false]) isTestData?: boolean;
  @IsOptional() @IsString() @MaxLength(60) rdNumber?: string;
  @IsOptional() @IsString() @MaxLength(200) postalAddress?: string;
  @IsOptional() @IsString() @MaxLength(200) remarks?: string;
  @IsOptional() @IsString() status?: string;
  @IsOptional() @IsIn(['ACTIVE', 'INACTIVE']) authorizedStatus?: 'ACTIVE' | 'INACTIVE';
  @IsOptional() @IsIn(['exclude', 'include', 'only']) archived?: 'exclude' | 'include' | 'only';
  @IsOptional() @IsIn(['ADMIN', 'APP']) channel?: 'ADMIN' | 'APP';
  @IsOptional() @IsString() districtId?: string;
  @IsOptional() @IsString() talukId?: string;
  @IsOptional() @IsString() gramPanchayatId?: string;
  @IsOptional() @IsString() villageId?: string;
  @IsOptional() @IsString() nativeDistrictId?: string;
  @IsOptional() @IsString() nativeTalukId?: string;
  @IsOptional() @IsString() nativeGramPanchayatId?: string;
  @IsOptional() @IsString() nativeVillageId?: string;
  @IsOptional() @IsString() presentDistrictId?: string;
  @IsOptional() @IsString() presentTalukId?: string;
  @IsOptional() @IsString() presentGramPanchayatId?: string;
  @IsOptional() @IsString() presentVillageId?: string;
  @IsOptional() @Matches(DATE) submittedFrom?: string;
  @IsOptional() @Matches(DATE) submittedTo?: string;
  @IsOptional() @Matches(DATE) approvedFrom?: string;
  @IsOptional() @Matches(DATE) approvedTo?: string;
  @IsOptional() @IsString() createdById?: string;
  @IsOptional() @IsIn(['true', 'false']) includeSensitive?: string;
}

export const MEMBER_FILTER_KEYS = [
  'q', 'serialNo', 'memberCode', 'familyCode', 'applicationNo', 'fullName', 'fatherOrHusbandName', 'mobile', 'aadhaar',
  'genderId', 'casteId', 'educationId', 'occupationId', 'maritalStatusId', 'relationshipId', 'ageMin', 'ageMax', 'dobFrom', 'dobTo',
  'gotraBedagu', 'dateOfMarriageFrom', 'dateOfMarriageTo', 'agricultureLand', 'ownSite', 'ownBuilding', 'isHead', 'isTestData',
  'rdNumber', 'postalAddress', 'remarks', 'status', 'authorizedStatus', 'archived', 'channel',
  'districtId', 'talukId', 'gramPanchayatId', 'villageId', 'nativeDistrictId', 'nativeTalukId', 'nativeGramPanchayatId', 'nativeVillageId',
  'presentDistrictId', 'presentTalukId', 'presentGramPanchayatId', 'presentVillageId', 'submittedFrom', 'submittedTo', 'approvedFrom', 'approvedTo', 'createdById',
] as const;

export type MemberFilters = Partial<Omit<MemberFilterQuery, 'page' | 'pageSize' | 'sort' | 'dir'>>;

const contains = (v: string) => ({ contains: v.trim(), mode: 'insensitive' as const });
const list = (v: string) => v.split(',').map((s) => s.trim()).filter(Boolean);
const inList = (v: string) => { const l = list(v); return l.length === 1 ? l[0] : { in: l }; };

function yearsAgo(n: number, extraDay = 0) {
  const t = new Date();
  return new Date(Date.UTC(t.getUTCFullYear() - n, t.getUTCMonth(), t.getUTCDate() + extraDay));
}

const STATUSES = ['DRAFT', 'PENDING', 'APPROVED', 'REJECTED', 'CORRECTION_REQUESTED'];

/**
 * Builds a Prisma where for members.
 * @param canSensitive caller holds the module's viewSensitive (needed for the Aadhaar filter)
 * @param defaults e.g. { status: 'APPROVED' }
 */
export function memberWhere(f: MemberFilters, canSensitive: boolean, defaults: { status?: string } = {}): Prisma.MemberWhereInput {
  const and: Prisma.MemberWhereInput[] = [];
  const status = f.status ?? defaults.status;
  if (status && status !== 'ALL') {
    const s = list(status).filter((x) => STATUSES.includes(x)) as Prisma.EnumMemberStatusFilter['in'];
    and.push({ status: { in: s } });
  }
  if (f.q) {
    const q = f.q.trim();
    const or: Prisma.MemberWhereInput[] = [
      { fullName: contains(q) }, { fatherOrHusbandName: contains(q) }, { mobile: { contains: q } },
      { memberCode: contains(q) }, { applicationNo: contains(q) }, { family: { familyCode: contains(q) } },
    ];
    if (/^\d{1,9}$/.test(q)) or.push({ serialNo: Number(q) });
    and.push({ OR: or });
  }
  if (f.serialNo !== undefined) and.push({ serialNo: Number(f.serialNo) });
  if (f.memberCode) and.push({ memberCode: contains(f.memberCode) });
  if (f.familyCode) and.push({ family: { familyCode: contains(f.familyCode) } });
  if (f.applicationNo) and.push({ applicationNo: contains(f.applicationNo) });
  if (f.fullName) and.push({ fullName: contains(f.fullName) });
  if (f.fatherOrHusbandName) and.push({ fatherOrHusbandName: contains(f.fatherOrHusbandName) });
  if (f.mobile) and.push({ mobile: { contains: f.mobile.trim() } });
  if (f.aadhaar) {
    if (!canSensitive) throw forbidden('Searching by Aadhaar number needs the "view sensitive fields" permission.');
    and.push({ aadhaarHash: aadhaarHash(f.aadhaar) });
  }
  if (f.genderId) and.push({ genderId: inList(f.genderId) });
  if (f.casteId) and.push({ casteId: inList(f.casteId) });
  if (f.educationId) and.push({ educationId: inList(f.educationId) });
  if (f.occupationId) and.push({ occupationId: inList(f.occupationId) });
  if (f.maritalStatusId) and.push({ maritalStatusId: inList(f.maritalStatusId) });
  if (f.relationshipId) and.push({ relationshipId: inList(f.relationshipId) });
  // age ≥ min  ⇔ born on/before today − min years; age ≤ max ⇔ born after today − (max+1) years
  if (f.ageMin !== undefined) and.push({ dateOfBirth: { lte: yearsAgo(Number(f.ageMin)) } });
  if (f.ageMax !== undefined) and.push({ dateOfBirth: { gt: yearsAgo(Number(f.ageMax) + 1) } });
  if (f.dobFrom) and.push({ dateOfBirth: { gte: parseYmd(f.dobFrom) } });
  if (f.dobTo) and.push({ dateOfBirth: { lte: parseYmd(f.dobTo) } });
  if (f.gotraBedagu) and.push({ gotraBedagu: contains(f.gotraBedagu) });
  if (f.dateOfMarriageFrom) and.push({ dateOfMarriage: { gte: parseYmd(f.dateOfMarriageFrom) } });
  if (f.dateOfMarriageTo) and.push({ dateOfMarriage: { lte: parseYmd(f.dateOfMarriageTo) } });
  for (const k of ['agricultureLand', 'ownSite', 'ownBuilding', 'isHead', 'isTestData'] as const)
    if (typeof f[k] === 'boolean') and.push({ [k]: f[k] });
  if (f.rdNumber) and.push({ rdNumber: contains(f.rdNumber) });
  if (f.postalAddress) and.push({ postalAddress: contains(f.postalAddress) });
  if (f.remarks) and.push({ remarks: contains(f.remarks) });
  if (f.authorizedStatus) and.push({ authorizedStatus: f.authorizedStatus });
  const archived = f.archived ?? 'exclude';
  if (archived === 'exclude') and.push({ archivedAt: null });
  if (archived === 'only') and.push({ archivedAt: { not: null } });
  if (f.channel) and.push({ channel: f.channel });
  const present = {
    presentDistrictId: f.presentDistrictId ?? f.districtId, presentTalukId: f.presentTalukId ?? f.talukId,
    presentGramPanchayatId: f.presentGramPanchayatId ?? f.gramPanchayatId, presentVillageId: f.presentVillageId ?? f.villageId,
  };
  for (const [k, v] of Object.entries(present)) if (v) and.push({ [k]: inList(v) });
  for (const k of ['nativeDistrictId', 'nativeTalukId', 'nativeGramPanchayatId', 'nativeVillageId'] as const) if (f[k]) and.push({ [k]: inList(f[k]!) });
  if (f.submittedFrom) and.push({ submittedAt: { gte: parseYmd(f.submittedFrom) } });
  if (f.submittedTo) and.push({ submittedAt: { lt: new Date(parseYmd(f.submittedTo).getTime() + 86400000) } });
  if (f.approvedFrom) and.push({ approvedAt: { gte: parseYmd(f.approvedFrom) } });
  if (f.approvedTo) and.push({ approvedAt: { lt: new Date(parseYmd(f.approvedTo).getTime() + 86400000) } });
  if (f.createdById) and.push({ createdById: f.createdById });
  return and.length ? { AND: and } : {};
}

export function pickMemberFilters(src: Record<string, unknown>): MemberFilters {
  const out: Record<string, unknown> = {};
  for (const k of MEMBER_FILTER_KEYS) if (src[k] !== undefined && src[k] !== null && src[k] !== '') out[k] = src[k];
  return out as MemberFilters;
}

export const MEMBER_SORTS: Record<string, string> = {
  serialNo: 'serialNo', memberCode: 'memberCode', fullName: 'fullName', dateOfBirth: 'dateOfBirth',
  submittedAt: 'submittedAt', approvedAt: 'approvedAt', createdAt: 'createdAt', applicationNo: 'applicationNo', status: 'status',
};
export function memberOrder(sort: string | undefined, dir: 'asc' | 'desc' | undefined, fallback: [string, 'asc' | 'desc']): Prisma.MemberOrderByWithRelationInput[] {
  const field = sort && MEMBER_SORTS[sort] ? MEMBER_SORTS[sort] : fallback[0];
  const d = dir ?? (sort ? 'asc' : fallback[1]);
  return [{ [field]: d }, { serialNo: 'asc' }];
}

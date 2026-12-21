// Family report registry (spec §6): family-level columns, filters, sorts and groupings.
import { Prisma } from '@prisma/client';
import { ageOn, ymd } from '../../common/list';
import { CellType, choiceWhere, FAMILY_STATUSES, FieldType, numWhere, OptionSource, textWhere } from './report-fields';

const nm = { select: { id: true, name: true } } as const;
const lb = { select: { label: true } } as const;
export const famInclude = {
  district: nm, taluk: nm, gramPanchayat: nm, village: nm,
  // Same membership rule as Family Management: every non-rejected member.
  members: {
    where: { status: { not: 'REJECTED' as const } }, orderBy: { serialNo: 'asc' as const },
    select: { id: true, serialNo: true, fullName: true, memberCode: true, mobile: true, isHead: true, status: true, postalAddress: true, dateOfBirth: true, gender: lb, relationship: lb },
  },
} satisfies Prisma.FamilyInclude;
export type Fam = Prisma.FamilyGetPayload<{ include: typeof famInclude }>;

const statusLabel = (s: string) => FAMILY_STATUSES.find((x) => x.value === s)?.label ?? s;
const head = (f: Fam) => f.members.find((m) => m.isHead) ?? null;

type FW = Prisma.FamilyWhereInput;
export interface FamilyField {
  key: string; label: string; category: string; type: FieldType; cell?: CellType; width?: number; options?: OptionSource; operators?: string[];
  get?: (f: Fam) => unknown;
  /** memberCount is resolved from a precomputed id list (see ReportsService). */
  where?: (op: string, v: unknown, v2: unknown) => FW;
}

const locW = (col: string, nullable: boolean) => choiceWhere<FW>((v) => ({ [col]: v }), nullable ? { [col]: null } : null);

export const FAMILY_FIELDS: FamilyField[] = [
  { key: 'familyCode', label: 'Family ID', category: 'H', type: 'text', width: 16, get: (f) => f.familyCode, where: textWhere<FW>((x) => ({ familyCode: x }), true) },
  { key: 'familySerial', label: 'Family Serial Number', category: 'H', type: 'number', cell: 'int', width: 9, get: (f) => f.familySerial, where: numWhere<FW>((x) => ({ familySerial: x })) },
  { key: 'headName', label: 'Family Head', category: 'H', type: 'text', width: 24, get: (f) => head(f)?.fullName ?? null, where: textWhere<FW>((x) => ({ members: { some: { isHead: true, fullName: x } } }), false) },
  { key: 'memberCount', label: 'Total People in Family', category: 'H', type: 'number', cell: 'int', width: 9, get: (f) => f.members.length },
  { key: 'district', label: 'District', category: 'H', type: 'location', width: 16, options: { kind: 'location', level: 'district' }, get: (f) => f.district.name, where: locW('districtId', false) },
  { key: 'taluk', label: 'Taluk', category: 'H', type: 'location', width: 15, options: { kind: 'location', level: 'taluk', parent: 'district' }, get: (f) => f.taluk.name, where: locW('talukId', false) },
  { key: 'gramPanchayat', label: 'Gram Panchayat', category: 'H', type: 'location', width: 16, options: { kind: 'location', level: 'gramPanchayat', parent: 'taluk' }, get: (f) => f.gramPanchayat?.name ?? null, where: locW('gramPanchayatId', true) },
  { key: 'village', label: 'Village', category: 'H', type: 'location', width: 16, options: { kind: 'location', level: 'village', parent: 'gramPanchayat' }, get: (f) => f.village?.name ?? null, where: locW('villageId', true) },
  { key: 'familyAddress', label: 'Family Address', category: 'H', type: 'text', width: 32, get: (f) => head(f)?.postalAddress ?? null, where: textWhere<FW>((x) => ({ members: { some: { isHead: true, postalAddress: x } } }), false) },
  {
    key: 'familyStatus', label: 'Registration Status', category: 'H', type: 'enum', width: 13, options: { kind: 'static', values: FAMILY_STATUSES },
    get: (f) => statusLabel(f.status), where: choiceWhere<FW>((v) => ({ status: v as never }), null, FAMILY_STATUSES.map((s) => s.value)),
  },
  { key: 'headMobile', label: 'Head Mobile Number', category: 'H', type: 'text', width: 13, get: (f) => head(f)?.mobile ?? null, where: textWhere<FW>((x) => ({ members: { some: { isHead: true, mobile: x } } }), false) },
  { key: 'createdAt', label: 'Family Created On', category: 'H', type: 'date', cell: 'date', width: 12, get: (f) => ymd(f.createdAt) },
];
/** Old column keys (POST /reports/query) → current keys. */
export const FAMILY_COLUMN_ALIASES: Record<string, string> = { status: 'familyStatus' };
export const FAMILY_FIELD = new Map(FAMILY_FIELDS.map((f) => [f.key, f]));
export const FAMILY_DEFAULT_COLUMNS = ['familyCode', 'familySerial', 'headName', 'memberCount', 'district', 'taluk', 'gramPanchayat', 'village', 'familyAddress', 'familyStatus'];

export interface FamilyDim { key: string; label: string; get: (f: Fam) => [string, string] }
const NS = 'Not specified';
const same = (v: string | null | undefined): [string, string] => (v ? [v.toLowerCase(), v] : ['￿', NS]);
export const FAMILY_DIMS: FamilyDim[] = [
  { key: 'district', label: 'District', get: (f) => same(f.district.name) },
  { key: 'taluk', label: 'Taluk', get: (f) => same(f.taluk.name) },
  { key: 'gramPanchayat', label: 'Gram Panchayat', get: (f) => same(f.gramPanchayat?.name) },
  { key: 'village', label: 'Village', get: (f) => same(f.village?.name) },
  { key: 'memberCount', label: 'Family Size', get: (f) => [String(f.members.length).padStart(4, '0'), String(f.members.length)] },
  { key: 'familyStatus', label: 'Registration Status', get: (f) => [f.status, statusLabel(f.status)] },
];
export const FAMILY_DIM_ALIASES: Record<string, string> = { status: 'familyStatus' };
export const FAMILY_DIM = new Map(FAMILY_DIMS.map((d) => [d.key, d]));

export interface FamilySort { key: string; label: string; get: (f: Fam) => string | number | null }
export const FAMILY_SORTS: FamilySort[] = [
  { key: 'familySerial', label: 'Family Serial Number', get: (f) => f.familySerial },
  { key: 'familyCode', label: 'Family ID', get: (f) => f.familyCode },
  { key: 'headName', label: 'Family Head', get: (f) => head(f)?.fullName.toLowerCase() ?? null },
  { key: 'memberCount', label: 'Total People in Family', get: (f) => f.members.length },
  { key: 'district', label: 'District', get: (f) => f.district.name },
  { key: 'taluk', label: 'Taluk', get: (f) => f.taluk.name },
  { key: 'village', label: 'Village', get: (f) => f.village?.name ?? null },
  { key: 'createdAt', label: 'Family Created On', get: (f) => f.createdAt.getTime() },
];
export const FAMILY_SORT = new Map(FAMILY_SORTS.map((s) => [s.key, s]));

/** Linked members shown in expandable rows and the member-detail exports. */
export const LINKED_MEMBER_COLUMNS = [
  { key: 'memberCode', label: 'Person ID', cell: 'text' as CellType, width: 19 },
  { key: 'fullName', label: 'Full Name', cell: 'text' as CellType, width: 24 },
  { key: 'relationship', label: 'Family Relationship', cell: 'text' as CellType, width: 15 },
  { key: 'gender', label: 'Gender', cell: 'text' as CellType, width: 9 },
  { key: 'age', label: 'Age', cell: 'int' as CellType, width: 6 },
  { key: 'mobile', label: 'Mobile Number', cell: 'text' as CellType, width: 13 },
  { key: 'memberStatus', label: 'Person Registration Status', cell: 'text' as CellType, width: 14 },
];
const MEMBER_STATUS_LABEL: Record<string, string> = { APPROVED: 'Approved', PENDING: 'Pending', REJECTED: 'Rejected', CORRECTION_REQUESTED: 'Correction requested', DRAFT: 'Draft' };
export const linkedMember = (m: Fam['members'][number]) => ({
  memberCode: m.memberCode, fullName: m.fullName, relationship: m.isHead ? 'Head of family' : m.relationship?.label ?? null,
  gender: m.gender.label, age: ageOn(m.dateOfBirth), mobile: m.mobile, memberStatus: MEMBER_STATUS_LABEL[m.status] ?? m.status,
});

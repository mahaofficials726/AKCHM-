// Reports field registry (docs/12-REPORTS-SPEC.md §3–§7).
// Every column, filter, sort and grouping the report engine accepts is listed
// here. Request values are only ever used as Prisma *values* (parameterised);
// field names, operators and relations come from this whitelist.
import { Prisma } from '@prisma/client';
import { aadhaarHash } from '../../common/aadhaar';
import { ageOn, parseYmd, ymd } from '../../common/list';
import type { MemberView } from '../../domain/member-view';

export type FieldType = 'text' | 'number' | 'date' | 'enum' | 'bool' | 'location';
export type CellType = 'text' | 'int' | 'date';

export const OPERATORS: Record<FieldType, { key: string; label: string; arity: 0 | 1 | 2 | 'many' }[]> = {
  text: [
    { key: 'eq', label: 'equals', arity: 1 }, { key: 'neq', label: 'does not equal', arity: 1 },
    { key: 'contains', label: 'contains', arity: 1 }, { key: 'notContains', label: 'does not contain', arity: 1 },
    { key: 'startsWith', label: 'starts with', arity: 1 }, { key: 'endsWith', label: 'ends with', arity: 1 },
  ],
  number: [
    { key: 'eq', label: 'equals', arity: 1 }, { key: 'gt', label: 'greater than', arity: 1 }, { key: 'lt', label: 'less than', arity: 1 },
    { key: 'gte', label: 'greater than or equal to', arity: 1 }, { key: 'lte', label: 'less than or equal to', arity: 1 }, { key: 'between', label: 'between', arity: 2 },
  ],
  date: [
    { key: 'on', label: 'on', arity: 1 }, { key: 'before', label: 'before', arity: 1 }, { key: 'after', label: 'after', arity: 1 }, { key: 'between', label: 'between', arity: 2 },
  ],
  enum: [{ key: 'is', label: 'is', arity: 1 }, { key: 'isNot', label: 'is not', arity: 1 }, { key: 'anyOf', label: 'is any of', arity: 'many' }],
  location: [{ key: 'is', label: 'is', arity: 1 }, { key: 'isNot', label: 'is not', arity: 1 }, { key: 'anyOf', label: 'is any of', arity: 'many' }],
  bool: [{ key: 'yes', label: 'is Yes', arity: 0 }, { key: 'no', label: 'is No', arity: 0 }],
};

export interface Cond { field: string; op: string; value?: unknown; value2?: unknown }
export type Ctx = { familySize: Map<string, number>; includeAadhaar: boolean };

export type OptionSource =
  | { kind: 'master'; category: string; extra?: { value: string; label: string }[] }
  | { kind: 'static'; values: { value: string; label: string }[] }
  | { kind: 'location'; level: 'district' | 'taluk' | 'gramPanchayat' | 'village'; parent?: string };

interface FieldBase {
  key: string; label: string; category: string; type: FieldType; cell?: CellType;
  sensitive?: boolean; operators?: string[]; options?: OptionSource; width?: number;
}
export interface MemberField extends FieldBase {
  get: (m: MemberView, c: Ctx) => unknown;
  where?: (op: string, v: unknown, v2: unknown) => Prisma.MemberWhereInput;
}

// ───────── value validation ─────────

export class CondError extends Error {}
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const ID = /^[A-Za-z0-9_-]{1,40}$/;
export function checkDate(v: unknown): string {
  if (typeof v !== 'string' || !DATE.test(v) || Number.isNaN(parseYmd(v).getTime()) || ymd(parseYmd(v)) !== v) throw new CondError('Enter a valid date (YYYY-MM-DD).');
  return v;
}
export function checkNum(v: unknown): number {
  const n = typeof v === 'string' && v.trim() !== '' ? Number(v) : v;
  if (typeof n !== 'number' || !Number.isFinite(n) || !Number.isInteger(n) || n < 0 || n > 10_000_000) throw new CondError('Enter a whole number.');
  return n;
}
export function checkText(v: unknown): string {
  if (typeof v !== 'string' || !v.trim()) throw new CondError('Enter a value.');
  if (v.length > 200) throw new CondError('Value is too long (200 characters at most).');
  return v.trim();
}
export function checkId(v: unknown, allowed?: string[]): string {
  if (typeof v !== 'string' || !ID.test(v)) throw new CondError('Choose a value.');
  if (allowed && !allowed.includes(v)) throw new CondError('Choose one of the listed values.');
  return v;
}
export function checkIds(v: unknown, allowed?: string[]): string[] {
  if (!Array.isArray(v) || !v.length) throw new CondError('Choose at least one value.');
  if (v.length > 500) throw new CondError('Too many values.');
  return v.map((x) => checkId(x, allowed));
}

// ───────── where builders (Prisma values only) ─────────

type W = Prisma.MemberWhereInput;
// eslint-disable-next-line @typescript-eslint/no-explicit-any -- a Prisma scalar filter for whichever column the wrapper targets
type Filt = any;
const ci = { mode: 'insensitive' as const };

/** Text filter on a (possibly nested / nullable) string column. */
export function textWhere<T>(wrap: (f: Filt) => T, nullable: boolean) {
  return (op: string, raw: unknown): T => {
    const v = checkText(raw);
    const pos = (f: object) => wrap({ ...f, ...ci });
    switch (op) {
      case 'eq': return pos({ equals: v });
      case 'contains': return pos({ contains: v });
      case 'startsWith': return pos({ startsWith: v });
      case 'endsWith': return pos({ endsWith: v });
      case 'neq': case 'notContains': {
        const not = { NOT: pos(op === 'neq' ? { equals: v } : { contains: v }) } as T;
        return (nullable ? { OR: [wrap(null), not] } : not) as T;
      }
    }
    throw new CondError('Unknown condition.');
  };
}

export function numWhere<T>(wrap: (f: Filt) => T) {
  return (op: string, raw: unknown, raw2: unknown): T => {
    const v = checkNum(raw);
    switch (op) {
      case 'eq': return wrap({ equals: v });
      case 'gt': return wrap({ gt: v });
      case 'lt': return wrap({ lt: v });
      case 'gte': return wrap({ gte: v });
      case 'lte': return wrap({ lte: v });
      case 'between': { const v2 = checkNum(raw2); if (v2 < v) throw new CondError('The second value must not be smaller than the first.'); return wrap({ gte: v, lte: v2 }); }
    }
    throw new CondError('Unknown condition.');
  };
}

/** DATE columns (no time part). */
export function dateWhere<T>(wrap: (f: Filt) => T) {
  return (op: string, raw: unknown, raw2: unknown): T => {
    const d = parseYmd(checkDate(raw));
    switch (op) {
      case 'on': return wrap({ equals: d });
      case 'before': return wrap({ lt: d });
      case 'after': return wrap({ gt: d });
      case 'between': { const d2 = parseYmd(checkDate(raw2)); if (d2 < d) throw new CondError('The end date must not be before the start date.'); return wrap({ gte: d, lte: d2 }); }
    }
    throw new CondError('Unknown condition.');
  };
}

const DAY = 86_400_000;
/** TIMESTAMP columns compared by calendar day (UTC). */
export function stampWhere<T>(wrap: (f: Filt) => T) {
  return (op: string, raw: unknown, raw2: unknown): T => {
    const d = parseYmd(checkDate(raw));
    const next = new Date(d.getTime() + DAY);
    switch (op) {
      case 'on': return wrap({ gte: d, lt: next });
      case 'before': return wrap({ lt: d });
      case 'after': return wrap({ gte: next });
      case 'between': { const d2 = parseYmd(checkDate(raw2)); if (d2 < d) throw new CondError('The end date must not be before the start date.'); return wrap({ gte: d, lt: new Date(d2.getTime() + DAY) }); }
    }
    throw new CondError('Unknown condition.');
  };
}

/** Dropdown / location on an id or enum column. `one` maps a single value to a where. */
export function choiceWhere<T>(one: (v: string) => T, isNull: T | null, allowed?: string[]) {
  return (op: string, raw: unknown): T => {
    switch (op) {
      case 'is': return one(checkId(raw, allowed));
      case 'isNot': { const not = { NOT: one(checkId(raw, allowed)) } as T; return (isNull ? { OR: [isNull, not] } : not) as T; }
      case 'anyOf': return { OR: checkIds(raw, allowed).map(one) } as T;
    }
    throw new CondError('Unknown condition.');
  };
}

export function boolWhere<T>(one: (b: boolean) => T) {
  return (op: string): T => {
    if (op === 'yes') return one(true);
    if (op === 'no') return one(false);
    throw new CondError('Unknown condition.');
  };
}

/** Age in completed years (same rule as ageOn) → date-of-birth range. */
export function yearsAgo(n: number, extraDay = 0) {
  const t = new Date();
  return new Date(Date.UTC(t.getUTCFullYear() - n, t.getUTCMonth(), t.getUTCDate() + extraDay));
}
function ageWhere(op: string, raw: unknown, raw2: unknown): W {
  const a = checkNum(raw);
  if (a > 150) throw new CondError('Age must be 150 or less.');
  const atLeast = (n: number): W => ({ dateOfBirth: { lte: yearsAgo(n) } });
  const atMost = (n: number): W => ({ dateOfBirth: { gt: yearsAgo(n + 1) } });
  switch (op) {
    case 'eq': return { AND: [atLeast(a), atMost(a)] };
    case 'gt': return atLeast(a + 1);
    case 'gte': return atLeast(a);
    case 'lt': return a === 0 ? { id: '__none__' } : atMost(a - 1);
    case 'lte': return atMost(a);
    case 'between': { const b = checkNum(raw2); if (b < a) throw new CondError('The second value must not be smaller than the first.'); return { AND: [atLeast(a), atMost(b)] }; }
  }
  throw new CondError('Unknown condition.');
}

export const MEMBER_STATUSES = [
  { value: 'APPROVED', label: 'Approved' }, { value: 'PENDING', label: 'Pending' }, { value: 'REJECTED', label: 'Rejected' },
  { value: 'CORRECTION_REQUESTED', label: 'Correction requested' }, { value: 'DRAFT', label: 'Draft' },
];
export const FAMILY_STATUSES = MEMBER_STATUSES.slice(0, 3);
const statusLabel = (s: string) => MEMBER_STATUSES.find((x) => x.value === s)?.label ?? s;

const yn = (b: boolean) => (b ? 'Yes' : 'No');
const master = (col: 'genderId' | 'casteId' | 'educationId' | 'occupationId' | 'maritalStatusId', nullable: boolean) =>
  choiceWhere<W>((v) => ({ [col]: v }), nullable ? { [col]: null } : null);
const loc = (col: string, nullable: boolean) => choiceWhere<W>((v) => ({ [col]: v }), nullable ? { [col]: null } : null);

const CATS = {
  A: 'Personal details', B: 'Location', C: 'Education & occupation', D: 'Family & marital', E: 'Property', F: 'Additional', G: 'Other registration details',
};
export const MEMBER_CATEGORIES = Object.entries(CATS).map(([key, label]) => ({ key, label }));

// The 34 fields of spec §3 (A–F, in order) plus a few real registration
// fields under G that the existing templates and exports already used.
export const MEMBER_FIELDS: MemberField[] = [
  { key: 'serialNo', label: 'Automatic Serial Number', category: 'A', type: 'number', cell: 'int', width: 9, get: (m) => m.serialNo, where: numWhere<W>((f) => ({ serialNo: f })) },
  { key: 'fullName', label: 'Full Name', category: 'A', type: 'text', width: 24, get: (m) => m.fullName, where: textWhere<W>((f) => ({ fullName: f }), false) },
  { key: 'fatherOrHusbandName', label: "Father's or Husband's Name", category: 'A', type: 'text', width: 24, get: (m) => m.fatherOrHusbandName, where: textWhere<W>((f) => ({ fatherOrHusbandName: f }), false) },
  { key: 'mobile', label: 'Mobile Number', category: 'A', type: 'text', width: 13, get: (m) => m.mobile, where: textWhere<W>((f) => ({ mobile: f }), true) },
  {
    // Reports never show the complete number: the column is the masked form
    // (XXXX XXXX 1234). Matching an exact number still works through its hash.
    key: 'aadhaar', label: 'Aadhaar Number (masked)', category: 'A', type: 'text', sensitive: true, operators: ['eq'], width: 17,
    get: (m, c) => (c.includeAadhaar ? m.aadhaar?.masked ?? null : null),
    where: (op, raw) => { if (op !== 'eq') throw new CondError('Aadhaar can only be matched exactly.'); const v = checkText(raw).replace(/\s/g, ''); if (!/^\d{12}$/.test(v)) throw new CondError('Enter the 12-digit Aadhaar number.'); return { aadhaarHash: aadhaarHash(v) }; },
  },
  { key: 'gender', label: 'Gender', category: 'A', type: 'enum', width: 9, options: { kind: 'master', category: 'GENDER' }, get: (m) => m.gender?.label, where: master('genderId', false) },
  { key: 'caste', label: 'Caste/Category', category: 'A', type: 'enum', width: 15, options: { kind: 'master', category: 'CASTE' }, get: (m) => m.caste?.label, where: master('casteId', true) },
  { key: 'dateOfBirth', label: 'Date of Birth', category: 'A', type: 'date', cell: 'date', width: 12, get: (m) => m.dateOfBirth, where: dateWhere<W>((f) => ({ dateOfBirth: f })) },
  { key: 'age', label: 'Age', category: 'A', type: 'number', cell: 'int', width: 6, get: (m) => m.age, where: ageWhere },
  { key: 'memberCode', label: 'Person ID', category: 'A', type: 'text', width: 19, get: (m) => m.memberCode, where: textWhere<W>((f) => ({ memberCode: f }), true) },
  { key: 'gotraBedagu', label: 'Gotra / Bedagu', category: 'A', type: 'text', width: 15, get: (m) => m.gotraBedagu, where: textWhere<W>((f) => ({ gotraBedagu: f }), true) },

  { key: 'nativeDistrict', label: 'Native District', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'district' }, get: (m) => m.nativePlace.district?.name, where: loc('nativeDistrictId', false) },
  { key: 'nativeTaluk', label: 'Native Taluk', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'taluk', parent: 'nativeDistrict' }, get: (m) => m.nativePlace.taluk?.name, where: loc('nativeTalukId', false) },
  { key: 'nativeGramPanchayat', label: 'Native Gram Panchayat', category: 'B', type: 'location', width: 16, options: { kind: 'location', level: 'gramPanchayat', parent: 'nativeTaluk' }, get: (m) => m.nativePlace.gramPanchayat?.name, where: loc('nativeGramPanchayatId', true) },
  { key: 'nativeVillage', label: 'Native Village', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'village', parent: 'nativeGramPanchayat' }, get: (m) => m.nativePlace.village?.name, where: loc('nativeVillageId', true) },
  { key: 'presentDistrict', label: 'Present Residential District', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'district' }, get: (m) => m.presentPlace.district?.name, where: loc('presentDistrictId', false) },
  { key: 'presentTaluk', label: 'Present Residential Taluk', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'taluk', parent: 'presentDistrict' }, get: (m) => m.presentPlace.taluk?.name, where: loc('presentTalukId', false) },
  { key: 'presentGramPanchayat', label: 'Present Residential Gram Panchayat', category: 'B', type: 'location', width: 16, options: { kind: 'location', level: 'gramPanchayat', parent: 'presentTaluk' }, get: (m) => m.presentPlace.gramPanchayat?.name, where: loc('presentGramPanchayatId', true) },
  { key: 'presentVillage', label: 'Present Residential Village', category: 'B', type: 'location', width: 15, options: { kind: 'location', level: 'village', parent: 'presentGramPanchayat' }, get: (m) => m.presentPlace.village?.name, where: loc('presentVillageId', true) },
  { key: 'postalAddress', label: 'Postal Address', category: 'B', type: 'text', width: 32, get: (m) => m.postalAddress, where: textWhere<W>((f) => ({ postalAddress: f }), true) },

  { key: 'education', label: 'Educational Qualification', category: 'C', type: 'enum', width: 18, options: { kind: 'master', category: 'EDUCATION' }, get: (m) => (m.education?.code === 'OTHER' && m.educationOther ? `Other: ${m.educationOther}` : m.education?.label), where: master('educationId', true) },
  { key: 'occupation', label: 'Occupation', category: 'C', type: 'enum', width: 16, options: { kind: 'master', category: 'OCCUPATION' }, get: (m) => m.occupation?.label, where: master('occupationId', true) },

  { key: 'familyCode', label: 'Family ID', category: 'D', type: 'text', width: 16, get: (m) => m.family.familyCode, where: textWhere<W>((f) => ({ family: { familyCode: f } }), true) },
  { key: 'familySerial', label: 'Family Serial Number', category: 'D', type: 'number', cell: 'int', width: 9, get: (m) => m.family.familySerial, where: numWhere<W>((f) => ({ family: { familySerial: f } })) },
  { key: 'maritalStatus', label: 'Marital Status', category: 'D', type: 'enum', width: 12, options: { kind: 'master', category: 'MARITAL_STATUS' }, get: (m) => m.maritalStatus?.label, where: master('maritalStatusId', true) },
  { key: 'dateOfMarriage', label: 'Date of Marriage', category: 'D', type: 'date', cell: 'date', width: 12, get: (m) => m.dateOfMarriage, where: dateWhere<W>((f) => ({ dateOfMarriage: f })) },
  {
    key: 'relationship', label: 'Family Relationship', category: 'D', type: 'enum', width: 14,
    options: { kind: 'master', category: 'RELATIONSHIP', extra: [{ value: 'HEAD', label: 'Head of family' }] },
    get: (m) => (m.isHead ? 'Head of family' : m.relationship?.label),
    where: choiceWhere<W>((v) => (v === 'HEAD' ? { isHead: true } : { relationshipId: v, isHead: false }), null),
  },

  { key: 'agricultureLand', label: 'Agricultural Land Ownership', category: 'E', type: 'bool', width: 10, get: (m) => yn(m.agricultureLand), where: boolWhere<W>((b) => ({ agricultureLand: b })) },
  { key: 'ownSite', label: 'Own Site', category: 'E', type: 'bool', width: 9, get: (m) => yn(m.ownSite), where: boolWhere<W>((b) => ({ ownSite: b })) },
  { key: 'ownBuilding', label: 'Own Building', category: 'E', type: 'bool', width: 10, get: (m) => yn(m.ownBuilding), where: boolWhere<W>((b) => ({ ownBuilding: b })) },
  { key: 'rdNumber', label: 'RD Number', category: 'E', type: 'text', width: 13, get: (m) => m.rdNumber, where: textWhere<W>((f) => ({ rdNumber: f }), true) },

  { key: 'remarks', label: 'Remarks', category: 'F', type: 'text', width: 24, get: (m) => m.remarks, where: textWhere<W>((f) => ({ remarks: f }), true) },
  { key: 'submittedAt', label: 'Registration Date', category: 'F', type: 'date', cell: 'date', width: 12, get: (m) => ymd(m.submittedAt), where: stampWhere<W>((f) => ({ submittedAt: f })) },
  {
    key: 'status', label: 'Registration Status', category: 'F', type: 'enum', width: 13, options: { kind: 'static', values: MEMBER_STATUSES },
    get: (m) => statusLabel(m.status), where: choiceWhere<W>((v) => ({ status: v as never }), null, MEMBER_STATUSES.map((s) => s.value)),
  },

  { key: 'applicationNo', label: 'Application Number', category: 'G', type: 'text', width: 17, get: (m) => m.applicationNo, where: textWhere<W>((f) => ({ applicationNo: f }), false) },
  { key: 'approvedAt', label: 'Approval Date', category: 'G', type: 'date', cell: 'date', width: 12, get: (m) => ymd(m.approvedAt), where: stampWhere<W>((f) => ({ approvedAt: f })) },
  { key: 'channel', label: 'Registration Channel', category: 'G', type: 'enum', width: 10, options: { kind: 'static', values: [{ value: 'ADMIN', label: 'Admin' }, { value: 'APP', label: 'App' }] }, get: (m) => (m.channel === 'APP' ? 'App' : 'Admin'), where: choiceWhere<W>((v) => ({ channel: v as never }), null, ['ADMIN', 'APP']) },
  { key: 'authorizedStatus', label: 'Authorized Status', category: 'G', type: 'enum', width: 10, options: { kind: 'static', values: [{ value: 'ACTIVE', label: 'Active' }, { value: 'INACTIVE', label: 'Inactive' }] }, get: (m) => (m.authorizedStatus === 'ACTIVE' ? 'Active' : 'Inactive'), where: choiceWhere<W>((v) => ({ authorizedStatus: v as never }), null, ['ACTIVE', 'INACTIVE']) },
  { key: 'isHead', label: 'Head of Family', category: 'G', type: 'bool', width: 8, get: (m) => yn(m.isHead), where: boolWhere<W>((b) => ({ isHead: b })) },
  { key: 'familyHead', label: 'Family Head Name', category: 'G', type: 'text', width: 22, get: (m) => m.family.headName, where: textWhere<W>((f) => ({ family: { members: { some: { isHead: true, fullName: f } } } }), false) },
  { key: 'familySize', label: 'Family Size', category: 'G', type: 'number', cell: 'int', width: 8, get: (m, c) => c.familySize.get(m.family.id) ?? 0 },
];
export const MEMBER_FIELD = new Map(MEMBER_FIELDS.map((f) => [f.key, f]));
export const SPEC_MEMBER_FIELD_COUNT = MEMBER_FIELDS.filter((f) => f.category !== 'G').length; // 34

// ───────── light rows (grouping / in-memory ordering) ─────────

const nm = { select: { name: true } } as const;
const lb = { select: { label: true } } as const;
export const lightSelect = {
  id: true, serialNo: true, memberCode: true, fullName: true, dateOfBirth: true, dateOfMarriage: true, submittedAt: true, approvedAt: true,
  applicationNo: true, gotraBedagu: true, agricultureLand: true, ownSite: true, ownBuilding: true, rdNumber: true, status: true, channel: true,
  authorizedStatus: true, familyId: true, isHead: true,
  gender: lb, caste: lb, education: lb, occupation: lb, maritalStatus: lb, relationship: lb,
  nativeDistrict: nm, nativeTaluk: nm, nativeGramPanchayat: nm, nativeVillage: nm,
  presentDistrict: nm, presentTaluk: nm, presentGramPanchayat: nm, presentVillage: nm,
  family: { select: { familyCode: true, familySerial: true } },
} satisfies Prisma.MemberSelect;
export type Light = Prisma.MemberGetPayload<{ select: typeof lightSelect }>;

export interface AgeGroup { from: number; to: number | null }
export const DEFAULT_AGE_GROUPS: AgeGroup[] = [{ from: 0, to: 17 }, { from: 18, to: 25 }, { from: 26, to: 35 }, { from: 36, to: 45 }, { from: 46, to: 60 }, { from: 61, to: null }];
export const ageGroupLabel = (g: AgeGroup) => (g.to === null ? `${g.from}+` : `${g.from}-${g.to}`);

export interface GCtx { familySize: Map<string, number>; ageGroups: AgeGroup[] }
/** Group dimension. `get` returns [sortKey, label]. */
export interface MemberDim { key: string; label: string; primary?: boolean; get: (l: Light, c: GCtx) => [string, string] }
const NS = 'Not specified';
const same = (v: string | null | undefined): [string, string] => (v === null || v === undefined || v === '' ? ['￿', NS] : [v.toLowerCase(), v]);
const pad = (n: number, label?: string): [string, string] => [String(n).padStart(6, '0'), label ?? String(n)];

export const MEMBER_DIMS: MemberDim[] = [
  { key: 'presentDistrict', label: 'District', primary: true, get: (l) => same(l.presentDistrict?.name) },
  { key: 'presentTaluk', label: 'Taluk', primary: true, get: (l) => same(l.presentTaluk?.name) },
  { key: 'presentGramPanchayat', label: 'Gram Panchayat', primary: true, get: (l) => same(l.presentGramPanchayat?.name) },
  { key: 'presentVillage', label: 'Village', primary: true, get: (l) => same(l.presentVillage?.name) },
  { key: 'gender', label: 'Gender', primary: true, get: (l) => same(l.gender?.label) },
  {
    key: 'ageGroup', label: 'Age Group', primary: true,
    get: (l, c) => {
      const a = ageOn(l.dateOfBirth);
      const i = c.ageGroups.findIndex((g) => a >= g.from && (g.to === null || a <= g.to));
      return i < 0 ? ['999', 'Other ages'] : [String(i).padStart(3, '0'), ageGroupLabel(c.ageGroups[i])];
    },
  },
  { key: 'caste', label: 'Caste/Category', primary: true, get: (l) => same(l.caste?.label) },
  { key: 'occupation', label: 'Occupation', primary: true, get: (l) => same(l.occupation?.label) },
  { key: 'education', label: 'Educational Qualification', primary: true, get: (l) => same(l.education?.label) },
  { key: 'maritalStatus', label: 'Marital Status', primary: true, get: (l) => same(l.maritalStatus?.label) },
  { key: 'family', label: 'Family', primary: true, get: (l) => (l.family.familyCode ? [l.family.familyCode, l.family.familyCode] : ['￿', 'Family ID pending']) },
  // used by templates
  { key: 'age', label: 'Age (years)', get: (l) => pad(ageOn(l.dateOfBirth)) },
  { key: 'birthYear', label: 'Year of Birth', get: (l) => same(ymd(l.dateOfBirth)!.slice(0, 4)) },
  { key: 'gotraBedagu', label: 'Gotra / Bedagu', get: (l) => same(l.gotraBedagu) },
  { key: 'nativeDistrict', label: 'Native District', get: (l) => same(l.nativeDistrict?.name) },
  { key: 'nativeTaluk', label: 'Native Taluk', get: (l) => same(l.nativeTaluk?.name) },
  { key: 'nativeGramPanchayat', label: 'Native Gram Panchayat', get: (l) => same(l.nativeGramPanchayat?.name) },
  { key: 'nativeVillage', label: 'Native Village', get: (l) => same(l.nativeVillage?.name) },
  { key: 'marriageYear', label: 'Year of Marriage', get: (l) => same(ymd(l.dateOfMarriage)?.slice(0, 4)) },
  { key: 'familySize', label: 'Family Size', get: (l, c) => pad(c.familySize.get(l.familyId) ?? 0) },
  { key: 'relationship', label: 'Family Relationship', get: (l) => (l.isHead ? ['0', 'Head of family'] : same(l.relationship?.label)) },
  { key: 'agricultureLand', label: 'Agricultural Land Ownership', get: (l) => [yn(l.agricultureLand), yn(l.agricultureLand)] },
  { key: 'ownSite', label: 'Own Site', get: (l) => [yn(l.ownSite), yn(l.ownSite)] },
  { key: 'ownBuilding', label: 'Own Building', get: (l) => [yn(l.ownBuilding), yn(l.ownBuilding)] },
  { key: 'rdNumber', label: 'RD Number', get: (l) => (l.rdNumber ? ['0', 'Has RD Number'] : ['1', 'No RD Number']) },
  { key: 'status', label: 'Registration Status', get: (l) => [l.status, statusLabel(l.status)] },
  { key: 'channel', label: 'Registration Channel', get: (l) => [l.channel, l.channel === 'APP' ? 'App' : 'Admin'] },
  { key: 'registrationMonth', label: 'Registration Month', get: (l) => same(l.submittedAt.toISOString().slice(0, 7)) },
];
/** Old keys still accepted by POST /reports/query. */
export const DIM_ALIASES: Record<string, string> = { ageBand: 'ageGroup', familyCode: 'family' };
export const MEMBER_DIM = new Map(MEMBER_DIMS.map((d) => [d.key, d]));

/** Sort: Prisma orderBy for the paged path, comparable value for the grouped path. */
export interface MemberSort { key: string; label: string; primary?: boolean; order: (d: 'asc' | 'desc') => Prisma.MemberOrderByWithRelationInput; light: (l: Light) => string | number | null }
const flip = (d: 'asc' | 'desc') => (d === 'asc' ? 'desc' : 'asc');
const rel = (r: string, f: string) => (d: 'asc' | 'desc') => ({ [r]: { [f]: d } }) as Prisma.MemberOrderByWithRelationInput;
export const MEMBER_SORTS: MemberSort[] = [
  { key: 'serialNo', label: 'Serial Number', primary: true, order: (d) => ({ serialNo: d }), light: (l) => l.serialNo },
  { key: 'memberCode', label: 'Person ID', primary: true, order: (d) => ({ memberCode: { sort: d, nulls: 'last' } }), light: (l) => l.memberCode },
  { key: 'fullName', label: 'Name', primary: true, order: (d) => ({ fullName: d }), light: (l) => l.fullName.toLowerCase() },
  // age ascending = date of birth descending
  { key: 'age', label: 'Age', primary: true, order: (d) => ({ dateOfBirth: flip(d) }), light: (l) => -l.dateOfBirth.getTime() },
  { key: 'gender', label: 'Gender', primary: true, order: rel('gender', 'label'), light: (l) => l.gender.label },
  { key: 'presentDistrict', label: 'District', primary: true, order: rel('presentDistrict', 'name'), light: (l) => l.presentDistrict.name },
  { key: 'presentTaluk', label: 'Taluk', primary: true, order: rel('presentTaluk', 'name'), light: (l) => l.presentTaluk.name },
  { key: 'presentVillage', label: 'Village', primary: true, order: rel('presentVillage', 'name'), light: (l) => l.presentVillage?.name ?? null },
  { key: 'occupation', label: 'Occupation', primary: true, order: rel('occupation', 'label'), light: (l) => l.occupation?.label ?? null },
  { key: 'submittedAt', label: 'Registration Date', primary: true, order: (d) => ({ submittedAt: d }), light: (l) => l.submittedAt.getTime() },
  { key: 'dateOfBirth', label: 'Date of Birth', order: (d) => ({ dateOfBirth: d }), light: (l) => l.dateOfBirth.getTime() },
  { key: 'dateOfMarriage', label: 'Date of Marriage', order: (d) => ({ dateOfMarriage: { sort: d, nulls: 'last' } }), light: (l) => l.dateOfMarriage?.getTime() ?? null },
  { key: 'familyCode', label: 'Family ID', order: (d) => ({ family: { familyCode: d } }), light: (l) => l.family.familyCode },
  { key: 'approvedAt', label: 'Approval Date', order: (d) => ({ approvedAt: { sort: d, nulls: 'last' } }), light: (l) => l.approvedAt?.getTime() ?? null },
  { key: 'applicationNo', label: 'Application Number', order: (d) => ({ applicationNo: d }), light: (l) => l.applicationNo },
];
export const MEMBER_SORT = new Map(MEMBER_SORTS.map((s) => [s.key, s]));

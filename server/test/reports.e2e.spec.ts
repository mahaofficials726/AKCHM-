// Reports module acceptance tests — docs/12-REPORTS-SPEC.md §13 (items 1–25).
// Data: the labelled test data of `npm run seed:test` (isTestData = true,
// remarks "TEST DATA …"), loaded into dmst_v2_test, plus whatever the admin
// suite created before. Expected results are computed independently from the
// database with Prisma + plain JavaScript, never by the report engine.
import 'reflect-metadata';
import { execSync } from 'node:child_process';
import * as ExcelJS from 'exceljs';
import { decrypt } from '../src/common/crypto';
import { ageOn, ymd } from '../src/common/list';
import { csvCell, guard } from '../src/modules/reports/report-export';
import { MEMBER_FIELDS } from '../src/modules/reports/report-fields';
import { auth, Ctx, setup } from './helpers';

const API = '/api/v1';
let c: Ctx;
type Body = Record<string, unknown>;
type Res = { total: number; items: Record<string, unknown>[]; columns: { key: string; label: string; type: string }[]; groups: { key: Record<string, string>; label: string; count: number; memberTotal?: number }[]; memberTotal?: number; page: number; pageSize: number; applied: { conditions: { fieldLabel: string; values: string[] }[] } };

const SCOPE = { field: 'remarks', op: 'startsWith', value: 'TEST DATA' };
const bin = (res: { on: (e: string, cb: (c?: Buffer) => void) => void }, cb: (e: null, b: Buffer) => void) => { const ch: Buffer[] = []; res.on('data', (x) => ch.push(x!)); res.on('end', () => cb(null, Buffer.concat(ch))); };

let tok: string;
const run = async (b: Body, token = tok, status = 200): Promise<Res> => (await c.http().post(`${API}/reports/run`).set(auth(token)).send(b).expect(status)).body;
/** Every row of a report (all pages). */
async function runAll(b: Body, token = tok) {
  const first = await run({ ...b, page: 1, pageSize: 200 }, token);
  const items = [...first.items];
  for (let p = 2; items.length < first.total; p++) items.push(...(await run({ ...b, page: p, pageSize: 200 }, token)).items);
  return { ...first, items };
}
const xlsx = async (b: Body, token = tok, status = 200) => c.http().post(`${API}/reports/export/xlsx`).set(auth(token)).send(b).buffer(true).parse(bin).expect(status);
const csv = async (b: Body, token = tok, status = 200) => c.http().post(`${API}/reports/export/csv`).set(auth(token)).send(b).buffer(true).parse(bin).expect(status);

function parseCsv(text: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [], f = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (q) { if (ch === '"') { if (text[i + 1] === '"') { f += '"'; i++; } else q = false; } else f += ch; continue; }
    if (ch === '"') q = true;
    else if (ch === ',') { row.push(f); f = ''; }
    else if (ch === '\r' && text[i + 1] === '\n') { row.push(f); rows.push(row); row = []; f = ''; i++; }
    else f += ch;
  }
  if (f || row.length) { row.push(f); rows.push(row); }
  return rows;
}
async function readXlsx(buf: Buffer) {
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(buf as unknown as ArrayBuffer);
  return wb;
}
const sheetRows = (ws: ExcelJS.Worksheet) => {
  const out: unknown[][] = [];
  ws.eachRow({ includeEmpty: false }, (r) => out.push((r.values as unknown[]).slice(1)));
  return out;
};
/** Report value as it must appear in a CSV cell. */
const asCsv = (v: unknown) => (v === null || v === undefined ? '' : String(v));
/** XLSX cell → comparable value. */
const fromXlsx = (v: unknown) => (v instanceof Date ? ymd(v) : v === undefined ? null : v);

type TM = Awaited<ReturnType<typeof loadMembers>>[number];
async function loadMembers() {
  return c.prisma.member.findMany({
    where: { archivedAt: null },
    include: { gender: true, caste: true, occupation: true, education: true, maritalStatus: true, relationship: true, presentDistrict: true, presentTaluk: true, presentGramPanchayat: true, presentVillage: true, nativeDistrict: true, nativeTaluk: true, nativeVillage: true, family: true },
    orderBy: { serialNo: 'asc' },
  });
}
let all: TM[];      // every non-archived member
let tApproved: TM[]; // approved test-data members
const serials = (r: { items: Record<string, unknown>[] }) => r.items.map((x) => x.serialNo as number).sort((a, b) => a - b);
const expectSerials = (list: TM[]) => list.map((m) => m.serialNo).sort((a, b) => a - b);
const o = (cat: string, code: string) => c.ids.options[cat][code];
async function loc(level: 'district' | 'taluk' | 'gramPanchayat' | 'village', name: string, parent?: string) {
  const r = await c.http().get(`${API}/reports/field-options?field=${{ district: 'presentDistrict', taluk: 'presentTaluk', gramPanchayat: 'presentGramPanchayat', village: 'presentVillage' }[level]}${parent ? `&parent=${parent}` : ''}`).set(auth(tok)).expect(200);
  const hit = (r.body.items as { value: string; label: string }[]).find((x) => x.label === name);
  if (!hit) throw new Error(`${level} ${name} not found`);
  return hit.value;
}

beforeAll(async () => {
  // Load the labelled test data into the test database (same script as `npm run seed:test`).
  execSync('npx ts-node --transpile-only scripts/seed-test-data.ts', { env: { ...process.env, DATABASE_URL: process.env.TEST_DATABASE_URL }, stdio: 'ignore' });
  c = await setup();
  tok = c.tokens.admin;
  all = await loadMembers();
  tApproved = all.filter((m) => m.isTestData && m.status === 'APPROVED');
}, 180_000);
afterAll(async () => { await c?.app.close(); });

describe('Reports — metadata, templates, field options', () => {
  it('metadata lists the 34 named fields in categories A–F, operators by type, sorts and groupings', async () => {
    const m = (await c.http().get(`${API}/reports/metadata`).set(auth(tok)).expect(200)).body;
    const named = m.member.categories.filter((x: { key: string }) => 'ABCDEF'.includes(x.key)).flatMap((x: { fields: { label: string }[] }) => x.fields.map((f) => f.label));
    expect(named).toEqual([
      'Automatic Serial Number', 'Full Name', "Father's or Husband's Name", 'Mobile Number', 'Aadhaar Number (masked)', 'Gender', 'Caste/Category', 'Date of Birth', 'Age', 'Person ID', 'Gotra / Bedagu',
      'Native District', 'Native Taluk', 'Native Gram Panchayat', 'Native Village', 'Present Residential District', 'Present Residential Taluk', 'Present Residential Gram Panchayat', 'Present Residential Village', 'Postal Address',
      'Educational Qualification', 'Occupation', 'Family ID', 'Family Serial Number', 'Marital Status', 'Date of Marriage', 'Family Relationship',
      'Agricultural Land Ownership', 'Own Site', 'Own Building', 'RD Number', 'Remarks', 'Registration Date', 'Registration Status',
    ]);
    expect(m.operators.text.map((x: { key: string }) => x.key)).toEqual(['eq', 'neq', 'contains', 'notContains', 'startsWith', 'endsWith']);
    expect(m.operators.number.map((x: { key: string }) => x.key)).toEqual(['eq', 'gt', 'lt', 'gte', 'lte', 'between']);
    expect(m.operators.date.map((x: { key: string }) => x.key)).toEqual(['on', 'before', 'after', 'between']);
    expect(m.operators.enum.map((x: { key: string }) => x.key)).toEqual(['is', 'isNot', 'anyOf']);
    expect(m.operators.bool.map((x: { key: string }) => x.key)).toEqual(['yes', 'no']);
    expect(m.member.sorts.filter((s: { primary: boolean }) => s.primary).map((s: { key: string }) => s.key)).toEqual(['serialNo', 'memberCode', 'fullName', 'age', 'gender', 'presentDistrict', 'presentTaluk', 'presentVillage', 'occupation', 'submittedAt']);
    expect(m.member.groupBy.filter((s: { primary: boolean }) => s.primary).map((s: { key: string }) => s.key)).toEqual(['presentDistrict', 'presentTaluk', 'presentGramPanchayat', 'presentVillage', 'gender', 'ageGroup', 'caste', 'occupation', 'education', 'maritalStatus', 'family']);
    expect(m.family.categories[0].fields.slice(0, 10).map((f: { label: string }) => f.label)).toEqual(['Family ID', 'Family Serial Number', 'Family Head', 'Total People in Family', 'District', 'Taluk', 'Gram Panchayat', 'Village', 'Family Address', 'Registration Status']);
  });
});

describe('§13 Reports', () => {
  it('1. person report', async () => {
    const r = await runAll({ entity: 'members', conditions: [SCOPE] });
    expect(r.total).toBe(tApproved.length);
    expect(r.columns.map((x) => x.key)).toEqual(['serialNo', 'memberCode', 'fullName', 'gender', 'age', 'presentDistrict', 'presentTaluk', 'presentVillage', 'status']);
    expect(serials(r)).toEqual(expectSerials(tApproved));
    expect(r.items.every((x) => x.status === 'Approved')).toBe(true);
  });

  it('2. family report: distinct families, linked members, member-based filter without duplicates', async () => {
    const r = await runAll({ entity: 'families', conditions: [SCOPE] });
    const fams = await c.prisma.family.findMany({ where: { members: { some: { remarks: { startsWith: 'TEST DATA', mode: 'insensitive' }, archivedAt: null, status: { not: 'REJECTED' } } } }, include: { members: { where: { status: { not: 'REJECTED' } } } } });
    expect(r.total).toBe(fams.length);
    expect(new Set(r.items.map((x) => x._id)).size).toBe(r.items.length);
    for (const row of r.items) {
      const f = fams.find((x) => x.id === row._id)!;
      expect(row.memberCount).toBe(f.members.length);
      expect((row._members as unknown[]).length).toBe(f.members.length);
      expect(row.headName).toBe(f.members.find((m) => m.isHead)?.fullName ?? null);
    }
    expect(r.memberTotal).toBe(fams.reduce((s, f) => s + f.members.length, 0));
    // families with at least one male member aged 25–40 in a selected village
    const anekal = await loc('taluk', 'Anekal', await loc('district', 'Bengaluru Urban'));
    const bannerghatta = await loc('village', 'Bannerghatta', await loc('gramPanchayat', 'Bannerghatta', anekal));
    const q = await runAll({ entity: 'families', conditions: [{ field: 'gender', op: 'is', value: o('GENDER', 'MALE') }, { field: 'age', op: 'between', value: 25, value2: 40 }, { field: 'presentVillage', op: 'is', value: bannerghatta }] });
    const want = new Set(all.filter((m) => m.status !== 'REJECTED' && m.gender.code === 'MALE' && ageOn(m.dateOfBirth) >= 25 && ageOn(m.dateOfBirth) <= 40 && m.presentVillageId === bannerghatta).map((m) => m.familyId));
    expect(want.size).toBeGreaterThan(0);
    expect(q.items.map((x) => x._id).sort()).toEqual([...want].sort());
    expect(new Set(q.items.map((x) => x._id)).size).toBe(q.items.length);
  });

  it('3. every template runs as a real query', async () => {
    const t = (await c.http().get(`${API}/reports/templates`).set(auth(tok)).expect(200)).body;
    const list = t.categories.flatMap((x: { templates: Body[] }) => x.templates);
    expect(list.map((x: Body) => x.key)).toEqual(expect.arrayContaining(['gender-wise', 'age-wise', 'dob-wise', 'caste-wise', 'gotra-wise', 'district-wise', 'taluk-wise', 'gp-wise', 'village-wise', 'native-place', 'present-residence',
      'education-wise', 'occupation-wise', 'family-wise', 'family-size-wise', 'family-member-wise', 'marital-status-wise', 'marriage-date-wise', 'agri-land', 'own-site', 'own-building', 'rd-number', 'approved', 'pending', 'rejected', 'monthly', 'date-range']));
    for (const tp of list) {
      const { key, label, ...cfg } = tp as Body;
      void label;
      const r = await run({ ...cfg, page: 1, pageSize: 10 });
      expect(r.total).toBeGreaterThan(0);
      if ((cfg.groupBy as string[]).length) expect(r.groups.reduce((s, g) => s + g.count, 0)).toBe(r.total);
      if (key === 'pending') expect(r.total).toBe(all.filter((m) => m.status === 'PENDING').length);
      if (key === 'rejected') expect(r.total).toBe(await c.prisma.member.count({ where: { status: 'REJECTED', archivedAt: null } }));
      if (key === 'gender-wise') expect(r.groups.map((g) => g.label)).toEqual(expect.arrayContaining(['Male', 'Female']));
    }
  });

  it('4. every field as a column (authorised user) with correct values', async () => {
    const keys = MEMBER_FIELDS.map((f) => f.key);
    const r = await runAll({ columns: keys, conditions: [SCOPE, { field: 'fullName', op: 'eq', value: 'Ramesh Krishnappa' }] });
    expect(r.columns.map((x) => x.key)).toEqual(keys);
    expect(r.total).toBe(1);
    const row = r.items[0];
    const m = all.find((x) => x.fullName === 'Ramesh Krishnappa' && x.isTestData)!;
    expect(row).toMatchObject({
      serialNo: m.serialNo, fullName: 'Ramesh Krishnappa', fatherOrHusbandName: 'Krishnappa', mobile: m.mobile, gender: 'Male', caste: m.caste!.label,
      dateOfBirth: '1975-03-12', age: ageOn(m.dateOfBirth), memberCode: m.memberCode, gotraBedagu: 'Kashyapa',
      nativeDistrict: 'Bengaluru Urban', nativeTaluk: 'Anekal', nativeGramPanchayat: 'Bannerghatta', nativeVillage: 'Bannerghatta',
      presentDistrict: 'Bengaluru Urban', presentTaluk: 'Anekal', presentGramPanchayat: 'Bannerghatta', presentVillage: 'Bannerghatta', postalAddress: m.postalAddress,
      education: m.education!.label, occupation: m.occupation!.label, familyCode: m.family.familyCode, familySerial: m.family.familySerial,
      maritalStatus: 'Married', dateOfMarriage: '2000-05-21', relationship: 'Head of family', agricultureLand: 'Yes', ownSite: 'Yes', ownBuilding: 'Yes',
      rdNumber: 'RD-TEST-001', remarks: m.remarks, submittedAt: ymd(m.submittedAt), status: 'Approved',
    });
    // Reports only ever show the masked number.
    expect(row.aadhaar).toBe(`XXXX XXXX ${m.aadhaarLast4}`);
  });

  it('5. text filters (equals, does not equal, contains, does not contain, starts with, ends with)', async () => {
    const cases: [string, string, (n: string) => boolean][] = [
      ['eq', 'kiran ramesh', (n) => n.toLowerCase() === 'kiran ramesh'],
      ['neq', 'Kiran Ramesh', (n) => n.toLowerCase() !== 'kiran ramesh'],
      ['contains', 'rames', (n) => n.toLowerCase().includes('rames')],
      ['notContains', 'a', (n) => !n.toLowerCase().includes('a')],
      ['startsWith', 'Ma', (n) => n.toLowerCase().startsWith('ma')],
      ['endsWith', 'Prakash', (n) => n.toLowerCase().endsWith('prakash')],
    ];
    for (const [op, value, pred] of cases) {
      const r = await runAll({ conditions: [SCOPE, { field: 'fullName', op, value }] });
      expect([op, serials(r)]).toEqual([op, expectSerials(tApproved.filter((m) => pred(m.fullName)))]);
    }
    // nullable text: "does not contain" keeps empty values
    const g = await runAll({ conditions: [SCOPE, { field: 'mobile', op: 'notContains', value: '9' }] });
    expect(serials(g)).toEqual(expectSerials(tApproved.filter((m) => !m.mobile || !m.mobile.includes('9'))));
  });

  it('6. numeric filters (=, >, <, >=, <=, between) on Age and Serial Number', async () => {
    const age = (m: TM) => ageOn(m.dateOfBirth);
    const cases: [string, number, number | undefined, (m: TM) => boolean][] = [
      ['eq', 25, undefined, (m) => age(m) === 25], ['gt', 50, undefined, (m) => age(m) > 50], ['lt', 18, undefined, (m) => age(m) < 18],
      ['gte', 51, undefined, (m) => age(m) >= 51], ['lte', 24, undefined, (m) => age(m) <= 24], ['between', 30, 45, (m) => age(m) >= 30 && age(m) <= 45],
    ];
    for (const [op, value, value2, pred] of cases) {
      const r = await runAll({ conditions: [SCOPE, { field: 'age', op, value, value2 }] });
      expect([op, serials(r)]).toEqual([op, expectSerials(tApproved.filter(pred))]);
    }
    const s = tApproved.map((m) => m.serialNo);
    const lo = s[2], hi = s[6];
    const r = await runAll({ conditions: [SCOPE, { field: 'serialNo', op: 'between', value: lo, value2: hi }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => m.serialNo >= lo && m.serialNo <= hi)));
  });

  it('7. date filters (on, before, after, between)', async () => {
    const d = (m: TM) => ymd(m.dateOfBirth)!;
    const cases: [string, string, string | undefined, (m: TM) => boolean][] = [
      ['on', '1975-03-12', undefined, (m) => d(m) === '1975-03-12'], ['before', '1960-01-01', undefined, (m) => d(m) < '1960-01-01'],
      ['after', '2005-01-01', undefined, (m) => d(m) > '2005-01-01'], ['between', '1980-01-01', '1989-12-31', (m) => d(m) >= '1980-01-01' && d(m) <= '1989-12-31'],
    ];
    for (const [op, value, value2, pred] of cases) {
      const r = await runAll({ conditions: [SCOPE, { field: 'dateOfBirth', op, value, value2 }] });
      expect([op, serials(r)]).toEqual([op, expectSerials(tApproved.filter(pred))]);
    }
    const mar = await runAll({ conditions: [SCOPE, { field: 'dateOfMarriage', op: 'after', value: '2010-01-01' }] });
    expect(serials(mar)).toEqual(expectSerials(tApproved.filter((m) => m.dateOfMarriage && ymd(m.dateOfMarriage)! > '2010-01-01')));
    const today = ymd(new Date())!;
    const reg = await runAll({ conditions: [SCOPE, { field: 'submittedAt', op: 'on', value: today }] });
    expect(serials(reg)).toEqual(expectSerials(tApproved.filter((m) => ymd(m.submittedAt) === today)));
    const before = await run({ conditions: [SCOPE, { field: 'submittedAt', op: 'before', value: '2000-01-01' }] });
    expect(before.total).toBe(0);
  });

  it('8. dropdown (is, is not, is any of) and yes/no filters', async () => {
    const g = (m: TM) => m.gender.code;
    let r = await runAll({ conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'FEMALE') }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => g(m) === 'FEMALE')));
    r = await runAll({ conditions: [SCOPE, { field: 'gender', op: 'isNot', value: o('GENDER', 'MALE') }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => g(m) !== 'MALE')));
    r = await runAll({ conditions: [SCOPE, { field: 'occupation', op: 'anyOf', value: [o('OCCUPATION', 'GOVT'), o('OCCUPATION', 'RETIRED')] }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => ['GOVT', 'RETIRED'].includes(m.occupation?.code ?? ''))));
    r = await runAll({ conditions: [SCOPE, { field: 'occupation', op: 'isNot', value: o('OCCUPATION', 'GOVT') }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => m.occupation?.code !== 'GOVT'))); // includes "not recorded"
    r = await runAll({ conditions: [SCOPE, { field: 'relationship', op: 'is', value: 'HEAD' }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => m.isHead)));
    r = await runAll({ conditions: [SCOPE, { field: 'status', op: 'anyOf', value: ['PENDING', 'CORRECTION_REQUESTED'] }] });
    expect(serials(r)).toEqual(expectSerials(all.filter((m) => m.isTestData && ['PENDING', 'CORRECTION_REQUESTED'].includes(m.status))));
    for (const [op, b] of [['yes', true], ['no', false]] as const) {
      r = await runAll({ conditions: [SCOPE, { field: 'agricultureLand', op }] });
      expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => m.agricultureLand === b)));
    }
  });

  it('9. location cascade (district → taluk → gram panchayat → village), native and present independent', async () => {
    const mys = await loc('district', 'Mysuru');
    const taluks = (await c.http().get(`${API}/reports/field-options?field=presentTaluk&parent=${mys}`).set(auth(tok)).expect(200)).body.items;
    const dbTaluks = await c.prisma.taluk.findMany({ where: { districtId: mys } });
    expect(taluks.map((x: { value: string }) => x.value).sort()).toEqual(dbTaluks.map((t) => t.id).sort());
    const hunsur = await loc('taluk', 'Hunsur', mys);
    const gps = (await c.http().get(`${API}/reports/field-options?field=nativeGramPanchayat&parent=${hunsur}`).set(auth(tok)).expect(200)).body.items;
    expect(gps.length).toBe(await c.prisma.gramPanchayat.count({ where: { talukId: hunsur } }));
    const bilikere = await loc('gramPanchayat', 'Bilikere', hunsur);
    const manu = await loc('village', 'Manuganahalli', bilikere);
    const r = await runAll({ conditions: [SCOPE, { field: 'presentDistrict', op: 'is', value: mys }, { field: 'presentTaluk', op: 'is', value: hunsur }, { field: 'presentGramPanchayat', op: 'is', value: bilikere }, { field: 'presentVillage', op: 'is', value: manu }] });
    expect(serials(r)).toEqual(expectSerials(tApproved.filter((m) => m.presentVillageId === manu)));
    expect(r.total).toBeGreaterThan(0);
    // native Mysuru but living in Bengaluru Urban
    const ben = await loc('district', 'Bengaluru Urban');
    const n = await runAll({ columns: ['serialNo', 'nativeDistrict', 'presentDistrict'], conditions: [SCOPE, { field: 'nativeDistrict', op: 'is', value: mys }, { field: 'presentDistrict', op: 'is', value: ben }] });
    expect(n.total).toBeGreaterThan(0);
    expect(serials(n)).toEqual(expectSerials(tApproved.filter((m) => m.nativeDistrictId === mys && m.presentDistrictId === ben)));
    for (const row of n.items) expect(row).toMatchObject({ nativeDistrict: 'Mysuru', presentDistrict: 'Bengaluru Urban' });
    expect(n.applied.conditions.map((x) => x.values[0])).toEqual(['TEST DATA', 'Mysuru', 'Bengaluru Urban']);
  });

  it('10. multiple filters combined with AND', async () => {
    const ben = await loc('district', 'Bengaluru Urban');
    const r = await runAll({ combinator: 'AND', conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'MALE') }, { field: 'age', op: 'gte', value: 30 }, { field: 'presentDistrict', op: 'is', value: ben }] });
    const want = tApproved.filter((m) => m.gender.code === 'MALE' && ageOn(m.dateOfBirth) >= 30 && m.presentDistrictId === ben);
    expect(want.length).toBeGreaterThan(0);
    expect(serials(r)).toEqual(expectSerials(want));
  });

  it('11. multiple filters combined with OR', async () => {
    const r = await runAll({ combinator: 'OR', conditions: [{ field: 'gender', op: 'is', value: o('GENDER', 'OTHER') }, { field: 'fullName', op: 'contains', value: 'sowmya' }, { field: 'gotraBedagu', op: 'eq', value: 'Gautama' }] });
    const want = all.filter((m) => m.status === 'APPROVED' && (m.gender.code === 'OTHER' || m.fullName.toLowerCase().includes('sowmya') || m.gotraBedagu?.toLowerCase() === 'gautama'));
    expect(want.length).toBeGreaterThan(2);
    expect(serials(r)).toEqual(expectSerials(want));
  });

  it('12. sorting (asc/desc) by name, age, serial number, district, registration date', async () => {
    const name = await runAll({ columns: ['serialNo', 'fullName'], conditions: [SCOPE], sort: { field: 'fullName', dir: 'desc' } });
    const names = name.items.map((x) => String(x.fullName).toLowerCase());
    expect(names).toEqual([...names].sort((a, b) => b.localeCompare(a)));
    const age = await runAll({ columns: ['serialNo', 'age', 'dateOfBirth'], conditions: [SCOPE], sort: { field: 'age', dir: 'asc' } });
    const dobs = age.items.map((x) => String(x.dateOfBirth));
    expect(dobs).toEqual([...dobs].sort().reverse());
    const sn = await runAll({ columns: ['serialNo'], conditions: [SCOPE], sort: { field: 'serialNo', dir: 'desc' } });
    expect(sn.items.map((x) => x.serialNo)).toEqual(expectSerials(tApproved).reverse());
    const dist = await runAll({ columns: ['serialNo', 'presentDistrict'], conditions: [SCOPE], sort: { field: 'presentDistrict', dir: 'asc' } });
    const ds = dist.items.map((x) => String(x.presentDistrict));
    expect(ds).toEqual([...ds].sort((a, b) => a.localeCompare(b)));
    await run({ sort: { field: 'notAField' } }, tok, 422);
  });

  it('13. grouping with counts, overall total, configurable age groups, two levels, families', async () => {
    const g = await run({ columns: ['serialNo', 'fullName'], conditions: [SCOPE], groupBy: ['gender'] });
    for (const grp of g.groups) expect(grp.count).toBe(tApproved.filter((m) => m.gender.label === grp.label).length);
    expect(g.groups.reduce((s, x) => s + x.count, 0)).toBe(g.total);
    expect(g.columns[0]).toMatchObject({ key: 'group_gender', label: 'Gender' });
    const a = await run({ conditions: [SCOPE], groupBy: ['ageGroup'], ageGroups: [{ from: 0, to: 30 }, { from: 31, to: null }] });
    expect(a.groups.map((x) => x.label)).toEqual(['0-30', '31+']);
    expect(a.groups[0].count).toBe(tApproved.filter((m) => ageOn(m.dateOfBirth) <= 30).length);
    expect(a.groups[1].count).toBe(tApproved.filter((m) => ageOn(m.dateOfBirth) >= 31).length);
    const d = await runAll({ conditions: [SCOPE], groupBy: ['presentDistrict', 'gender'], columns: ['serialNo', 'fullName'] });
    for (const grp of d.groups) expect(grp.count).toBe(tApproved.filter((m) => `${m.presentDistrict.name} / ${m.gender.label}` === grp.label).length);
    // rows come out group by group
    const seq = d.items.map((x) => `${x.group_presentDistrict} / ${x.group_gender}`);
    expect(seq.filter((v, i) => i === 0 || v !== seq[i - 1])).toEqual(d.groups.map((x) => x.label));
    const f = await run({ entity: 'families', conditions: [SCOPE], groupBy: ['district'] });
    expect(f.groups.reduce((s, x) => s + x.count, 0)).toBe(f.total);
    expect(f.groups.reduce((s, x) => s + (x.memberTotal ?? 0), 0)).toBe(f.memberTotal);
    await run({ groupBy: ['ageGroup'], ageGroups: [{ from: 0, to: 30 }, { from: 25, to: 40 }] }, tok, 422);
  });

  it('14. clear filters: same type, columns, sort and grouping without conditions', async () => {
    const cfg = { entity: 'members', columns: ['serialNo', 'fullName', 'gender'], sort: { field: 'fullName', dir: 'asc' }, groupBy: ['gender'] };
    const filtered = await run({ ...cfg, conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'FEMALE') }] });
    const cleared = await run({ ...cfg, conditions: [] });
    expect(cleared.columns).toEqual(filtered.columns);
    expect(cleared.total).toBe(all.filter((m) => m.status === 'APPROVED').length);
    expect(cleared.total).toBeGreaterThan(filtered.total);
    expect(cleared.groups.length).toBeGreaterThan(1);
  });

  it('15. clear columns: filters kept, no columns → default column set', async () => {
    const r = await run({ columns: [], conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'FEMALE') }] });
    expect(r.columns.map((x) => x.key)).toEqual(['serialNo', 'memberCode', 'fullName', 'gender', 'age', 'presentDistrict', 'presentTaluk', 'presentVillage', 'status']);
    expect(r.total).toBe(tApproved.filter((m) => m.gender.code === 'FEMALE').length);
  });

  it('16. reset all: an empty configuration is the default person report', async () => {
    const r = await run({});
    expect(r.columns.map((x) => x.key)).toEqual(['serialNo', 'memberCode', 'fullName', 'gender', 'age', 'presentDistrict', 'presentTaluk', 'presentVillage', 'status']);
    expect(r.groups).toEqual([]);
    expect(r.total).toBe(all.filter((m) => m.status === 'APPROVED').length);
    expect(r.items.map((x) => x.serialNo)).toEqual(all.filter((m) => m.status === 'APPROVED').slice(0, 50).map((m) => m.serialNo));
  });

  it('17. pagination', async () => {
    const pages: number[] = [];
    const first = await run({ conditions: [SCOPE], pageSize: 7, page: 1 });
    for (let p = 1; p <= Math.ceil(first.total / 7); p++) {
      const r = await run({ conditions: [SCOPE], pageSize: 7, page: p });
      expect(r.items.length).toBe(Math.min(7, first.total - (p - 1) * 7));
      pages.push(...r.items.map((x) => x.serialNo as number));
    }
    expect(pages).toEqual(expectSerials(tApproved));
    expect((await run({ conditions: [SCOPE], pageSize: 7, page: 99 })).items).toEqual([]);
    const grouped = await run({ conditions: [SCOPE], groupBy: ['gender'], pageSize: 5, page: 2 });
    expect(grouped.items.length).toBe(5);
    await run({ pageSize: 500 }, tok, 422);
  });

  it('18. total counts are totals of all matches, not of the page', async () => {
    for (const ps of [1, 5, 200]) expect((await run({ conditions: [SCOPE], pageSize: ps })).total).toBe(tApproved.length);
    const fams = await run({ entity: 'families', pageSize: 1 });
    expect(fams.total).toBe(await c.prisma.family.count());
  });

  it('19. Excel export: real workbook, headings, typed cells, exactly the run result', async () => {
    const cfg = { columns: ['serialNo', 'fullName', 'dateOfBirth', 'age', 'postalAddress', 'gender'], conditions: [SCOPE, { field: 'age', op: 'gte', value: 18 }], groupBy: ['gender'], sort: { field: 'age', dir: 'desc' } };
    const r = await runAll(cfg);
    const res = await xlsx(cfg);
    expect(res.headers['content-type']).toMatch(/spreadsheetml/);
    expect(res.headers['content-disposition']).toMatch(/attachment; filename="member-report-\d{4}-\d{2}-\d{2}\.xlsx"/);
    expect(res.headers['x-report-total']).toBe(String(r.total));
    const wb = await readXlsx(res.body as Buffer);
    expect(wb.worksheets.map((w) => w.name)).toEqual(['Person report', 'Group totals', 'Report details']);
    const rows = sheetRows(wb.worksheets[0]);
    expect(rows[0]).toEqual(r.columns.map((x) => x.label));
    expect(rows.length - 1).toBe(r.total);
    expect(rows.slice(1).map((row) => row.map(fromXlsx))).toEqual(r.items.map((it) => r.columns.map((col) => it[col.key] ?? null)));
    const ws = wb.worksheets[0];
    expect(typeof ws.getCell('D2').value).toBe('number'); // Age
    expect(ws.getCell('C2').value).toBeInstanceOf(Date); // Date of Birth
    expect(ws.getCell('C2').numFmt).toBe('dd-mm-yyyy');
    const gt = sheetRows(wb.worksheets[1]);
    expect(gt.slice(1, -1)).toEqual(r.groups.map((g) => [g.label, g.count]));
    expect(gt[gt.length - 1]).toEqual(['Overall total', r.total]);
  });

  it('20. CSV export: UTF-8 with BOM, escaping, exactly the run result; formula guard', async () => {
    const cfg = { columns: ['serialNo', 'fullName', 'postalAddress', 'dateOfBirth', 'age', 'remarks'], conditions: [SCOPE] };
    const r = await runAll(cfg);
    const res = await csv(cfg);
    expect(res.headers['content-type']).toMatch(/text\/csv; charset=utf-8/);
    const buf = res.body as Buffer;
    expect([...buf.subarray(0, 3)]).toEqual([0xef, 0xbb, 0xbf]);
    const text = buf.toString('utf8').slice(1);
    expect(text).toContain('"TEST DATA, House 1,'); // commas are quoted
    expect(text).toContain('—'); // UTF-8 kept (em dash in the remarks)
    const rows = parseCsv(text);
    expect(rows[0]).toEqual(r.columns.map((x) => x.label));
    expect(rows.slice(1)).toEqual(r.items.map((it) => r.columns.map((col) => asCsv(it[col.key]))));
    // escaping and formula-injection protection of the writer itself
    expect(csvCell('a "b", c\nd', 'text')).toBe('"a ""b"", c\nd"');
    expect(csvCell('=SUM(A1)', 'text')).toBe("'=SUM(A1)");
    expect(csvCell('+91 98450', 'text')).toBe("'+91 98450");
    expect(csvCell('@cmd', 'text')).toBe("'@cmd");
    expect(guard('-5')).toBe("'-5");
    expect(csvCell(42, 'int')).toBe('42');
  });

  it('21. exports contain the full matching dataset, never just the current page (people and the three family variants)', async () => {
    const r = await run({ page: 2, pageSize: 5 });
    const approved = all.filter((m) => m.status === 'APPROVED').length;
    expect(r.total).toBe(approved);
    const rows = parseCsv((await csv({ page: 2, pageSize: 5 })).body.toString('utf8').slice(1));
    expect(rows.length - 1).toBe(approved);
    const x = sheetRows((await readXlsx((await xlsx({})).body)).worksheets[0]);
    expect(x.length - 1).toBe(approved);

    const fams = await c.prisma.family.findMany({ include: { members: { where: { status: { not: 'REJECTED' } } } } });
    const nMembers = fams.reduce((s, f) => s + f.members.length, 0);
    const nComplete = fams.reduce((s, f) => s + Math.max(1, f.members.length), 0);
    const fr = await runAll({ entity: 'families' });
    const summary = parseCsv((await csv({ entity: 'families', variant: 'summary' })).body.toString('utf8').slice(1));
    expect(summary.length - 1).toBe(fams.length);
    expect(summary.slice(1)).toEqual(fr.items.map((it) => fr.columns.map((col) => asCsv(it[col.key]))));
    const mem = parseCsv((await csv({ entity: 'families', variant: 'members' })).body.toString('utf8').slice(1));
    expect(mem[0]).toEqual(['Family ID', 'Family Serial Number', 'Person ID', 'Full Name', 'Family Relationship', 'Gender', 'Age', 'Mobile Number', 'Registration Status']);
    expect(mem.length - 1).toBe(nMembers);
    const comp = await readXlsx((await xlsx({ entity: 'families', variant: 'complete' })).body);
    const cr = sheetRows(comp.worksheets[0]);
    expect(cr.length - 1).toBe(nComplete);
    expect(cr[0].slice(0, 10)).toEqual(fr.columns.map((x) => x.label));
  });

  it('22. sensitive field access: masked Aadhaar only with reports.viewSensitive, never the full number, audited without values', async () => {
    const v = c.tokens.viewer;
    const vm = (await c.http().get(`${API}/reports/metadata`).set(auth(v)).expect(200)).body;
    expect(vm.member.categories.flatMap((x: { fields: { key: string }[] }) => x.fields.map((f) => f.key))).not.toContain('aadhaar');
    await run({ columns: ['fullName', 'aadhaar'] }, v, 403);
    await run({ conditions: [{ field: 'aadhaar', op: 'eq', value: '234567890123' }] }, v, 403);
    const before = await c.prisma.auditLog.count({ where: { action: 'reports.viewSensitive' } });
    const withA = await run({ columns: ['serialNo', 'fullName', 'aadhaar'], conditions: [SCOPE, { field: 'fullName', op: 'eq', value: 'Ramesh Krishnappa' }] });
    const rec = await c.prisma.member.findFirstOrThrow({ where: { serialNo: Number(withA.items[0].serialNo) } });
    const number = decrypt(rec.aadhaarEncrypted!)!;
    expect(number).toMatch(/^\d{12}$/);
    // The report shows only the masked form, never the full number.
    expect(withA.items[0].aadhaar).toBe(`XXXX XXXX ${number.slice(-4)}`);
    // filter by the exact number (hash lookup)
    const byA = await run({ columns: ['serialNo'], conditions: [{ field: 'aadhaar', op: 'eq', value: number }] });
    expect(byA.items.map((x) => x.serialNo)).toEqual([withA.items[0].serialNo]);
    expect(byA.applied.conditions[0].values).toEqual(['(hidden)']);
    const plain = (await csv({ conditions: [SCOPE] })).body.toString('utf8');
    expect(plain).not.toContain(number);
    expect(plain).not.toContain('Aadhaar');
    const sens = (await csv({ columns: ['serialNo', 'aadhaar'], conditions: [{ field: 'aadhaar', op: 'eq', value: number }] })).body.toString('utf8');
    expect(sens).toContain(`XXXX XXXX ${number.slice(-4)}`);
    expect(sens).not.toContain(number);
    const logs = await c.prisma.auditLog.findMany({ where: { action: { in: ['reports.viewSensitive', 'reports.export'] } } });
    expect(logs.filter((l) => l.action === 'reports.viewSensitive').length).toBeGreaterThanOrEqual(before + 2);
    for (const l of logs) expect(JSON.stringify(l)).not.toContain(number);
    await csv({ columns: ['aadhaar'] }, v, 403);
  });

  it('23. role-based permissions (view, run, export, families, sensitive)', async () => {
    const sup = c.tokens.super;
    const mk = async (name: string, permissions: string[]) => {
      const role = await c.http().post(`${API}/roles`).set(auth(sup)).send({ name, permissions }).expect(201);
      const email = `${name.toLowerCase().replace(/\W+/g, '.')}@dmst.local`;
      await c.http().post(`${API}/admins`).set(auth(sup)).send({ name, email, password: 'Passw0rd!x', roleId: role.body.id }).expect(201);
      return (await c.http().post(`${API}/auth/login`).send({ email, password: 'Passw0rd!x' }).expect(200)).body.accessToken as string;
    };
    const viewOnly = await mk('Report Viewer Only', ['reports.read']);
    await c.http().get(`${API}/reports/metadata`).set(auth(viewOnly)).expect(200);
    await c.http().get(`${API}/reports/templates`).set(auth(viewOnly)).expect(200);
    await run({}, viewOnly, 403);
    await csv({}, viewOnly, 403);
    const noFamily = await mk('Report Runner No Families', ['reports.read', 'reports.create', 'reports.export']);
    await run({}, noFamily, 200);
    await run({ entity: 'families' }, noFamily, 403);
    await csv({ entity: 'families' }, noFamily, 403);
    await csv({}, noFamily, 200);
    await xlsx({}, noFamily, 200);
    const m = (await c.http().get(`${API}/reports/metadata`).set(auth(noFamily)).expect(200)).body;
    expect(m.permissions).toEqual({ view: true, run: true, export: true, viewSensitive: false, families: false });
    // seeded roles: Viewer may view and run but not export; DEO has no reports
    await run({}, c.tokens.viewer, 200);
    await csv({}, c.tokens.viewer, 403);
    await xlsx({}, c.tokens.viewer, 403);
    await c.http().get(`${API}/reports/metadata`).set(auth(c.tokens.deo)).expect(403);
    await run({}, c.tokens.deo, 403);
  });

  it('24. empty results', async () => {
    const r = await run({ conditions: [SCOPE, { field: 'fullName', op: 'eq', value: "x'; DROP TABLE \"Member\"; --" }], groupBy: ['gender'] });
    expect(r).toMatchObject({ total: 0, items: [], groups: [] });
    expect(await c.prisma.member.count()).toBeGreaterThan(0);
    const rows = parseCsv((await csv({ conditions: [SCOPE, { field: 'fullName', op: 'eq', value: 'no such person' }] })).body.toString('utf8').slice(1));
    expect(rows.length).toBe(1);
    const x = await readXlsx((await xlsx({ conditions: [SCOPE, { field: 'fullName', op: 'eq', value: 'no such person' }] })).body);
    expect(sheetRows(x.worksheets[0]).length).toBe(1);
    const f = await run({ entity: 'families', conditions: [{ field: 'familyCode', op: 'eq', value: 'NONE-0000' }] });
    expect(f.total).toBe(0);
  });

  it('25. export after a filter change uses the new configuration', async () => {
    const a = { columns: ['serialNo', 'fullName'], conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'MALE') }] };
    const b = { columns: ['serialNo', 'fullName', 'gender'], conditions: [SCOPE, { field: 'gender', op: 'is', value: o('GENDER', 'FEMALE') }] };
    await run(a);
    const rb = await runAll(b);
    const rows = parseCsv((await csv(b)).body.toString('utf8').slice(1));
    expect(rows[0]).toEqual(['Automatic Serial Number', 'Full Name', 'Gender']);
    expect(rows.slice(1).map((x) => Number(x[0]))).toEqual(rb.items.map((x) => x.serialNo));
    expect(rows.slice(1).every((x) => x[2] === 'Female')).toBe(true);
  });

  it('rejects incomplete or invalid filters with 422 and per-row messages', async () => {
    const bad = async (cond: Body, key: string) => {
      const r = await c.http().post(`${API}/reports/run`).set(auth(tok)).send({ conditions: [cond] }).expect(422);
      expect(Object.keys(r.body.error.details.fields)).toContain(key);
    };
    await bad({ field: 'fullName', op: 'contains' }, 'conditions.0.value');
    await bad({ field: 'fullName', op: 'contains', value: '   ' }, 'conditions.0.value');
    await bad({ field: 'nope', op: 'eq', value: 'x' }, 'conditions.0.field');
    await bad({ field: 'age', op: 'contains', value: 'x' }, 'conditions.0.op');
    await bad({ field: 'age', op: 'between', value: 40, value2: 20 }, 'conditions.0.value');
    await bad({ field: 'dateOfBirth', op: 'on', value: '2020-02-30' }, 'conditions.0.value');
    await bad({ field: 'gender', op: 'anyOf', value: [] }, 'conditions.0.value');
    await bad({ field: 'status', op: 'is', value: 'HACKED' }, 'conditions.0.value');
    await bad({ field: 'familySize', op: 'eq', value: 2 }, 'conditions.0.field');
    const r = await c.http().post(`${API}/reports/run`).set(auth(tok)).send({ columns: ['fullName', 'password'] }).expect(422);
    expect(r.body.error.details.fields.columns).toMatch(/Unknown column/);
  });
});

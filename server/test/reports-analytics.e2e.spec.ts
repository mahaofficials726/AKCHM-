// Reports & analytics (/reports/analytics/*). Runs after the admin suite, on
// whatever persons it registered. Every expected number is computed directly
// from the database with Prisma, never by the endpoint under test.
import 'reflect-metadata';
import * as ExcelJS from 'exceljs';
import { decrypt } from '../src/common/crypto';
import { ageOn } from '../src/common/list';
import { auth, Ctx, setup } from './helpers';

const API = '/api/v1/reports/analytics';
let c: Ctx;
let tok: string;
const bin = (res: { on: (e: string, cb: (c?: Buffer) => void) => void }, cb: (e: null, b: Buffer) => void) => { const ch: Buffer[] = []; res.on('data', (x) => ch.push(x!)); res.on('end', () => cb(null, Buffer.concat(ch))); };
const get = async (path: string, query: Record<string, unknown> = {}, token = tok, status = 200) => (await c.http().get(`${API}/${path}`).query(query).set(auth(token)).expect(status)).body;
const file = (query: Record<string, unknown>, token = tok, status = 200) => c.http().get(`${API}/export`).query(query).set(auth(token)).buffer(true).parse(bin).expect(status);

type M = Awaited<ReturnType<typeof load>>[number];
const load = () => c.prisma.member.findMany({ where: { archivedAt: null }, include: { gender: true, maritalStatus: true } });
let approved: M[];

beforeAll(async () => {
  c = await setup();
  tok = c.tokens.admin;
  approved = (await load()).filter((m) => m.status === 'APPROVED');
}, 120_000);
afterAll(async () => { await c?.app.close(); });

describe('Reports & analytics', () => {
  it('summary counts approved persons, families and heads; every breakdown adds up', async () => {
    expect(approved.length).toBeGreaterThan(0);
    const s = await get('summary');
    expect(s.totals).toEqual({
      persons: approved.length,
      familyHeads: approved.filter((m) => m.isHead).length,
      families: new Set(approved.map((m) => m.familyId)).size,
    });
    for (const k of ['byGender', 'byCaste', 'byEducation', 'byOccupation', 'byMaritalStatus', 'byDistrict', 'byTaluk', 'byAgeBand'])
      expect((s[k] as { count: number }[]).reduce((n, x) => n + x.count, 0)).toBe(approved.length);
    const male = approved.filter((m) => m.gender.code === 'MALE').length;
    expect(s.byGender.find((x: { code: string }) => x.code === 'MALE').count).toBe(male);
    const married = approved.filter((m) => m.maritalStatus?.code === 'MARRIED').length;
    expect(s.byMaritalStatus.find((x: { code: string }) => x.code === 'MARRIED').count).toBe(married);
  });

  it('filters combine, and the summary and list always describe the same persons', async () => {
    const m = approved[0];
    const lo = Math.max(0, ageOn(m.dateOfBirth) - 5), hi = ageOn(m.dateOfBirth) + 5;
    const f = { genderId: m.genderId, presentDistrictId: m.presentDistrictId, ageMin: lo, ageMax: hi };
    const expected = approved.filter((x) => x.genderId === m.genderId && x.presentDistrictId === m.presentDistrictId && ageOn(x.dateOfBirth) >= lo && ageOn(x.dateOfBirth) <= hi);
    const s = await get('summary', f);
    const list = await get('persons', { ...f, pageSize: 200 });
    expect(s.totals.persons).toBe(expected.length);
    expect(list.total).toBe(expected.length);
    expect(list.items.map((x: { id: string }) => x.id).sort()).toEqual(expected.map((x) => x.id).sort());
    // a name search narrows it further
    const byName = await get('persons', { ...f, fullName: m.fullName });
    expect(byName.items.every((x: { fullName: string }) => x.fullName.toLowerCase().includes(m.fullName.toLowerCase()))).toBe(true);
  });

  it('registration status widens to every submitted registration', async () => {
    const submitted = (await load()).filter((m) => ['APPROVED', 'PENDING', 'CORRECTION_REQUESTED', 'REJECTED'].includes(m.status));
    expect((await get('summary', { status: 'ALL_SUBMITTED' })).totals.persons).toBe(submitted.length);
  });

  it('pages and sorts the detailed list', async () => {
    const p1 = await get('persons', { pageSize: 2, sort: 'age', dir: 'desc' });
    expect(p1.total).toBe(approved.length);
    expect(p1.items.length).toBe(Math.min(2, approved.length));
    const ages = p1.items.map((x: { age: number }) => x.age);
    expect([...ages].sort((a, b) => b - a)).toEqual(ages);
    expect(Object.keys(p1.items[0])).toEqual(expect.arrayContaining(['serialNo', 'fullName', 'fatherOrHusbandName', 'mobile', 'gender', 'caste', 'age',
      'nativeDistrict', 'nativeTaluk', 'presentDistrict', 'presentTaluk', 'education', 'occupation', 'maritalStatus', 'familyCode']));
  });

  it('never exposes Aadhaar: no column, no export value, no Aadhaar search', async () => {
    const list = await get('persons', { pageSize: 200 });
    for (const row of list.items) expect(Object.keys(row).some((k) => k.toLowerCase().includes('aadhaar'))).toBe(false);
    await get('persons', { aadhaar: '234567890123' }, tok, 403);
    const csv = (await file({ format: 'csv' })).body.toString('utf8');
    expect(csv.toLowerCase()).not.toContain('aadhaar');
    for (const m of approved.filter((x) => x.aadhaarEncrypted)) expect(csv).not.toContain(decrypt(m.aadhaarEncrypted!)!);
  });

  it('exports every matching person (not one page) as CSV, Excel with group totals, and PDF', async () => {
    const csv = (await file({ format: 'csv', pageSize: 1 })).body.toString('utf8').replace(/^﻿/, '').trim().split('\r\n');
    expect(csv[0]).toContain('Sl No.,Name,Father / Husband name,Mobile,Gender,Caste,Age');
    expect(csv.length - 1).toBe(approved.length);

    const x = await file({ format: 'xlsx', breakdown: 'district' });
    expect(x.headers['content-disposition']).toContain('district-wise-report-');
    const wb = new ExcelJS.Workbook();
    await wb.xlsx.load(x.body as unknown as ArrayBuffer);
    expect(wb.worksheets[0].rowCount - 1).toBe(approved.length);
    const totals = wb.getWorksheet('Group totals')!;
    const counts: number[] = [];
    totals.eachRow((r, i) => { if (i > 1 && r.getCell(1).value !== 'Total') counts.push(Number(r.getCell(2).value)); });
    expect(counts.reduce((a, b) => a + b, 0)).toBe(approved.length);
    expect(counts.length).toBe(new Set(approved.map((m) => m.presentDistrictId)).size);

    const pdf = await file({ format: 'pdf', breakdown: 'caste' });
    expect(pdf.headers['content-type']).toBe('application/pdf');
    expect(pdf.headers['content-disposition']).toMatch(/^attachment; filename="caste-wise-report-/);
    expect(pdf.body.subarray(0, 4).toString()).toBe('%PDF');
    const print = await file({ format: 'pdf', inline: 'true' });
    expect(print.headers['content-disposition']).toMatch(/^inline; /);

    const logs = await c.prisma.auditLog.count({ where: { action: 'reports.export', summary: { contains: 'district-wise report' } } });
    expect(logs).toBeGreaterThan(0);
  });

  it('respects permissions: run needs Reports: Create, downloads need Reports: Export', async () => {
    await get('summary', {}, c.tokens.viewer); // viewer may run reports
    await file({ format: 'csv' }, c.tokens.viewer, 403); // but not export them
    await get('summary', {}, c.tokens.deo, 403); // data entry has no reports
    await get('persons', {}, c.tokens.deo, 403);
    await c.http().get(`${API}/summary`).expect(401);
  });
});

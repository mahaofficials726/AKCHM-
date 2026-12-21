import { withVerhoeff } from '../src/common/aadhaar';
import { auth, Ctx, member, setup } from './helpers';

// 1x1 transparent PNG
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=', 'base64');
const API = '/api/v1';

let c: Ctx;
const ids: Record<string, string> = {};

beforeAll(async () => { c = await setup(); });
afterAll(async () => { await c.app.close(); });

describe('1. Admin registration (Data Entry Operator)', () => {
  it('creates a new family with two people, PENDING, serial numbers and computed age', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal', 'Bannerghatta', 'Bannerghatta');
    const res = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({
      members: [
        member(c, anekal, { isHead: true, fullName: 'Ramesh Head', aadhaar: withVerhoeff('23456789012'), maritalStatusId: c.ids.options.MARITAL_STATUS.MARRIED, dateOfMarriage: '2010-02-01' }),
        member(c, anekal, { fullName: 'Lakshmi Spouse', genderId: c.ids.options.GENDER.FEMALE, relationshipId: c.ids.options.RELATIONSHIP.SPOUSE, dateOfBirth: '1990-01-01', mobile: null, occupationId: c.ids.options.OCCUPATION.PRIVATE_SECTOR }),
      ],
    });
    expect(res.status).toBe(201);
    expect(res.body.directlyApproved).toBe(false);
    expect(res.body.family.familyCode).toBeNull();
    const [h, s] = res.body.members;
    expect(h.status).toBe('PENDING');
    expect(h.memberCode).toBeNull();
    expect(h.applicationNo).toMatch(/^APP-\d{4}-\d{6}$/);
    expect(s.serialNo).toBe(h.serialNo + 1);
    expect(h.age).toBeGreaterThanOrEqual(40);
    expect(h.aadhaar.masked).toMatch(/^XXXX XXXX \d{4}$/);
    expect(h.aadhaar.full).toBeNull(); // DEO lacks members.viewSensitive
    ids.family1 = res.body.family.id;
    ids.head1 = h.id;
    ids.spouse1 = s.id;
  });

  it('rejects invalid input with 422 and details.fields', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal');
    const res = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({
      members: [member(c, anekal, { isHead: true, mobile: '12345', aadhaar: '123456789012', maritalStatusId: c.ids.options.MARITAL_STATUS.MARRIED, dateOfMarriage: null })],
    });
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('VALIDATION_FAILED');
    expect(res.body.error.details.fields['members.0.mobile']).toBeDefined();
    const res2 = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({
      members: [member(c, anekal, { isHead: true, aadhaar: '234567890123', maritalStatusId: c.ids.options.MARITAL_STATUS.MARRIED, dateOfMarriage: null })],
    });
    expect(res2.status).toBe(422);
    expect(res2.body.error.details.fields['members.0.aadhaar']).toMatch(/not a valid Aadhaar/);
    expect(res2.body.error.details.fields['members.0.dateOfMarriage']).toBeDefined();
  });

  it('rejects a duplicate Aadhaar with 409', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal');
    const res = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({ members: [member(c, anekal, { isHead: true, aadhaar: withVerhoeff('23456789012') })] });
    expect(res.status).toBe(409);
  });

  it('DEO cannot directly approve (403) and cannot approve in Approvals (403)', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal');
    const r = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({ directApproval: true, members: [member(c, anekal, { isHead: true })] });
    expect(r.status).toBe(403);
    await c.http().post(`${API}/approvals/${ids.head1}/approve`).set(auth(c.tokens.deo)).send({}).expect(403);
  });

  it('saves, lists, resumes and submits a draft', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal', 'Haragadde', 'Haragadde');
    const d = await c.http().post(`${API}/registrations/drafts`).set(auth(c.tokens.deo)).send({ title: 'Half done', members: [{ fullName: 'Draft Person' }] }).expect(201);
    const list = await c.http().get(`${API}/registrations/drafts`).set(auth(c.tokens.deo)).expect(200);
    expect(list.body.items.some((x: { id: string }) => x.id === d.body.id)).toBe(true);
    await c.http().put(`${API}/registrations/drafts/${d.body.id}`).set(auth(c.tokens.deo)).send({ title: 'Complete', members: [member(c, anekal, { isHead: true, fullName: 'Draft Person' })] }).expect(200);
    const sub = await c.http().post(`${API}/registrations/drafts/${d.body.id}/submit`).set(auth(c.tokens.deo)).send({}).expect(201);
    expect(sub.body.members[0].status).toBe('PENDING');
    await c.http().get(`${API}/registrations/drafts/${d.body.id}`).set(auth(c.tokens.deo)).expect(404);
    ids.draftMember = sub.body.members[0].id;
  });
});

describe('2. Application approval issues IDs', () => {
  it('approves the head: Family ID + Person ID in BENG-ANEK-0001-01 format', async () => {
    const q = await c.http().get(`${API}/approvals`).set(auth(c.tokens.officer)).expect(200);
    expect(q.body.items.map((x: { id: string }) => x.id)).toContain(ids.head1);
    const det = await c.http().get(`${API}/approvals/${ids.head1}`).set(auth(c.tokens.officer)).expect(200);
    expect(det.body.history[0].action).toBe('SUBMITTED');
    for (const k of ['fullName', 'fatherOrHusbandName', 'mobile', 'aadhaar', 'gender', 'caste', 'nativePlace', 'presentPlace', 'dateOfBirth', 'gotraBedagu', 'education', 'occupation', 'maritalStatus', 'dateOfMarriage', 'agricultureLand', 'ownSite', 'ownBuilding', 'rdNumber', 'postalAddress', 'remarks', 'serialNo'])
      expect(det.body).toHaveProperty(k);
    const r = await c.http().post(`${API}/approvals/${ids.head1}/approve`).set(auth(c.tokens.officer)).send({ note: 'ok' }).expect(200);
    expect(r.body.memberCode).toBe('BENG-ANEK-0001-01');
    expect(r.body.family.familyCode).toBe('BENG-ANEK-0001');
    expect(r.body.status).toBe('APPROVED');
    const r2 = await c.http().post(`${API}/approvals/${ids.spouse1}/approve`).set(auth(c.tokens.officer)).send({}).expect(200);
    expect(r2.body.memberCode).toBe('BENG-ANEK-0001-02');
    // second family in the same taluk gets serial 0002
    const r3 = await c.http().post(`${API}/approvals/${ids.draftMember}/approve`).set(auth(c.tokens.officer)).send({}).expect(200);
    expect(r3.body.memberCode).toBe('BENG-ANEK-0002-01');
  });

  it('cannot approve twice (409); history records reviewer and date', async () => {
    await c.http().post(`${API}/approvals/${ids.head1}/approve`).set(auth(c.tokens.officer)).send({}).expect(409);
    const h = await c.http().get(`${API}/approvals/${ids.head1}/history`).set(auth(c.tokens.officer)).expect(200);
    const appr = h.body.find((x: { action: string }) => x.action === 'APPROVED');
    expect(appr.reviewer.name).toBe('Test officer');
    expect(new Date(appr.createdAt).getTime()).toBeGreaterThan(0);
  });

  it('reject needs a reason; return for correction then resubmit', async () => {
    const hunsur = await c.ids.loc('MYSU', 'Hunsur', 'Bilikere', 'Bilikere');
    const reg = await c.http().post(`${API}/registrations`).set(auth(c.tokens.deo)).send({ members: [member(c, hunsur, { isHead: true, fullName: 'Hunsur Head' }), member(c, hunsur, { fullName: 'Hunsur Son', relationshipId: c.ids.options.RELATIONSHIP.SON, dateOfBirth: '2010-01-01' })] }).expect(201);
    const [a, b] = reg.body.members;
    const bad = await c.http().post(`${API}/approvals/${a.id}/reject`).set(auth(c.tokens.officer)).send({ reason: '' });
    expect(bad.status).toBe(422);
    expect(bad.body.error.details.fields.reason).toBeDefined();
    const rej = await c.http().post(`${API}/approvals/${b.id}/reject`).set(auth(c.tokens.officer)).send({ reason: 'Duplicate application' }).expect(200);
    expect(rej.body.status).toBe('REJECTED');
    expect(rej.body.lastDecision.reason).toBe('Duplicate application');
    const ret = await c.http().post(`${API}/approvals/${a.id}/return`).set(auth(c.tokens.officer)).send({ reason: 'Fix the date of birth' }).expect(200);
    expect(ret.body.status).toBe('CORRECTION_REQUESTED');
    const re = await c.http().post(`${API}/registrations/${a.id}/resubmit`).set(auth(c.tokens.deo)).send({ dateOfBirth: '1984-04-04' }).expect(200);
    expect(re.body.status).toBe('PENDING');
    expect(re.body.dateOfBirth).toBe('1984-04-04');
    const ok = await c.http().post(`${API}/approvals/${a.id}/approve`).set(auth(c.tokens.officer)).send({}).expect(200);
    expect(ok.body.memberCode).toBe('MYSU-HUNS-0001-01');
    const all = await c.http().get(`${API}/approvals/history?q=Hunsur`).set(auth(c.tokens.officer)).expect(200);
    expect(all.body.items.map((x: { action: string }) => x.action)).toEqual(expect.arrayContaining(['REJECTED', 'CORRECTION_REQUESTED', 'RESUBMITTED', 'APPROVED']));
  });
});

describe('3. Person editing', () => {
  it('edits fields and writes one history row per changed field', async () => {
    const res = await c.http().patch(`${API}/members/${ids.head1}`).set(auth(c.tokens.officer)).send({ fullName: 'Ramesh K Head', remarks: 'edited', ownBuilding: true }).expect(200);
    expect(res.body.fullName).toBe('Ramesh K Head');
    expect(res.body.memberCode).toBe('BENG-ANEK-0001-01'); // ID never changes
    const h = await c.http().get(`${API}/members/${ids.head1}/history`).set(auth(c.tokens.officer)).expect(200);
    const edits = h.body.filter((x: { action: string }) => x.action === 'EDIT');
    expect(edits.map((x: { field: string }) => x.field).sort()).toEqual(['fullName', 'ownBuilding', 'remarks']);
    expect(edits.find((x: { field: string }) => x.field === 'fullName')).toMatchObject({ oldValue: 'Ramesh Head', newValue: 'Ramesh K Head' });
  });

  it('validates edits (422), Viewer cannot edit (403), authorized status + archive work', async () => {
    const r = await c.http().patch(`${API}/members/${ids.head1}`).set(auth(c.tokens.officer)).send({ mobile: '' });
    expect(r.status).toBe(422);
    expect(r.body.error.details.fields.mobile).toBeDefined();
    await c.http().patch(`${API}/members/${ids.head1}`).set(auth(c.tokens.viewer)).send({ remarks: 'x' }).expect(403);
    const s = await c.http().patch(`${API}/members/${ids.head1}/authorized-status`).set(auth(c.tokens.officer)).send({ authorizedStatus: 'INACTIVE' }).expect(200);
    expect(s.body.authorizedStatus).toBe('INACTIVE');
    await c.http().post(`${API}/members/${ids.spouse1}/archive`).set(auth(c.tokens.officer)).send({}).expect(403); // officer lacks members.archive
    await c.http().post(`${API}/members/${ids.spouse1}/archive`).set(auth(c.tokens.admin)).send({ reason: 'moved' }).expect(200);
    const list = await c.http().get(`${API}/members?q=Spouse`).set(auth(c.tokens.viewer)).expect(200);
    expect(list.body.total).toBe(0);
    const arch = await c.http().get(`${API}/members?q=Spouse&archived=only`).set(auth(c.tokens.viewer)).expect(200);
    expect(arch.body.total).toBe(1);
    await c.http().post(`${API}/members/${ids.spouse1}/unarchive`).set(auth(c.tokens.admin)).send({}).expect(200);
  });

  it('searches people by serial no, person ID, family ID, father name, mobile and location', async () => {
    const m = (await c.http().get(`${API}/members/${ids.head1}`).set(auth(c.tokens.viewer)).expect(200)).body;
    const anekal = await c.ids.loc('BENG', 'Anekal', 'Bannerghatta', 'Bannerghatta');
    const qs = [`serialNo=${m.serialNo}`, 'memberCode=BENG-ANEK-0001-01', 'familyCode=BENG-ANEK-0001', `fatherOrHusbandName=${encodeURIComponent(m.fatherOrHusbandName)}`, `mobile=${m.mobile}`,
      `districtId=${anekal.districtId}&talukId=${anekal.talukId}&gramPanchayatId=${anekal.gramPanchayatId}&villageId=${anekal.villageId}`, `q=${m.serialNo}`];
    for (const q of qs) {
      const r = await c.http().get(`${API}/members?${q}`).set(auth(c.tokens.viewer)).expect(200);
      expect(r.body.items.map((x: { id: string }) => x.id)).toContain(ids.head1);
    }
  });
});

describe('4. Admin-created registration with direct approval', () => {
  it('super admin registration is approved immediately with IDs and DIRECT_APPROVED history', async () => {
    const maddur = await c.ids.loc('MAND', 'Maddur', 'Kestur', 'Kestur');
    const r = await c.http().post(`${API}/registrations`).set(auth(c.tokens.super)).send({
      members: [member(c, maddur, { isHead: true, fullName: 'Maddur Head', genderId: c.ids.options.GENDER.FEMALE, dateOfBirth: '1995-01-01', occupationId: c.ids.options.OCCUPATION.AGRICULTURIST })],
    }).expect(201);
    expect(r.body.directlyApproved).toBe(true);
    expect(r.body.members[0].status).toBe('APPROVED');
    expect(r.body.members[0].memberCode).toBe('MAND-MADD-0001-01');
    expect(r.body.members[0].lastDecision.action).toBe('DIRECT_APPROVED');
    ids.family2 = r.body.family.id;
    // add a member to the existing family, routed to Approvals by choice
    const add = await c.http().post(`${API}/registrations/families/${ids.family2}/members`).set(auth(c.tokens.super)).send({
      directApproval: false, members: [member(c, maddur, { fullName: 'Maddur Son', relationshipId: c.ids.options.RELATIONSHIP.SON, dateOfBirth: '2015-05-05', mobile: null })],
    }).expect(201);
    expect(add.body.members[0].status).toBe('PENDING');
    const hist = await c.http().get(`${API}/registrations?q=Maddur`).set(auth(c.tokens.deo)).expect(200);
    expect(hist.body.total).toBe(2);
    const fam = await c.http().get(`${API}/registrations/families/search?q=MAND-MADD-0001`).set(auth(c.tokens.deo)).expect(200);
    expect(fam.body.items[0]).toMatchObject({ familyCode: 'MAND-MADD-0001', headName: 'Maddur Head', memberCount: 2 });
  });
});

describe('5. Family search on different fields', () => {
  it('finds families by family ID, name, mobile, village, gotra, caste, gender+age and property', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal', 'Bannerghatta', 'Bannerghatta');
    const head = (await c.http().get(`${API}/members/${ids.head1}`).set(auth(c.tokens.viewer))).body;
    const o = c.ids.options;
    const cases: [string, string][] = [
      ['familyCode=BENG-ANEK-0001', ids.family1], ['fullName=Ramesh', ids.family1], [`mobile=${head.mobile}`, ids.family1],
      [`villageId=${anekal.villageId}`, ids.family1], ['gotraBedagu=kashyapa', ids.family1], [`casteId=${o.CASTE.CHANNA_DASAR}`, ids.family1],
      [`genderId=${o.GENDER.FEMALE}&ageMin=25&ageMax=40`, ids.family1], ['ownBuilding=true', ids.family1], ['memberCode=BENG-ANEK-0001-02', ids.family1],
      [`occupationId=${o.OCCUPATION.AGRICULTURIST}`, ids.family2], ['familyStatus=APPROVED&q=Maddur', ids.family2],
    ];
    for (const [q, expected] of cases) {
      const r = await c.http().get(`${API}/families?${q}`).set(auth(c.tokens.viewer)).expect(200);
      expect({ q, ids: r.body.items.map((x: { id: string }) => x.id) }).toEqual({ q, ids: expect.arrayContaining([expected]) });
    }
    const neg = await c.http().get(`${API}/families?familyCode=BENG-ANEK-0001&genderId=${o.GENDER.OTHER}`).set(auth(c.tokens.viewer)).expect(200);
    expect(neg.body.total).toBe(0);
    const f = await c.http().get(`${API}/families/${ids.family1}`).set(auth(c.tokens.viewer)).expect(200);
    expect(f.body.familyCode).toBe('BENG-ANEK-0001');
    expect(f.body.head.fullName).toBe('Ramesh K Head');
    expect(f.body.members.length).toBe(2);
  });

  it('Aadhaar filter only for families.viewSensitive (matched by hash)', async () => {
    const a = withVerhoeff('23456789012');
    await c.http().get(`${API}/families?aadhaar=${a}`).set(auth(c.tokens.viewer)).expect(403);
    const r = await c.http().get(`${API}/families?aadhaar=${a}`).set(auth(c.tokens.super)).expect(200);
    expect(r.body.items.map((x: { id: string }) => x.id)).toEqual([ids.family1]);
    const det = await c.http().get(`${API}/families/${ids.family1}`).set(auth(c.tokens.super)).expect(200);
    expect(det.body.members.find((m: { id: string }) => m.id === ids.head1).aadhaar.full).toBe(a);
  });
});

describe('6–7. Reports: age/gender, district/village', () => {
  it('male people aged 25–45 in a district+village grouped by occupation', async () => {
    const anekal = await c.ids.loc('BENG', 'Anekal', 'Bannerghatta', 'Bannerghatta');
    const r = await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({
      columns: ['memberCode', 'fullName', 'age', 'gender', 'occupation', 'presentVillage'],
      filters: { genderId: c.ids.options.GENDER.MALE, ageMin: 25, ageMax: 45, districtId: anekal.districtId, villageId: anekal.villageId },
      groupBy: ['occupation'], sort: { field: 'fullName', dir: 'asc' },
    }).expect(200);
    expect(r.body.total).toBeGreaterThanOrEqual(1);
    for (const row of r.body.items) { expect(row.gender).toBe('Male'); expect(row.age).toBeGreaterThanOrEqual(25); expect(row.age).toBeLessThanOrEqual(45); expect(row.presentVillage).toBe('Bannerghatta'); }
    expect(r.body.groups.reduce((s: number, g: { count: number }) => s + g.count, 0)).toBe(r.body.total);
    expect(r.body.groups[0].key).toHaveProperty('occupation');
  });

  it('gender and age-band group totals match approved people', async () => {
    const g = await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({ groupBy: ['gender'], columns: ['fullName'] }).expect(200);
    const approved = await c.prisma.member.count({ where: { status: 'APPROVED', archivedAt: null } });
    expect(g.body.total).toBe(approved);
    expect(g.body.groups.find((x: { label: string }) => x.label === 'Female').count).toBeGreaterThanOrEqual(2);
    const a = await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({ groupBy: ['ageBand'], filters: { ageMax: 17 } }).expect(200);
    expect(a.body.groups.every((x: { label: string }) => x.label === '0-17')).toBe(true);
  });

  it('district-wise and village-wise family report (family ID, head, total people)', async () => {
    const d = await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({ groupBy: ['presentDistrict'] }).expect(200);
    expect(d.body.groups.map((x: { label: string }) => x.label)).toEqual(expect.arrayContaining(['Bengaluru Urban', 'Mandya', 'Mysuru']));
    const v = await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({ entity: 'families', columns: ['familyCode', 'headName', 'memberCount'], groupBy: ['village'] }).expect(200);
    const row = v.body.items.find((x: { familyCode: string }) => x.familyCode === 'BENG-ANEK-0001');
    expect(row).toMatchObject({ headName: 'Ramesh K Head', memberCount: 2, group_village: 'Bannerghatta' });
  });

  it('Aadhaar column requires reports.viewSensitive; catalogue lists categories A–G', async () => {
    await c.http().post(`${API}/reports/query`).set(auth(c.tokens.viewer)).send({ columns: ['fullName', 'aadhaar'] }).expect(403);
    await c.http().post(`${API}/reports/query`).set(auth(c.tokens.super)).send({ columns: ['fullName', 'aadhaar'] }).expect(200);
    const cat = await c.http().get(`${API}/reports/catalogue`).set(auth(c.tokens.viewer)).expect(200);
    expect(cat.body.categories.map((x: { key: string }) => x.key)).toEqual(['A', 'B', 'C', 'D', 'E', 'F', 'G']);
  });
});

describe('8. Excel and CSV exports', () => {
  const bin = (res: { on: (e: string, cb: (c?: Buffer) => void) => void }, cb: (e: null, b: Buffer) => void) => { const chunks: Buffer[] = []; res.on('data', (x) => chunks.push(x!)); res.on('end', () => cb(null, Buffer.concat(chunks))); };

  it('people CSV and XLSX with permission check and audit row', async () => {
    const csv = await c.http().get(`${API}/members/export?format=csv&familyCode=BENG-ANEK-0001`).set(auth(c.tokens.super)).expect(200);
    expect(csv.headers['content-type']).toMatch(/text\/csv/);
    expect(csv.headers['content-disposition']).toMatch(/attachment; filename="members-.*\.csv"/);
    expect(csv.text).toContain('Person ID');
    expect(csv.text).toContain('BENG-ANEK-0001-01');
    expect(csv.text).not.toContain(withVerhoeff('23456789012')); // no Aadhaar unless includeSensitive
    const withA = await c.http().get(`${API}/members/export?format=csv&familyCode=BENG-ANEK-0001&includeSensitive=true`).set(auth(c.tokens.super)).expect(200);
    expect(withA.text).toContain(withVerhoeff('23456789012'));
    const x = await c.http().get(`${API}/members/export?format=xlsx`).set(auth(c.tokens.super)).buffer(true).parse(bin).expect(200);
    expect((x.body as Buffer).subarray(0, 2).toString()).toBe('PK');
    await c.http().get(`${API}/members/export?format=csv`).set(auth(c.tokens.viewer)).expect(403);
    expect(await c.prisma.auditLog.count({ where: { action: 'members.export' } })).toBeGreaterThanOrEqual(3);
  });

  it('families (filtered, all people, single) and report exports', async () => {
    const f = await c.http().get(`${API}/families/export?format=csv&districtId=${(await c.ids.loc('BENG', 'Anekal')).districtId}`).set(auth(c.tokens.admin)).expect(200);
    expect(f.text).toContain('BENG-ANEK-0001');
    const fm = await c.http().get(`${API}/families/export?format=xlsx&scope=members`).set(auth(c.tokens.admin)).buffer(true).parse(bin).expect(200);
    expect((fm.body as Buffer).subarray(0, 2).toString()).toBe('PK');
    const one = await c.http().get(`${API}/families/${ids.family1}/export?format=pdf`).set(auth(c.tokens.admin)).buffer(true).parse(bin).expect(200);
    expect((one.body as Buffer).subarray(0, 4).toString()).toBe('%PDF');
    const rep = await c.http().post(`${API}/reports/export`).set(auth(c.tokens.admin)).send({ format: 'xlsx', groupBy: ['gender'] }).buffer(true).parse(bin).expect(200);
    expect((rep.body as Buffer).subarray(0, 2).toString()).toBe('PK');
    const repCsv = await c.http().get(`${API}/reports/export?format=csv&query=${encodeURIComponent(JSON.stringify({ columns: ['memberCode', 'fullName'] }))}`).set(auth(c.tokens.admin)).expect(200);
    expect(repCsv.text.split('\r\n')[0]).toContain('Person ID');
    await c.http().get(`${API}/families/export?format=csv`).set(auth(c.tokens.viewer)).expect(403);
    await c.http().post(`${API}/reports/export`).set(auth(c.tokens.viewer)).send({ format: 'csv' }).expect(403);
    const pdf = await c.http().get(`${API}/members/${ids.head1}/print`).set(auth(c.tokens.viewer)).buffer(true).parse(bin).expect(200);
    expect((pdf.body as Buffer).subarray(0, 4).toString()).toBe('%PDF');
  });
});

describe('9. Role-specific CRUD permissions, delegation, super-admin lockout', () => {
  it('enforces permissions with 403 for each role', async () => {
    const cases: [keyof Ctx['tokens'], string, string, number][] = [
      ['viewer', 'get', '/roles', 403], ['viewer', 'post', '/roles', 403], ['deo', 'get', '/roles', 403], ['deo', 'get', '/approvals', 403],
      ['deo', 'get', '/reports/catalogue', 403], ['officer', 'get', '/settings', 403], ['officer', 'get', '/approvals', 200],
      ['viewer', 'get', '/members', 200], ['viewer', 'post', '/registrations', 403], ['viewer', 'get', '/dashboard/summary', 200],
      ['admin', 'get', '/roles', 200], ['admin', 'get', '/audit-logs', 200], ['viewer', 'get', '/audit-logs', 403],
    ];
    for (const [who, method, path, code] of cases) {
      const r = await (c.http() as unknown as Record<string, (p: string) => import('supertest').Test>)[method](`${API}${path}`).set(auth(c.tokens[who])).send({});
      expect({ who, method, path, status: r.status }).toEqual({ who, method, path, status: code });
      if (code === 403) expect(r.body.error.code).toBe('FORBIDDEN');
    }
    await c.http().get(`${API}/members`).expect(401);
  });

  it('role CRUD as administrator; delete needs roles.delete', async () => {
    const created = await c.http().post(`${API}/roles`).set(auth(c.tokens.admin)).send({ name: 'Report Clerk', permissions: ['reports.read', 'reports.export'] }).expect(201);
    expect(created.body.permissions).toEqual(['reports.export', 'reports.read']);
    const upd = await c.http().put(`${API}/roles/${created.body.id}/permissions`).set(auth(c.tokens.admin)).send({ permissions: ['reports.read', 'dashboard.read'] }).expect(200);
    expect(upd.body.permissions).toEqual(['dashboard.read', 'reports.read']);
    await c.http().patch(`${API}/roles/${created.body.id}`).set(auth(c.tokens.admin)).send({ description: 'Reads reports' }).expect(200);
    await c.http().delete(`${API}/roles/${created.body.id}`).set(auth(c.tokens.admin)).expect(403);
    await c.http().delete(`${API}/roles/${created.body.id}`).set(auth(c.tokens.super)).expect(200);
    const audit = await c.prisma.auditLog.findFirst({ where: { action: 'roles.permissions', entityId: created.body.id } });
    expect(audit?.before).toEqual({ permissions: ['reports.export', 'reports.read'] });
  });

  it('delegation rule: cannot grant codes you do not hold', async () => {
    const r = await c.http().post(`${API}/roles`).set(auth(c.tokens.admin)).send({ name: 'Sneaky', permissions: ['roles.delete'] });
    expect(r.status).toBe(403);
    expect(r.body.error.details.notDelegable).toEqual(['roles.delete']);
    const ok = await c.http().post(`${API}/roles`).set(auth(c.tokens.super)).send({ name: 'Deleter', permissions: ['roles.delete'] }).expect(201);
    const rm = await c.http().put(`${API}/roles/${ok.body.id}/permissions`).set(auth(c.tokens.admin)).send({ permissions: [] });
    expect(rm.status).toBe(403); // cannot remove a code the caller does not hold either
    // cannot assign a role whose codes you lack
    const roles = (await c.http().get(`${API}/roles`).set(auth(c.tokens.admin))).body.items;
    const sup = roles.find((x: { key: string }) => x.key === 'SUPER_ADMIN');
    await c.http().post(`${API}/admins`).set(auth(c.tokens.admin)).send({ name: 'Xavier', email: 'x@dmst.local', password: 'Passw0rd!', roleId: sup.id }).expect(403);
    await c.http().post(`${API}/admins`).set(auth(c.tokens.admin)).send({ name: 'Yamuna', email: 'y@dmst.local', password: 'Passw0rd!', roleId: ok.body.id }).expect(403);
  });

  it('super admin lockout protection', async () => {
    const roles = (await c.http().get(`${API}/roles`).set(auth(c.tokens.super))).body.items;
    const sup = roles.find((x: { key: string }) => x.key === 'SUPER_ADMIN');
    expect(sup.isProtected).toBe(true);
    await c.http().put(`${API}/roles/${sup.id}/permissions`).set(auth(c.tokens.super)).send({ permissions: [] }).expect(403);
    await c.http().patch(`${API}/roles/${sup.id}`).set(auth(c.tokens.super)).send({ name: 'Renamed' }).expect(403);
    await c.http().delete(`${API}/roles/${sup.id}`).set(auth(c.tokens.super)).expect(403);
    const me = (await c.http().get(`${API}/auth/me`).set(auth(c.tokens.super))).body;
    const viewerRole = roles.find((x: { key: string }) => x.key === 'VIEWER');
    const demote = await c.http().put(`${API}/admins/${me.id}/role`).set(auth(c.tokens.super)).send({ roleId: viewerRole.id });
    expect(demote.status).toBe(409);
    await c.http().post(`${API}/admins/${me.id}/disable`).set(auth(c.tokens.admin)).expect(403);
    await c.http().post(`${API}/admins/${me.id}/disable`).set(auth(c.tokens.super)).expect(409);
  });

  it('permission changes apply on next refresh/login', async () => {
    const login = await c.http().post(`${API}/auth/login`).send({ email: 'viewer.t@dmst.local', password: 'Test@12345' }).expect(200);
    expect(login.body.user.permissions).not.toContain('reports.export');
    const viewerRole = (await c.http().get(`${API}/roles`).set(auth(c.tokens.super))).body.items.find((x: { key: string }) => x.key === 'VIEWER');
    await c.http().put(`${API}/roles/${viewerRole.id}/permissions`).set(auth(c.tokens.super)).send({ permissions: [...viewerRole.permissions, 'reports.export'] }).expect(200);
    const ref = await c.http().post(`${API}/auth/refresh`).send({ refreshToken: login.body.refreshToken }).expect(200);
    expect(ref.body.user.permissions).toContain('reports.export');
    await c.http().post(`${API}/auth/refresh`).send({ refreshToken: login.body.refreshToken }).expect(401); // rotated
    await c.http().put(`${API}/roles/${viewerRole.id}/permissions`).set(auth(c.tokens.super)).send({ permissions: viewerRole.permissions }).expect(200);
  });
});

describe('10. Organisation logo and footer', () => {
  it('uploads a logo, updates footer/address/links, served publicly', async () => {
    await c.http().patch(`${API}/settings`).set(auth(c.tokens.viewer)).send({ footerText: 'x' }).expect(403);
    const s = await c.http().patch(`${API}/settings`).set(auth(c.tokens.super)).send({ footerText: '© DMST Test', postalAddress: 'No. 1, Test Road, Mysuru 570001' }).expect(200);
    expect(s.body.footerText).toBe('© DMST Test');
    const bad = await c.http().post(`${API}/settings/logo`).set(auth(c.tokens.super)).attach('file', Buffer.from('not an image'), 'x.png');
    expect(bad.status).toBe(415);
    const up = await c.http().post(`${API}/settings/logo`).set(auth(c.tokens.super)).attach('file', PNG, 'logo.png').expect(201);
    expect(up.body.logoUrl).toMatch(/^\/api\/v1\/files\/public\/.+\.png$/);
    const img = await c.http().get(up.body.logoUrl).expect(200);
    expect(img.headers['content-type']).toBe('image/png');
    const link = await c.http().post(`${API}/settings/social-links`).set(auth(c.tokens.super)).send({ platform: 'FACEBOOK', url: 'https://facebook.com/dmst' }).expect(201);
    await c.http().post(`${API}/settings/social-links`).set(auth(c.tokens.super)).send({ platform: 'YOUTUBE', url: 'javascript:alert(1)' }).expect(422);
    await c.http().post(`${API}/settings/social-links`).set(auth(c.tokens.super)).send({ platform: 'YOUTUBE', url: 'https://youtube.com/@dmst', enabled: false }).expect(201);
    const pub = await c.http().get(`${API}/public/organization`).expect(200);
    expect(pub.body).toMatchObject({ footerText: '© DMST Test', postalAddress: 'No. 1, Test Road, Mysuru 570001', logoUrl: up.body.logoUrl });
    expect(pub.body.socialLinks).toEqual([{ platform: 'FACEBOOK', url: 'https://facebook.com/dmst', sortOrder: link.body.sortOrder }]);
  });

  it('member-app themes: Classic Maroon default, CRUD for custom themes, publish', async () => {
    const boot0 = await c.http().get(`${API}/public/bootstrap`).expect(200);
    expect(boot0.body.theme).toMatchObject({ id: 'classic-maroon', primary: '#7E030D', deep: '#4C0301', background: '#FEF3E2', accent: '#F1AF35' });
    const read = await c.http().get(`${API}/settings/app-theme`).set(auth(c.tokens.super)).expect(200);
    expect(read.body.themes.filter((t: { builtIn: boolean }) => t.builtIn).map((t: { id: string }) => t.id)).toEqual(['classic-maroon', 'royal-blue', 'emerald-luxe', 'indigo-lavender', 'teal-champagne']);

    const body = { name: 'Festival Saffron', primary: '#d9480f', deep: '#3b1a0b', background: '#FFF7F0', surface: '#FFFFFF', accent: '#ffd43b' };
    await c.http().post(`${API}/settings/app-themes`).send(body).expect(401);
    await c.http().post(`${API}/settings/app-themes`).set(auth(c.tokens.viewer)).send(body).expect(403);
    await c.http().post(`${API}/settings/app-themes`).set(auth(c.tokens.super)).send({ ...body, primary: 'red' }).expect(422);
    await c.http().post(`${API}/settings/app-themes`).set(auth(c.tokens.super)).send({ ...body, name: 'royal blue' }).expect(409);
    const created = await c.http().post(`${API}/settings/app-themes`).set(auth(c.tokens.super)).send(body).expect(201);
    const mine = created.body.themes.find((t: { name: string }) => t.name === 'Festival Saffron');
    expect(mine).toMatchObject({ builtIn: false, primary: '#D9480F', accent: '#FFD43B' });

    await c.http().patch(`${API}/settings/app-themes/royal-blue`).set(auth(c.tokens.super)).send({ primary: '#000000' }).expect(409);
    await c.http().delete(`${API}/settings/app-themes/royal-blue`).set(auth(c.tokens.super)).expect(409);
    const upd = await c.http().patch(`${API}/settings/app-themes/${mine.id}`).set(auth(c.tokens.super)).send({ name: 'Festival Saffron 2', accent: '' }).expect(200);
    expect(upd.body.themes.find((t: { id: string }) => t.id === mine.id)).toMatchObject({ name: 'Festival Saffron 2', accent: null });

    await c.http().put(`${API}/settings/app-theme`).set(auth(c.tokens.viewer)).send({ themeId: mine.id }).expect(403);
    await c.http().put(`${API}/settings/app-theme`).set(auth(c.tokens.super)).send({ themeId: 'nope' }).expect(422);
    await c.http().put(`${API}/settings/app-theme`).set(auth(c.tokens.super)).send({ themeId: mine.id }).expect(200);
    const boot = await c.http().get(`${API}/public/bootstrap`).expect(200);
    expect(boot.body.theme).toMatchObject({ id: mine.id, primary: '#D9480F', accent: null });
    expect(boot.body.theme.version).not.toBe(boot0.body.theme.version);
    await c.http().delete(`${API}/settings/app-themes/${mine.id}`).set(auth(c.tokens.super)).expect(409); // live

    await c.http().put(`${API}/settings/app-theme`).set(auth(c.tokens.super)).send({ themeId: 'classic-maroon' }).expect(200);
    const del = await c.http().delete(`${API}/settings/app-themes/${mine.id}`).set(auth(c.tokens.super)).expect(200);
    expect(del.body.themes.some((t: { id: string }) => t.id === mine.id)).toBe(false);
  });

  it('locations tab: add district/taluk with 4-letter codes and import CSV', async () => {
    const d = await c.http().post(`${API}/settings/locations/districts`).set(auth(c.tokens.super)).send({ name: 'Testpura', code: 'tstp' }).expect(201);
    expect(d.body.code).toBe('TSTP');
    await c.http().post(`${API}/settings/locations/districts`).set(auth(c.tokens.super)).send({ name: 'Bad', code: 'TOOLONG' }).expect(422);
    const csv = 'district,districtCode,taluk,talukCode,gramPanchayat,village,pincode\nTestpura,TSTP,Testhalli,TSTH,Test GP,Test Village,570001\nTestpura,TSTP,Testhalli,TSTH,Test GP,Other Village,\nNowhere,,X,,,,\n';
    const r = await c.http().post(`${API}/settings/locations/import`).set(auth(c.tokens.super)).attach('file', Buffer.from(csv), 'loc.csv').expect(201);
    expect(r.body.created).toEqual({ districts: 0, taluks: 1, gramPanchayats: 1, villages: 2 });
    expect(r.body.errors).toHaveLength(1);
  });
});

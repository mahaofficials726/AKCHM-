import { withVerhoeff } from '../src/common/aadhaar';
import { auth, Ctx, setup } from './helpers';

// Member-app Help & Support, Profile pages, typed village names and the caste label.
// Runs after the admin and reports suites (file name order), so the people it
// registers do not change their counts.

const API = '/api/v1';
let c: Ctx;
let member: string;

beforeAll(async () => {
  process.env.MEMBER_OTP_REQUIRED = 'false';
  c = await setup();
  const r = await c.http().post(`${API}/member/auth/register`).send({ displayName: 'Support Tester', mobile: '9845099001', password: 'Member@2026' });
  expect(r.status).toBe(201);
  member = r.body.session.accessToken;
});
afterAll(async () => { await c.app.close(); });

describe('Help & Support', () => {
  let id: string;

  it('stores a request from the app and returns a ticket number', async () => {
    const r = await c.http().post(`${API}/me/support`).set(auth(member)).send({ category: 'REGISTRATION', subject: 'Cannot submit', message: 'The form stops at the last step.' });
    expect(r.status).toBe(201);
    expect(r.body.ticketNo).toMatch(/^SUP-\d{6}$/);
    expect(r.body.status).toBe('OPEN');
    id = r.body.id;
    const mine = await c.http().get(`${API}/me/support`).set(auth(member)).expect(200);
    expect(mine.body.items[0]).toMatchObject({ id, subject: 'Cannot submit', status: 'OPEN', adminReply: null });
  });

  it('refuses a request that is too short, and one without a session', async () => {
    const r = await c.http().post(`${API}/me/support`).set(auth(member)).send({ subject: 'Hi', message: 'short' });
    expect(r.status).toBe(422);
    expect(Object.keys(r.body.error.details.fields).sort()).toEqual(['message', 'subject']);
    await c.http().post(`${API}/me/support`).send({ subject: 'Valid subject', message: 'A long enough message.' }).expect(401);
  });

  it('lists requests for administrators with the person, and lets them reply', async () => {
    const list = await c.http().get(`${API}/support`).set(auth(c.tokens.admin)).expect(200);
    expect(list.body.open).toBeGreaterThanOrEqual(1);
    expect(list.body.items.find((t: { id: string }) => t.id === id).account).toMatchObject({ name: 'Support Tester', mobile: '9845099001' });
    const upd = await c.http().patch(`${API}/support/${id}`).set(auth(c.tokens.admin)).send({ status: 'RESOLVED', adminReply: 'Fixed, please try again.' }).expect(200);
    expect(upd.body).toMatchObject({ status: 'RESOLVED', adminReply: 'Fixed, please try again.' });
    const mine = await c.http().get(`${API}/me/support`).set(auth(member)).expect(200);
    expect(mine.body.items[0]).toMatchObject({ status: 'RESOLVED', adminReply: 'Fixed, please try again.' });
  });

  it('is closed to roles without Settings access', async () => {
    await c.http().get(`${API}/support`).set(auth(c.tokens.deo)).expect(403);
  });
});

describe('Profile pages', () => {
  it('starts with unpublished Terms and Privacy drafts the app does not list', async () => {
    const admin = await c.http().get(`${API}/content/pages`).set(auth(c.tokens.admin)).expect(200);
    expect(admin.body.items.map((p: { slug: string }) => p.slug)).toEqual(expect.arrayContaining(['terms-and-conditions', 'privacy-policy']));
    const pub = await c.http().get(`${API}/public/policies`).expect(200);
    expect(pub.body.items).toEqual([]);
  });

  it('publishes a page and a link, and the app lists both in order', async () => {
    const pages = (await c.http().get(`${API}/content/pages`).set(auth(c.tokens.admin))).body.items as { id: string; slug: string }[];
    const terms = pages.find((p) => p.slug === 'terms-and-conditions')!;
    // Publishing an empty page is refused.
    await c.http().patch(`${API}/content/pages/${terms.id}`).set(auth(c.tokens.admin)).send({ published: true }).expect(422);
    await c.http().patch(`${API}/content/pages/${terms.id}`).set(auth(c.tokens.admin)).send({ content: '## Terms\n\nBe accurate.', published: true }).expect(200);
    const link = await c.http().post(`${API}/content/pages`).set(auth(c.tokens.admin)).send({ title: 'Our Website', linkUrl: 'https://example.org', published: true });
    expect(link.status).toBe(201);
    expect(link.body.slug).toBe('our-website');
    await c.http().post(`${API}/content/pages`).set(auth(c.tokens.admin)).send({ title: 'Bad link', linkUrl: 'example.org' }).expect(422);

    const pub = await c.http().get(`${API}/public/policies`).expect(200);
    expect(pub.body.items.map((p: { slug: string; linkUrl: string | null }) => [p.slug, p.linkUrl])).toEqual([
      ['terms-and-conditions', null], ['our-website', 'https://example.org'],
    ]);
    const doc = await c.http().get(`${API}/public/policies/terms-and-conditions`).expect(200);
    expect(doc.body).toMatchObject({ title: 'Terms & Conditions', content: '## Terms\n\nBe accurate.' });
    await c.http().get(`${API}/public/policies/privacy-policy`).expect(404);

    await c.http().delete(`${API}/content/pages/${link.body.id}`).set(auth(c.tokens.admin)).expect(200);
  });
});

describe('Caste and typed village', () => {
  it('labels BOLEYA_DASAR as Holeya Dasar', async () => {
    const r = await c.http().get(`${API}/public/registration-config`).expect(200);
    expect(r.body.options.CASTE.find((o: { code: string }) => o.code === 'BOLEYA_DASAR').label).toBe('Holeya Dasar');
  });

  it('turns typed village names from the app into villages of the gram panchayat', async () => {
    const p = await c.ids.loc('BENG', 'Anekal', 'Bannerghatta');
    const r = await c.http().post(`${API}/member/registrations`).set(auth(member)).send({
      family: { districtId: p.districtId, talukId: p.talukId, gramPanchayatId: p.gramPanchayatId, villageName: 'Kalkere Doddi' },
      member: {
        fullName: 'Village Tester', fatherOrGuardianName: 'Father', aadhaar: withVerhoeff('34567890123'), dateOfBirth: '1990-01-01',
        nativeDistrictId: p.districtId, nativeTalukId: p.talukId, nativeGramPanchayatId: p.gramPanchayatId, nativeVillageName: '  kalkere   doddi ',
      },
    });
    expect(r.status).toBe(201);
    const m = await c.prisma.member.findFirstOrThrow({ where: { fullName: 'Village Tester' }, include: { presentVillage: true, nativeVillage: true } });
    expect(m.presentVillage?.name).toBe('Kalkere Doddi');
    // Same name, other case and spacing: the same village, not a second one.
    expect(m.nativeVillageId).toBe(m.presentVillageId);
  });

  it('refuses a typed village without a gram panchayat', async () => {
    const p = await c.ids.loc('BENG', 'Anekal');
    const r = await c.http().post(`${API}/member/registrations`).set(auth(member)).send({
      family: { districtId: p.districtId, talukId: p.talukId, villageName: 'Nowhere' },
      member: { fullName: 'No GP', aadhaar: withVerhoeff('45678901234'), dateOfBirth: '1990-01-01' },
    });
    expect(r.status).toBe(422);
    expect(r.body.error.details.fields).toHaveProperty(['family.villageName']);
  });
});

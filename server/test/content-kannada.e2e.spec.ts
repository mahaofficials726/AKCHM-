import { auth, Ctx, setup } from './helpers';

// Kannada versions of the app content: the admin saves them in `kn`, and the
// public routes return them for `?lang=kn`, falling back to English per field.

const API = '/api/v1';
let c: Ctx;

beforeAll(async () => { c = await setup(); });
afterAll(async () => { await c.app.close(); });

describe('Kannada app content', () => {
  it('serves a service in Kannada, field by field, and English without lang', async () => {
    const created = await c.http().post(`${API}/content/services`).set(auth(c.tokens.admin)).send({
      title: 'Kannada Test Service', shortDescription: 'Help with studies.', benefits: ['Books'], eligibility: ['Students'], instructions: 'Visit the office.',
      kn: { title: 'ಕನ್ನಡ ಸೇವೆ', shortDescription: 'ಓದಿಗೆ ನೆರವು.', benefits: ['ಪುಸ್ತಕಗಳು', ' '], instructions: '' },
    }).expect(201);
    expect(created.body.kn).toEqual({ title: 'ಕನ್ನಡ ಸೇವೆ', shortDescription: 'ಓದಿಗೆ ನೆರವು.', benefits: ['ಪುಸ್ತಕಗಳು'] });
    const slug = created.body.slug;

    const kn = await c.http().get(`${API}/public/services/${slug}?lang=kn`).expect(200);
    expect(kn.body).toMatchObject({ title: 'ಕನ್ನಡ ಸೇವೆ', shortDescription: 'ಓದಿಗೆ ನೆರವು.', benefits: ['ಪುಸ್ತಕಗಳು'], eligibility: ['Students'], instructions: 'Visit the office.' });
    expect(kn.body.kn).toBeUndefined();
    const en = await c.http().get(`${API}/public/services/${slug}`).expect(200);
    expect(en.body.title).toBe('Kannada Test Service');
    const list = await c.http().get(`${API}/public/services?lang=kn`).expect(200);
    expect(list.body.items.find((s: { slug: string }) => s.slug === slug).title).toBe('ಕನ್ನಡ ಸೇವೆ');
    await c.http().delete(`${API}/content/services/${created.body.id}`).set(auth(c.tokens.admin)).expect(200);
  });

  it('serves the home page and announcements in Kannada', async () => {
    await c.http().put(`${API}/content/home`).set(auth(c.tokens.admin)).send({
      slides: [{ title: 'Welcome', body: 'Together', titleKn: 'ಸ್ವಾಗತ', bodyKn: '' }],
      visionTitle: 'Our Vision', visionBody: 'Education for all.',
      kn: { visionBody: 'ಎಲ್ಲರಿಗೂ ಶಿಕ್ಷಣ.' },
    }).expect(200);
    const a = await c.http().post(`${API}/content/announcements`).set(auth(c.tokens.admin)).send({
      title: 'Annual meeting', body: 'All are welcome.', kn: { title: 'ವಾರ್ಷಿಕ ಸಭೆ', body: 'ಎಲ್ಲರಿಗೂ ಸ್ವಾಗತ.' },
    }).expect(201);

    const kn = await c.http().get(`${API}/public/home?lang=kn`).expect(200);
    expect(kn.body.content.slides).toEqual([expect.objectContaining({ title: 'ಸ್ವಾಗತ', body: 'Together' })]);
    expect(kn.body.content.vision).toMatchObject({ title: 'Our Vision', body: 'ಎಲ್ಲರಿಗೂ ಶಿಕ್ಷಣ.' });
    expect(kn.body.announcements.find((x: { id: string }) => x.id === a.body.id)).toMatchObject({ title: 'ವಾರ್ಷಿಕ ಸಭೆ', body: 'ಎಲ್ಲರಿಗೂ ಸ್ವಾಗತ.' });
    const all = await c.http().get(`${API}/public/announcements?lang=kn`).expect(200);
    expect(all.body.items.find((x: { id: string }) => x.id === a.body.id).title).toBe('ವಾರ್ಷಿಕ ಸಭೆ');
    const en = await c.http().get(`${API}/public/home`).expect(200);
    expect(en.body.content.slides[0].title).toBe('Welcome');

    const admin = await c.http().get(`${API}/content/home`).set(auth(c.tokens.admin)).expect(200);
    expect(admin.body.slides[0]).toMatchObject({ titleKn: 'ಸ್ವಾಗತ', bodyKn: '' });
    expect(admin.body.kn).toEqual({ visionBody: 'ಎಲ್ಲರಿಗೂ ಶಿಕ್ಷಣ.' });

    await c.http().delete(`${API}/content/announcements/${a.body.id}`).set(auth(c.tokens.admin)).expect(200);
    await c.http().put(`${API}/content/home`).set(auth(c.tokens.admin)).send({ slides: [], visionTitle: null, visionBody: null, kn: {} }).expect(200);
  });

  it('serves profile pages in Kannada', async () => {
    const p = await c.http().post(`${API}/content/pages`).set(auth(c.tokens.admin)).send({
      title: 'Rules', content: 'Be kind.', published: true, kn: { title: 'ನಿಯಮಗಳು', content: 'ದಯೆಯಿಂದಿರಿ.' },
    }).expect(201);
    const list = await c.http().get(`${API}/public/policies?lang=kn`).expect(200);
    expect(list.body.items.find((x: { slug: string }) => x.slug === p.body.slug).title).toBe('ನಿಯಮಗಳು');
    const doc = await c.http().get(`${API}/public/policies/${p.body.slug}?lang=kn`).expect(200);
    expect(doc.body).toMatchObject({ title: 'ನಿಯಮಗಳು', content: 'ದಯೆಯಿಂದಿರಿ.' });
    await c.http().delete(`${API}/content/pages/${p.body.id}`).set(auth(c.tokens.admin)).expect(200);
  });

  it('rejects Kannada text that is too long, naming the field', async () => {
    const r = await c.http().post(`${API}/content/announcements`).set(auth(c.tokens.admin)).send({ title: 'Valid title', body: 'Valid body', kn: { title: 'ಅ'.repeat(161) } });
    expect(r.status).toBe(422);
    expect(Object.keys(r.body.error.details.fields)).toEqual(['kn.title']);
  });
});

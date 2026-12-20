// Smoke test: hits every route as Super Admin, Data Entry Operator and Viewer
// against a running server (default http://localhost:4100) and prints the
// status matrix. Non-destructive except for a few clearly named smoke rows.
//   node scripts/smoke.mjs
const B = process.env.API ?? 'http://localhost:4100/api/v1';
const PW = process.env.TEST_ADMIN_PASSWORD ?? 'Test@12345';

async function call(method, path, token, body, form) {
  const headers = token ? { Authorization: `Bearer ${token}` } : {};
  let payload;
  if (form) payload = form;
  else if (body !== undefined) { headers['Content-Type'] = 'application/json'; payload = JSON.stringify(body); }
  const r = await fetch(B + path, { method, headers, body: payload });
  const type = r.headers.get('content-type') ?? '';
  const data = type.includes('json') ? await r.json() : Buffer.from(await r.arrayBuffer());
  return { status: r.status, data };
}
const login = async (email, password) => (await call('POST', '/auth/login', null, { email, password })).data;

const sa = await login('superadmin@dmst.local', process.env.SUPERADMIN_PASSWORD ?? 'ChangeMe@2026');
const deo = await login('deo@dmst.local', PW);
const viewer = await login('viewer@dmst.local', PW);
const T = { super: sa.accessToken, deo: deo.accessToken, viewer: viewer.accessToken };

// Fixture ids
const get = async (p) => (await call('GET', p, T.super)).data;
const member = (await get('/members?pageSize=1')).items[0];
const pending = (await get('/approvals?pageSize=5')).items;
const family = (await get('/families?pageSize=1&familyStatus=APPROVED')).items[0];
const roles = (await get('/roles')).items;
const viewerRole = roles.find((r) => r.key === 'VIEWER');
const admins = (await get('/admins')).items;
const district = (await get('/lookups/districts'))[0];
const taluk = (await get(`/lookups/taluks?districtId=${district.id}`))[0];
const opts = await get('/lookups/options');
const loc = { districtId: member.presentPlace.district.id, talukId: member.presentPlace.taluk.id };
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=', 'base64');
const smokeMember = (over = {}) => ({
  fullName: 'Smoke Test Person', fatherOrHusbandName: 'Smoke Father', mobile: '9900000001', genderId: opts.GENDER[0].id, casteId: opts.CASTE[0].id,
  nativeDistrictId: loc.districtId, nativeTalukId: loc.talukId, presentDistrictId: loc.districtId, presentTalukId: loc.talukId,
  dateOfBirth: '1990-01-01', maritalStatusId: opts.MARITAL_STATUS.find((o) => o.code === 'UNMARRIED').id, remarks: 'SMOKE TEST', ...over,
});

const R = [
  ['GET', '/health'], ['GET', '/public/organization'], ['GET', '/auth/me'],
  ['GET', '/lookups/options'], ['GET', '/lookups/districts'], ['GET', `/lookups/taluks?districtId=${district.id}`], ['GET', `/lookups/gram-panchayats?talukId=${taluk.id}`], ['GET', '/lookups/villages'],
  ['GET', '/dashboard/summary'],
  ['GET', '/approvals'], ['GET', '/approvals/history'], ['GET', `/approvals/${pending[0]?.id}`], ['GET', `/approvals/${pending[0]?.id}/history`],
  ['POST', `/approvals/${pending[0]?.id}/approve`, {}], ['POST', `/approvals/${pending[1]?.id}/return`, { reason: 'Smoke test: please recheck' }], ['POST', `/approvals/${pending[2]?.id}/reject`, { reason: 'Smoke test rejection' }],
  ['GET', '/members'], ['GET', `/members/${member.id}`], ['PATCH', `/members/${member.id}`, { remarks: member.remarks }], ['GET', `/members/${member.id}/history`],
  ['PATCH', `/members/${member.id}/authorized-status`, { authorizedStatus: 'ACTIVE' }], ['POST', `/members/${member.id}/archive`, {}], ['POST', `/members/${member.id}/unarchive`, {}],
  ['GET', '/members/export?format=csv'], ['GET', '/members/export?format=xlsx'], ['GET', '/members/export?format=pdf'], ['GET', `/members/${member.id}/print`],
  ['POST', '/registrations', { directApproval: false, members: [smokeMember({ isHead: true })] }],
  ['POST', `/registrations/families/${family.id}/members`, { directApproval: false, members: [smokeMember({ fullName: 'Smoke Child', relationshipId: opts.RELATIONSHIP.find((o) => o.code === 'SON').id, mobile: null, dateOfBirth: '2015-02-02' })] }],
  ['GET', '/registrations'], ['GET', '/registrations/families/search?q=a'],
  ['GET', '/registrations/drafts'], ['POST', '/registrations/drafts', { title: 'Smoke draft', members: [{ fullName: 'Draft' }] }],
  ['GET', '/families'], ['GET', `/families/${family.id}`], ['PATCH', `/families/${family.id}`, { ...loc }],
  ['GET', '/families/export?format=csv'], ['GET', '/families/export?format=xlsx&scope=members'], ['GET', `/families/${family.id}/export?format=pdf`],
  ['GET', '/reports/catalogue'], ['POST', '/reports/query', { groupBy: ['gender'] }], ['POST', '/reports/export', { format: 'xlsx' }], ['GET', '/reports/export?format=csv'],
  ['GET', '/permissions'], ['GET', '/roles'], ['GET', `/roles/${viewerRole.id}`], ['POST', '/roles', { name: `Smoke role ${Date.now()}` }],
  ['PATCH', `/roles/${viewerRole.id}`, { description: viewerRole.description }], ['PUT', `/roles/${viewerRole.id}/permissions`, { permissions: viewerRole.permissions }],
  ['GET', '/admins'], ['GET', `/admins/${admins[0].id}`], ['GET', '/audit-logs'],
  ['GET', '/settings'], ['PATCH', '/settings', {}], ['GET', '/settings/social-links'], ['POST', '/settings/social-links', { platform: 'WEBSITE', url: 'https://example.org/smoke', enabled: false }],
  ['POST', '/settings/logo', 'LOGO'],
  ['GET', '/settings/locations/districts'], ['GET', '/settings/locations/taluks'], ['GET', '/settings/locations/gram-panchayats'], ['GET', '/settings/locations/villages'],
  ['POST', '/uploads/photo', 'LOGO'],
];

const rows = [];
for (const who of ['viewer', 'deo', 'super']) {
  for (const [m, p, body] of R) {
    const form = body === 'LOGO' ? (() => { const f = new FormData(); f.append('file', new Blob([PNG], { type: 'image/png' }), 'x.png'); return f; })() : undefined;
    const r = await call(m, p, T[who], body === 'LOGO' ? undefined : body, form);
    let row = rows.find((x) => x.route === `${m} ${p.split('?')[0]}${p.includes('?') ? '?' + p.split('?')[1].slice(0, 30) : ''}`);
    if (!row) { row = { route: `${m} ${p.split('?')[0]}${p.includes('?') ? '?' + p.split('?')[1].slice(0, 30) : ''}` }; rows.push(row); }
    row[who] = r.status;
    if (r.status >= 500) row.err = JSON.stringify(r.data).slice(0, 200);
  }
}
const short = (s) => s.replace(/c[a-z0-9]{24}/g, ':id');
console.log('route'.padEnd(70), 'viewer', 'deo', 'super');
for (const r of rows) console.log(short(r.route).padEnd(70), String(r.viewer).padEnd(6), String(r.deo).padEnd(3), r.super, r.err ?? '');
const five = rows.filter((r) => [r.viewer, r.deo, r.super].some((s) => s >= 500));
console.log(`\n${rows.length} routes × 3 roles; 5xx: ${five.length}`);

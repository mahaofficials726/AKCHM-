// TEST DATA — creates clearly labelled test families/members through the real
// RegistrationService and ReviewService so screens and reports can be
// exercised. Every row has isTestData = true and remarks starting "TEST DATA".
// Re-running removes the previous test data first. Also creates one test
// administrator per seeded role (password TEST_ADMIN_PASSWORD, default Test@12345).
//   npm run seed:test
import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import * as bcrypt from 'bcryptjs';
import { AppModule } from '../src/app.module';
import { withVerhoeff } from '../src/common/aadhaar';
import type { Actor } from '../src/common/auth';
import { PrismaService } from '../src/common/prisma.service';
import { RegistrationService } from '../src/domain/registration.service';
import { ReviewService } from '../src/domain/review.service';

const TEST_ADMINS = [
  { email: 'admin@dmst.local', name: 'Test Administrator', role: 'ADMINISTRATOR' },
  { email: 'officer@dmst.local', name: 'Test Registration Officer', role: 'REGISTRATION_OFFICER' },
  { email: 'deo@dmst.local', name: 'Test Data Entry Operator', role: 'DATA_ENTRY_OPERATOR' },
  { email: 'viewer@dmst.local', name: 'Test Viewer', role: 'VIEWER' },
];

type Plan = 'approve' | 'pending' | 'reject' | 'return';
interface P { name: string; father: string; g: 'MALE' | 'FEMALE' | 'OTHER'; dob: string; rel?: string; marital?: 'MARRIED' | 'UNMARRIED'; dom?: string; edu?: string; occ?: string; plan: Plan }
interface F { place: [district: string, taluk: string, gp?: string, village?: string]; native?: [string, string, string?, string?]; caste: string; gotra: string; land: boolean; site: boolean; building: boolean; members: P[] }

const FAMILIES: F[] = [
  { place: ['BENG', 'Anekal', 'Bannerghatta', 'Bannerghatta'], caste: 'CHANNA_DASAR', gotra: 'Kashyapa', land: true, site: true, building: true, members: [
    { name: 'Ramesh Krishnappa', father: 'Krishnappa', g: 'MALE', dob: '1975-03-12', marital: 'MARRIED', dom: '2000-05-21', edu: 'GRADUATE', occ: 'GOVT', plan: 'approve' },
    { name: 'Lakshmi Ramesh', father: 'Ramesh Krishnappa', g: 'FEMALE', dob: '1980-07-02', rel: 'SPOUSE', marital: 'MARRIED', dom: '2000-05-21', edu: 'PUC', occ: 'OTHERS', plan: 'approve' },
    { name: 'Kiran Ramesh', father: 'Ramesh Krishnappa', g: 'MALE', dob: '2001-11-15', rel: 'SON', marital: 'UNMARRIED', edu: 'POST_GRADUATE', occ: 'PRIVATE_SECTOR', plan: 'approve' },
    { name: 'Divya Ramesh', father: 'Ramesh Krishnappa', g: 'FEMALE', dob: '2008-01-30', rel: 'DAUGHTER', marital: 'UNMARRIED', edu: 'HIGH_SCHOOL', plan: 'pending' },
  ] },
  { place: ['BENG', 'Anekal', 'Haragadde', 'Haragadde'], caste: 'BOLEYA_DASAR', gotra: 'Bharadwaja', land: false, site: true, building: false, members: [
    { name: 'Manjunath Hanumaiah', father: 'Hanumaiah', g: 'MALE', dob: '1988-06-10', marital: 'MARRIED', dom: '2014-02-14', edu: 'DIPLOMA', occ: 'PRIVATE_SECTOR', plan: 'approve' },
    { name: 'Shilpa Manjunath', father: 'Manjunath Hanumaiah', g: 'FEMALE', dob: '1992-09-19', rel: 'SPOUSE', marital: 'MARRIED', dom: '2014-02-14', edu: 'GRADUATE', occ: 'PUBLIC_SECTOR', plan: 'approve' },
    { name: 'Hanumaiah Muniyappa', father: 'Muniyappa', g: 'MALE', dob: '1955-01-05', rel: 'FATHER', marital: 'MARRIED', dom: '1978-04-10', edu: 'PRIMARY', occ: 'RETIRED', plan: 'approve' },
  ] },
  { place: ['BENG', 'Anekal', 'Samandur', 'Ballur'], native: ['MYSU', 'Hunsur', 'Bilikere', 'Bilikere'], caste: 'MALA_DASARI', gotra: 'Vasishta', land: true, site: false, building: true, members: [
    { name: 'Nagaraj Venkatesh', father: 'Venkatesh', g: 'MALE', dob: '1983-12-01', marital: 'MARRIED', dom: '2010-11-28', edu: 'PUC', occ: 'AGRICULTURIST', plan: 'approve' },
    { name: 'Pavithra Nagaraj', father: 'Nagaraj Venkatesh', g: 'FEMALE', dob: '1987-04-23', rel: 'SPOUSE', marital: 'MARRIED', dom: '2010-11-28', edu: 'HIGH_SCHOOL', occ: 'AGRICULTURIST', plan: 'approve' },
    { name: 'Sagar Nagaraj', father: 'Nagaraj Venkatesh', g: 'MALE', dob: '2012-08-08', rel: 'SON', marital: 'UNMARRIED', edu: 'PRIMARY', plan: 'return' },
  ] },
  { place: ['MYSU', 'Hunsur', 'Bilikere', 'Manuganahalli'], caste: 'HOLEYA_DASARI', gotra: 'Gautama', land: true, site: true, building: true, members: [
    { name: 'Puttaswamy Siddaiah', father: 'Siddaiah', g: 'MALE', dob: '1968-02-17', marital: 'MARRIED', dom: '1992-06-01', edu: 'HIGH_SCHOOL', occ: 'AGRICULTURIST', plan: 'approve' },
    { name: 'Gowramma Puttaswamy', father: 'Puttaswamy Siddaiah', g: 'FEMALE', dob: '1972-10-10', rel: 'SPOUSE', marital: 'MARRIED', dom: '1992-06-01', edu: 'NONE', occ: 'AGRICULTURIST', plan: 'approve' },
    { name: 'Mahesh Puttaswamy', father: 'Puttaswamy Siddaiah', g: 'MALE', dob: '1995-05-05', rel: 'SON', marital: 'MARRIED', dom: '2021-12-12', edu: 'GRADUATE', occ: 'GOVT', plan: 'approve' },
    { name: 'Rekha Mahesh', father: 'Mahesh Puttaswamy', g: 'FEMALE', dob: '1998-03-03', rel: 'DAUGHTER_IN_LAW', marital: 'MARRIED', dom: '2021-12-12', edu: 'GRADUATE', occ: 'PRIVATE_SECTOR', plan: 'approve' },
  ] },
  { place: ['MYSU', 'Hunsur', 'Gavadagere', 'Chilkunda'], caste: 'CHANNA_DASAR', gotra: 'Atri', land: false, site: false, building: false, members: [
    { name: 'Basavaraju Chennaiah', father: 'Chennaiah', g: 'MALE', dob: '1990-07-07', marital: 'UNMARRIED', edu: 'POST_GRADUATE', occ: 'PRIVATE_SECTOR', plan: 'pending' },
    { name: 'Chennaiah Kempaiah', father: 'Kempaiah', g: 'MALE', dob: '1960-12-25', rel: 'FATHER', marital: 'MARRIED', dom: '1985-03-15', edu: 'PRIMARY', occ: 'RETIRED', plan: 'pending' },
  ] },
  { place: ['MYSU', 'Hunsur', 'Hanagodu', 'Kallahalli'], caste: 'BOLEYA_DASAR', gotra: 'Jamadagni', land: true, site: true, building: false, members: [
    { name: 'Savitha Kumar', father: 'Kumar Swamy', g: 'FEMALE', dob: '1985-09-09', marital: 'MARRIED', dom: '2008-08-18', edu: 'GRADUATE', occ: 'GOVT', plan: 'approve' },
    { name: 'Arjun Kumar', father: 'Kumar Swamy', g: 'MALE', dob: '2010-04-14', rel: 'SON', marital: 'UNMARRIED', edu: 'HIGH_SCHOOL', plan: 'approve' },
    { name: 'Anitha Kumar', father: 'Kumar Swamy', g: 'FEMALE', dob: '2014-06-20', rel: 'DAUGHTER', marital: 'UNMARRIED', edu: 'PRIMARY', plan: 'reject' },
  ] },
  { place: ['MAND', 'Maddur', 'Besagarahalli', 'Besagarahalli'], caste: 'MALA_DASARI', gotra: 'Kashyapa', land: true, site: true, building: true, members: [
    { name: 'Shivakumar Boraiah', father: 'Boraiah', g: 'MALE', dob: '1978-11-11', marital: 'MARRIED', dom: '2003-01-26', edu: 'DIPLOMA', occ: 'PUBLIC_SECTOR', plan: 'approve' },
    { name: 'Sunanda Shivakumar', father: 'Shivakumar Boraiah', g: 'FEMALE', dob: '1982-02-28', rel: 'SPOUSE', marital: 'MARRIED', dom: '2003-01-26', edu: 'PUC', occ: 'OTHERS', plan: 'approve' },
    { name: 'Deepak Shivakumar', father: 'Shivakumar Boraiah', g: 'MALE', dob: '2004-10-02', rel: 'SON', marital: 'UNMARRIED', edu: 'GRADUATE', occ: 'OTHERS', plan: 'approve' },
  ] },
  { place: ['MAND', 'Maddur', 'Kestur', 'Hemmanahalli'], native: ['HASS', 'Arsikere', 'Banavara', 'Kenkere'], caste: 'HOLEYA_DASARI', gotra: 'Vishwamitra', land: false, site: true, building: true, members: [
    { name: 'Thimmegowda Ningaiah', father: 'Ningaiah', g: 'MALE', dob: '1950-05-15', marital: 'MARRIED', dom: '1972-05-01', edu: 'NONE', occ: 'RETIRED', plan: 'approve' },
    { name: 'Jayamma Thimmegowda', father: 'Thimmegowda Ningaiah', g: 'FEMALE', dob: '1955-08-08', rel: 'SPOUSE', marital: 'MARRIED', dom: '1972-05-01', edu: 'NONE', occ: 'OTHERS', plan: 'approve' },
  ] },
  { place: ['MAND', 'Maddur', 'Bharathinagar', 'Chikkarasinakere'], caste: 'CHANNA_DASAR', gotra: 'Agastya', land: true, site: false, building: false, members: [
    { name: 'Raghu Nanjundaiah', father: 'Nanjundaiah', g: 'MALE', dob: '1993-01-19', marital: 'UNMARRIED', edu: 'GRADUATE', occ: 'AGRICULTURIST', plan: 'reject' },
  ] },
  { place: ['HASS', 'Arsikere', 'Gandasi', 'Gandasi'], caste: 'BOLEYA_DASAR', gotra: 'Bharadwaja', land: true, site: true, building: true, members: [
    { name: 'Prakash Mallesh', father: 'Mallesh', g: 'MALE', dob: '1986-04-04', marital: 'MARRIED', dom: '2012-04-22', edu: 'GRADUATE', occ: 'GOVT', plan: 'approve' },
    { name: 'Asha Prakash', father: 'Prakash Mallesh', g: 'FEMALE', dob: '1990-12-12', rel: 'SPOUSE', marital: 'MARRIED', dom: '2012-04-22', edu: 'POST_GRADUATE', occ: 'GOVT', plan: 'approve' },
    { name: 'Tejas Prakash', father: 'Prakash Mallesh', g: 'MALE', dob: '2015-07-17', rel: 'SON', marital: 'UNMARRIED', edu: 'PRIMARY', plan: 'approve' },
    { name: 'Kavya Prakash', father: 'Prakash Mallesh', g: 'FEMALE', dob: '2018-11-01', rel: 'DAUGHTER', marital: 'UNMARRIED', edu: 'NONE', plan: 'pending' },
  ] },
  { place: ['HASS', 'Arsikere', 'Javagal', 'Kanakatte'], caste: 'MALA_DASARI', gotra: 'Gautama', land: false, site: false, building: false, members: [
    { name: 'Alex Murthy', father: 'Narasimha Murthy', g: 'OTHER', dob: '1997-03-21', marital: 'UNMARRIED', edu: 'DIPLOMA', occ: 'PRIVATE_SECTOR', plan: 'approve' },
  ] },
  { place: ['HASS', 'Arsikere', 'Banavara', 'Banavara'], caste: 'HOLEYA_DASARI', gotra: 'Atri', land: true, site: true, building: false, members: [
    { name: 'Chandrashekar Rangaiah', father: 'Rangaiah', g: 'MALE', dob: '1970-10-30', marital: 'MARRIED', dom: '1996-02-02', edu: 'HIGH_SCHOOL', occ: 'AGRICULTURIST', plan: 'pending' },
    { name: 'Vani Chandrashekar', father: 'Chandrashekar Rangaiah', g: 'FEMALE', dob: '1976-06-06', rel: 'SPOUSE', marital: 'MARRIED', dom: '1996-02-02', edu: 'PRIMARY', occ: 'AGRICULTURIST', plan: 'pending' },
  ] },
  { place: ['DHAR', 'Hubballi'], caste: 'CHANNA_DASAR', gotra: 'Vasishta', land: false, site: true, building: true, members: [
    { name: 'Veeresh Basappa', father: 'Basappa', g: 'MALE', dob: '1982-08-15', marital: 'MARRIED', dom: '2009-05-10', edu: 'GRADUATE', occ: 'PRIVATE_SECTOR', plan: 'approve' },
    { name: 'Geetha Veeresh', father: 'Veeresh Basappa', g: 'FEMALE', dob: '1986-01-26', rel: 'SPOUSE', marital: 'MARRIED', dom: '2009-05-10', edu: 'GRADUATE', occ: 'OTHERS', plan: 'approve' },
  ] },
  { place: ['BENG', 'Bengaluru South'], native: ['MAND', 'Maddur', 'Kestur', 'Kestur'], caste: 'BOLEYA_DASAR', gotra: 'Kashyapa', land: false, site: true, building: true, members: [
    { name: 'Sowmya Rao', father: 'Raghavendra Rao', g: 'FEMALE', dob: '1994-02-02', marital: 'UNMARRIED', edu: 'DOCTORATE', occ: 'PUBLIC_SECTOR', plan: 'approve' },
    { name: 'Raghavendra Rao', father: 'Srinivasa Rao', g: 'MALE', dob: '1962-09-09', rel: 'FATHER', marital: 'MARRIED', dom: '1990-01-01', edu: 'GRADUATE', occ: 'RETIRED', plan: 'return' },
  ] },
];

async function main() {
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  const prisma = app.get(PrismaService);
  const reg = app.get(RegistrationService);
  const review = app.get(ReviewService);

  // Test administrators, one per role.
  const pwd = process.env.TEST_ADMIN_PASSWORD ?? 'Test@12345';
  for (const a of TEST_ADMINS) {
    const role = await prisma.role.findUniqueOrThrow({ where: { key: a.role } });
    await prisma.adminUser.upsert({ where: { email: a.email }, create: { email: a.email, name: a.name, roleId: role.id, passwordHash: await bcrypt.hash(pwd, 11) }, update: { roleId: role.id, status: 'ACTIVE' } });
  }
  console.info(`[seed:test] test administrators: ${TEST_ADMINS.map((a) => a.email).join(', ')} (password ${pwd})`);

  // Remove previous test data.
  const old = await prisma.member.findMany({ where: { isTestData: true }, select: { id: true } });
  await prisma.member.deleteMany({ where: { id: { in: old.map((o) => o.id) } } });
  await prisma.family.deleteMany({ where: { isTestData: true } });
  console.info(`[seed:test] removed ${old.length} previous test members`);

  const officer = await prisma.adminUser.findUniqueOrThrow({ where: { email: 'officer@dmst.local' } });
  const deo = await prisma.adminUser.findUniqueOrThrow({ where: { email: 'deo@dmst.local' } });
  const deoActor: Actor = { type: 'ADMIN', id: deo.id, name: deo.name };
  const officerActor: Actor = { type: 'ADMIN', id: officer.id, name: officer.name };

  const opts = await prisma.masterOption.findMany();
  const opt = (cat: string, code?: string) => (code ? opts.find((o) => o.categoryKey === cat && o.code === code)!.id : null);
  const place = async (p: [string, string, string?, string?]) => {
    const d = await prisma.district.findUniqueOrThrow({ where: { code: p[0] } });
    const t = await prisma.taluk.findUniqueOrThrow({ where: { districtId_name: { districtId: d.id, name: p[1] } } });
    const g = p[2] ? await prisma.gramPanchayat.findUniqueOrThrow({ where: { talukId_name: { talukId: t.id, name: p[2] } } }) : null;
    const v = p[3] && g ? await prisma.village.findUniqueOrThrow({ where: { gramPanchayatId_name: { gramPanchayatId: g.id, name: p[3] } } }) : null;
    return { d: d.id, t: t.id, g: g?.id ?? null, v: v?.id ?? null };
  };

  let n = 0, aadhaarSeq = 0;
  const stats = { approve: 0, pending: 0, reject: 0, return: 0 };
  const stamp = Date.now() % 1_000_000;
  for (const [fi, f] of FAMILIES.entries()) {
    const present = await place(f.place);
    const native = await place(f.native ?? f.place);
    const members = f.members.map((m, i) => {
      aadhaarSeq++;
      return {
        isHead: i === 0,
        fullName: m.name, fatherOrHusbandName: m.father,
        mobile: i === 0 || m.occ ? `9${String(800000000 + stamp * 10 + aadhaarSeq).slice(-9)}` : null,
        aadhaar: aadhaarSeq % 3 === 0 ? null : withVerhoeff(`9${String(stamp).padStart(6, '0')}${String(aadhaarSeq).padStart(4, '0')}`),
        genderId: opt('GENDER', m.g)!, casteId: opt('CASTE', f.caste),
        nativeDistrictId: native.d, nativeTalukId: native.t, nativeGramPanchayatId: native.g, nativeVillageId: native.v,
        presentDistrictId: present.d, presentTalukId: present.t, presentGramPanchayatId: present.g, presentVillageId: present.v,
        dateOfBirth: m.dob, gotraBedagu: f.gotra,
        educationId: opt('EDUCATION', m.edu), occupationId: opt('OCCUPATION', m.occ),
        maritalStatusId: opt('MARITAL_STATUS', m.marital), dateOfMarriage: m.marital === 'MARRIED' ? m.dom : null,
        agricultureLand: f.land, ownSite: f.site, ownBuilding: f.building,
        rdNumber: f.building ? `RD-TEST-${String(fi + 1).padStart(3, '0')}` : null,
        postalAddress: `TEST DATA, House ${fi + 1}, ${f.place.slice(1).reverse().filter(Boolean).join(', ')}, Karnataka`,
        remarks: 'TEST DATA — created by npm run seed:test',
        relationshipId: i === 0 ? null : opt('RELATIONSHIP', m.rel),
      };
    });
    const r = await reg.register({ members, directApproval: false }, { actor: deoActor, adminId: deo.id, canDirectApprove: false, channel: fi % 4 === 3 ? 'APP' : 'ADMIN', isTestData: true });
    for (const [i, id] of r.memberIds.entries()) {
      const plan = f.members[i].plan;
      if (plan === 'approve') await review.approve(id, officerActor, 'Documents verified (test data).');
      if (plan === 'reject') await review.reject(id, officerActor, 'Test data: duplicate application.');
      if (plan === 'return') await review.returnForCorrection(id, officerActor, 'Test data: please correct the date of birth.');
      stats[plan]++;
      n++;
    }
  }
  console.info(`[seed:test] ${FAMILIES.length} test families, ${n} test members: ${JSON.stringify(stats)}`);
  await app.close();
}

main().catch((e) => { console.error(e); process.exit(1); });

import { INestApplication } from '@nestjs/common';
import { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule, configureApp } from '../src/app.module';
import { PrismaService } from '../src/common/prisma.service';

export interface Ctx {
  app: INestApplication;
  prisma: PrismaService;
  http: () => ReturnType<typeof request>;
  tokens: Record<'super' | 'admin' | 'officer' | 'deo' | 'viewer', string>;
  ids: { options: Record<string, Record<string, string>>; loc: (d: string, t: string, g?: string, v?: string) => Promise<Record<string, string | null>> };
}

export const PASSWORD = 'Test@12345';

export async function setup(): Promise<Ctx> {
  const mod = await Test.createTestingModule({ imports: [AppModule] }).compile();
  const app = mod.createNestApplication<NestExpressApplication>({ logger: ['error'] });
  configureApp(app);
  await app.init();
  const prisma = app.get(PrismaService);
  const http = () => request(app.getHttpServer());
  const login = async (email: string, password = PASSWORD) => {
    const r = await http().post('/api/v1/auth/login').send({ email, password });
    if (r.status !== 200) throw new Error(`login ${email}: ${r.status} ${JSON.stringify(r.body)}`);
    return r.body.accessToken as string;
  };
  const sup = await login('superadmin@dmst.local', process.env.SUPERADMIN_PASSWORD ?? 'ChangeMe@2026');
  const roles = (await http().get('/api/v1/roles').set('Authorization', `Bearer ${sup}`)).body.items as { id: string; key: string }[];
  const roleId = (k: string) => roles.find((r) => r.key === k)!.id;
  const users = { admin: 'ADMINISTRATOR', officer: 'REGISTRATION_OFFICER', deo: 'DATA_ENTRY_OPERATOR', viewer: 'VIEWER' } as const;
  for (const [u, key] of Object.entries(users)) {
    const email = `${u}.t@dmst.local`;
    if (!(await prisma.adminUser.findUnique({ where: { email } })))
      await http().post('/api/v1/admins').set('Authorization', `Bearer ${sup}`).send({ name: `Test ${u}`, email, password: PASSWORD, roleId: roleId(key) }).expect(201);
  }
  const tokens = { super: sup, admin: await login('admin.t@dmst.local'), officer: await login('officer.t@dmst.local'), deo: await login('deo.t@dmst.local'), viewer: await login('viewer.t@dmst.local') };
  const optRows = await prisma.masterOption.findMany();
  const options: Record<string, Record<string, string>> = {};
  for (const o of optRows) (options[o.categoryKey] ??= {})[o.code] = o.id;
  const loc = async (d: string, t: string, g?: string, v?: string) => {
    const dist = await prisma.district.findUniqueOrThrow({ where: { code: d } });
    const tal = await prisma.taluk.findUniqueOrThrow({ where: { districtId_name: { districtId: dist.id, name: t } } });
    const gp = g ? await prisma.gramPanchayat.findUniqueOrThrow({ where: { talukId_name: { talukId: tal.id, name: g } } }) : null;
    const vil = v && gp ? await prisma.village.findUniqueOrThrow({ where: { gramPanchayatId_name: { gramPanchayatId: gp.id, name: v } } }) : null;
    return { districtId: dist.id, talukId: tal.id, gramPanchayatId: gp?.id ?? null, villageId: vil?.id ?? null };
  };
  return { app, prisma, http, tokens, ids: { options, loc } };
}

let mobileSeq = 0;
/** A complete, valid MemberInput. */
export function member(ctx: Ctx, place: Record<string, string | null>, over: Record<string, unknown> = {}) {
  const o = ctx.ids.options;
  mobileSeq++;
  return {
    fullName: 'Test Person', fatherOrHusbandName: 'Test Father', mobile: `98450${String(10000 + mobileSeq).slice(-5)}`,
    genderId: o.GENDER.MALE, casteId: o.CASTE.CHANNA_DASAR,
    nativeDistrictId: place.districtId, nativeTalukId: place.talukId, nativeGramPanchayatId: place.gramPanchayatId, nativeVillageId: place.villageId,
    presentDistrictId: place.districtId, presentTalukId: place.talukId, presentGramPanchayatId: place.gramPanchayatId, presentVillageId: place.villageId,
    dateOfBirth: '1985-06-15', gotraBedagu: 'Kashyapa', educationId: o.EDUCATION.GRADUATE, occupationId: o.OCCUPATION.GOVT,
    maritalStatusId: o.MARITAL_STATUS.UNMARRIED, agricultureLand: false, ownSite: true, ownBuilding: false,
    rdNumber: 'RD-1', postalAddress: 'House 1, Test Street', remarks: 'jest', ...over,
  };
}

export const auth = (t: string) => ({ Authorization: `Bearer ${t}` });

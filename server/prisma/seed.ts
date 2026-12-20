// Reference data every environment needs. Idempotent: run as often as you like.
// Permission catalogue and the Super Admin grants are force-synced; other
// role grants are written only when the role is first created, so an
// administrator's edits survive re-seeding.
//   npx prisma db seed   (or npm run seed)
import 'dotenv/config';
import { PrismaClient } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import { ACTIONS, ALL_PERMS, DEFAULT_ROLES, MODULES } from '../src/common/permissions';
import { DISTRICTS, OPTIONS, talukCodes, VILLAGES } from './seed-data';

const prisma = new PrismaClient();
const log = (s: string) => console.info(`[seed] ${s}`);

async function permissions() {
  let i = 0;
  for (const m of MODULES) for (const a of ACTIONS) {
    const code = `${m.key}.${a.key}`;
    await prisma.permission.upsert({ where: { code }, create: { code, module: m.key, action: a.key, label: `${m.label}: ${a.label}`, sortOrder: i }, update: { module: m.key, action: a.key, label: `${m.label}: ${a.label}`, sortOrder: i } });
    i++;
  }
  await prisma.permission.deleteMany({ where: { code: { notIn: ALL_PERMS } } });
  log(`permissions: ${ALL_PERMS.length}`);
}

async function roles() {
  for (const r of DEFAULT_ROLES) {
    const existing = await prisma.role.findUnique({ where: { key: r.key } });
    const role = existing
      ? await prisma.role.update({ where: { id: existing.id }, data: { isSystem: true } })
      : await prisma.role.create({ data: { key: r.key, name: r.name, description: r.description, isSystem: true } });
    if (!existing || r.key === 'SUPER_ADMIN')
      await prisma.rolePermission.createMany({ data: r.perms.map((permissionCode) => ({ roleId: role.id, permissionCode })), skipDuplicates: true });
  }
  log(`roles: ${DEFAULT_ROLES.map((r) => r.key).join(', ')}`);
}

async function superAdmin() {
  const email = (process.env.SUPERADMIN_EMAIL ?? 'superadmin@dmst.local').trim().toLowerCase();
  const password = process.env.SUPERADMIN_PASSWORD ?? 'ChangeMe@2026';
  const role = await prisma.role.findUniqueOrThrow({ where: { key: 'SUPER_ADMIN' } });
  const existing = await prisma.adminUser.findUnique({ where: { email } });
  if (existing) {
    await prisma.adminUser.update({ where: { id: existing.id }, data: { roleId: role.id, status: 'ACTIVE' } });
    log(`super admin ${email}: present (password unchanged)`);
  } else {
    await prisma.adminUser.create({ data: { name: 'Super Admin', email, roleId: role.id, passwordHash: await bcrypt.hash(password, 11) } });
    log(`super admin ${email}: created`);
  }
}

async function options() {
  let n = 0;
  for (const [cat, list] of Object.entries(OPTIONS))
    for (const [i, [code, label]] of list.entries()) {
      await prisma.masterOption.upsert({ where: { categoryKey_code: { categoryKey: cat, code } }, create: { categoryKey: cat, code, label, sortOrder: (i + 1) * 10 }, update: { label, sortOrder: (i + 1) * 10, isActive: true } });
      n++;
    }
  log(`master options: ${Object.keys(OPTIONS).length} categories, ${n} options`);
}

async function locations() {
  let t = 0, g = 0, v = 0;
  for (const [di, d] of DISTRICTS.entries()) {
    const district = await prisma.district.upsert({ where: { code: d.code }, create: { name: d.name, code: d.code, sortOrder: di }, update: {} });
    const codes = talukCodes(d.taluks);
    for (const [ti, name] of d.taluks.entries()) {
      const ex = await prisma.taluk.findUnique({ where: { districtId_name: { districtId: district.id, name } } });
      if (!ex) await prisma.taluk.create({ data: { districtId: district.id, name, code: codes[ti], sortOrder: ti } });
      t++;
    }
  }
  for (const block of VILLAGES) {
    const district = await prisma.district.findUniqueOrThrow({ where: { code: block.district } });
    const taluk = await prisma.taluk.findUniqueOrThrow({ where: { districtId_name: { districtId: district.id, name: block.taluk } } });
    for (const [gi, gp] of block.gps.entries()) {
      const row = await prisma.gramPanchayat.upsert({ where: { talukId_name: { talukId: taluk.id, name: gp.name } }, create: { talukId: taluk.id, name: gp.name, sortOrder: gi }, update: {} });
      g++;
      for (const [vi, [name, pincode]] of gp.villages.entries()) {
        await prisma.village.upsert({ where: { gramPanchayatId_name: { gramPanchayatId: row.id, name } }, create: { gramPanchayatId: row.id, name, pincode, sortOrder: vi }, update: {} });
        v++;
      }
    }
  }
  log(`locations: ${DISTRICTS.length} districts, ${t} taluks, ${g} gram panchayats, ${v} villages`);
}

async function settings() {
  await prisma.organizationSettings.upsert({
    where: { id: 'default' },
    create: { id: 'default', footerText: '© 2026 DMST. All rights reserved.', postalAddress: 'DMST, Bengaluru, Karnataka' },
    update: {},
  });
  log('organisation settings: present');
}

async function main() {
  await permissions();
  await roles();
  await superAdmin();
  await options();
  await locations();
  await settings();
}

main().then(() => prisma.$disconnect()).catch(async (e) => { console.error(e); await prisma.$disconnect(); process.exit(1); });

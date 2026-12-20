import { execSync } from 'node:child_process';
import 'dotenv/config';
import { PrismaClient } from '@prisma/client';

// Fresh dmst_v2_test for every run: create the database if missing, drop and
// recreate its public schema, apply the real migrations, seed reference data.
export default async function () {
  const url = process.env.TEST_DATABASE_URL;
  if (!url || !/\/dmst_v2_test(\?|$)/.test(url)) throw new Error('TEST_DATABASE_URL must point at the dmst_v2_test database');
  const admin = new PrismaClient({ datasourceUrl: url.replace(/\/dmst_v2_test/, '/postgres') });
  const exists = await admin.$queryRaw<unknown[]>`SELECT 1 FROM pg_database WHERE datname = 'dmst_v2_test'`;
  if (!exists.length) await admin.$executeRawUnsafe('CREATE DATABASE dmst_v2_test');
  await admin.$disconnect();
  const db = new PrismaClient({ datasourceUrl: url });
  await db.$executeRawUnsafe('DROP SCHEMA IF EXISTS public CASCADE');
  await db.$executeRawUnsafe('CREATE SCHEMA public');
  await db.$disconnect();
  const env = { ...process.env, DATABASE_URL: url, PRISMA_HIDE_UPDATE_MESSAGE: '1' };
  execSync('npx prisma migrate deploy', { env, stdio: 'ignore' });
  execSync('npx ts-node --transpile-only prisma/seed.ts', { env, stdio: 'ignore' });
}

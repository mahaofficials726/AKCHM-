import 'dotenv/config';
import * as path from 'node:path';

function need(name: string): string {
  const v = process.env[name];
  if (!v) throw new Error(`Missing environment variable ${name}`);
  return v;
}

export const config = {
  port: Number(process.env.PORT ?? 4100),
  isProd: process.env.NODE_ENV === 'production',
  isTest: process.env.NODE_ENV === 'test',
  jwtSecret: need('JWT_SECRET'),
  accessTtlSeconds: Number(process.env.ACCESS_TTL_SECONDS ?? 900),
  refreshTtlDays: Number(process.env.REFRESH_TTL_DAYS ?? 7),
  aadhaarPepper: need('AADHAAR_PEPPER'),
  aadhaarKey: Buffer.from(need('AADHAAR_AES_KEY'), 'base64'),
  corsOrigins: (process.env.CORS_ORIGINS ?? 'http://localhost:3100').split(',').map((s) => s.trim()),
  storageDir: path.resolve(process.env.STORAGE_DIR ?? './storage'),
  loginRateLimit: Number(process.env.LOGIN_RATE_LIMIT ?? 10),
  maxUploadBytes: 2 * 1024 * 1024,
};
if (config.aadhaarKey.length !== 32) throw new Error('AADHAAR_AES_KEY must be 32 bytes, base64-encoded');

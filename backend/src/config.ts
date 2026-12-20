import "dotenv/config";

function need(name: string): string {
  const v = process.env[name];
  if (!v) throw new Error(`Missing environment variable ${name}`);
  return v;
}

export const config = {
  port: Number(process.env.PORT ?? 4000),
  isProd: process.env.NODE_ENV === "production",
  jwtSecret: new TextEncoder().encode(need("JWT_SECRET")),
  aadhaarPepper: need("AADHAAR_PEPPER"),
  otpPepper: need("OTP_PEPPER"),
  // Never honoured in production, whatever the variable says.
  otpDevEcho: process.env.NODE_ENV !== "production" && process.env.OTP_DEV_ECHO === "true",
  corsOrigins: (process.env.CORS_ORIGINS ?? "*").split(",").map((s) => s.trim()),
  storageDir: process.env.STORAGE_DIR ?? "./storage",
  publicBaseUrl: process.env.PUBLIC_BASE_URL ?? "http://localhost:4000",
  accessTtlSeconds: 15 * 60,
  memberRefreshDays: 60,
  adminRefreshDays: 7,
  maxUploadBytes: 5 * 1024 * 1024,
};

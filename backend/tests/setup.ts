// Runs in every test file before anything is imported: point Prisma at the
// test database.
import "dotenv/config";

if (!process.env.TEST_DATABASE_URL) throw new Error("TEST_DATABASE_URL is not set.");
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL;
process.env.NODE_ENV = "test";
process.env.OTP_DEV_ECHO = "true";

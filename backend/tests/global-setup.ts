// Runs once before the suite: creates/updates the schema of the TEST database
// and loads the reference data. The development database is never touched.
import "dotenv/config";
import { execSync } from "node:child_process";

export default function setup() {
  const url = process.env.TEST_DATABASE_URL;
  if (!url) throw new Error("TEST_DATABASE_URL is not set — tests need their own database.");
  if (url === process.env.DATABASE_URL) throw new Error("TEST_DATABASE_URL must not be the development database.");
  const env = { ...process.env, DATABASE_URL: url, NODE_ENV: "test" };
  execSync("npx prisma db push --skip-generate --accept-data-loss", { env, stdio: "pipe" });
  execSync("npx tsx prisma/seed.ts", { env, stdio: "pipe" });
}

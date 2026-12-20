// Brings an EXISTING database to the "22 fields" state that a fresh
// `npm run db:seed` produces (see prisma/upgrade-22.ts for what changes).
// Idempotent; never deletes data.
//
//   npm run db:upgrade-22:prepare   # adds Member.serialNo in creation order
//   npx prisma db push              # adds the other new columns
//   npm run db:upgrade-22           # master data, field settings, ID format, locations
//
// Add --force to re-apply the one-time changes (relabels, deactivations, ID
// format, location codes) after they have been applied once.
import "dotenv/config";
import { prisma } from "../src/db.js";
import { applyUpgrade22, prepareSerialNo } from "../prisma/upgrade-22.js";

const log = (s: string) => console.info(`[upgrade-22] ${s}`);

async function main() {
  if (process.argv.includes("--prepare")) {
    await prepareSerialNo(prisma, log);
    log("prepared; now run `npx prisma db push`, then `npm run db:upgrade-22`");
    return;
  }
  await applyUpgrade22(prisma, { force: process.argv.includes("--force"), log });
  log("done");
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());

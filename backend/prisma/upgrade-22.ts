// The "22 fields" upgrade: the member register the organisation asked for
// (Sl No, native and present place, Gotra/Bedagu, marriage date, land / site /
// building, RD No., postal address, remarks), its dropdown lists and field
// settings, the BENG-ANEK-0001-01 ID format and every Karnataka district and
// taluk with 4-letter codes.
//
// Used by prisma/seed.ts (fresh databases) and scripts/upgrade-22-fields.ts
// (existing databases). Idempotent. Rows are created when missing on every
// run; the one-time changes (relabels, deactivations, the new ID format
// version, location code changes) are applied once and recorded in
// SystemSetting "upgrade.22-fields", so later edits by an administrator are
// not undone by running the seed again. Pass { force: true } to re-apply them.
import type { PrismaClient } from "@prisma/client";
import type { Tx } from "../src/db.js";
import { checkKarnataka, KARNATAKA } from "./data/karnataka.js";

export const UPGRADE_KEY = "upgrade.22-fields";

export const TARGET_ID_FORMAT = {
  orgPrefix: "",
  familyTemplate: "{DIST}-{TALUK}-{SEQ}",
  memberTemplate: "{FAMILY}-{MSEQ}",
  familyScope: "TALUK" as const,
  familySeqWidth: 4,
  memberSeqWidth: 2,
};

// Dropdown lists whose active options must be exactly these (others are
// deactivated, never deleted: old member records keep pointing at them).
export const OPTION_TARGETS: { key: string; label: string; description: string; options: [code: string, label: string][] }[] = [
  {
    key: "CASTE_CATEGORY", label: "Caste", description: "Caste of the member.",
    options: [["CHANNA_DASAR", "Channa Dasar"], ["BOLEYA_DASAR", "Boleya Dasar"], ["MALA_DASARI", "Mala Dasari"], ["HOLEYA_DASARI", "Holeya Dasari"]],
  },
  {
    key: "OCCUPATION", label: "Job", description: "Main job or occupation.",
    options: [["STUDENT", "Student"], ["GOVT", "Government"], ["PUBLIC_SECTOR", "Public sector"], ["PRIVATE_SECTOR", "Private sector"], ["AGRICULTURIST", "Agriculturist"], ["RETIRED", "Retired"], ["OTHERS", "Others"]],
  },
  { key: "MARITAL_STATUS", label: "Marital status", description: "Marital status of the member.", options: [["MARRIED", "Married"], ["UNMARRIED", "Unmarried"]] },
];
// Lists that are only renamed.
export const CATEGORY_LABELS: Record<string, string> = { EDUCATION: "Qualification" };

// fieldKey, label, section, visible, required, locked, helpText, sortOrder
export type FieldRow = [string, string, string, boolean, boolean, boolean, string | null, number];
export const NEW_FIELDS: FieldRow[] = [
  ["nativeDistrictId", "Native district", "native", true, true, true, null, 61],
  ["nativeTalukId", "Native taluk", "native", true, true, true, null, 62],
  ["nativeGramPanchayatId", "Native gram panchayat", "native", true, false, false, null, 63],
  ["nativeVillageId", "Native village", "native", true, false, false, null, 64],
  ["dateOfMarriage", "Date of marriage", "personal", true, false, false, "Asked only when the marital status is Married.", 125],
  ["postalAddress", "Postal address", "contact", true, false, false, "Full address for letters, with PIN code.", 145],
  ["gotraBedagu", "Gotra / Bedagu", "other", true, false, false, null, 192],
  ["agricultureLand", "Agriculture land", "other", true, false, false, null, 215],
  ["ownSite", "Own site", "other", true, false, false, null, 220],
  ["ownBuilding", "Own building", "other", true, false, false, null, 225],
  ["rdNumber", "RD No.", "other", true, false, false, null, 230],
  ["remarks", "Remarks", "other", true, false, false, null, 240],
];
// One-time changes to existing field settings.
export const FIELD_CHANGES: Record<string, { label?: string; visible?: boolean; required?: boolean }> = {
  fatherOrGuardianName: { label: "Father / Husband name", visible: true, required: true },
  casteCategoryId: { label: "Caste", visible: true, required: true },
  educationId: { label: "Qualification" },
  occupationId: { label: "Job" },
  districtId: { label: "Present district" },
  talukId: { label: "Present taluk" },
  gramPanchayatId: { label: "Present gram panchayat" },
  villageId: { label: "Present village" },
  gotraId: { visible: false, required: false },
  landHoldingId: { visible: false, required: false },
  propertyOwnershipId: { visible: false, required: false },
};

type Log = (s: string) => void;
const norm = (s: string) => s.trim().toLowerCase().replace(/\s+/g, " ");

// ───────────── Member.serialNo ─────────────
// `prisma db push` reports a possible data loss when it adds the unique
// serialNo column to a table with rows (and would number them in no
// particular order). Run this BEFORE db push on an existing database: it adds
// the column exactly as Prisma defines it, numbered in creation order, so db
// push has nothing left to do for it.
export async function prepareSerialNo(db: PrismaClient, log: Log = () => {}) {
  const [{ n }] = await db.$queryRaw<{ n: bigint }[]>`
    SELECT count(*) AS n FROM information_schema.columns
    WHERE table_schema = current_schema() AND table_name = 'Member' AND column_name = 'serialNo'`;
  if (Number(n)) {
    log("Member.serialNo: column already present");
    return false;
  }
  await db.$transaction(async (tx) => {
    await tx.$executeRawUnsafe(`ALTER TABLE "Member" ADD COLUMN "serialNo" INTEGER`);
    await tx.$executeRawUnsafe(`CREATE SEQUENCE "Member_serialNo_seq" AS INTEGER OWNED BY "Member"."serialNo"`);
    await tx.$executeRawUnsafe(
      `UPDATE "Member" m SET "serialNo" = o.rn FROM (SELECT id, row_number() OVER (ORDER BY "createdAt", id) AS rn FROM "Member") o WHERE o.id = m.id`,
    );
    await tx.$executeRawUnsafe(`SELECT setval('"Member_serialNo_seq"', COALESCE((SELECT max("serialNo") FROM "Member"), 0) + 1, false)`);
    await tx.$executeRawUnsafe(`ALTER TABLE "Member" ALTER COLUMN "serialNo" SET DEFAULT nextval('"Member_serialNo_seq"'), ALTER COLUMN "serialNo" SET NOT NULL`);
    await tx.$executeRawUnsafe(`CREATE UNIQUE INDEX "Member_serialNo_key" ON "Member"("serialNo")`);
  });
  log("Member.serialNo: added and numbered in creation order");
  return true;
}

// Renumbers serialNo in creation order if it is not (e.g. after a db push
// that created the column itself). One-time step only.
async function renumberSerials(tx: Tx, log: Log) {
  const [{ n }] = await tx.$queryRaw<{ n: bigint }[]>`
    SELECT count(*) AS n FROM (SELECT "serialNo", row_number() OVER (ORDER BY "createdAt", id) AS rn FROM "Member") x WHERE x."serialNo" <> x.rn`;
  if (Number(n)) {
    // Two passes so the unique index never sees a transient duplicate.
    await tx.$executeRawUnsafe(`UPDATE "Member" m SET "serialNo" = -o.rn FROM (SELECT id, row_number() OVER (ORDER BY "createdAt", id) AS rn FROM "Member") o WHERE o.id = m.id`);
    await tx.$executeRawUnsafe(`UPDATE "Member" SET "serialNo" = -"serialNo"`);
    log(`Member.serialNo: renumbered ${n} row(s) in creation order`);
  }
  await tx.$executeRawUnsafe(`SELECT setval(pg_get_serial_sequence('"Member"', 'serialNo'), COALESCE((SELECT max("serialNo") FROM "Member"), 0) + 1, false)`);
}

// ───────────── Locations ─────────────
// Matches existing districts/taluks by name (then by code), so rows that
// families, gram panchayats and villages already point at are updated in
// place, never duplicated. Codes and sort order of existing rows change only
// when `updateExisting` is set (the one-time step); issued IDs are stored on
// each record and do not change.
export async function syncKarnatakaLocations(db: Tx, updateExisting: boolean, log: Log = () => {}) {
  checkKarnataka();
  const s = { districtsCreated: 0, districtsUpdated: 0, taluksCreated: 0, taluksUpdated: 0 };
  const districts = await db.district.findMany();
  for (const [i, d] of KARNATAKA.entries()) {
    const sortOrder = (i + 1) * 10;
    let row = districts.find((x) => norm(x.name) === norm(d.name)) ?? districts.find((x) => x.code === d.code);
    if (!row) {
      if (districts.some((x) => x.code === d.code)) throw new Error(`District code ${d.code} is used by another district`);
      row = await db.district.create({ data: { name: d.name, code: d.code, sortOrder } });
      districts.push(row);
      s.districtsCreated++;
    } else if (updateExisting && (row.code !== d.code || row.sortOrder !== sortOrder)) {
      const clash = districts.find((x) => x.code === d.code && x.id !== row!.id);
      if (clash) throw new Error(`District code ${d.code} is already used by ${clash.name}`);
      const updated = await db.district.update({ where: { id: row.id }, data: { code: d.code, sortOrder } });
      districts.splice(districts.indexOf(row), 1, updated);
      row = updated;
      s.districtsUpdated++;
    }

    const taluks = await db.taluk.findMany({ where: { districtId: row.id } });
    for (const [j, [name, code]] of d.taluks.entries()) {
      const tSort = (j + 1) * 10;
      const t = taluks.find((x) => norm(x.name) === norm(name)) ?? taluks.find((x) => x.code === code);
      if (!t) {
        if (taluks.some((x) => x.code === code)) throw new Error(`Taluk code ${d.code}/${code} is used by another taluk`);
        taluks.push(await db.taluk.create({ data: { districtId: row.id, name, code, sortOrder: tSort } }));
        s.taluksCreated++;
      } else if (updateExisting && (t.code !== code || t.sortOrder !== tSort)) {
        const clash = taluks.find((x) => x.code === code && x.id !== t.id);
        if (clash) throw new Error(`Taluk code ${d.code}/${code} is already used by ${clash.name}`);
        taluks.splice(taluks.indexOf(t), 1, await db.taluk.update({ where: { id: t.id }, data: { code, sortOrder: tSort } }));
        s.taluksUpdated++;
      }
    }
  }
  log(`locations: ${KARNATAKA.length} districts / ${KARNATAKA.reduce((n, d) => n + d.taluks.length, 0)} taluks in the list; created ${s.districtsCreated}/${s.taluksCreated}, updated ${s.districtsUpdated}/${s.taluksUpdated} (districts/taluks)`);
  return s;
}

// ───────────── The upgrade ─────────────

async function columnsReady(db: PrismaClient) {
  const rows = await db.$queryRaw<{ column_name: string }[]>`
    SELECT column_name FROM information_schema.columns
    WHERE table_schema = current_schema() AND table_name = 'Member' AND column_name IN ('serialNo', 'nativeDistrictId', 'remarks')`;
  return rows.length === 3;
}

export async function applyUpgrade22(db: PrismaClient, opts: { force?: boolean; log?: Log } = {}) {
  const log = opts.log ?? (() => {});
  if (!(await columnsReady(db)))
    throw new Error("The Member table has no 22-field columns yet. Run `npm run db:upgrade-22:prepare`, then `npx prisma db push`, then this again.");

  // Always: create what is missing.
  for (const c of OPTION_TARGETS)
    for (const [j, [code, label]] of c.options.entries())
      if (await db.masterCategory.findUnique({ where: { key: c.key } }))
        await db.masterOption.upsert({
          where: { categoryKey_code: { categoryKey: c.key, code } },
          create: { categoryKey: c.key, code, label, sortOrder: (j + 1) * 10 },
          update: {},
        });
  for (const [fieldKey, label, section, visible, required, locked, helpText, sortOrder] of NEW_FIELDS)
    await db.fieldSetting.upsert({
      where: { fieldKey },
      create: { fieldKey, label, section, visible, required, locked, helpText, sortOrder },
      update: { locked, section },
    });

  const marker = await db.systemSetting.findUnique({ where: { key: UPGRADE_KEY } });
  const once = !marker || !!opts.force;
  await syncKarnatakaLocations(db, once, log);
  if (!once) {
    log(`one-time changes: already applied ${(marker!.value as { appliedAt?: string }).appliedAt ?? ""} (use --force to re-apply)`);
    return { applied: false };
  }

  await db.$transaction(
    async (tx) => {
      // Dropdown lists.
      for (const c of OPTION_TARGETS) {
        if (!(await tx.masterCategory.findUnique({ where: { key: c.key } }))) continue;
        await tx.masterCategory.update({ where: { key: c.key }, data: { label: c.label, description: c.description } });
        for (const [j, [code, label]] of c.options.entries())
          await tx.masterOption.update({ where: { categoryKey_code: { categoryKey: c.key, code } }, data: { label, isActive: true, sortOrder: (j + 1) * 10 } });
        const off = await tx.masterOption.updateMany({
          where: { categoryKey: c.key, isActive: true, code: { notIn: c.options.map(([code]) => code) } },
          data: { isActive: false },
        });
        log(`list ${c.key}: "${c.label}" with ${c.options.map(([, l]) => l).join(", ")}${off.count ? `; ${off.count} old option(s) deactivated` : ""}`);
      }
      for (const [key, label] of Object.entries(CATEGORY_LABELS))
        await tx.masterCategory.updateMany({ where: { key }, data: { label } });

      // Field settings.
      for (const [fieldKey, ch] of Object.entries(FIELD_CHANGES))
        await tx.fieldSetting.updateMany({ where: { fieldKey }, data: ch });
      log(`field settings: ${NEW_FIELDS.length} new fields; relabelled/hidden ${Object.keys(FIELD_CHANGES).join(", ")}`);

      // ID format: a new version; issued IDs stay as they are.
      const active = await tx.idFormatConfig.findFirst({ where: { isActive: true } });
      const same = active && (Object.keys(TARGET_ID_FORMAT) as (keyof typeof TARGET_ID_FORMAT)[]).every((k) => active[k] === TARGET_ID_FORMAT[k]);
      if (!same) {
        const last = await tx.idFormatConfig.findFirst({ orderBy: { version: "desc" } });
        await tx.idFormatConfig.updateMany({ where: { isActive: true }, data: { isActive: false } });
        const v = await tx.idFormatConfig.create({ data: { ...TARGET_ID_FORMAT, version: (last?.version ?? 0) + 1, isActive: true } });
        log(`ID format v${v.version}: {DIST}-{TALUK}-{SEQ} / {FAMILY}-{MSEQ}, e.g. BENG-ANEK-0001-01 (v${active?.version ?? "-"} deactivated)`);
      } else log(`ID format: v${active!.version} already ${TARGET_ID_FORMAT.familyTemplate}`);

      await renumberSerials(tx, log);
      await tx.systemSetting.upsert({
        where: { key: UPGRADE_KEY },
        create: { key: UPGRADE_KEY, value: { appliedAt: new Date().toISOString() } },
        update: { value: { appliedAt: new Date().toISOString(), forced: !!opts.force } },
      });
    },
    { timeout: 120_000 },
  );
  log("one-time changes: applied");
  return { applied: true };
}

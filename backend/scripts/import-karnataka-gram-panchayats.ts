import "dotenv/config";
import { readFile } from "node:fs/promises";
import { prisma } from "../src/db.js";

// Source: Local Government Directory dump, Karnataka, 08 Dec 2026.
// https://github.com/ramSeraph/opendata/releases/tag/lgd-latest
const CSV = process.env.LGD_PRI_CSV ?? "./storage/pri_local_bodies.08Dec2026.csv";

function parseLine(line: string): string[] {
  const out: string[] = [];
  let value = "";
  let quoted = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') {
      if (quoted && line[i + 1] === '"') { value += '"'; i++; }
      else quoted = !quoted;
    } else if (ch === "," && !quoted) { out.push(value); value = ""; }
    else value += ch;
  }
  out.push(value);
  return out;
}

function key(value: string): string {
  const normalized = value.toLowerCase().replace(/&/g, "and").replace(/bangalore/g, "bengaluru").replace(/belgaum/g, "belagavi").replace(/bellary/g, "ballari").replace(/gulbarga/g, "kalaburagi").replace(/[^a-z0-9]/g, "");
  const aliases: Record<string, string> = {
    bagalkot: "bagalkote", chikballapur: "chikkaballapura", davangere: "davanagere", bengalurusouth: "ramanagara", chamarajanagar: "chamarajanagara",
    athni: "athani", bylahongal: "bailhongal", kagawada: "kagwad", parasgad: "saundatti", raybag: "raibag", devanhalli: "devanahalli", dodballapur: "doddaballapura",
    chittaguppa: "chitguppa", hulasuru: "hulsoor", kamalanagara: "kamalnagar", bantval: "bantwal", beltangadi: "belthangady", mudubidare: "moodabidri", sulya: "sullia",
    gajendragada: "gajendragad", laxmeshwara: "lakshmeshwar", naragund: "nargund", arkalgud: "arakalagudu", holenarsipur: "holenarsipura", sakaleshpur: "sakleshpura",
    hanagal: "hangal", chitapur: "chittapur", shabad: "shahabad", kushalanagar: "kushalnagar", kgf: "kolargoldfieldskgf", kukunuru: "kukanoor", krishnarajpet: "krpete",
    heggadadevankote: "hdkote", krishnarajanagara: "krnagar", piriyapatna: "periyapatna", sirawara: "sirwar", shikarpur: "shikaripura", tirthahalli: "thirthahalli",
    chiknayakanhalli: "chikkanayakanahalli", brahmavara: "brahmavar", bynduru: "byndoor", karkal: "karkala", honavar: "honnavar", supa: "joida", hadagalli: "hoovinahadagali",
    harappanahalli: "harapanahalli", kottur: "kotturu", almel: "alamel", chadachana: "chadachan", thalikoti: "talikoti", gurumitkal: "gurmitkal",
    guledagudda: "guledgudda", rabakavibanahatti: "rabkavibanhatti", sandur: "sanduru", chikodi: "chikkodi", hukeri: "hukkeri", hanuru: "hanur", hosdurga: "hosadurga",
    ullala: "ulla", harihara: "harihar", mundaragi: "mundargi", somvarpet: "somwarpet", malvalli: "malavalli", shrirangapattana: "srirangapatna",
    saraguru: "saragur", tirumakudalnarsipur: "tnarasipura", devarahipparagi: "devarahippargi", thikota: "tikota",
  };
  return aliases[normalized] ?? normalized;
}

const text = await readFile(CSV, "utf8");
const lines = text.split(/\r?\n/).filter(Boolean);
const headers = parseLine(lines[0]);
const rows = lines.slice(1).map((line) => Object.fromEntries(parseLine(line).map((v, i) => [headers[i], v])));
const karnataka = rows.filter((r) => r["State Name"] === "Karnataka");
const zillas = new Map(karnataka.filter((r) => r["Localbody Type Name"] === "Zila Panchayat").map((r) => [r["Localbody Code"], r["Localbody Name (In English)"]]));
const taluks = new Map(karnataka.filter((r) => r["Localbody Type Name"] === "Taluka Panchayat").map((r) => [r["Localbody Code"], { name: r["Localbody Name (In English)"], district: zillas.get(r["Parent Localbody Code"]) ?? "" }]));
const gps = karnataka.filter((r) => r["Localbody Type Name"] === "Gram Panchayat");

const districts = await prisma.district.findMany({ include: { taluks: true } });
const districtMap = new Map(districts.map((d) => [key(d.name), d]));
let imported = 0;
let skipped = 0;
const skippedTaluks = new Set<string>();
const sortOrders = new Map<string, number>();

for (const row of gps) {
  const parent = taluks.get(row["Parent Localbody Code"]) ?? (row["Parent Localbody Code"] === "296787" ? { name: "Nyamathi", district: "Davanagere" } : undefined);
  const district = parent ? districtMap.get(key(parent.district)) : undefined;
  let taluk = district && parent ? district.taluks.find((t) => key(t.name) === key(parent.name)) : undefined;
  if (!taluk && district && parent) {
    // The current project master predates a few LGD taluk reorganisations.
    // Add those taluks so every official GP has a valid parent instead of
    // silently dropping the GP.
    taluk = await prisma.taluk.create({
      data: { districtId: district.id, name: parent.name.trim(), code: `LGD-${row["Parent Localbody Code"]}`, sortOrder: district.taluks.length + 1 },
    });
    district.taluks.push(taluk);
  }
  if (!taluk) {
    skipped++;
    if (parent) skippedTaluks.add(`${parent.district} / ${parent.name}`);
    continue;
  }
  const sortOrder = sortOrders.get(taluk.id) ?? 0;
  await prisma.gramPanchayat.upsert({
    where: { talukId_name: { talukId: taluk.id, name: row["Localbody Name (In English)"].trim() } },
    create: { talukId: taluk.id, name: row["Localbody Name (In English)"].trim(), code: row["Localbody Code"], sortOrder },
    update: { code: row["Localbody Code"], isActive: true, sortOrder },
  });
  sortOrders.set(taluk.id, sortOrder + 1);
  imported++;
}

console.info(`[lgd] Karnataka GPs: ${gps.length}; imported/updated: ${imported}; skipped: ${skipped}`);
if (skippedTaluks.size) console.info(`[lgd] Unmatched district/taluks: ${[...skippedTaluks].sort().join(" | ")}`);
await prisma.$disconnect();

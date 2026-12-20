import type { IdFormatConfig } from "@prisma/client";
import { z } from "zod";
import type { Tx } from "../db.js";
import { badRequest, conflict } from "./errors.js";

// Identification numbers are issued only here, inside the caller's
// transaction. An issued code is stored verbatim and never recomputed, so a
// later format change affects new IDs only.

export const idConfigInput = z
  .object({
    orgPrefix: z.string().trim().regex(/^[A-Z0-9]{0,8}$/, "Use up to 8 capital letters or digits."),
    familyTemplate: z.string().trim().min(5).max(60),
    memberTemplate: z.string().trim().min(5).max(60),
    familyScope: z.enum(["GLOBAL", "DISTRICT", "TALUK"]),
    familySeqWidth: z.number().int().min(3).max(8),
    memberSeqWidth: z.number().int().min(1).max(4),
  })
  .superRefine((v, ctx) => {
    const allowedF = ["ORG", "DIST", "TALUK", "SEQ"];
    const allowedM = ["FAMILY", "MSEQ"];
    const tokens = (t: string) => [...t.matchAll(/\{(\w+)\}/g)].map((m) => m[1]);
    const ft = tokens(v.familyTemplate);
    const mt = tokens(v.memberTemplate);
    if (!ft.includes("SEQ")) ctx.addIssue({ code: "custom", path: ["familyTemplate"], message: "The family format must contain {SEQ}." });
    if (ft.some((t) => !allowedF.includes(t))) ctx.addIssue({ code: "custom", path: ["familyTemplate"], message: `Allowed tokens: ${allowedF.map((t) => `{${t}}`).join(" ")}` });
    if (v.familyScope !== "GLOBAL" && !ft.includes("DIST")) ctx.addIssue({ code: "custom", path: ["familyTemplate"], message: "District or taluk numbering needs {DIST} in the format, or IDs would collide." });
    if (v.familyScope === "TALUK" && !ft.includes("TALUK")) ctx.addIssue({ code: "custom", path: ["familyTemplate"], message: "Taluk numbering needs {TALUK} in the format, or IDs would collide." });
    if (!mt.includes("FAMILY") || !mt.includes("MSEQ")) ctx.addIssue({ code: "custom", path: ["memberTemplate"], message: "The member format must contain {FAMILY} and {MSEQ}." });
    if (mt.some((t) => !allowedM.includes(t))) ctx.addIssue({ code: "custom", path: ["memberTemplate"], message: `Allowed tokens: ${allowedM.map((t) => `{${t}}`).join(" ")}` });
    if (/[^A-Za-z0-9{}\-/_]/.test(v.familyTemplate.replace(/\{\w+\}/g, ""))) ctx.addIssue({ code: "custom", path: ["familyTemplate"], message: "Use only letters, digits, - / _ between tokens." });
  });

export type IdConfigInput = z.infer<typeof idConfigInput>;

export function formatFamilyCode(cfg: Pick<IdFormatConfig, "orgPrefix" | "familyTemplate" | "familySeqWidth">, dist: string, taluk: string, seq: number) {
  return cfg.familyTemplate
    .replace("{ORG}", cfg.orgPrefix)
    .replace("{DIST}", dist)
    .replace("{TALUK}", taluk)
    .replace("{SEQ}", String(seq).padStart(cfg.familySeqWidth, "0"))
    .replace(/^-+|-+$/g, "");
}

export function formatMemberCode(cfg: Pick<IdFormatConfig, "memberTemplate" | "memberSeqWidth">, familyCode: string, n: number) {
  return cfg.memberTemplate.replace("{FAMILY}", familyCode).replace("{MSEQ}", String(n).padStart(cfg.memberSeqWidth, "0"));
}

export async function nextSequence(tx: Tx, scopeKey: string): Promise<number> {
  const rows = await tx.$queryRaw<{ lastValue: number }[]>`
    INSERT INTO "IdSequence" ("scopeKey", "lastValue", "updatedAt") VALUES (${scopeKey}, 1, now())
    ON CONFLICT ("scopeKey") DO UPDATE SET "lastValue" = "IdSequence"."lastValue" + 1, "updatedAt" = now()
    RETURNING "lastValue"`;
  return Number(rows[0].lastValue);
}

export async function activeIdConfig(tx: Tx) {
  const cfg = await tx.idFormatConfig.findFirst({ where: { isActive: true } });
  if (!cfg) throw conflict("Identification format is not configured. Ask an administrator to set it up in Master Configuration.");
  return cfg;
}

export async function issueFamilyCode(tx: Tx, district: { id: string; code: string }, taluk: { id: string; code: string }) {
  const cfg = await activeIdConfig(tx);
  const scopeKey =
    cfg.familyScope === "GLOBAL" ? "family:GLOBAL" : cfg.familyScope === "DISTRICT" ? `family:D:${district.id}` : `family:T:${taluk.id}`;
  for (let attempt = 0; attempt < 20; attempt++) {
    const seq = await nextSequence(tx, scopeKey);
    const code = formatFamilyCode(cfg, district.code, taluk.code, seq);
    const taken = await tx.family.findUnique({ where: { familyCode: code }, select: { id: true } });
    if (!taken) return { code, version: cfg.version };
  }
  throw badRequest("Could not allocate a unique Family ID. Check the identification format.");
}

export async function issueMemberNumber(tx: Tx, familyId: string, familyCode: string) {
  const cfg = await activeIdConfig(tx);
  // Row-level increment: concurrent registrations into one family serialise here.
  const rows = await tx.$queryRaw<{ n: number }[]>`
    UPDATE "Family" SET "nextMemberNumber" = "nextMemberNumber" + 1, "updatedAt" = now()
    WHERE "id" = ${familyId} RETURNING "nextMemberNumber" - 1 AS n`;
  const n = Number(rows[0].n);
  return { memberNumber: n, memberCode: formatMemberCode(cfg, familyCode, n) };
}

export async function issueRegNo(tx: Tx) {
  const year = new Date().getFullYear();
  const seq = await nextSequence(tx, `reg:${year}`);
  return `REG-${year}-${String(seq).padStart(6, "0")}`;
}

export async function issueTicketNo(tx: Tx) {
  const seq = await nextSequence(tx, "ticket");
  return `SR-${String(seq).padStart(6, "0")}`;
}

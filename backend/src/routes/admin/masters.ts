import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin } from "../../lib/auth.js";
import { badRequest, conflict, notFound } from "../../lib/errors.js";
import { formatFamilyCode, formatMemberCode, idConfigInput } from "../../lib/ids.js";
import { getWorkflow, workflowSchema } from "../../lib/settings.js";
import { parse } from "../../lib/validate.js";

const code = z.string().trim().toUpperCase().regex(/^[A-Z0-9]{2,6}$/, "Use 2–6 capital letters or digits.");
const name = z.string().trim().min(2, "Enter a name.").max(100);
const listQ = z.object({ q: z.string().trim().max(100).optional(), includeInactive: z.enum(["true", "false"]).default("true") });

export async function masterRoutes(app: FastifyInstance) {
  // ───── Locations ─────
  app.get("/masters/districts", async (req) => {
    await requireAdmin(req, "masters.view");
    const q = parse(listQ, req.query);
    const rows = await prisma.district.findMany({
      where: { ...(q.includeInactive === "false" ? { isActive: true } : {}), ...(q.q ? { name: { contains: q.q, mode: "insensitive" } } : {}) },
      orderBy: [{ sortOrder: "asc" }, { name: "asc" }],
      include: { _count: { select: { taluks: true, families: true } } },
    });
    return { items: rows.map((r) => ({ id: r.id, name: r.name, code: r.code, isActive: r.isActive, sortOrder: r.sortOrder, taluks: r._count.taluks, families: r._count.families })) };
  });
  app.post("/masters/districts", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ name, code, sortOrder: z.number().int().default(0) }), req.body);
    if (await prisma.district.findUnique({ where: { code: b.code } })) throw conflict("This district code is already used.", { fields: { code: "Already used." } });
    const d = await prisma.district.create({ data: b });
    await audit(admin.actor, "master.create", "District", d.id, `Added district ${d.name} (${d.code})`);
    return d;
  });
  app.put<{ Params: { id: string } }>("/masters/districts/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ name, code, sortOrder: z.number().int().default(0), isActive: z.boolean() }), req.body);
    const before = await prisma.district.findUnique({ where: { id: req.params.id }, include: { _count: { select: { families: true } } } });
    if (!before) throw notFound("District");
    // Codes appear inside issued Family IDs; once used they are frozen.
    if (before.code !== b.code && before._count.families) throw conflict("This code is part of issued Family IDs and cannot change.", { fields: { code: "In use by issued IDs." } });
    const d = await prisma.district.update({ where: { id: before.id }, data: b });
    await audit(admin.actor, "master.update", "District", d.id, `Updated district ${d.name}`, { before, after: d });
    return d;
  });

  app.get("/masters/taluks", async (req) => {
    await requireAdmin(req, "masters.view");
    const q = parse(listQ.extend({ districtId: z.string().optional() }), req.query);
    const rows = await prisma.taluk.findMany({
      where: { ...(q.districtId ? { districtId: q.districtId } : {}), ...(q.includeInactive === "false" ? { isActive: true } : {}), ...(q.q ? { name: { contains: q.q, mode: "insensitive" } } : {}) },
      orderBy: [{ district: { name: "asc" } }, { sortOrder: "asc" }, { name: "asc" }],
      include: { district: true, _count: { select: { gramPanchayats: true, families: true } } },
    });
    return { items: rows.map((r) => ({ id: r.id, name: r.name, code: r.code, isActive: r.isActive, sortOrder: r.sortOrder, districtId: r.districtId, district: r.district.name, gramPanchayats: r._count.gramPanchayats, families: r._count.families })) };
  });
  app.post("/masters/taluks", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ districtId: z.string().min(1, "Select a district."), name, code, sortOrder: z.number().int().default(0) }), req.body);
    if (await prisma.taluk.findFirst({ where: { districtId: b.districtId, code: b.code } })) throw conflict("This taluk code is already used in the district.", { fields: { code: "Already used." } });
    const t = await prisma.taluk.create({ data: b });
    await audit(admin.actor, "master.create", "Taluk", t.id, `Added taluk ${t.name} (${t.code})`);
    return t;
  });
  app.put<{ Params: { id: string } }>("/masters/taluks/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ name, code, sortOrder: z.number().int().default(0), isActive: z.boolean() }), req.body);
    const before = await prisma.taluk.findUnique({ where: { id: req.params.id }, include: { _count: { select: { families: true } } } });
    if (!before) throw notFound("Taluk");
    if (before.code !== b.code && before._count.families) throw conflict("This code is part of issued Family IDs and cannot change.", { fields: { code: "In use by issued IDs." } });
    const t = await prisma.taluk.update({ where: { id: before.id }, data: b });
    await audit(admin.actor, "master.update", "Taluk", t.id, `Updated taluk ${t.name}`, { before, after: t });
    return t;
  });

  app.get("/masters/gram-panchayats", async (req) => {
    await requireAdmin(req, "masters.view");
    const q = parse(listQ.extend({ talukId: z.string().optional() }), req.query);
    const rows = await prisma.gramPanchayat.findMany({
      where: { ...(q.talukId ? { talukId: q.talukId } : {}), ...(q.includeInactive === "false" ? { isActive: true } : {}), ...(q.q ? { name: { contains: q.q, mode: "insensitive" } } : {}) },
      orderBy: [{ sortOrder: "asc" }, { name: "asc" }],
      include: { taluk: { include: { district: true } }, _count: { select: { villages: true, families: true } } },
      take: 1000,
    });
    return { items: rows.map((r) => ({ id: r.id, name: r.name, code: r.code, isActive: r.isActive, sortOrder: r.sortOrder, talukId: r.talukId, taluk: r.taluk.name, district: r.taluk.district.name, villages: r._count.villages, families: r._count.families })) };
  });
  app.post("/masters/gram-panchayats", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ talukId: z.string().min(1, "Select a taluk."), name, code: z.string().trim().max(10).optional().nullable(), sortOrder: z.number().int().default(0) }), req.body);
    const g = await prisma.gramPanchayat.create({ data: b });
    await audit(admin.actor, "master.create", "GramPanchayat", g.id, `Added gram panchayat ${g.name}`);
    return g;
  });
  app.put<{ Params: { id: string } }>("/masters/gram-panchayats/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ name, code: z.string().trim().max(10).optional().nullable(), sortOrder: z.number().int().default(0), isActive: z.boolean() }), req.body);
    const g = await prisma.gramPanchayat.update({ where: { id: req.params.id }, data: b });
    await audit(admin.actor, "master.update", "GramPanchayat", g.id, `Updated gram panchayat ${g.name}`);
    return g;
  });

  app.get("/masters/villages", async (req) => {
    await requireAdmin(req, "masters.view");
    const q = parse(listQ.extend({ gramPanchayatId: z.string().optional() }), req.query);
    const rows = await prisma.village.findMany({
      where: { ...(q.gramPanchayatId ? { gramPanchayatId: q.gramPanchayatId } : {}), ...(q.includeInactive === "false" ? { isActive: true } : {}), ...(q.q ? { name: { contains: q.q, mode: "insensitive" } } : {}) },
      orderBy: [{ sortOrder: "asc" }, { name: "asc" }],
      include: { gramPanchayat: { include: { taluk: true } }, _count: { select: { families: true } } },
      take: 1000,
    });
    return { items: rows.map((r) => ({ id: r.id, name: r.name, pincode: r.pincode, isActive: r.isActive, sortOrder: r.sortOrder, gramPanchayatId: r.gramPanchayatId, gramPanchayat: r.gramPanchayat.name, taluk: r.gramPanchayat.taluk.name, families: r._count.families })) };
  });
  const pincode = z.string().trim().optional().nullable().transform((v) => v || null).refine((v) => v === null || /^[1-9]\d{5}$/.test(v), "Use a 6-digit PIN code.");
  app.post("/masters/villages", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ gramPanchayatId: z.string().min(1, "Select a gram panchayat."), name, pincode, sortOrder: z.number().int().default(0) }), req.body);
    const v = await prisma.village.create({ data: b });
    await audit(admin.actor, "master.create", "Village", v.id, `Added village ${v.name}`);
    return v;
  });
  app.put<{ Params: { id: string } }>("/masters/villages/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ name, pincode, sortOrder: z.number().int().default(0), isActive: z.boolean() }), req.body);
    const v = await prisma.village.update({ where: { id: req.params.id }, data: b });
    await audit(admin.actor, "master.update", "Village", v.id, `Updated village ${v.name}`);
    return v;
  });

  // Bulk import: one row per village. Columns:
  // district,districtCode,taluk,talukCode,gramPanchayat,village,pincode
  app.post("/masters/locations/import", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const { csv, dryRun } = parse(z.object({ csv: z.string().min(10).max(2_000_000), dryRun: z.boolean().default(true) }), req.body);
    const lines = csv.replace(/\r/g, "").split("\n").map((l) => l.trim()).filter(Boolean);
    const header = lines.shift()?.toLowerCase().split(",").map((s) => s.trim()) ?? [];
    const need = ["district", "districtcode", "taluk", "talukcode", "grampanchayat", "village", "pincode"];
    if (need.some((n, i) => header[i] !== n)) throw badRequest(`The first line must be: ${need.join(",")}`);
    const errors: { line: number; message: string }[] = [];
    const rows = lines.map((l, i) => {
      const c = l.split(",").map((s) => s.trim());
      const r = { line: i + 2, district: c[0], districtCode: (c[1] ?? "").toUpperCase(), taluk: c[2], talukCode: (c[3] ?? "").toUpperCase(), gp: c[4] ?? "", village: c[5] ?? "", pincode: c[6] ?? "" };
      if (!r.district || !/^[A-Z0-9]{2,6}$/.test(r.districtCode)) errors.push({ line: r.line, message: "District name and a 2–6 character code are required." });
      if (!r.taluk || !/^[A-Z0-9]{2,6}$/.test(r.talukCode)) errors.push({ line: r.line, message: "Taluk name and a 2–6 character code are required." });
      if (r.village && !r.gp) errors.push({ line: r.line, message: "A village needs its gram panchayat." });
      if (r.pincode && !/^[1-9]\d{5}$/.test(r.pincode)) errors.push({ line: r.line, message: "PIN code must be 6 digits." });
      return r;
    });
    const stats = { districts: 0, taluks: 0, gramPanchayats: 0, villages: 0 };
    if (errors.length || dryRun) return { dryRun: true, rows: rows.length, errors, stats };
    await prisma.$transaction(async (tx) => {
      for (const r of rows) {
        let d = await tx.district.findUnique({ where: { code: r.districtCode } });
        if (!d) { d = await tx.district.create({ data: { name: r.district, code: r.districtCode } }); stats.districts++; }
        let t = await tx.taluk.findFirst({ where: { districtId: d.id, code: r.talukCode } });
        if (!t) { t = await tx.taluk.create({ data: { districtId: d.id, name: r.taluk, code: r.talukCode } }); stats.taluks++; }
        if (!r.gp) continue;
        let g = await tx.gramPanchayat.findFirst({ where: { talukId: t.id, name: r.gp } });
        if (!g) { g = await tx.gramPanchayat.create({ data: { talukId: t.id, name: r.gp } }); stats.gramPanchayats++; }
        if (!r.village) continue;
        const v = await tx.village.findFirst({ where: { gramPanchayatId: g.id, name: r.village } });
        if (!v) { await tx.village.create({ data: { gramPanchayatId: g.id, name: r.village, pincode: r.pincode || null } }); stats.villages++; }
      }
    }, { timeout: 120000 });
    await audit(admin.actor, "master.import", "Location", null, `Imported locations: ${JSON.stringify(stats)}`);
    return { dryRun: false, rows: rows.length, errors: [], stats };
  });

  // ───── Dropdown options ─────
  app.get("/masters/categories", async (req) => {
    await requireAdmin(req, "masters.view");
    const cats = await prisma.masterCategory.findMany({ orderBy: [{ sortOrder: "asc" }, { label: "asc" }], include: { _count: { select: { options: true } } } });
    return { items: cats.map((c) => ({ key: c.key, label: c.label, description: c.description, isSystem: c.isSystem, optionCount: c._count.options })) };
  });
  app.post("/masters/categories", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ key: z.string().trim().toUpperCase().regex(/^[A-Z][A-Z0-9_]{2,30}$/, "Use capitals, digits and underscores."), label: name, description: z.string().trim().max(300).optional() }), req.body);
    const c = await prisma.masterCategory.create({ data: { ...b, sortOrder: 100 } });
    await audit(admin.actor, "master.create", "MasterCategory", c.key, `Added dropdown list ${c.label}`);
    return c;
  });
  app.get<{ Params: { key: string } }>("/masters/categories/:key/options", async (req) => {
    await requireAdmin(req, "masters.view");
    const cat = await prisma.masterCategory.findUnique({ where: { key: req.params.key } });
    if (!cat) throw notFound("List");
    const options = await prisma.masterOption.findMany({ where: { categoryKey: cat.key }, orderBy: [{ sortOrder: "asc" }, { label: "asc" }] });
    const used = await Promise.all(options.map(async (o) => ({ id: o.id, count: await usage(o.id) })));
    return { category: cat, items: options.map((o) => ({ ...o, usedBy: used.find((u) => u.id === o.id)!.count })) };
  });
  async function usage(optionId: string) {
    return prisma.member.count({
      where: { OR: ["genderId", "relationshipId", "maritalStatusId", "educationId", "occupationId", "casteCategoryId", "gotraId", "landHoldingId", "propertyOwnershipId"].map((k) => ({ [k]: optionId })) },
    });
  }
  app.post<{ Params: { key: string } }>("/masters/categories/:key/options", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ label: z.string().trim().min(1).max(100), code: z.string().trim().toUpperCase().regex(/^[A-Z0-9_]{1,40}$/, "Use capitals, digits, underscores."), sortOrder: z.number().int().default(0) }), req.body);
    if (!(await prisma.masterCategory.findUnique({ where: { key: req.params.key } }))) throw notFound("List");
    if (await prisma.masterOption.findUnique({ where: { categoryKey_code: { categoryKey: req.params.key, code: b.code } } }))
      throw conflict("This code is already used in the list.", { fields: { code: "Already used." } });
    const o = await prisma.masterOption.create({ data: { ...b, categoryKey: req.params.key } });
    await audit(admin.actor, "master.create", "MasterOption", o.id, `Added "${o.label}" to ${req.params.key}`);
    return o;
  });
  app.put<{ Params: { id: string } }>("/masters/options/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const b = parse(z.object({ label: z.string().trim().min(1).max(100), sortOrder: z.number().int().default(0), isActive: z.boolean() }), req.body);
    const before = await prisma.masterOption.findUnique({ where: { id: req.params.id } });
    if (!before) throw notFound("Option");
    const o = await prisma.masterOption.update({ where: { id: before.id }, data: b });
    await audit(admin.actor, "master.update", "MasterOption", o.id, `Updated "${o.label}" in ${o.categoryKey}${before.isActive && !o.isActive ? " (deactivated)" : ""}`, { before, after: o });
    return o;
  });
  app.delete<{ Params: { id: string } }>("/masters/options/:id", async (req) => {
    const admin = await requireAdmin(req, "masters.manage");
    const o = await prisma.masterOption.findUnique({ where: { id: req.params.id } });
    if (!o) throw notFound("Option");
    if (await usage(o.id)) throw conflict("This option is used by member records. Deactivate it instead.");
    await prisma.masterOption.delete({ where: { id: o.id } });
    await audit(admin.actor, "master.delete", "MasterOption", o.id, `Deleted "${o.label}" from ${o.categoryKey}`);
    return { ok: true };
  });

  // ───── Identification format ─────
  app.get("/masters/id-config", async (req) => {
    await requireAdmin(req, "masters.view");
    const all = await prisma.idFormatConfig.findMany({ orderBy: { version: "desc" } });
    const active = all.find((c) => c.isActive) ?? null;
    const issued = await prisma.family.groupBy({ by: ["idConfigVersion"], _count: true });
    return {
      active,
      history: all.map((c) => ({ ...c, familiesIssued: issued.find((i) => i.idConfigVersion === c.version)?._count ?? 0 })),
      example: active ? { family: formatFamilyCode(active, "BENG", "ANEK", 1), member: formatMemberCode(active, formatFamilyCode(active, "BENG", "ANEK", 1), 1) } : null,
    };
  });
  app.post("/masters/id-config/preview", async (req) => {
    await requireAdmin(req, "masters.view");
    const b = parse(idConfigInput, req.body);
    const fam = formatFamilyCode(b, "BENG", "ANEK", 1);
    return { family: fam, member: formatMemberCode(b, fam, 1), secondFamily: formatFamilyCode(b, "BENG", "ANEK", 2) };
  });
  // A change creates a new version for IDs issued from now on. Issued IDs
  // are stored on each record and are never rewritten.
  app.post("/masters/id-config", async (req) => {
    const admin = await requireAdmin(req, "masters.idConfig");
    const b = parse(idConfigInput.and(z.object({ confirm: z.literal(true, { errorMap: () => ({ message: "Confirm that existing IDs stay unchanged." }) }) })), req.body);
    const created = await prisma.$transaction(async (tx) => {
      const last = await tx.idFormatConfig.findFirst({ orderBy: { version: "desc" } });
      await tx.idFormatConfig.updateMany({ where: { isActive: true }, data: { isActive: false } });
      const { confirm: _c, ...data } = b;
      return tx.idFormatConfig.create({ data: { ...data, version: (last?.version ?? 0) + 1, isActive: true, createdById: admin.id } });
    });
    await audit(admin.actor, "master.idConfig", "IdFormatConfig", created.id, `Activated ID format v${created.version}: ${created.familyTemplate} / ${created.memberTemplate} (${created.familyScope})`, { after: created });
    return created;
  });

  // ───── Registration field settings ─────
  app.get("/masters/fields", async (req) => {
    await requireAdmin(req, "masters.view");
    return { items: await prisma.fieldSetting.findMany({ orderBy: [{ section: "asc" }, { sortOrder: "asc" }] }) };
  });
  app.put("/masters/fields", async (req) => {
    const admin = await requireAdmin(req, "masters.fields");
    const { items } = parse(
      z.object({ items: z.array(z.object({ fieldKey: z.string(), label: z.string().trim().min(2).max(60), visible: z.boolean(), required: z.boolean(), helpText: z.string().trim().max(200).nullable().optional() })) }),
      req.body,
    );
    const current = await prisma.fieldSetting.findMany();
    for (const it of items) {
      const cur = current.find((c) => c.fieldKey === it.fieldKey);
      if (!cur) throw badRequest(`Unknown field ${it.fieldKey}.`);
      // Business-mandatory fields keep visible+required whatever is sent.
      await prisma.fieldSetting.update({
        where: { fieldKey: it.fieldKey },
        data: { label: it.label, helpText: it.helpText ?? null, visible: cur.locked ? true : it.visible, required: cur.locked ? true : it.visible && it.required },
      });
    }
    await audit(admin.actor, "master.fields", "FieldSetting", null, "Updated registration field settings", { before: current, after: items });
    return { items: await prisma.fieldSetting.findMany({ orderBy: [{ section: "asc" }, { sortOrder: "asc" }] }) };
  });

  // ───── Workflow & verification ─────
  app.get("/masters/workflow", async (req) => {
    await requireAdmin(req, "masters.view");
    return getWorkflow();
  });
  app.put("/masters/workflow", async (req) => {
    const admin = await requireAdmin(req, "masters.workflow");
    const b = parse(workflowSchema, req.body);
    const before = await getWorkflow();
    await prisma.systemSetting.upsert({ where: { key: "workflow" }, create: { key: "workflow", value: b }, update: { value: b } });
    await audit(admin.actor, "master.workflow", "SystemSetting", "workflow", "Updated workflow settings", { before, after: b });
    return b;
  });
}

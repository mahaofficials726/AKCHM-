import { Prisma } from "@prisma/client";
import ExcelJS from "exceljs";
import type { FastifyInstance } from "fastify";
import PDFDocument from "pdfkit";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin, type AdminCtx } from "../../lib/auth.js";
import { forbidden, notFound } from "../../lib/errors.js";
import { maskMobile } from "../../lib/mask.js";
import { parse } from "../../lib/validate.js";
import { dateRange, familyWhere, locationFilter, sqlConds, type LocationFilter } from "./filters.js";

// Report catalogue. Grouped reports count approved (ACTIVE) members by a
// dimension; row reports list records. Contact details appear only for
// admins holding reports.exportSensitive / registrations.viewContact, and
// Aadhaar is never included in any report.

type Column = { key: string; label: string; numeric?: boolean };
interface ReportResult {
  type: string;
  title: string;
  summary: { label: string; value: number | string }[];
  chart: { kind: "bar" | "pie" | "line"; series: { label: string; value: number }[] } | null;
  columns: Column[];
  rows: Record<string, unknown>[];
  total: number;
  page: number;
  pageSize: number;
}

const GROUPED: Record<string, { title: string; label: string; join: Prisma.Sql; labelExpr: Prisma.Sql; chart: "bar" | "pie" }> = {
  district: { title: "District-wise members", label: "District", join: Prisma.sql`JOIN "District" g ON g.id = f."districtId"`, labelExpr: Prisma.sql`g.name`, chart: "bar" },
  taluk: { title: "Taluk-wise members", label: "Taluk", join: Prisma.sql`JOIN "Taluk" g ON g.id = f."talukId" JOIN "District" dd ON dd.id = f."districtId"`, labelExpr: Prisma.sql`g.name || ' (' || dd.name || ')'`, chart: "bar" },
  "gram-panchayat": { title: "Gram Panchayat-wise members", label: "Gram Panchayat", join: Prisma.sql`LEFT JOIN "GramPanchayat" g ON g.id = f."gramPanchayatId"`, labelExpr: Prisma.sql`COALESCE(g.name, 'Not specified')`, chart: "bar" },
  village: { title: "Village-wise members", label: "Village", join: Prisma.sql`LEFT JOIN "Village" g ON g.id = f."villageId"`, labelExpr: Prisma.sql`COALESCE(g.name, 'Not specified')`, chart: "bar" },
  gender: { title: "Gender-wise members", label: "Gender", join: Prisma.sql`LEFT JOIN "MasterOption" g ON g.id = m."genderId"`, labelExpr: Prisma.sql`COALESCE(g.label, 'Not specified')`, chart: "pie" },
  occupation: { title: "Occupation-wise members", label: "Occupation", join: Prisma.sql`LEFT JOIN "MasterOption" g ON g.id = m."occupationId"`, labelExpr: Prisma.sql`COALESCE(g.label, 'Not specified')`, chart: "bar" },
  education: { title: "Education-wise members", label: "Education", join: Prisma.sql`LEFT JOIN "MasterOption" g ON g.id = m."educationId"`, labelExpr: Prisma.sql`COALESCE(g.label, 'Not specified')`, chart: "bar" },
};

const ROW_TYPES = ["members", "families", "registrations", "approvals", "rejections", "onboarding"] as const;
export const REPORT_TYPES = [...ROW_TYPES, ...Object.keys(GROUPED)] as const;

const query = locationFilter.extend({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(500).default(25),
  q: z.string().trim().max(100).optional(),
});

async function grouped(type: string, f: LocationFilter): Promise<ReportResult> {
  const g = GROUPED[type];
  const conds = sqlConds(f);
  const rows = await prisma.$queryRaw<{ label: string; count: bigint; families: bigint }[]>`
    SELECT ${g.labelExpr} AS label, count(m.id) AS count, count(DISTINCT m."familyId") AS families
    FROM "Member" m JOIN "Family" f ON f.id = m."familyId" ${g.join}
    WHERE m.lifecycle = 'ACTIVE' AND ${conds}
    GROUP BY 1 ORDER BY count DESC, label ASC`;
  const total = rows.reduce((s, r) => s + Number(r.count), 0);
  const data = rows.map((r) => ({
    label: r.label,
    members: Number(r.count),
    families: Number(r.families),
    share: total ? `${((Number(r.count) / total) * 100).toFixed(1)}%` : "0%",
  }));
  return {
    type,
    title: g.title,
    summary: [
      { label: "Approved members", value: total },
      { label: `${g.label} groups`, value: rows.length },
      { label: "Largest group", value: data[0]?.label ?? "—" },
    ],
    chart: { kind: g.chart, series: data.slice(0, 12).map((d) => ({ label: d.label, value: d.members })) },
    columns: [
      { key: "label", label: g.label },
      { key: "members", label: "Members", numeric: true },
      { key: "families", label: "Families", numeric: true },
      { key: "share", label: "Share", numeric: true },
    ],
    rows: data,
    total: data.length,
    page: 1,
    pageSize: data.length,
  };
}

async function rowReport(type: (typeof ROW_TYPES)[number], f: z.infer<typeof query>, admin: AdminCtx, all = false): Promise<ReportResult> {
  const showContact = admin.perms.has("registrations.viewContact");
  const contact = (m: string | null) => (showContact ? m : maskMobile(m));
  const skip = all ? 0 : (f.page - 1) * f.pageSize;
  const take = all ? 50_000 : f.pageSize;
  const range = dateRange(f);
  const fam = familyWhere(f);
  const search = f.q ? { OR: [{ fullName: { contains: f.q, mode: "insensitive" as const } }, { memberCode: { contains: f.q, mode: "insensitive" as const } }] } : {};
  const labels = new Map((await prisma.masterOption.findMany({ select: { id: true, label: true } })).map((o) => [o.id, o.label]));
  const l = (id: string | null) => (id ? labels.get(id) ?? "" : "");

  if (type === "members") {
    const where: Prisma.MemberWhereInput = { lifecycle: "ACTIVE", family: fam, ...(range ? { createdAt: range } : {}), ...search };
    const [total, rows, families] = await Promise.all([
      prisma.member.count({ where }),
      prisma.member.findMany({
        where, skip, take, orderBy: { serialNo: "asc" },
        include: { family: { include: { district: true, taluk: true, gramPanchayat: true, village: true } }, nativeDistrict: true, nativeTaluk: true, nativeGramPanchayat: true, nativeVillage: true },
      }),
      prisma.member.findMany({ where, distinct: ["familyId"], select: { familyId: true } }),
    ]);
    const yn = (b: boolean | null) => (b == null ? "" : b ? "Y" : "N");
    return {
      type, title: "Total member report",
      summary: [{ label: "Approved members", value: total }, { label: "Families", value: families.length }],
      chart: null,
      // The organisation's register columns (Aadhaar is never exported).
      columns: [
        { key: "serialNo", label: "Sl No", numeric: true }, { key: "memberCode", label: "Member ID" }, { key: "familyCode", label: "Family ID" },
        { key: "fullName", label: "Name" }, { key: "fatherOrGuardianName", label: "Father / Husband name" }, { key: "mobile", label: "Mobile" },
        { key: "gender", label: "Gender" }, { key: "caste", label: "Caste" },
        { key: "nativeDistrict", label: "Native district" }, { key: "nativeTaluk", label: "Native taluk" }, { key: "nativeGramPanchayat", label: "Native GP" }, { key: "nativeVillage", label: "Native village" },
        { key: "district", label: "Present district" }, { key: "taluk", label: "Present taluk" }, { key: "gramPanchayat", label: "Present GP" }, { key: "village", label: "Present village" },
        { key: "dateOfBirth", label: "Date of birth" }, { key: "age", label: "Age", numeric: true }, { key: "gotraBedagu", label: "Gotra / Bedagu" },
        { key: "education", label: "Qualification" }, { key: "occupation", label: "Job" }, { key: "maritalStatus", label: "Marital status" },
        { key: "dateOfMarriage", label: "Date of marriage" }, { key: "agricultureLand", label: "Agriculture land" }, { key: "ownSite", label: "Own site" },
        { key: "ownBuilding", label: "Own building" }, { key: "rdNumber", label: "RD No." }, { key: "postalAddress", label: "Postal address" }, { key: "remarks", label: "Remarks" },
      ],
      rows: rows.map((m) => {
        const dob = m.dateOfBirth;
        const now = new Date();
        const age = now.getFullYear() - dob.getUTCFullYear() - (now.getMonth() < dob.getUTCMonth() || (now.getMonth() === dob.getUTCMonth() && now.getDate() < dob.getUTCDate()) ? 1 : 0);
        return {
          serialNo: m.serialNo, memberCode: m.memberCode, familyCode: m.family.familyCode, fullName: m.fullName, fatherOrGuardianName: m.fatherOrGuardianName ?? "",
          mobile: contact(m.mobile), gender: l(m.genderId), caste: l(m.casteCategoryId),
          nativeDistrict: m.nativeDistrict?.name ?? "", nativeTaluk: m.nativeTaluk?.name ?? "", nativeGramPanchayat: m.nativeGramPanchayat?.name ?? "", nativeVillage: m.nativeVillage?.name ?? "",
          district: m.family.district.name, taluk: m.family.taluk.name, gramPanchayat: m.family.gramPanchayat?.name ?? "", village: m.family.village?.name ?? "",
          dateOfBirth: dob.toISOString().slice(0, 10), age, gotraBedagu: m.gotraBedagu ?? "",
          education: l(m.educationId), occupation: l(m.occupationId), maritalStatus: l(m.maritalStatusId),
          dateOfMarriage: m.dateOfMarriage?.toISOString().slice(0, 10) ?? "", agricultureLand: yn(m.agricultureLand), ownSite: yn(m.ownSite), ownBuilding: yn(m.ownBuilding),
          rdNumber: m.rdNumber ?? "", postalAddress: m.postalAddress ?? "", remarks: m.remarks ?? "",
        };
      }),
      total, page: all ? 1 : f.page, pageSize: all ? total : f.pageSize,
    };
  }

  if (type === "families") {
    const where: Prisma.FamilyWhereInput = { ...fam, ...(range ? { createdAt: range } : {}), members: { some: { lifecycle: "ACTIVE" } }, ...(f.q ? { familyCode: { contains: f.q, mode: "insensitive" } } : {}) };
    const [total, rows] = await Promise.all([
      prisma.family.count({ where }),
      prisma.family.findMany({ where, skip, take, orderBy: { familyCode: "asc" }, include: { district: true, taluk: true, village: true, members: { where: { lifecycle: "ACTIVE" }, select: { fullName: true, isHead: true, mobile: true } } } }),
    ]);
    const memberTotal = rows.reduce((s, r) => s + r.members.length, 0);
    return {
      type, title: "Family report",
      summary: [{ label: "Families", value: total }, { label: "Avg. members (this page)", value: rows.length ? (memberTotal / rows.length).toFixed(1) : "0" }],
      chart: null,
      columns: [
        { key: "familyCode", label: "Family ID" }, { key: "head", label: "Head of family" }, { key: "mobile", label: "Mobile" },
        { key: "members", label: "Members", numeric: true }, { key: "district", label: "District" }, { key: "taluk", label: "Taluk" }, { key: "village", label: "Village" },
        { key: "createdAt", label: "Registered" },
      ],
      rows: rows.map((r) => {
        const head = r.members.find((m) => m.isHead);
        return {
          familyCode: r.familyCode, head: head?.fullName ?? "", mobile: contact(head?.mobile ?? null), members: r.members.length,
          district: r.district.name, taluk: r.taluk.name, village: r.village?.name ?? "", createdAt: r.createdAt.toISOString().slice(0, 10),
        };
      }),
      total, page: all ? 1 : f.page, pageSize: all ? total : f.pageSize,
    };
  }

  if (type === "onboarding") {
    const where: Prisma.MemberWhereInput = { lifecycle: "ACTIVE", family: fam, ...(range ? { updatedAt: range } : {}), ...search };
    const [total, rows, counts] = await Promise.all([
      prisma.member.count({ where }),
      prisma.member.findMany({ where, skip, take, orderBy: { updatedAt: "desc" }, include: { family: { include: { district: true, taluk: true } }, onboardingItems: true } }),
      prisma.member.groupBy({ by: ["onboardingStatus"], where, _count: true }),
    ]);
    const c = Object.fromEntries(counts.map((x) => [x.onboardingStatus, x._count]));
    return {
      type, title: "Onboarding report",
      summary: [
        { label: "Completed", value: c.COMPLETED ?? 0 }, { label: "In progress", value: c.IN_PROGRESS ?? 0 },
        { label: "Not started", value: c.NOT_STARTED ?? 0 }, { label: "Failed", value: c.FAILED ?? 0 },
      ],
      chart: { kind: "pie", series: ["COMPLETED", "IN_PROGRESS", "NOT_STARTED", "FAILED"].map((k) => ({ label: k.replace("_", " ").toLowerCase(), value: c[k] ?? 0 })) },
      columns: [
        { key: "memberCode", label: "Member ID" }, { key: "fullName", label: "Name" }, { key: "status", label: "Onboarding" },
        { key: "progress", label: "Steps done" }, { key: "district", label: "District" }, { key: "taluk", label: "Taluk" },
      ],
      rows: rows.map((m) => ({
        memberCode: m.memberCode, fullName: m.fullName, status: m.onboardingStatus,
        progress: `${m.onboardingItems.filter((i) => i.status === "DONE" || i.status === "SKIPPED").length}/${m.onboardingItems.length}`,
        district: m.family.district.name, taluk: m.family.taluk.name,
      })),
      total, page: all ? 1 : f.page, pageSize: all ? total : f.pageSize,
    };
  }

  // registrations / approvals / rejections
  const status = type === "approvals" ? "APPROVED" : type === "rejections" ? "REJECTED" : undefined;
  const dateField = type === "registrations" ? "submittedAt" : "decidedAt";
  const where: Prisma.RegistrationWhereInput = {
    member: { family: fam, ...search },
    ...(status ? { status } : {}),
    ...(range ? { [dateField]: range } : {}),
  };
  const [total, rows, byStatus] = await Promise.all([
    prisma.registration.count({ where }),
    prisma.registration.findMany({ where, skip, take, orderBy: { [dateField]: "desc" }, include: { member: { include: { family: { include: { district: true, taluk: true } } } } } }),
    prisma.registration.groupBy({ by: ["status"], where, _count: true }),
  ]);
  const deciders = new Map(
    (await prisma.adminUser.findMany({ where: { id: { in: rows.map((r) => r.decidedById).filter(Boolean) as string[] } }, select: { id: true, name: true } })).map((a) => [a.id, a.name]),
  );
  const cols: Column[] = [
    { key: "regNo", label: "Registration ID" }, { key: "memberCode", label: "Member ID" }, { key: "familyCode", label: "Family ID" },
    { key: "fullName", label: "Name" }, { key: "district", label: "District" }, { key: "taluk", label: "Taluk" },
    { key: "submittedAt", label: "Submitted" }, { key: "status", label: "Status" },
  ];
  if (type !== "registrations") cols.push({ key: "decidedAt", label: "Decided" }, { key: "decidedBy", label: "Decided by" });
  if (type === "rejections") cols.push({ key: "reason", label: "Reason" });
  return {
    type,
    title: type === "registrations" ? "Registration report" : type === "approvals" ? "Approval report" : "Rejection report",
    summary: type === "registrations"
      ? [{ label: "Registrations", value: total }, ...byStatus.map((b) => ({ label: b.status.replace("_", " ").toLowerCase(), value: b._count }))]
      : [{ label: type === "approvals" ? "Approved" : "Rejected", value: total }],
    chart: type === "registrations" ? { kind: "pie", series: byStatus.map((b) => ({ label: b.status, value: b._count })) } : null,
    columns: cols,
    rows: rows.map((r) => ({
      regNo: r.regNo, memberCode: r.member.memberCode, familyCode: r.member.family.familyCode, fullName: r.member.fullName,
      district: r.member.family.district.name, taluk: r.member.family.taluk.name, submittedAt: r.submittedAt.toISOString().slice(0, 10), status: r.status,
      decidedAt: r.decidedAt?.toISOString().slice(0, 10) ?? "", decidedBy: r.decidedById ? deciders.get(r.decidedById) ?? "" : "", reason: r.rejectionReason ?? "",
    })),
    total, page: all ? 1 : f.page, pageSize: all ? total : f.pageSize,
  };
}

export async function runReport(type: string, f: z.infer<typeof query>, admin: AdminCtx, all = false) {
  if (GROUPED[type]) return grouped(type, f);
  if ((ROW_TYPES as readonly string[]).includes(type)) return rowReport(type as (typeof ROW_TYPES)[number], f, admin, all);
  throw notFound("Report");
}

function csvCell(v: unknown) {
  let s = v == null ? "" : String(v);
  // Neutralise spreadsheet formula injection.
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
  return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

async function toPdf(r: ReportResult, filters: string, orgName: string): Promise<Buffer> {
  // The full member register has ~30 columns: A3 and a smaller font keep it legible.
  const wide = r.columns.length > 14;
  const cellFont = wide ? 6 : 8;
  const doc = new PDFDocument({ size: wide ? "A3" : "A4", layout: r.columns.length > 6 ? "landscape" : "portrait", margin: 36 });
  const chunks: Buffer[] = [];
  doc.on("data", (c: Buffer) => chunks.push(c));
  const done = new Promise<Buffer>((res) => doc.on("end", () => res(Buffer.concat(chunks))));
  doc.fillColor("#101B3A").fontSize(16).font("Helvetica-Bold").text(r.title);
  doc.moveDown(0.2).fontSize(9).font("Helvetica").fillColor("#68748A").text(`${orgName ? orgName + " · " : ""}Generated ${new Date().toLocaleString("en-IN")} · ${filters}`);
  doc.moveDown(0.6).fillColor("#17233C").fontSize(10).text(r.summary.map((s) => `${s.label}: ${s.value}`).join("    "));
  doc.moveDown(0.8);
  const width = doc.page.width - 72;
  const colW = width / r.columns.length;
  const row = (cells: string[], bold = false) => {
    const y = doc.y;
    doc.font(bold ? "Helvetica-Bold" : "Helvetica").fontSize(cellFont);
    const h = Math.max(...cells.map((c) => doc.heightOfString(c, { width: colW - 6 }))) + 6;
    if (y + h > doc.page.height - 48) {
      doc.addPage();
      return row(cells, bold);
    }
    doc.font(bold ? "Helvetica-Bold" : "Helvetica").fontSize(cellFont).fillColor(bold ? "#101B3A" : "#17233C");
    cells.forEach((c, i) => doc.text(c, 36 + i * colW + 3, y + 3, { width: colW - 6 }));
    doc.moveTo(36, y + h).lineTo(36 + width, y + h).strokeColor("#E4EAF3").lineWidth(0.5).stroke();
    doc.y = y + h;
    doc.x = 36;
  };
  row(r.columns.map((c) => c.label), true);
  for (const x of r.rows) row(r.columns.map((c) => String(x[c.key] ?? "")));
  doc.end();
  return done;
}

export async function reportRoutes(app: FastifyInstance) {
  app.get("/reports", async (req) => {
    await requireAdmin(req, "reports.view");
    return {
      items: [
        { type: "members", title: "Total member report", group: "Members" },
        { type: "families", title: "Family report", group: "Members" },
        { type: "district", title: "District-wise report", group: "Location" },
        { type: "taluk", title: "Taluk-wise report", group: "Location" },
        { type: "gram-panchayat", title: "Gram Panchayat-wise report", group: "Location" },
        { type: "village", title: "Village-wise report", group: "Location" },
        { type: "gender", title: "Gender-wise report", group: "Demographics" },
        { type: "occupation", title: "Occupation-wise report", group: "Demographics" },
        { type: "education", title: "Education-wise report", group: "Demographics" },
        { type: "registrations", title: "Registration report", group: "Workflow" },
        { type: "approvals", title: "Approval report", group: "Workflow" },
        { type: "rejections", title: "Rejection report", group: "Workflow" },
        { type: "onboarding", title: "Onboarding report", group: "Workflow" },
      ],
    };
  });

  app.get<{ Params: { type: string } }>("/reports/:type", async (req) => {
    const admin = await requireAdmin(req, "reports.view");
    return runReport(req.params.type, parse(query, req.query), admin);
  });

  app.get<{ Params: { type: string } }>("/reports/:type/export", async (req, reply) => {
    const admin = await requireAdmin(req, "reports.export");
    const q = parse(query.extend({ format: z.enum(["csv", "xlsx", "pdf"]), includeContact: z.enum(["true", "false"]).default("false") }), req.query);
    const includeContact = q.includeContact === "true";
    if (includeContact && !admin.perms.has("reports.exportSensitive")) throw forbidden("You may not export contact details.");
    // Without explicit authorisation, exports carry masked contact details even
    // for admins who can see them on screen.
    const ctx: AdminCtx = includeContact ? admin : { ...admin, perms: new Set([...admin.perms].filter((p) => p !== "registrations.viewContact")) };
    const r = await runReport(req.params.type, q, ctx, true);
    const filters = [q.from && `from ${q.from}`, q.to && `to ${q.to}`, q.districtId && "district filter", q.talukId && "taluk filter"].filter(Boolean).join(", ") || "All records";
    const stamp = new Date().toISOString().slice(0, 10);
    const name = `${r.type}-report-${stamp}.${q.format}`;
    await audit(admin.actor, "report.export", "Report", r.type, `Exported ${r.title} (${r.rows.length} rows, ${q.format.toUpperCase()}${includeContact ? ", with contact details" : ""})`, { after: { filters: q } });
    reply.header("Content-Disposition", `attachment; filename="${name}"`);
    if (q.format === "csv") {
      reply.header("Content-Type", "text/csv; charset=utf-8");
      return "﻿" + [r.columns.map((c) => csvCell(c.label)).join(","), ...r.rows.map((x) => r.columns.map((c) => csvCell(x[c.key])).join(","))].join("\r\n");
    }
    if (q.format === "xlsx") {
      const wb = new ExcelJS.Workbook();
      const ws = wb.addWorksheet(r.title.slice(0, 31));
      ws.addRow([r.title]).font = { bold: true, size: 14 };
      ws.addRow([`Generated ${new Date().toLocaleString("en-IN")} · ${filters}`]);
      ws.addRow([]);
      const header = ws.addRow(r.columns.map((c) => c.label));
      header.font = { bold: true, color: { argb: "FFFFFFFF" } };
      header.eachCell((c) => (c.fill = { type: "pattern", pattern: "solid", fgColor: { argb: "FF101B3A" } }));
      for (const x of r.rows) ws.addRow(r.columns.map((c) => x[c.key] ?? ""));
      ws.columns.forEach((col) => (col.width = 18));
      reply.header("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
      return Buffer.from(await wb.xlsx.writeBuffer());
    }
    const org = await prisma.contentDocument.findUnique({ where: { key: "organization" } });
    reply.header("Content-Type", "application/pdf");
    return toPdf(r, filters, (org?.published as { name?: string } | null)?.name ?? "");
  });
}

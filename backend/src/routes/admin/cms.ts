import type { Prisma } from "@prisma/client";
import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin, type AdminCtx } from "../../lib/auth.js";
import { DOC_KEYS, DOC_SCHEMAS, fileUrl, withFileUrls, type DocKey } from "../../lib/content.js";
import { badRequest, conflict, forbidden, notFound } from "../../lib/errors.js";
import { sanitizeMarkdown, slugify } from "../../lib/text.js";
import { parse } from "../../lib/validate.js";
import { saveUpload } from "../files.js";

const slug = z.string().trim().toLowerCase().regex(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, "Use lowercase letters, digits and hyphens.").max(80);
const status = z.enum(["DRAFT", "PUBLISHED", "ARCHIVED"]);

function docKey(k: string): DocKey {
  if (!(DOC_KEYS as string[]).includes(k)) throw notFound("Content");
  return k as DocKey;
}

function checkDocPerm(admin: AdminCtx, key: DocKey, publish: boolean) {
  if (key === "branding" && !admin.perms.has("cms.branding")) throw forbidden("Changing branding needs the branding permission.");
  if (publish && !admin.perms.has("cms.publish")) throw forbidden("You may edit drafts but not publish.");
  if (!publish && !admin.perms.has("cms.edit")) throw forbidden();
}

export async function cmsRoutes(app: FastifyInstance) {
  // ───── Uploads ─────
  app.post("/uploads", async (req) => {
    const admin = await requireAdmin(req, "cms.edit");
    const purpose = parse(z.object({ purpose: z.string().max(40).default("content") }), req.query).purpose;
    const f = await saveUpload(req, purpose, admin.id);
    await audit(admin.actor, "cms.upload", "Upload", f.id, `Uploaded ${f.originalName} (${purpose})`);
    return { id: f.id, url: await fileUrl(f.id), mime: f.mime, size: f.size, width: f.width, height: f.height };
  });

  // ───── Singleton documents (organization, branding, home, footer) ─────
  app.get("/cms/documents", async (req) => {
    await requireAdmin(req, "cms.view");
    const docs = await prisma.contentDocument.findMany();
    return {
      items: DOC_KEYS.map((k) => {
        const d = docs.find((x) => x.key === k);
        return {
          key: k,
          publishedVersion: d?.publishedVersion ?? 0,
          publishedAt: d?.publishedAt ?? null,
          updatedAt: d?.updatedAt ?? null,
          hasUnpublishedChanges: !!d && JSON.stringify(d.draft) !== JSON.stringify(d.published),
        };
      }),
    };
  });

  app.get<{ Params: { key: string } }>("/cms/documents/:key", async (req) => {
    await requireAdmin(req, "cms.view");
    const key = docKey(req.params.key);
    const d = await prisma.contentDocument.findUnique({ where: { key } });
    const draft = d?.draft ?? DOC_SCHEMAS[key].safeParse({}).data ?? {};
    return {
      key,
      draft,
      // The same document with image URLs resolved, for the live preview.
      preview: await withFileUrls(draft),
      published: d?.published ?? null,
      publishedVersion: d?.publishedVersion ?? 0,
      publishedAt: d?.publishedAt ?? null,
      updatedAt: d?.updatedAt ?? null,
      hasUnpublishedChanges: !!d && JSON.stringify(d.draft) !== JSON.stringify(d.published),
    };
  });

  app.put<{ Params: { key: string } }>("/cms/documents/:key", async (req) => {
    const admin = await requireAdmin(req, "cms.view");
    const key = docKey(req.params.key);
    checkDocPerm(admin, key, false);
    const data = parse(DOC_SCHEMAS[key], req.body) as Prisma.InputJsonValue;
    await prisma.contentDocument.upsert({ where: { key }, create: { key, draft: data, updatedById: admin.id }, update: { draft: data, updatedById: admin.id } });
    await audit(admin.actor, "cms.saveDraft", "ContentDocument", key, `Saved ${key} draft`);
    return { key, draft: data, preview: await withFileUrls(data) };
  });

  app.post<{ Params: { key: string } }>("/cms/documents/:key/publish", async (req) => {
    const admin = await requireAdmin(req, "cms.view");
    const key = docKey(req.params.key);
    checkDocPerm(admin, key, true);
    const d = await prisma.contentDocument.findUnique({ where: { key } });
    if (!d) throw badRequest("Save a draft before publishing.");
    const valid = parse(DOC_SCHEMAS[key], d.draft) as Prisma.InputJsonValue;
    const version = d.publishedVersion + 1;
    await prisma.$transaction([
      prisma.contentDocument.update({ where: { key }, data: { published: valid, publishedVersion: version, publishedAt: new Date(), publishedById: admin.id } }),
      prisma.contentRevision.create({ data: { documentKey: key, version, data: valid, publishedById: admin.id } }),
    ]);
    await audit(admin.actor, "cms.publish", "ContentDocument", key, `Published ${key} v${version}`, { before: d.published, after: valid });
    return { key, publishedVersion: version };
  });

  app.get<{ Params: { key: string } }>("/cms/documents/:key/revisions", async (req) => {
    await requireAdmin(req, "cms.view");
    const key = docKey(req.params.key);
    const revs = await prisma.contentRevision.findMany({ where: { documentKey: key }, orderBy: { version: "desc" }, take: 50 });
    const names = new Map((await prisma.adminUser.findMany({ where: { id: { in: revs.map((r) => r.publishedById).filter(Boolean) as string[] } }, select: { id: true, name: true } })).map((a) => [a.id, a.name]));
    return { items: revs.map((r) => ({ id: r.id, version: r.version, publishedAt: r.publishedAt, publishedBy: r.publishedById ? names.get(r.publishedById) ?? null : null, data: r.data })) };
  });

  // Copies an old revision into the draft; it still needs Publish.
  app.post<{ Params: { key: string; version: string } }>("/cms/documents/:key/revisions/:version/restore", async (req) => {
    const admin = await requireAdmin(req, "cms.view");
    const key = docKey(req.params.key);
    checkDocPerm(admin, key, false);
    const rev = await prisma.contentRevision.findUnique({ where: { documentKey_version: { documentKey: key, version: Number(req.params.version) } } });
    if (!rev) throw notFound("Revision");
    await prisma.contentDocument.update({ where: { key }, data: { draft: rev.data as Prisma.InputJsonValue, updatedById: admin.id } });
    await audit(admin.actor, "cms.restore", "ContentDocument", key, `Restored ${key} draft from v${rev.version}`);
    return { ok: true };
  });

  // ───── CMS pages (e.g. full About Us) ─────
  app.get("/cms/pages", async (req) => {
    await requireAdmin(req, "cms.view");
    return { items: await prisma.cmsPage.findMany({ orderBy: { title: "asc" } }) };
  });
  app.get<{ Params: { id: string } }>("/cms/pages/:id", async (req) => {
    await requireAdmin(req, "cms.view");
    const p = await prisma.cmsPage.findUnique({ where: { id: req.params.id } });
    if (!p) throw notFound("Page");
    return p;
  });
  const pageBody = z.object({ title: z.string().trim().min(2).max(120), slug, summary: z.string().trim().max(300).optional().nullable(), body: z.string().max(50000) });
  app.post("/cms/pages", async (req) => {
    const admin = await requireAdmin(req, "cms.edit");
    const b = parse(pageBody, req.body);
    const p = await prisma.cmsPage.create({ data: { title: b.title, slug: b.slug, summary: b.summary, draftBody: sanitizeMarkdown(b.body) } });
    await audit(admin.actor, "cms.page.create", "CmsPage", p.id, `Created page ${p.slug}`);
    return p;
  });
  app.put<{ Params: { id: string } }>("/cms/pages/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.edit");
    const b = parse(pageBody, req.body);
    const p = await prisma.cmsPage.update({ where: { id: req.params.id }, data: { title: b.title, slug: b.slug, summary: b.summary, draftBody: sanitizeMarkdown(b.body) } });
    await audit(admin.actor, "cms.page.update", "CmsPage", p.id, `Saved page ${p.slug} draft`);
    return p;
  });
  app.post<{ Params: { id: string } }>("/cms/pages/:id/publish", async (req) => {
    const admin = await requireAdmin(req, "cms.publish");
    const cur = await prisma.cmsPage.findUnique({ where: { id: req.params.id } });
    if (!cur) throw notFound("Page");
    const p = await prisma.cmsPage.update({ where: { id: cur.id }, data: { status: "PUBLISHED", publishedBody: cur.draftBody, publishedTitle: cur.title, publishedAt: new Date() } });
    await audit(admin.actor, "cms.page.publish", "CmsPage", p.id, `Published page ${p.slug}`);
    return p;
  });
  app.post<{ Params: { id: string } }>("/cms/pages/:id/unpublish", async (req) => {
    const admin = await requireAdmin(req, "cms.publish");
    const p = await prisma.cmsPage.update({ where: { id: req.params.id }, data: { status: "DRAFT" } });
    await audit(admin.actor, "cms.page.unpublish", "CmsPage", p.id, `Unpublished page ${p.slug}`);
    return p;
  });

  // ───── Announcements ─────
  app.get("/cms/announcements", async (req) => {
    await requireAdmin(req, "cms.view");
    const rows = await prisma.announcement.findMany({ orderBy: [{ status: "asc" }, { createdAt: "desc" }] });
    return { items: await Promise.all(rows.map(async (a) => ({ ...a, imageUrl: await fileUrl(a.imageId) }))) };
  });
  const annBody = z.object({
    title: z.string().trim().min(3).max(140),
    body: z.string().trim().min(3).max(5000).transform(sanitizeMarkdown),
    imageId: z.string().nullable().optional(),
    pinned: z.boolean().default(false),
    expiresAt: z.string().datetime({ offset: true }).nullable().optional(),
  });
  app.post("/cms/announcements", async (req) => {
    const admin = await requireAdmin(req, "cms.edit");
    const b = parse(annBody, req.body);
    const a = await prisma.announcement.create({ data: { ...b, expiresAt: b.expiresAt ? new Date(b.expiresAt) : null } });
    await audit(admin.actor, "cms.announcement.create", "Announcement", a.id, `Created announcement "${a.title}"`);
    return a;
  });
  app.put<{ Params: { id: string } }>("/cms/announcements/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.edit");
    const b = parse(annBody, req.body);
    const a = await prisma.announcement.update({ where: { id: req.params.id }, data: { ...b, expiresAt: b.expiresAt ? new Date(b.expiresAt) : null } });
    await audit(admin.actor, "cms.announcement.update", "Announcement", a.id, `Updated announcement "${a.title}"`);
    return a;
  });
  app.post<{ Params: { id: string } }>("/cms/announcements/:id/status", async (req) => {
    const admin = await requireAdmin(req, "cms.publish");
    const { status: s } = parse(z.object({ status }), req.body);
    const cur = await prisma.announcement.findUnique({ where: { id: req.params.id } });
    if (!cur) throw notFound("Announcement");
    const a = await prisma.announcement.update({ where: { id: cur.id }, data: { status: s, publishedAt: s === "PUBLISHED" ? cur.publishedAt ?? new Date() : cur.publishedAt } });
    await audit(admin.actor, "cms.announcement.status", "Announcement", a.id, `Announcement "${a.title}" → ${s}`);
    return a;
  });

  // ───── Service categories ─────
  app.get("/cms/service-categories", async (req) => {
    await requireAdmin(req, "cms.view");
    const rows = await prisma.serviceCategory.findMany({ orderBy: [{ sortOrder: "asc" }, { name: "asc" }], include: { _count: { select: { services: true } } } });
    return { items: rows.map((c) => ({ ...c, serviceCount: c._count.services, _count: undefined })) };
  });
  const catBody = z.object({ name: z.string().trim().min(2).max(60), slug: slug.optional(), icon: z.string().trim().max(40).nullable().optional(), sortOrder: z.number().int().default(0), isActive: z.boolean().default(true) });
  app.post("/cms/service-categories", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    const b = parse(catBody, req.body);
    const c = await prisma.serviceCategory.create({ data: { ...b, slug: b.slug ?? slugify(b.name) } });
    await audit(admin.actor, "cms.category.create", "ServiceCategory", c.id, `Created service category ${c.name}`);
    return c;
  });
  app.put<{ Params: { id: string } }>("/cms/service-categories/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    const b = parse(catBody, req.body);
    const c = await prisma.serviceCategory.update({ where: { id: req.params.id }, data: { ...b, slug: b.slug ?? slugify(b.name) } });
    await audit(admin.actor, "cms.category.update", "ServiceCategory", c.id, `Updated service category ${c.name}`);
    return c;
  });
  app.delete<{ Params: { id: string } }>("/cms/service-categories/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    if (await prisma.service.count({ where: { categoryId: req.params.id } })) throw conflict("Move or archive this category's services first, or deactivate it.");
    const c = await prisma.serviceCategory.delete({ where: { id: req.params.id } });
    await audit(admin.actor, "cms.category.delete", "ServiceCategory", c.id, `Deleted service category ${c.name}`);
    return { ok: true };
  });

  // ───── Services ─────
  app.get("/cms/services", async (req) => {
    await requireAdmin(req, "cms.view");
    const q = parse(z.object({ q: z.string().trim().max(100).optional(), status: status.optional(), categoryId: z.string().optional() }), req.query);
    const rows = await prisma.service.findMany({
      where: { ...(q.status ? { status: q.status } : {}), ...(q.categoryId ? { categoryId: q.categoryId } : {}), ...(q.q ? { title: { contains: q.q, mode: "insensitive" } } : {}) },
      orderBy: [{ sortOrder: "asc" }, { title: "asc" }],
      include: { category: true, _count: { select: { faqs: true } } },
    });
    return {
      items: await Promise.all(rows.map(async (s) => ({
        id: s.id, slug: s.slug, title: s.title, category: s.category?.name ?? null, categoryId: s.categoryId, status: s.status, isFeatured: s.isFeatured,
        sortOrder: s.sortOrder, imageUrl: await fileUrl(s.imageId), faqCount: s._count.faqs, updatedAt: s.updatedAt, publishedAt: s.publishedAt,
      }))),
    };
  });
  app.get<{ Params: { id: string } }>("/cms/services/:id", async (req) => {
    await requireAdmin(req, "cms.view");
    const s = await prisma.service.findUnique({ where: { id: req.params.id }, include: { faqs: { orderBy: { sortOrder: "asc" } }, category: true } });
    if (!s) throw notFound("Service");
    return { ...s, imageUrl: await fileUrl(s.imageId) };
  });
  const list = z.array(z.string().trim().min(1).max(300)).max(30).default([]);
  const serviceBody = z
    .object({
      title: z.string().trim().min(3).max(120),
      slug: slug.optional(),
      categoryId: z.string().nullable().optional(),
      shortDescription: z.string().trim().min(10, "Write at least 10 characters.").max(240),
      description: z.string().max(30000).default("").transform(sanitizeMarkdown),
      imageId: z.string().nullable().optional(),
      icon: z.string().trim().max(40).nullable().optional(),
      benefits: list,
      eligibility: list,
      documents: list,
      instructions: z.string().max(20000).nullable().optional().transform((v) => (v ? sanitizeMarkdown(v) : null)),
      contactName: z.string().trim().max(100).nullable().optional(),
      contactPhone: z.string().trim().max(20).nullable().optional(),
      contactEmail: z.union([z.string().trim().email(), z.literal(""), z.null()]).optional().transform((v) => v || null),
      actionType: z.enum(["NONE", "URL", "PHONE", "EMAIL", "REGISTRATION"]).default("NONE"),
      actionLabel: z.string().trim().max(40).nullable().optional(),
      actionTarget: z.string().trim().max(500).nullable().optional(),
      isFeatured: z.boolean().default(false),
      sortOrder: z.number().int().default(0),
      faqs: z.array(z.object({ question: z.string().trim().min(3).max(300), answer: z.string().trim().min(1).max(3000).transform(sanitizeMarkdown) })).max(30).default([]),
    })
    .superRefine((v, ctx) => {
      if (v.actionType !== "NONE" && !v.actionLabel) ctx.addIssue({ code: "custom", path: ["actionLabel"], message: "Give the button a label." });
      if (v.actionType === "URL" && !/^https:\/\//.test(v.actionTarget ?? "")) ctx.addIssue({ code: "custom", path: ["actionTarget"], message: "Use a link starting with https://" });
      if (v.actionType === "PHONE" && !/^\+?\d[\d\s-]{6,}$/.test(v.actionTarget ?? "")) ctx.addIssue({ code: "custom", path: ["actionTarget"], message: "Enter a phone number." });
      if (v.actionType === "EMAIL" && !/^\S+@\S+\.\S+$/.test(v.actionTarget ?? "")) ctx.addIssue({ code: "custom", path: ["actionTarget"], message: "Enter an email address." });
    });
  async function saveService(id: string | null, b: z.infer<typeof serviceBody>) {
    const { faqs, ...data } = b;
    const s = { ...data, slug: data.slug ?? slugify(data.title), actionTarget: data.actionType === "REGISTRATION" ? null : data.actionTarget };
    return prisma.$transaction(async (tx) => {
      const svc = id ? await tx.service.update({ where: { id }, data: s }) : await tx.service.create({ data: s });
      await tx.serviceFaq.deleteMany({ where: { serviceId: svc.id } });
      if (faqs.length) await tx.serviceFaq.createMany({ data: faqs.map((f, i) => ({ ...f, serviceId: svc.id, sortOrder: i })) });
      return svc;
    });
  }
  app.post("/cms/services", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    const s = await saveService(null, parse(serviceBody, req.body));
    await audit(admin.actor, "cms.service.create", "Service", s.id, `Created service "${s.title}"`);
    return s;
  });
  app.put<{ Params: { id: string } }>("/cms/services/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    const s = await saveService(req.params.id, parse(serviceBody, req.body));
    await audit(admin.actor, "cms.service.update", "Service", s.id, `Updated service "${s.title}"${s.status === "PUBLISHED" ? " (live)" : ""}`);
    return s;
  });
  app.post<{ Params: { id: string } }>("/cms/services/:id/status", async (req) => {
    const admin = await requireAdmin(req, "cms.services", "cms.publish");
    const { status: st } = parse(z.object({ status }), req.body);
    const cur = await prisma.service.findUnique({ where: { id: req.params.id } });
    if (!cur) throw notFound("Service");
    const s = await prisma.service.update({ where: { id: cur.id }, data: { status: st, publishedAt: st === "PUBLISHED" ? new Date() : cur.publishedAt, isFeatured: st === "PUBLISHED" ? cur.isFeatured : false } });
    await audit(admin.actor, "cms.service.status", "Service", s.id, `Service "${s.title}" → ${st}`);
    return s;
  });
  app.post("/cms/services/reorder", async (req) => {
    const admin = await requireAdmin(req, "cms.services");
    const { ids } = parse(z.object({ ids: z.array(z.string()).min(1).max(500) }), req.body);
    await prisma.$transaction(ids.map((id, i) => prisma.service.update({ where: { id }, data: { sortOrder: i } })));
    await audit(admin.actor, "cms.service.reorder", "Service", null, `Reordered ${ids.length} services`);
    return { ok: true };
  });

  // ───── Legal policies ─────
  app.get("/cms/policies", async (req) => {
    await requireAdmin(req, "cms.view");
    const rows = await prisma.policyPage.findMany({
      orderBy: [{ sortOrder: "asc" }, { title: "asc" }],
      include: { currentVersion: true, versions: { select: { id: true, version: true, status: true }, orderBy: { version: "desc" } } },
    });
    return {
      items: await Promise.all(rows.map(async (p) => ({
        id: p.id, slug: p.slug, title: p.title, status: p.status, requiresAcknowledgement: p.requiresAcknowledgement,
        reacknowledgeOnNewVersion: p.reacknowledgeOnNewVersion, showInFooter: p.showInFooter, sortOrder: p.sortOrder,
        currentVersion: p.currentVersion ? { id: p.currentVersion.id, version: p.currentVersion.version, publishedAt: p.currentVersion.publishedAt, effectiveDate: p.currentVersion.effectiveDate } : null,
        hasDraft: p.versions.some((v) => v.status === "DRAFT"),
        versionCount: p.versions.length,
        acknowledgements: p.currentVersionId ? await prisma.policyAcknowledgement.count({ where: { policyVersionId: p.currentVersionId } }) : 0,
        updatedAt: p.updatedAt,
      }))),
    };
  });
  app.get<{ Params: { id: string } }>("/cms/policies/:id", async (req) => {
    await requireAdmin(req, "cms.view");
    const p = await prisma.policyPage.findUnique({ where: { id: req.params.id }, include: { versions: { orderBy: { version: "desc" }, include: { _count: { select: { acknowledgements: true } } } } } });
    if (!p) throw notFound("Policy");
    return { ...p, versions: p.versions.map((v) => ({ ...v, acknowledgements: v._count.acknowledgements, _count: undefined })) };
  });
  const policyMeta = z.object({
    title: z.string().trim().min(3).max(120),
    slug,
    requiresAcknowledgement: z.boolean().default(false),
    reacknowledgeOnNewVersion: z.boolean().default(true),
    showInFooter: z.boolean().default(true),
    sortOrder: z.number().int().default(0),
  });
  app.post("/cms/policies", async (req) => {
    const admin = await requireAdmin(req, "cms.policies");
    const b = parse(policyMeta, req.body);
    const p = await prisma.policyPage.create({ data: { ...b, versions: { create: { version: 1, title: b.title, content: "" } } } });
    await audit(admin.actor, "policy.create", "PolicyPage", p.id, `Created policy ${p.slug}`);
    return p;
  });
  app.put<{ Params: { id: string } }>("/cms/policies/:id", async (req) => {
    const admin = await requireAdmin(req, "cms.policies");
    const b = parse(policyMeta, req.body);
    const p = await prisma.policyPage.update({ where: { id: req.params.id }, data: b });
    await audit(admin.actor, "policy.update", "PolicyPage", p.id, `Updated policy settings for ${p.slug}`);
    return p;
  });
  // Start a new draft version (copied from the current published text).
  app.post<{ Params: { id: string } }>("/cms/policies/:id/versions", async (req) => {
    const admin = await requireAdmin(req, "cms.policies");
    const p = await prisma.policyPage.findUnique({ where: { id: req.params.id }, include: { versions: { orderBy: { version: "desc" }, take: 1 }, currentVersion: true } });
    if (!p) throw notFound("Policy");
    if (p.versions[0]?.status === "DRAFT") throw conflict("A draft version already exists. Edit it instead.");
    const v = await prisma.policyVersion.create({
      data: { policyId: p.id, version: (p.versions[0]?.version ?? 0) + 1, title: p.currentVersion?.title ?? p.title, content: p.currentVersion?.content ?? "" },
    });
    await audit(admin.actor, "policy.version.create", "PolicyVersion", v.id, `Started ${p.slug} v${v.version}`);
    return v;
  });
  app.put<{ Params: { versionId: string } }>("/cms/policy-versions/:versionId", async (req) => {
    const admin = await requireAdmin(req, "cms.policies");
    const b = parse(
      z.object({
        title: z.string().trim().min(3).max(120),
        content: z.string().max(100000).transform(sanitizeMarkdown),
        changeSummary: z.string().trim().max(500).nullable().optional(),
        effectiveDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional(),
      }),
      req.body,
    );
    const cur = await prisma.policyVersion.findUnique({ where: { id: req.params.versionId } });
    if (!cur) throw notFound("Policy version");
    // Published text is immutable: what a member accepted must stay readable.
    if (cur.status !== "DRAFT") throw conflict("Published and archived versions cannot be edited. Start a new version.");
    const v = await prisma.policyVersion.update({
      where: { id: cur.id },
      data: { title: b.title, content: b.content, changeSummary: b.changeSummary ?? null, effectiveDate: b.effectiveDate ? new Date(`${b.effectiveDate}T00:00:00Z`) : null },
    });
    await audit(admin.actor, "policy.version.update", "PolicyVersion", v.id, `Saved draft v${v.version}`);
    return v;
  });
  app.post<{ Params: { versionId: string } }>("/cms/policy-versions/:versionId/publish", async (req) => {
    const admin = await requireAdmin(req, "cms.policiesPublish");
    const v = await prisma.policyVersion.findUnique({ where: { id: req.params.versionId }, include: { policy: true } });
    if (!v) throw notFound("Policy version");
    if (v.status !== "DRAFT") throw conflict("Only a draft version can be published.");
    if (v.content.trim().length < 50) throw badRequest("The policy text is too short to publish.", { fields: { content: "Add the full policy text." } });
    await prisma.$transaction([
      prisma.policyVersion.updateMany({ where: { policyId: v.policyId, status: "PUBLISHED" }, data: { status: "ARCHIVED" } }),
      prisma.policyVersion.update({ where: { id: v.id }, data: { status: "PUBLISHED", publishedAt: new Date(), effectiveDate: v.effectiveDate ?? new Date() } }),
      prisma.policyPage.update({ where: { id: v.policyId }, data: { status: "PUBLISHED", currentVersionId: v.id, title: v.title } }),
    ]);
    await audit(admin.actor, "policy.publish", "PolicyVersion", v.id, `Published ${v.policy.slug} v${v.version}${v.policy.requiresAcknowledgement && v.policy.reacknowledgeOnNewVersion ? " (members must acknowledge again)" : ""}`);
    return { ok: true };
  });
  app.post<{ Params: { id: string } }>("/cms/policies/:id/archive", async (req) => {
    const admin = await requireAdmin(req, "cms.policiesPublish");
    const p = await prisma.policyPage.update({ where: { id: req.params.id }, data: { status: "ARCHIVED" } });
    await audit(admin.actor, "policy.archive", "PolicyPage", p.id, `Archived policy ${p.slug} (history and acknowledgements kept)`);
    return p;
  });
  app.post<{ Params: { id: string } }>("/cms/policies/:id/restore", async (req) => {
    const admin = await requireAdmin(req, "cms.policiesPublish");
    const cur = await prisma.policyPage.findUnique({ where: { id: req.params.id } });
    if (!cur) throw notFound("Policy");
    const p = await prisma.policyPage.update({ where: { id: cur.id }, data: { status: cur.currentVersionId ? "PUBLISHED" : "DRAFT" } });
    await audit(admin.actor, "policy.restore", "PolicyPage", p.id, `Restored policy ${p.slug}`);
    return p;
  });
  app.get<{ Params: { id: string } }>("/cms/policies/:id/acknowledgements", async (req) => {
    await requireAdmin(req, "cms.view");
    const q = parse(z.object({ versionId: z.string().optional(), page: z.coerce.number().int().min(1).default(1), pageSize: z.coerce.number().int().min(1).max(100).default(25) }), req.query);
    const where = { policyVersion: { policyId: req.params.id, ...(q.versionId ? { id: q.versionId } : {}) } };
    const [total, rows] = await Promise.all([
      prisma.policyAcknowledgement.count({ where }),
      prisma.policyAcknowledgement.findMany({ where, orderBy: { acknowledgedAt: "desc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize, include: { account: true, policyVersion: true } }),
    ]);
    return {
      items: rows.map((r) => ({ id: r.id, accountName: r.account.displayName, mobileLast4: r.account.mobile.slice(-4), version: r.policyVersion.version, acknowledgedAt: r.acknowledgedAt, ip: r.ip })),
      total, page: q.page, pageSize: q.pageSize,
    };
  });
}

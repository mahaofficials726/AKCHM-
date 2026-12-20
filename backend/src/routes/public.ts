import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../db.js";
import { DOC_KEYS, publishedDoc, withFileUrls, fileUrl } from "../lib/content.js";
import { sha256 } from "../lib/crypto.js";
import { notFound } from "../lib/errors.js";
import { formatFamilyCode, formatMemberCode } from "../lib/ids.js";
import { getWorkflow } from "../lib/settings.js";
import { pageQuery, parse } from "../lib/validate.js";

// Published content only. Drafts never leave the admin API.

export async function servicesCard(s: { id: string; slug: string; title: string; shortDescription: string; icon: string | null; imageId: string | null; isFeatured: boolean; category: { name: string; slug: string } | null }) {
  return {
    id: s.id,
    slug: s.slug,
    title: s.title,
    shortDescription: s.shortDescription,
    icon: s.icon,
    imageUrl: await fileUrl(s.imageId),
    isFeatured: s.isFeatured,
    category: s.category ? { name: s.category.name, slug: s.category.slug } : null,
  };
}

const liveAnnouncements = () => ({
  status: "PUBLISHED" as const,
  OR: [{ expiresAt: null }, { expiresAt: { gt: new Date() } }],
});

export async function publicPolicies() {
  const policies = await prisma.policyPage.findMany({
    where: { status: "PUBLISHED", currentVersionId: { not: null } },
    include: { currentVersion: true },
    orderBy: [{ sortOrder: "asc" }, { title: "asc" }],
  });
  return policies.map((p) => ({
    slug: p.slug,
    title: p.currentVersion!.title,
    requiresAcknowledgement: p.requiresAcknowledgement,
    showInFooter: p.showInFooter,
    versionId: p.currentVersion!.id,
    version: p.currentVersion!.version,
    effectiveDate: p.currentVersion!.effectiveDate,
    publishedAt: p.currentVersion!.publishedAt,
  }));
}

export async function bootstrapPayload() {
  const docs = Object.fromEntries(
    await Promise.all(DOC_KEYS.map(async (k) => [k, await publishedDoc(k)] as const)),
  ) as Record<string, Awaited<ReturnType<typeof publishedDoc>>>;
  const policies = await publicPolicies();
  const wf = await getWorkflow();
  const branding = docs.branding ? await withFileUrls(docs.branding.data) : null;
  const body = {
    branding,
    organization: docs.organization ? await withFileUrls(docs.organization.data) : null,
    footer: docs.footer ? await withFileUrls(docs.footer.data) : null,
    policies,
    // Policies a member is asked to accept at sign-in / sign-up.
    signInPolicies: policies.filter((p) => p.requiresAcknowledgement),
    auth: {
      otpEnabled: wf.otpEnabled,
      googleEnabled: !!process.env.GOOGLE_CLIENT_IDS,
      googleServerClientId: process.env.GOOGLE_CLIENT_IDS?.split(",")[0] ?? null,
      registrationOpen: wf.allowMemberSelfRegistration,
    },
    versions: Object.fromEntries(DOC_KEYS.map((k) => [k, docs[k]?.version ?? 0])),
  };
  return { ...body, contentVersion: sha256(JSON.stringify(body)).slice(0, 16) };
}

export async function publicRoutes(app: FastifyInstance) {
  // Branding, organization, footer and policy list in one call. Apps cache it
  // and revalidate with If-None-Match on launch and on resume, so a published
  // change shows up without a new release.
  app.get("/bootstrap", async (req, reply) => {
    const payload = await bootstrapPayload();
    const etag = `"${payload.contentVersion}"`;
    reply.header("ETag", etag).header("Cache-Control", "no-cache");
    if (req.headers["if-none-match"] === etag) return reply.status(304).send();
    return payload;
  });

  app.get("/home", async () => {
    const home = await publishedDoc("home");
    const data = (home?.data ?? null) as null | {
      featuredServiceIds: string[];
      announcementsCount: number;
      [k: string]: unknown;
    };
    const featured = data?.featuredServiceIds?.length
      ? await prisma.service.findMany({ where: { id: { in: data.featuredServiceIds }, status: "PUBLISHED" }, include: { category: true } })
      : [];
    const announcements = await prisma.announcement.findMany({
      where: liveAnnouncements(),
      orderBy: [{ pinned: "desc" }, { publishedAt: "desc" }],
      take: data?.announcementsCount ?? 3,
    });
    return {
      version: home?.version ?? 0,
      content: data ? await withFileUrls(data) : null,
      featuredServices: await Promise.all(
        (data?.featuredServiceIds ?? []).map((id) => featured.find((f) => f.id === id)).filter(Boolean).map((s) => servicesCard(s!)),
      ),
      announcements: await Promise.all(
        announcements.map(async (a) => ({ id: a.id, title: a.title, body: a.body, pinned: a.pinned, publishedAt: a.publishedAt, imageUrl: await fileUrl(a.imageId) })),
      ),
    };
  });

  app.get("/service-categories", async () => {
    const cats = await prisma.serviceCategory.findMany({
      where: { isActive: true, services: { some: { status: "PUBLISHED" } } },
      orderBy: [{ sortOrder: "asc" }, { name: "asc" }],
      include: { _count: { select: { services: { where: { status: "PUBLISHED" } } } } },
    });
    return { items: cats.map((c) => ({ id: c.id, name: c.name, slug: c.slug, icon: c.icon, serviceCount: c._count.services })) };
  });

  app.get("/services", async (req) => {
    const q = parse(z.object({ q: z.string().trim().max(100).optional(), category: z.string().optional(), featured: z.enum(["true", "false"]).optional() }), req.query);
    const items = await prisma.service.findMany({
      where: {
        status: "PUBLISHED",
        ...(q.category ? { category: { slug: q.category } } : {}),
        ...(q.featured === "true" ? { isFeatured: true } : {}),
        ...(q.q
          ? { OR: [{ title: { contains: q.q, mode: "insensitive" } }, { shortDescription: { contains: q.q, mode: "insensitive" } }] }
          : {}),
      },
      include: { category: true },
      orderBy: [{ sortOrder: "asc" }, { title: "asc" }],
    });
    return { items: await Promise.all(items.map(servicesCard)) };
  });

  app.get<{ Params: { slug: string } }>("/services/:slug", async (req) => {
    const s = await prisma.service.findFirst({
      where: { slug: req.params.slug, status: "PUBLISHED" },
      include: { category: true, faqs: { orderBy: { sortOrder: "asc" } } },
    });
    if (!s) throw notFound("Service");
    return {
      ...(await servicesCard(s)),
      description: s.description,
      benefits: s.benefits,
      eligibility: s.eligibility,
      documents: s.documents,
      instructions: s.instructions,
      contact: { name: s.contactName, phone: s.contactPhone, email: s.contactEmail },
      action: s.actionType === "NONE" ? null : { label: s.actionLabel, type: s.actionType, target: s.actionTarget },
      faqs: s.faqs.map((f) => ({ question: f.question, answer: f.answer })),
      updatedAt: s.updatedAt,
    };
  });

  app.get("/announcements", async (req) => {
    const { page, pageSize } = parse(pageQuery, req.query);
    const [total, rows] = await Promise.all([
      prisma.announcement.count({ where: liveAnnouncements() }),
      prisma.announcement.findMany({ where: liveAnnouncements(), orderBy: [{ pinned: "desc" }, { publishedAt: "desc" }], skip: (page - 1) * pageSize, take: pageSize }),
    ]);
    return {
      items: await Promise.all(rows.map(async (a) => ({ id: a.id, title: a.title, body: a.body, pinned: a.pinned, publishedAt: a.publishedAt, imageUrl: await fileUrl(a.imageId) }))),
      total, page, pageSize,
    };
  });

  app.get<{ Params: { slug: string } }>("/pages/:slug", async (req) => {
    const p = await prisma.cmsPage.findFirst({ where: { slug: req.params.slug, status: "PUBLISHED" } });
    if (!p || p.publishedBody == null) throw notFound("Page");
    return { slug: p.slug, title: p.publishedTitle ?? p.title, body: p.publishedBody, publishedAt: p.publishedAt };
  });

  app.get("/policies", async () => ({ items: await publicPolicies() }));

  app.get<{ Params: { slug: string } }>("/policies/:slug", async (req) => {
    const p = await prisma.policyPage.findFirst({
      where: { slug: req.params.slug, status: "PUBLISHED" },
      include: { currentVersion: true },
    });
    if (!p?.currentVersion) throw notFound("Policy");
    const v = p.currentVersion;
    return {
      slug: p.slug,
      title: v.title,
      content: v.content,
      version: v.version,
      versionId: v.id,
      requiresAcknowledgement: p.requiresAcknowledgement,
      effectiveDate: v.effectiveDate,
      publishedAt: v.publishedAt,
      updatedAt: v.updatedAt,
    };
  });

  // ── Location cascade (active entries only) ──
  app.get("/locations/districts", async () => ({
    items: await prisma.district.findMany({ where: { isActive: true }, orderBy: [{ sortOrder: "asc" }, { name: "asc" }], select: { id: true, name: true, code: true } }),
  }));
  app.get("/locations/taluks", async (req) => {
    const { districtId } = parse(z.object({ districtId: z.string().min(1) }), req.query);
    return { items: await prisma.taluk.findMany({ where: { districtId, isActive: true }, orderBy: [{ sortOrder: "asc" }, { name: "asc" }], select: { id: true, name: true, code: true } }) };
  });
  app.get("/locations/gram-panchayats", async (req) => {
    const { talukId } = parse(z.object({ talukId: z.string().min(1) }), req.query);
    return { items: await prisma.gramPanchayat.findMany({ where: { talukId, isActive: true }, orderBy: [{ sortOrder: "asc" }, { name: "asc" }], select: { id: true, name: true } }) };
  });
  app.get("/locations/villages", async (req) => {
    const { gramPanchayatId } = parse(z.object({ gramPanchayatId: z.string().min(1) }), req.query);
    return { items: await prisma.village.findMany({ where: { gramPanchayatId, isActive: true }, orderBy: [{ sortOrder: "asc" }, { name: "asc" }], select: { id: true, name: true, pincode: true } }) };
  });

  // Everything the registration wizard needs to render itself.
  app.get("/registration-config", async () => {
    const [fields, cats, wf, cfg] = await Promise.all([
      prisma.fieldSetting.findMany({ orderBy: [{ section: "asc" }, { sortOrder: "asc" }] }),
      prisma.masterCategory.findMany({ include: { options: { where: { isActive: true }, orderBy: [{ sortOrder: "asc" }, { label: "asc" }] } }, orderBy: { sortOrder: "asc" } }),
      getWorkflow(),
      prisma.idFormatConfig.findFirst({ where: { isActive: true } }),
    ]);
    return {
      fields: fields.map((f) => ({
        key: f.fieldKey, label: f.label, section: f.section, visible: f.visible || f.locked, required: f.locked || (f.visible && f.required), helpText: f.helpText, sortOrder: f.sortOrder,
      })),
      options: Object.fromEntries(cats.map((c) => [c.key, c.options.map((o) => ({ id: o.id, code: o.code, label: o.label }))])),
      categories: cats.map((c) => ({ key: c.key, label: c.label })),
      workflow: {
        otpEnabled: wf.otpEnabled,
        requireContactVerification: wf.requireContactVerification,
        identityVerificationEnabled: wf.identityVerificationEnabled,
        registrationOpen: wf.allowMemberSelfRegistration,
        maxMembersPerFamily: wf.maxMembersPerFamily,
        minimumAgeYears: wf.minimumAgeYears,
        draftRetentionDays: wf.draftRetentionDays,
      },
      idFormat: cfg
        ? { familyExample: formatFamilyCode(cfg, "BENG", "ANEK", 1), memberExample: formatMemberCode(cfg, formatFamilyCode(cfg, "BENG", "ANEK", 1), 1) }
        : null,
    };
  });
}

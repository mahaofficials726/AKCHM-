import { z } from "zod";
import { config } from "../config.js";
import { prisma } from "../db.js";
import { sanitizeMarkdown } from "./text.js";

// Singleton CMS documents. Editors save drafts; Publish copies the draft into
// `published`, bumps the version and keeps a revision. The apps only ever
// receive published content.

const str = (max: number) => z.string().trim().max(max).default("");
const md = (max: number) => z.string().max(max).default("").transform(sanitizeMarkdown);
const url = z
  .string()
  .trim()
  .max(500)
  .refine((v) => v === "" || /^https?:\/\/[^\s]+$/i.test(v), "Use a full link starting with https://")
  .default("");
const hex = z.string().regex(/^#[0-9A-Fa-f]{6}$/, "Use a colour like #2864F0");
const fileId = z.string().max(40).nullable().default(null);
const social = z
  .array(z.object({ platform: z.enum(["facebook", "instagram", "x", "youtube", "linkedin", "whatsapp", "telegram", "website"]), url }))
  .max(10)
  .default([]);

export const DESTINATIONS = ["registration", "services", "profile", "family", "member-card", "notifications", "support", "about", "url"] as const;
const cta = z.object({ label: str(40), destination: z.enum(DESTINATIONS).default("registration"), url: url });

export const organizationSchema = z.object({
  name: z.string().trim().min(2).max(120),
  shortName: str(40),
  shortIntro: str(400),
  aboutUs: md(20000),
  address: z
    .object({
      line1: str(200),
      line2: str(200),
      cityOrVillage: str(80),
      taluk: str(80),
      district: str(80),
      state: str(80),
      country: str(80),
      postalCode: z.string().trim().refine((v) => v === "" || /^[1-9]\d{5}$/.test(v), "Use a 6-digit PIN code").default(""),
    })
    .default({}),
  contactPhone: str(20),
  supportPhone: str(20),
  email: z.union([z.string().trim().email(), z.literal("")]).default(""),
  website: url,
  officeHours: str(120),
  mapUrl: url,
  social,
});

export const brandingSchema = z.object({
  appName: z.string().trim().min(2).max(40),
  organizationName: z.string().trim().min(2).max(120),
  tagline: str(120),
  logoId: fileId,
  logoLightId: fileId,
  logoDarkId: fileId,
  splashImageId: fileId,
  faviconId: fileId,
  // Emblem drawn over the left of the member app's header banner.
  bannerLogoId: fileId,
  primaryColor: hex.default("#101B3A"),
  secondaryColor: hex.default("#2864F0"),
  accentColor: hex.nullable().default(null),
});

export const HOME_SECTION_KEYS = ["identity", "quickActions", "about", "featuredServices", "vision", "mission", "announcements", "footer"] as const;

export const homeSchema = z.object({
  slides: z.array(z.object({ title: str(100), body: str(300), imageId: fileId })).max(2).default([]),
  welcomeMessage: str(120),
  hero: z
    .object({ heading: str(120), description: str(400), bannerImageId: fileId, cta: cta.default({}) })
    .default({}),
  aboutPreview: str(600),
  aboutImageId: fileId,
  vision: z.object({ title: str(60), body: str(1200), imageId: fileId }).default({}),
  mission: z.object({ title: str(60), body: str(1200), imageId: fileId, points: z.array(z.string().trim().max(200)).max(8).default([]) }).default({}),
  featuredServiceIds: z.array(z.string()).max(2, "Feature one or two services").default([]),
  announcementsCount: z.number().int().min(0).max(10).default(3),
  quickActions: z
    .array(z.object({ label: str(30), icon: str(40), destination: z.enum(DESTINATIONS), url }))
    .max(8)
    .default([]),
  sections: z
    .array(z.object({ key: z.enum(HOME_SECTION_KEYS), visible: z.boolean() }))
    .default(HOME_SECTION_KEYS.map((key) => ({ key, visible: true }))),
});

export const footerSchema = z.object({
  organizationName: str(120),
  logoId: fileId,
  description: str(400),
  address: str(300),
  contactNumber: str(20),
  email: z.union([z.string().trim().email(), z.literal("")]).default(""),
  website: url,
  social,
  copyright: str(160),
  usefulLinks: z.array(z.object({ label: str(40), url })).max(10).default([]),
  showPolicyLinks: z.boolean().default(true),
  visibility: z
    .object({ about: z.boolean(), contact: z.boolean(), links: z.boolean(), policies: z.boolean(), social: z.boolean() })
    .default({ about: true, contact: true, links: true, policies: true, social: true }),
  layout: z.enum(["stacked", "columns"]).default("stacked"),
});

export const DOC_SCHEMAS = {
  organization: organizationSchema,
  branding: brandingSchema,
  home: homeSchema,
  footer: footerSchema,
} as const;
export type DocKey = keyof typeof DOC_SCHEMAS;
export const DOC_KEYS = Object.keys(DOC_SCHEMAS) as DocKey[];

export async function fileUrl(id: string | null | undefined): Promise<string | null> {
  if (!id) return null;
  const f = await prisma.upload.findUnique({ where: { id } });
  return f ? `${config.publicBaseUrl}/files/${f.id}/${f.sha256.slice(0, 10)}.${f.ext}` : null;
}

// Replace every `…Id` that names an upload with a matching `…Url`, recursively.
export async function withFileUrls(value: unknown): Promise<unknown> {
  if (Array.isArray(value)) return Promise.all(value.map(withFileUrls));
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      if (/(logo|image|favicon|banner|splash)\w*Id$/i.test(k) || k === "logoId") {
        out[k] = v;
        out[k.replace(/Id$/, "Url")] = await fileUrl(v as string | null);
      } else out[k] = await withFileUrls(v);
    }
    return out;
  }
  return value;
}

export async function publishedDoc(key: DocKey) {
  const d = await prisma.contentDocument.findUnique({ where: { key } });
  return d?.published ? { version: d.publishedVersion, publishedAt: d.publishedAt, data: d.published } : null;
}

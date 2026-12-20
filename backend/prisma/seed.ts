// Reference data every environment needs. Idempotent: run it as often as you
// like. Rows an administrator may have edited since (settings, templates,
// content, role grants) are created when missing and otherwise left alone;
// only the permission catalogue and the Super Admin role are force-synced.
//
//   npm run db:seed
import "dotenv/config";
import type { Prisma } from "@prisma/client";
import { prisma } from "../src/db.js";
import { DOC_SCHEMAS, type DocKey } from "../src/lib/content.js";
import { hashPassword } from "../src/lib/crypto.js";
import { ALL_PERMS, DEFAULT_ROLES, PERMISSIONS } from "../src/lib/permissions.js";
import { DEFAULT_WORKFLOW } from "../src/lib/settings.js";
import { applyUpgrade22, NEW_FIELDS, OPTION_TARGETS, syncKarnatakaLocations, TARGET_ID_FORMAT } from "./upgrade-22.js";

const log = (s: string) => console.info(`[seed] ${s}`);

// ───────────── RBAC ─────────────

async function seedPermissions() {
  for (const [code, [group, label]] of Object.entries(PERMISSIONS))
    await prisma.permission.upsert({ where: { code }, create: { code, group, label }, update: { group, label } });
  const stale = await prisma.permission.deleteMany({ where: { code: { notIn: ALL_PERMS } } });
  log(`permissions: ${ALL_PERMS.length} synced${stale.count ? `, ${stale.count} stale removed` : ""}`);
}

async function seedRoles() {
  for (const r of DEFAULT_ROLES) {
    const existing = await prisma.role.findUnique({ where: { key: r.key } });
    const role = existing
      ? await prisma.role.update({ where: { id: existing.id }, data: { isSystem: true } })
      : await prisma.role.create({ data: { key: r.key, name: r.name, description: r.description, isSystem: true } });
    // Grants are written when the role is first created. Later runs leave an
    // administrator's edits alone, except Super Admin, which always holds everything.
    if (!existing || r.key === "SUPER_ADMIN")
      await prisma.rolePermission.createMany({ data: r.perms.map((permissionCode) => ({ roleId: role.id, permissionCode })), skipDuplicates: true });
  }
  log(`roles: ${DEFAULT_ROLES.map((r) => r.key).join(", ")}`);
}

async function seedSuperAdmin() {
  const email = (process.env.SUPERADMIN_EMAIL ?? "superadmin@dmst.local").trim().toLowerCase();
  const password = process.env.SUPERADMIN_PASSWORD ?? "ChangeMe@2026";
  const role = await prisma.role.findUniqueOrThrow({ where: { key: "SUPER_ADMIN" } });
  const existing = await prisma.adminUser.findUnique({ where: { email } });
  if (existing) {
    // Never resets a password that may have been changed since.
    await prisma.adminUser.update({ where: { id: existing.id }, data: { isSuperAdmin: true, status: "ACTIVE", roleId: role.id } });
    log(`super admin ${email}: already present (password unchanged)`);
  } else {
    await prisma.adminUser.create({ data: { name: "Super Admin", email, passwordHash: await hashPassword(password), isSuperAdmin: true, roleId: role.id } });
    log(`super admin ${email}: created with SUPERADMIN_PASSWORD`);
  }
}

// ───────────── Master configuration ─────────────

// Marital status, Job (OCCUPATION) and Caste come from the 22-field register
// (prisma/upgrade-22.ts), so a fresh database and an upgraded one match.
const target = (key: string) => OPTION_TARGETS.find((c) => c.key === key)!;
const CATEGORIES: { key: string; label: string; description: string; options: [code: string, label: string][] }[] = [
  { key: "GENDER", label: "Gender", description: "Gender of the member.", options: [["MALE", "Male"], ["FEMALE", "Female"], ["OTHER", "Other"]] },
  {
    key: "RELATIONSHIP", label: "Relationship to head", description: "How the member is related to the head of the family.",
    options: [["SPOUSE", "Spouse"], ["SON", "Son"], ["DAUGHTER", "Daughter"], ["FATHER", "Father"], ["MOTHER", "Mother"], ["BROTHER", "Brother"], ["SISTER", "Sister"], ["DAUGHTER_IN_LAW", "Daughter-in-law"], ["SON_IN_LAW", "Son-in-law"], ["GRANDSON", "Grandson"], ["GRANDDAUGHTER", "Granddaughter"], ["OTHER", "Other relative"]],
  },
  target("MARITAL_STATUS"),
  {
    key: "EDUCATION", label: "Qualification", description: "Highest education completed.",
    options: [["NONE", "No formal education"], ["PRIMARY", "Primary school"], ["HIGH_SCHOOL", "High school (SSLC)"], ["PUC", "Pre-university (PUC)"], ["DIPLOMA", "Diploma / ITI"], ["GRADUATE", "Graduate"], ["POST_GRADUATE", "Post-graduate"], ["DOCTORATE", "Doctorate"]],
  },
  target("OCCUPATION"),
  target("CASTE_CATEGORY"),
  // Gotra, land holding and property ownership dropdowns are hidden in the
  // 22-field register (Gotra / Bedagu is free text; land, site and building
  // are Y/N). The lists stay for older records.
  {
    key: "GOTRA", label: "Gotra", description: "Family gotra.",
    options: [["KASHYAPA", "Kashyapa"], ["BHARADWAJA", "Bharadwaja"], ["VASISHTA", "Vasishta"], ["VISHWAMITRA", "Vishwamitra"], ["GAUTAMA", "Gautama"], ["ATRI", "Atri"], ["JAMADAGNI", "Jamadagni"], ["AGASTYA", "Agastya"], ["OTHER", "Other / not known"]],
  },
  { key: "LAND_HOLDING", label: "Land holding", description: "Agricultural land held.", options: [["NONE", "No land"], ["MARGINAL", "Below 1 acre"], ["SMALL", "1 to 2.5 acres"], ["MEDIUM", "2.5 to 5 acres"], ["LARGE", "Above 5 acres"]] },
  { key: "PROPERTY_OWNERSHIP", label: "Property ownership", description: "Ownership of the home.", options: [["OWN", "Own house"], ["RENTED", "Rented"], ["FAMILY", "Family / ancestral house"], ["GOVT_SCHEME", "Government scheme house"], ["NONE", "No house"]] },
];

async function seedMasters() {
  for (const [i, c] of CATEGORIES.entries()) {
    await prisma.masterCategory.upsert({
      where: { key: c.key },
      create: { key: c.key, label: c.label, description: c.description, isSystem: true, sortOrder: (i + 1) * 10 },
      update: { isSystem: true },
    });
    for (const [j, [code, label]] of c.options.entries())
      await prisma.masterOption.upsert({
        where: { categoryKey_code: { categoryKey: c.key, code } },
        create: { categoryKey: c.key, code, label, sortOrder: (j + 1) * 10 },
        update: {},
      });
  }
  log(`dropdown lists: ${CATEGORIES.length} categories, ${CATEGORIES.reduce((s, c) => s + c.options.length, 0)} options`);
}

// fieldKey, label, section, visible, required, locked, helpText, sortOrder
// The family's location is the PRESENT place; native place is per member.
const FIELDS: [string, string, string, boolean, boolean, boolean, string | null, number][] = [
  ["districtId", "Present district", "location", true, true, true, null, 10],
  ["talukId", "Present taluk", "location", true, true, true, null, 20],
  ["gramPanchayatId", "Present gram panchayat", "location", true, false, false, null, 30],
  ["villageId", "Present village", "location", true, false, false, null, 40],
  ["addressLine", "Address", "location", true, false, false, "House number, street or landmark.", 50],
  ["pincode", "PIN code", "location", true, false, false, null, 60],
  ["fullName", "Full name", "personal", true, true, true, "As written on an official document.", 70],
  ["genderId", "Gender", "personal", true, true, true, null, 80],
  ["dateOfBirth", "Date of birth", "personal", true, true, true, null, 90],
  ["relationshipId", "Relationship to head of family", "personal", true, true, false, "Not asked for the head of the family.", 100],
  ["fatherOrGuardianName", "Father / Husband name", "personal", true, true, false, null, 110],
  ["maritalStatusId", "Marital status", "personal", true, false, false, null, 120],
  ["mobile", "Mobile number", "contact", true, false, false, "A family may share one number.", 130],
  ["email", "Email", "contact", true, false, false, null, 140],
  ["aadhaar", "Aadhaar number", "identity", true, false, false, "Used only to prevent duplicate registration. Only the last four digits are kept.", 150],
  ["educationId", "Qualification", "other", true, false, false, null, 160],
  ["occupationId", "Job", "other", true, false, false, null, 170],
  ["casteCategoryId", "Caste", "other", true, true, false, null, 180],
  ["gotraId", "Gotra", "other", false, false, false, null, 190],
  ["landHoldingId", "Land holding", "other", false, false, false, null, 200],
  ["propertyOwnershipId", "Property ownership", "other", false, false, false, null, 210],
  ...NEW_FIELDS,
];

async function seedFields() {
  for (const [fieldKey, label, section, visible, required, locked, helpText, sortOrder] of FIELDS)
    await prisma.fieldSetting.upsert({
      where: { fieldKey },
      create: { fieldKey, label, section, visible, required, locked, helpText, sortOrder },
      // `locked` and `section` are owned by the code; the rest is admin-editable.
      update: { locked, section },
    });
  log(`registration fields: ${FIELDS.length}`);
}

async function seedIdConfigAndWorkflow() {
  if (!(await prisma.idFormatConfig.count())) {
    await prisma.idFormatConfig.create({ data: { version: 1, ...TARGET_ID_FORMAT, isActive: true } });
    log("ID format v1: <DIST>-<TALUK>-0001 / <FAMILY>-01, e.g. BENG-ANEK-0001-01 (numbered per taluk)");
  } else log("ID format: already configured");
  await prisma.systemSetting.upsert({ where: { key: "workflow" }, create: { key: "workflow", value: DEFAULT_WORKFLOW }, update: {} });
  log("workflow settings: present");
}

// ───────────── Locations ─────────────

// All districts and taluks come from prisma/data/karnataka.ts. Gram
// panchayats and villages are imported by administrators (Masters → Locations
// → Import); the few below are sample data for development and the demo.
type Loc = { name: string; taluks: { name: string; gps: { name: string; villages: [name: string, pincode: string][] }[] }[] };
const LOCATIONS: Loc[] = [
  {
    name: "Mysuru",
    taluks: [
      { name: "Hunsur", gps: [
        { name: "Bilikere", villages: [["Bilikere", "571103"], ["Manuganahalli", "571103"], ["Hosa Ramanahalli", "571103"]] },
        { name: "Gavadagere", villages: [["Gavadagere", "571105"], ["Chilkunda", "571105"]] },
      ] },
      { name: "Nanjangud", gps: [
        { name: "Hullahalli", villages: [["Hullahalli", "571314"], ["Hura", "571314"]] },
        { name: "Tagadur", villages: [["Tagadur", "571119"], ["Kasuvinahalli", "571119"]] },
      ] },
      { name: "T. Narasipura", gps: [
        { name: "Bannur", villages: [["Bannur", "571101"], ["Kodagahalli", "571101"]] },
      ] },
    ],
  },
  {
    name: "Mandya",
    taluks: [
      { name: "Maddur", gps: [
        { name: "Besagarahalli", villages: [["Besagarahalli", "571428"], ["Koppa", "571425"]] },
        { name: "Keregodu", villages: [["Keregodu", "571446"], ["Hemmige", "571446"]] },
      ] },
      { name: "Srirangapatna", gps: [
        { name: "Belagola", villages: [["Belagola", "571606"], ["Palahalli", "571438"]] },
        { name: "Arakere", villages: [["Arakere", "571415"], ["Gamanahalli", "571415"]] },
      ] },
    ],
  },
  {
    name: "Hassan",
    taluks: [
      { name: "Arsikere", gps: [
        { name: "Banavara", villages: [["Banavara", "573112"], ["Kenkere", "573112"]] },
        { name: "Gandasi", villages: [["Gandasi", "573119"], ["Bageshapura", "573119"]] },
      ] },
      { name: "Channarayapatna", gps: [
        { name: "Shravanabelagola", villages: [["Shravanabelagola", "573135"], ["Jinnenahalli", "573135"]] },
      ] },
    ],
  },
  {
    name: "Tumakuru",
    taluks: [
      { name: "Tiptur", gps: [
        { name: "Nonavinakere", villages: [["Nonavinakere", "572224"], ["Aladahalli", "572224"]] },
      ] },
      { name: "Gubbi", gps: [
        { name: "Nittur", villages: [["Nittur", "572223"], ["Kadaba", "572219"]] },
      ] },
    ],
  },
];

async function seedLocations() {
  // Codes of rows that already exist change only in the one-time step of the
  // 22-field upgrade (applyUpgrade22), never on a plain re-seed.
  const fresh = !(await prisma.systemSetting.findUnique({ where: { key: "upgrade.22-fields" } }));
  await syncKarnatakaLocations(prisma, fresh, log);
  const n = { g: 0, v: 0 };
  for (const d of LOCATIONS) {
    const district = await prisma.district.findFirst({ where: { name: { equals: d.name, mode: "insensitive" } } });
    if (!district) continue;
    for (const t of d.taluks) {
      const taluk = await prisma.taluk.findFirst({ where: { districtId: district.id, name: { equals: t.name, mode: "insensitive" } } });
      if (!taluk) continue;
      for (const [gi, g] of t.gps.entries()) {
        const gp = await prisma.gramPanchayat.upsert({
          where: { talukId_name: { talukId: taluk.id, name: g.name } },
          create: { talukId: taluk.id, name: g.name, sortOrder: gi },
          update: {},
        });
        n.g++;
        for (const [vi, [name, pincode]] of g.villages.entries()) {
          await prisma.village.upsert({
            where: { gramPanchayatId_name: { gramPanchayatId: gp.id, name } },
            create: { gramPanchayatId: gp.id, name, pincode, sortOrder: vi },
            update: {},
          });
          n.v++;
        }
      }
    }
  }
  log(`sample locations: ${n.g} gram panchayats, ${n.v} villages`);
}

// ───────────── Notification templates ─────────────

const TEMPLATES: Prisma.NotificationTemplateCreateInput[] = [
  {
    key: "OTP", name: "One-time code", description: "Sent when a mobile number has to be confirmed. Always delivered; never shown in the in-app inbox.",
    variables: ["otp", "minutes", "orgName"], smsEnabled: true, smsBody: "{{otp}} is your {{orgName}} verification code. It is valid for {{minutes}} minutes. Do not share it with anyone.", emailEnabled: true, emailSubject: "Your {{orgName}} verification code", emailBody: "Your verification code is {{otp}}. It is valid for {{minutes}} minutes. Do not share it with anyone.",
    pushEnabled: false,
  },
  {
    key: "REGISTRATION_CONFIRMATION", name: "Registration received", description: "Sent to the submitting account when a registration is submitted.",
    variables: ["name", "memberId", "familyId", "regNo", "orgName"],
    smsEnabled: true, smsBody: "{{orgName}}: registration {{regNo}} for {{name}} is received. Member ID {{memberId}}, Family ID {{familyId}}. We will notify you once it is reviewed.",
    emailEnabled: true, emailSubject: "Registration {{regNo}} received", emailBody: "Namaskara,\n\nWe have received the registration for {{name}}.\n\nRegistration ID: {{regNo}}\nMember ID: {{memberId}}\nFamily ID: {{familyId}}\n\nYou will be notified when it has been reviewed.\n\n{{orgName}}",
    pushEnabled: true, pushTitle: "Registration received", pushBody: "{{name}} — {{regNo}} is waiting for review.",
  },
  {
    key: "REGISTRATION_APPROVED", name: "Registration approved", description: "Sent when an officer approves a registration.",
    variables: ["name", "memberId", "familyId", "regNo", "orgName"],
    smsEnabled: true, smsBody: "{{orgName}}: {{name}} is now an approved member. Member ID {{memberId}}, Family ID {{familyId}}.",
    emailEnabled: true, emailSubject: "Membership approved — {{memberId}}", emailBody: "Namaskara,\n\nThe registration {{regNo}} for {{name}} has been approved.\n\nMember ID: {{memberId}}\nFamily ID: {{familyId}}\n\nOpen the app to view the member card.\n\n{{orgName}}",
    pushEnabled: true, pushTitle: "Membership approved", pushBody: "{{name}} is now a member. Member ID {{memberId}}.",
  },
  {
    key: "REGISTRATION_REJECTED", name: "Registration rejected", description: "Sent when an officer rejects a registration. Carries the reason.",
    variables: ["name", "regNo", "reason", "orgName"],
    smsEnabled: true, smsBody: "{{orgName}}: registration {{regNo}} for {{name}} could not be approved. Reason: {{reason}}",
    emailEnabled: true, emailSubject: "Registration {{regNo}} was not approved", emailBody: "Namaskara,\n\nThe registration {{regNo}} for {{name}} could not be approved.\n\nReason: {{reason}}\n\nIf you believe this is a mistake, please contact support from the app.\n\n{{orgName}}",
    pushEnabled: true, pushTitle: "Registration not approved", pushBody: "{{regNo}}: {{reason}}",
  },
  {
    key: "CORRECTION_REQUESTED", name: "Correction requested", description: "Sent when an officer sends a registration back for correction.",
    variables: ["name", "regNo", "reason", "orgName"],
    smsEnabled: true, smsBody: "{{orgName}}: registration {{regNo}} for {{name}} needs a correction: {{reason}}. Open the app to update and resubmit.",
    emailEnabled: false,
    pushEnabled: true, pushTitle: "Correction needed", pushBody: "{{regNo}} for {{name}}: {{reason}}",
  },
  {
    key: "ONBOARDING_WELCOME", name: "Welcome message", description: "Sent from Onboardings when an officer welcomes an approved member.",
    variables: ["name", "memberId", "familyId", "orgName"],
    smsEnabled: true, smsBody: "Welcome to {{orgName}}, {{name}}! Your Member ID is {{memberId}} (Family {{familyId}}). Sign in to the app to see your member card and services.",
    emailEnabled: true, emailSubject: "Welcome to {{orgName}}", emailBody: "Namaskara {{name}},\n\nWelcome to {{orgName}}.\n\nMember ID: {{memberId}}\nFamily ID: {{familyId}}\n\nSign in to the app to view your member card, family details and the services available to you.\n\n{{orgName}}",
    pushEnabled: true, pushTitle: "Welcome to {{orgName}}", pushBody: "{{name}}, your Member ID is {{memberId}}.",
  },
];

async function seedTemplates() {
  for (const t of TEMPLATES) {
    const { key: _key, ...values } = t;
    await prisma.notificationTemplate.upsert({ where: { key: t.key }, create: t, update: values });
  }
  log(`notification templates: ${TEMPLATES.map((t) => t.key).join(", ")}`);
}

// ───────────── Content ─────────────
// Placeholder organisation content. Replace it from Settings & CMS.

const ORG_NAME = "DMST Community Trust";

const DOCS: Record<DocKey, unknown> = {
  organization: {
    name: ORG_NAME, shortName: "DMST",
    shortIntro: "A member organisation that registers families, issues member identity and connects members to welfare services.",
    aboutUs: "## About us\n\nDMST Community Trust brings families of the community together under one membership register. Every family receives a Family ID and every member a Member ID.\n\n### What we do\n\n- Maintain an accurate family and member register\n- Help members reach education, health and welfare schemes\n- Keep members informed through announcements and events",
    address: { line1: "No. 12, 1st Main Road", line2: "Saraswathipuram", cityOrVillage: "Mysuru", taluk: "Mysuru", district: "Mysuru", state: "Karnataka", country: "India", postalCode: "570009" },
    contactPhone: "+91 821 400 0100", supportPhone: "+91 821 400 0101", email: "info@dmst.local", website: "https://www.example.org",
    officeHours: "Mon–Sat, 10:00 am – 5:30 pm", mapUrl: "", social: [{ platform: "facebook", url: "https://www.facebook.com/" }, { platform: "youtube", url: "https://www.youtube.com/" }],
  },
  branding: {
    appName: "DMST", organizationName: ORG_NAME, tagline: "One community. One register.",
    primaryColor: "#101B3A", secondaryColor: "#2864F0", accentColor: null,
  },
  home: {
    slides: [
      { title: "Unity · Welfare · Progress", body: "Bringing our communities together through unity, education, social welfare and community development.", imageId: null },
      { title: "Together for a stronger community", body: "Accessible community services, equal opportunities and support for all our people.", imageId: null },
    ],
    welcomeMessage: "Namaskara",
    hero: { heading: "Register your family", description: "Add every member of your family and receive your Family ID and Member IDs.", cta: { label: "Start registration", destination: "registration", url: "" } },
    aboutPreview: "DMST Community Trust maintains the family and member register of the community and connects members to welfare services.",
    vision: { title: "Our vision", body: "A community in which every family is counted, connected and supported." },
    mission: { title: "Our mission", body: "To keep an accurate register and to use it to bring services to members.", points: ["Register every family", "Verify and approve members fairly", "Bring schemes and services closer to members"] },
    featuredServiceIds: [], announcementsCount: 3,
    quickActions: [
      { label: "Register", icon: "person_add", destination: "registration", url: "" },
      { label: "My family", icon: "groups", destination: "family", url: "" },
      { label: "Member card", icon: "badge", destination: "member-card", url: "" },
      { label: "Services", icon: "volunteer_activism", destination: "services", url: "" },
      { label: "Support", icon: "support_agent", destination: "support", url: "" },
    ],
  },
  footer: {
    organizationName: ORG_NAME, description: "Family and member register of the community.",
    address: "No. 12, 1st Main Road, Saraswathipuram, Mysuru 570009, Karnataka", contactNumber: "+91 821 400 0100", email: "info@dmst.local", website: "https://www.example.org",
    social: [{ platform: "facebook", url: "https://www.facebook.com/" }],
    copyright: "© 2026 DMST Community Trust. All rights reserved.",
    usefulLinks: [{ label: "About us", url: "" }], showPolicyLinks: true,
  },
};

async function seedDocuments() {
  for (const key of Object.keys(DOCS) as DocKey[]) {
    if (await prisma.contentDocument.findUnique({ where: { key } })) continue;
    // Parsed through the same schema the CMS uses, so defaults are filled in.
    const data = DOC_SCHEMAS[key].parse(DOCS[key]) as Prisma.InputJsonValue;
    await prisma.contentDocument.create({
      data: { key, draft: data, published: data, publishedVersion: 1, publishedAt: new Date(), revisions: { create: { version: 1, data } } },
    });
  }
  log("content documents: organization, branding, home, footer (published v1 when first created)");
}

const ABOUT_BODY = `## Who we are

DMST Community Trust is a registered member organisation. It keeps the family and member register of the community and works with volunteers in every taluk.

## Membership

Membership is by family. The head of the family registers first and receives a **Family ID**; each member of the family is then added and receives a **Member ID**. Registrations are reviewed by an officer before they are approved.

## Contact

Visit the office during working hours or raise a support request from the app.`;

const TERMS = `## 1. Acceptance

By creating an account or registering a member you agree to these terms.

## 2. Accurate information

You confirm that the details you submit about yourself and your family members are true and that you are authorised to submit them.

## 3. Review of registrations

Every registration is reviewed. The organisation may approve it, ask for a correction, or reject it with a reason.

## 4. Use of the app

Do not misuse the app, attempt to access another family's records, or register a person more than once.

## 5. Changes

These terms may be updated. You will be asked to accept a new version when it is published.`;

const PRIVACY = `## 1. What we collect

Name, date of birth, gender, family relationship, address, contact details and the other details asked in the registration form.

## 2. Aadhaar

If you provide an Aadhaar number it is used only to prevent duplicate registration. The full number is never stored: only a one-way fingerprint and the last four digits are kept.

## 3. How we use your information

To maintain the member register, to issue Family and Member IDs, to contact you about your registration and to plan services for members.

## 4. Who can see it

Authorised officers of the organisation, according to their role. Contact details are masked for officers who do not need them.

## 5. Your choices

You may ask for a correction of your details at any time from the app or at the office.`;

const REFUND = `## Membership fee

Registration through this app is free of charge. No payment is collected in the app, so no refund arises.

## Events and services

Where a separate fee is collected for an event or service, the refund terms announced for that event or service apply.`;

async function seedPagesAndPolicies() {
  if (!(await prisma.cmsPage.findUnique({ where: { slug: "about-us" } })))
    await prisma.cmsPage.create({
      data: { slug: "about-us", title: "About us", summary: "Who we are and how membership works.", draftBody: ABOUT_BODY, publishedBody: ABOUT_BODY, publishedTitle: "About us", status: "PUBLISHED", publishedAt: new Date() },
    });

  const policies = [
    { slug: "terms-and-conditions", title: "Terms & Conditions", content: TERMS, requiresAcknowledgement: true, sortOrder: 10 },
    { slug: "privacy-policy", title: "Privacy Policy", content: PRIVACY, requiresAcknowledgement: true, sortOrder: 20 },
    { slug: "refund-policy", title: "Refund Policy", content: REFUND, requiresAcknowledgement: false, sortOrder: 30 },
  ];
  for (const p of policies) {
    if (await prisma.policyPage.findUnique({ where: { slug: p.slug } })) continue;
    const page = await prisma.policyPage.create({ data: { slug: p.slug, title: p.title, requiresAcknowledgement: p.requiresAcknowledgement, sortOrder: p.sortOrder } });
    const v = await prisma.policyVersion.create({
      data: { policyId: page.id, version: 1, title: p.title, content: p.content, changeSummary: "First version.", status: "PUBLISHED", publishedAt: new Date(), effectiveDate: new Date() },
    });
    await prisma.policyPage.update({ where: { id: page.id }, data: { status: "PUBLISHED", currentVersionId: v.id } });
  }
  log("CMS page about-us; policies terms-and-conditions, privacy-policy, refund-policy (published v1 when first created)");
}

async function main() {
  await seedPermissions();
  await seedRoles();
  await seedSuperAdmin();
  await seedMasters();
  await seedFields();
  await seedIdConfigAndWorkflow();
  await seedLocations();
  await seedTemplates();
  await seedDocuments();
  await seedPagesAndPolicies();
  // Brings a database seeded before the 22-field register up to date (a
  // no-op for one seeded just now, apart from recording that it is done).
  await applyUpgrade22(prisma, { log: (s) => log(`22-fields: ${s}`) });
  log("done");
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());

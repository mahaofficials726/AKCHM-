// The permission catalogue. Every admin route names one of these codes;
// prisma/seed.ts syncs this list into the Permission table and grants the
// default role matrix below.

export const PERMISSIONS = {
  "dashboard.view": ["Dashboard", "View dashboard"],
  "registrations.view": ["Registrations", "View registrations"],
  "registrations.create": ["Registrations", "Register members on behalf of applicants"],
  "registrations.edit": ["Registrations", "Edit registration details"],
  "registrations.viewContact": ["Registrations", "See full mobile numbers and emails"],
  "registrations.viewDrafts": ["Registrations", "View unsubmitted drafts"],
  "approvals.view": ["Approvals", "View approval queues"],
  "approvals.verify": ["Approvals", "Mark records as verified"],
  "approvals.approve": ["Approvals", "Approve registrations"],
  "approvals.reject": ["Approvals", "Reject registrations"],
  "approvals.requestCorrection": ["Approvals", "Request corrections"],
  "approvals.note": ["Approvals", "Add internal review notes"],
  "approvals.identity": ["Approvals", "Record identity verification outcome"],
  "onboarding.view": ["Onboardings", "View onboarding"],
  "onboarding.manage": ["Onboardings", "Update onboarding checklist and send welcome"],
  "reports.view": ["Reports", "View reports"],
  "reports.export": ["Reports", "Export reports"],
  "reports.exportSensitive": ["Reports", "Include contact details in exports"],
  "masters.view": ["Master Configuration", "View master data"],
  "masters.manage": ["Master Configuration", "Create, edit and archive master data"],
  "masters.idConfig": ["Master Configuration", "Change identification format"],
  "masters.fields": ["Master Configuration", "Change registration field settings"],
  "masters.workflow": ["Master Configuration", "Change workflow and verification settings"],
  "cms.view": ["Settings & CMS", "View content and settings"],
  "cms.edit": ["Settings & CMS", "Edit content drafts"],
  "cms.publish": ["Settings & CMS", "Publish content"],
  "cms.branding": ["Settings & CMS", "Change branding"],
  "cms.services": ["Settings & CMS", "Manage services"],
  "cms.policies": ["Settings & CMS", "Edit legal policies"],
  "cms.policiesPublish": ["Settings & CMS", "Publish legal policies"],
  "notifications.view": ["Notifications", "View notifications, outbox and support"],
  "notifications.templates": ["Notifications", "Edit notification templates"],
  "notifications.send": ["Notifications", "Send announcements"],
  "notifications.support": ["Notifications", "Respond to support requests"],
  "roles.view": ["Roles & Permissions", "View roles and administrators"],
  "roles.manage": ["Roles & Permissions", "Manage roles, permissions and administrators"],
  "audit.view": ["Audit Logs", "View audit logs"],
} as const;

export type Perm = keyof typeof PERMISSIONS;
export const ALL_PERMS = Object.keys(PERMISSIONS) as Perm[];

const viewAll = ALL_PERMS.filter((p) => p.endsWith(".view"));

export const DEFAULT_ROLES: { key: string; name: string; description: string; perms: Perm[] }[] = [
  {
    key: "SUPER_ADMIN",
    name: "Super Admin",
    description: "Full access, including roles, branding and legal policies.",
    perms: ALL_PERMS,
  },
  {
    key: "ORG_ADMIN",
    name: "Organization Administrator",
    description: "Runs day-to-day operations and content. Cannot change roles or ID formats.",
    perms: ALL_PERMS.filter((p) => !["roles.manage", "masters.idConfig", "cms.policiesPublish"].includes(p)),
  },
  {
    key: "APPROVAL_OFFICER",
    name: "Approval Officer",
    description: "Reviews and decides registrations.",
    perms: [
      "dashboard.view", "registrations.view", "registrations.viewContact", "approvals.view", "approvals.verify",
      "approvals.approve", "approvals.reject", "approvals.requestCorrection", "approvals.note", "approvals.identity",
      "reports.view",
    ],
  },
  {
    key: "REGISTRATION_OFFICER",
    name: "Registration Officer",
    description: "Registers families and members and corrects registration data.",
    perms: [
      "dashboard.view", "registrations.view", "registrations.create", "registrations.edit",
      "registrations.viewContact", "registrations.viewDrafts", "approvals.view", "approvals.note",
    ],
  },
  {
    key: "ONBOARDING_OFFICER",
    name: "Onboarding Officer",
    description: "Activates approved members and tracks onboarding.",
    perms: ["dashboard.view", "registrations.view", "registrations.viewContact", "onboarding.view", "onboarding.manage", "notifications.view"],
  },
  {
    key: "REPORT_VIEWER",
    name: "Report Viewer",
    description: "Read-only access to dashboard and reports.",
    perms: ["dashboard.view", "reports.view", "reports.export"],
  },
];
void viewAll;

// Permission catalogue: 8 modules × 10 actions = 80 codes (docs/10-REBUILD-SPEC.md).
export const MODULES = [
  { key: 'dashboard', label: 'Dashboard' },
  { key: 'approvals', label: 'Approvals' },
  { key: 'members', label: 'Member Management' },
  { key: 'registrations', label: 'Registrations' },
  { key: 'families', label: 'Family Management' },
  { key: 'reports', label: 'Reports' },
  { key: 'roles', label: 'Roles & Permissions' },
  { key: 'settings', label: 'Settings' },
] as const;

export const ACTIONS = [
  { key: 'create', label: 'Create' },
  { key: 'read', label: 'Read' },
  { key: 'update', label: 'Update' },
  { key: 'delete', label: 'Delete' },
  { key: 'approve', label: 'Approve' },
  { key: 'reject', label: 'Reject' },
  { key: 'export', label: 'Export' },
  { key: 'archive', label: 'Archive' },
  { key: 'directApproval', label: 'Direct approval' },
  { key: 'viewSensitive', label: 'View sensitive fields' },
] as const;

export type ModuleKey = (typeof MODULES)[number]['key'];
export type ActionKey = (typeof ACTIONS)[number]['key'];
export type Perm = `${ModuleKey}.${ActionKey}`;

export const ALL_PERMS: Perm[] = MODULES.flatMap((m) => ACTIONS.map((a) => `${m.key}.${a.key}` as Perm));

/** Codes some endpoint actually checks (the rest are grantable but inert). */
export const MEANINGFUL: Perm[] = [
  'dashboard.read',
  'approvals.read', 'approvals.approve', 'approvals.reject', 'approvals.update',
  'members.read', 'members.update', 'members.archive', 'members.export', 'members.viewSensitive',
  'registrations.create', 'registrations.read', 'registrations.update', 'registrations.delete', 'registrations.directApproval',
  'families.read', 'families.update', 'families.export', 'families.viewSensitive',
  'reports.read', 'reports.create', 'reports.export', 'reports.viewSensitive',
  'roles.read', 'roles.create', 'roles.update', 'roles.delete',
  'settings.read', 'settings.create', 'settings.update', 'settings.delete',
];

const of = (mod: ModuleKey, ...acts: ActionKey[]) => acts.map((a) => `${mod}.${a}` as Perm);

export const DEFAULT_ROLES: { key: string; name: string; description: string; perms: Perm[] }[] = [
  { key: 'SUPER_ADMIN', name: 'Super Admin', description: 'Full access. Protected system role.', perms: ALL_PERMS },
  { key: 'ADMINISTRATOR', name: 'Administrator', description: 'Runs the organisation; cannot delete roles or manage the Super Admin role.', perms: ALL_PERMS.filter((p) => p !== 'roles.delete') },
  {
    key: 'REGISTRATION_OFFICER', name: 'Registration Officer', description: 'Registers members and decides applications.',
    perms: [...of('dashboard', 'read'), ...of('registrations', 'create', 'read', 'update', 'delete'), ...of('approvals', 'read', 'approve', 'reject', 'update'), ...of('members', 'read', 'update'), ...of('families', 'read')],
  },
  {
    key: 'DATA_ENTRY_OPERATOR', name: 'Data Entry Operator', description: 'Enters registrations; cannot approve.',
    perms: [...of('dashboard', 'read'), ...of('registrations', 'create', 'read', 'update'), ...of('members', 'read'), ...of('families', 'read')],
  },
  { key: 'VIEWER', name: 'Viewer', description: 'Read-only access.', perms: [...of('dashboard', 'read'), ...of('members', 'read'), ...of('families', 'read'), ...of('reports', 'read', 'create')] },
];

export const SUPER_ADMIN_KEY = 'SUPER_ADMIN';
export const isPerm = (s: string): s is Perm => (ALL_PERMS as string[]).includes(s);

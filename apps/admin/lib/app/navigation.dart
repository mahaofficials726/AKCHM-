import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/widgets.dart';

/// Badge keys understood by `AdminAlerts.badge` (`lib/shared/alerts.dart`).
abstract final class NavBadge {
  /// Registrations ready for review or approval.
  static const String approvals = 'approvals';

  /// Approved members whose onboarding is not complete.
  static const String onboardings = 'onboardings';

  /// Open support requests.
  static const String support = 'support';
}

/// One sidebar entry.
class NavItem {
  /// Creates an entry.
  const NavItem({
    required this.label,
    required this.icon,
    required this.path,
    this.permission,
    this.badge,
  });

  /// Text shown in the sidebar (sentence case).
  final String label;

  /// Lucide icon.
  final IconData icon;

  /// Route path; must equal the `path` of an `AppRoute`.
  final String path;

  /// `Perms.*` code needed to see the entry; null shows it to everyone.
  final String? permission;

  /// Optional `NavBadge` key whose count is shown next to the label.
  final String? badge;
}

/// A group of sidebar entries. Sections without a [label] render their
/// items directly, separated from their neighbours by a divider.
class NavSection {
  /// Creates a section.
  const NavSection({this.label, required this.items});

  /// Group heading; null for stand-alone items.
  final String? label;

  /// Entries, top to bottom.
  final List<NavItem> items;
}

/// The whole navigation of the portal. This is the only place that lists
/// sidebar entries; the sidebar shows the ones the administrator's
/// permissions allow.
const List<NavSection> navSections = <NavSection>[
  NavSection(
    items: <NavItem>[
      NavItem(
        label: 'Dashboard',
        icon: LucideIcons.layoutDashboard,
        path: '/dashboard',
        permission: Perms.dashboardView,
      ),
    ],
  ),
  NavSection(
    label: 'Registrations',
    items: <NavItem>[
      NavItem(
        label: 'All registrations',
        icon: LucideIcons.clipboardList,
        path: '/registrations',
        permission: Perms.registrationsView,
      ),
      NavItem(
        label: 'Families',
        icon: LucideIcons.users,
        path: '/families',
        permission: Perms.registrationsView,
      ),
      NavItem(
        label: 'Drafts',
        icon: LucideIcons.filePen,
        path: '/drafts',
        permission: Perms.registrationsViewDrafts,
      ),
      NavItem(
        label: 'New registration',
        icon: LucideIcons.userPlus,
        path: '/registrations/new',
        permission: Perms.registrationsCreate,
      ),
    ],
  ),
  NavSection(
    items: <NavItem>[
      NavItem(
        label: 'Approvals',
        icon: LucideIcons.badgeCheck,
        path: '/approvals',
        permission: Perms.approvalsView,
        badge: NavBadge.approvals,
      ),
      NavItem(
        label: 'Onboardings',
        icon: LucideIcons.userCheck,
        path: '/onboardings',
        permission: Perms.onboardingView,
        badge: NavBadge.onboardings,
      ),
      NavItem(
        label: 'Reports',
        icon: LucideIcons.chartColumn,
        path: '/reports',
        permission: Perms.reportsView,
      ),
    ],
  ),
  NavSection(
    label: 'Master configuration',
    items: <NavItem>[
      NavItem(
        label: 'Locations',
        icon: LucideIcons.mapPin,
        path: '/masters/locations',
        permission: Perms.mastersView,
      ),
      NavItem(
        label: 'Member categories',
        icon: LucideIcons.tags,
        path: '/masters/categories',
        permission: Perms.mastersView,
      ),
      NavItem(
        label: 'ID format',
        icon: LucideIcons.hash,
        path: '/masters/id-format',
        permission: Perms.mastersView,
      ),
      NavItem(
        label: 'Registration fields',
        icon: LucideIcons.listChecks,
        path: '/masters/fields',
        permission: Perms.mastersView,
      ),
      NavItem(
        label: 'Workflow',
        icon: LucideIcons.workflow,
        path: '/masters/workflow',
        permission: Perms.mastersView,
      ),
    ],
  ),
  NavSection(
    label: 'Settings and CMS',
    items: <NavItem>[
      NavItem(
        label: 'Branding and documents',
        icon: LucideIcons.palette,
        path: '/cms/documents',
        permission: Perms.cmsView,
      ),
      NavItem(
        label: 'Pages',
        icon: LucideIcons.fileText,
        path: '/cms/pages',
        permission: Perms.cmsView,
      ),
      NavItem(
        label: 'Announcements',
        icon: LucideIcons.megaphone,
        path: '/cms/announcements',
        permission: Perms.cmsView,
      ),
      NavItem(
        label: 'Service categories',
        icon: LucideIcons.folderTree,
        path: '/cms/service-categories',
        permission: Perms.cmsView,
      ),
      NavItem(
        label: 'Services',
        icon: LucideIcons.handHelping,
        path: '/cms/services',
        permission: Perms.cmsView,
      ),
      NavItem(
        label: 'Policies',
        icon: LucideIcons.scale,
        path: '/cms/policies',
        permission: Perms.cmsView,
      ),
    ],
  ),
  NavSection(
    label: 'Notifications',
    items: <NavItem>[
      NavItem(
        label: 'Templates',
        icon: LucideIcons.mailOpen,
        path: '/notifications/templates',
        permission: Perms.notificationsView,
      ),
      NavItem(
        label: 'Outbox',
        icon: LucideIcons.send,
        path: '/notifications/outbox',
        permission: Perms.notificationsView,
      ),
      NavItem(
        label: 'Support requests',
        icon: LucideIcons.lifeBuoy,
        path: '/notifications/support',
        permission: Perms.notificationsView,
        badge: NavBadge.support,
      ),
    ],
  ),
  NavSection(
    label: 'Roles and permissions',
    items: <NavItem>[
      NavItem(
        label: 'Roles',
        icon: LucideIcons.shieldCheck,
        path: '/roles',
        permission: Perms.rolesView,
      ),
      NavItem(
        label: 'Administrators',
        icon: LucideIcons.userCog,
        path: '/administrators',
        permission: Perms.rolesView,
      ),
    ],
  ),
  NavSection(
    items: <NavItem>[
      NavItem(
        label: 'Audit logs',
        icon: LucideIcons.history,
        path: '/audit',
        permission: Perms.auditView,
      ),
    ],
  ),
];

/// Every entry, flattened.
Iterable<NavItem> get allNavItems =>
    navSections.expand((NavSection s) => s.items);

/// The sections and entries [admin] may see (empty sections are dropped).
List<NavSection> visibleNavFor(AdminUser admin) => <NavSection>[
  for (final NavSection s in navSections)
    if (s.items.any((NavItem i) => admin.can(i.permission)))
      NavSection(
        label: s.label,
        items: s.items.where((NavItem i) => admin.can(i.permission)).toList(),
      ),
];

/// Where [admin] lands after signing in: the first entry they may open, or
/// null when their role grants no screen at all.
String? homePathFor(AdminUser admin) {
  for (final NavItem i in allNavItems) {
    if (admin.can(i.permission)) return i.path;
  }
  return null;
}

/// The section that holds the entry with [path], or null.
NavSection? navSectionOf(String path) {
  for (final NavSection s in navSections) {
    if (s.items.any((NavItem i) => i.path == path)) return s;
  }
  return null;
}

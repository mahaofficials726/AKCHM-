// Mirror of backend/src/lib/permissions.ts. Keep the two in sync.

/// One entry of the permission catalogue.
class PermInfo {
  /// Creates a catalogue entry.
  const PermInfo(this.code, this.group, this.label);

  /// Permission code, e.g. `registrations.view`.
  final String code;

  /// Module the permission belongs to, e.g. "Registrations".
  final String group;

  /// What the permission allows.
  final String label;
}

/// Permission codes checked by the admin API.
abstract final class Perms {
  /// Dashboard: View dashboard.
  static const String dashboardView = 'dashboard.view';

  /// Registrations: View registrations.
  static const String registrationsView = 'registrations.view';

  /// Registrations: Register members on behalf of applicants.
  static const String registrationsCreate = 'registrations.create';

  /// Registrations: Edit registration details.
  static const String registrationsEdit = 'registrations.edit';

  /// Registrations: See full mobile numbers and emails.
  static const String registrationsViewContact = 'registrations.viewContact';

  /// Registrations: View unsubmitted drafts.
  static const String registrationsViewDrafts = 'registrations.viewDrafts';

  /// Approvals: View approval queues.
  static const String approvalsView = 'approvals.view';

  /// Approvals: Mark records as verified.
  static const String approvalsVerify = 'approvals.verify';

  /// Approvals: Approve registrations.
  static const String approvalsApprove = 'approvals.approve';

  /// Approvals: Reject registrations.
  static const String approvalsReject = 'approvals.reject';

  /// Approvals: Request corrections.
  static const String approvalsRequestCorrection = 'approvals.requestCorrection';

  /// Approvals: Add internal review notes.
  static const String approvalsNote = 'approvals.note';

  /// Approvals: Record identity verification outcome.
  static const String approvalsIdentity = 'approvals.identity';

  /// Onboardings: View onboarding.
  static const String onboardingView = 'onboarding.view';

  /// Onboardings: Update onboarding checklist and send welcome.
  static const String onboardingManage = 'onboarding.manage';

  /// Reports: View reports.
  static const String reportsView = 'reports.view';

  /// Reports: Export reports.
  static const String reportsExport = 'reports.export';

  /// Reports: Include contact details in exports.
  static const String reportsExportSensitive = 'reports.exportSensitive';

  /// Master Configuration: View master data.
  static const String mastersView = 'masters.view';

  /// Master Configuration: Create, edit and archive master data.
  static const String mastersManage = 'masters.manage';

  /// Master Configuration: Change identification format.
  static const String mastersIdConfig = 'masters.idConfig';

  /// Master Configuration: Change registration field settings.
  static const String mastersFields = 'masters.fields';

  /// Master Configuration: Change workflow and verification settings.
  static const String mastersWorkflow = 'masters.workflow';

  /// Settings & CMS: View content and settings.
  static const String cmsView = 'cms.view';

  /// Settings & CMS: Edit content drafts.
  static const String cmsEdit = 'cms.edit';

  /// Settings & CMS: Publish content.
  static const String cmsPublish = 'cms.publish';

  /// Settings & CMS: Change branding.
  static const String cmsBranding = 'cms.branding';

  /// Settings & CMS: Manage services.
  static const String cmsServices = 'cms.services';

  /// Settings & CMS: Edit legal policies.
  static const String cmsPolicies = 'cms.policies';

  /// Settings & CMS: Publish legal policies.
  static const String cmsPoliciesPublish = 'cms.policiesPublish';

  /// Notifications: View notifications, outbox and support.
  static const String notificationsView = 'notifications.view';

  /// Notifications: Edit notification templates.
  static const String notificationsTemplates = 'notifications.templates';

  /// Notifications: Send announcements.
  static const String notificationsSend = 'notifications.send';

  /// Notifications: Respond to support requests.
  static const String notificationsSupport = 'notifications.support';

  /// Roles & Permissions: View roles and administrators.
  static const String rolesView = 'roles.view';

  /// Roles & Permissions: Manage roles, permissions and administrators.
  static const String rolesManage = 'roles.manage';

  /// Audit Logs: View audit logs.
  static const String auditView = 'audit.view';

  /// The full catalogue, in backend order (grouped by module).
  static const List<PermInfo> catalogue = <PermInfo>[
    PermInfo(dashboardView, 'Dashboard', 'View dashboard'),
    PermInfo(registrationsView, 'Registrations', 'View registrations'),
    PermInfo(registrationsCreate, 'Registrations', 'Register members on behalf of applicants'),
    PermInfo(registrationsEdit, 'Registrations', 'Edit registration details'),
    PermInfo(registrationsViewContact, 'Registrations', 'See full mobile numbers and emails'),
    PermInfo(registrationsViewDrafts, 'Registrations', 'View unsubmitted drafts'),
    PermInfo(approvalsView, 'Approvals', 'View approval queues'),
    PermInfo(approvalsVerify, 'Approvals', 'Mark records as verified'),
    PermInfo(approvalsApprove, 'Approvals', 'Approve registrations'),
    PermInfo(approvalsReject, 'Approvals', 'Reject registrations'),
    PermInfo(approvalsRequestCorrection, 'Approvals', 'Request corrections'),
    PermInfo(approvalsNote, 'Approvals', 'Add internal review notes'),
    PermInfo(approvalsIdentity, 'Approvals', 'Record identity verification outcome'),
    PermInfo(onboardingView, 'Onboardings', 'View onboarding'),
    PermInfo(onboardingManage, 'Onboardings', 'Update onboarding checklist and send welcome'),
    PermInfo(reportsView, 'Reports', 'View reports'),
    PermInfo(reportsExport, 'Reports', 'Export reports'),
    PermInfo(reportsExportSensitive, 'Reports', 'Include contact details in exports'),
    PermInfo(mastersView, 'Master Configuration', 'View master data'),
    PermInfo(mastersManage, 'Master Configuration', 'Create, edit and archive master data'),
    PermInfo(mastersIdConfig, 'Master Configuration', 'Change identification format'),
    PermInfo(mastersFields, 'Master Configuration', 'Change registration field settings'),
    PermInfo(mastersWorkflow, 'Master Configuration', 'Change workflow and verification settings'),
    PermInfo(cmsView, 'Settings & CMS', 'View content and settings'),
    PermInfo(cmsEdit, 'Settings & CMS', 'Edit content drafts'),
    PermInfo(cmsPublish, 'Settings & CMS', 'Publish content'),
    PermInfo(cmsBranding, 'Settings & CMS', 'Change branding'),
    PermInfo(cmsServices, 'Settings & CMS', 'Manage services'),
    PermInfo(cmsPolicies, 'Settings & CMS', 'Edit legal policies'),
    PermInfo(cmsPoliciesPublish, 'Settings & CMS', 'Publish legal policies'),
    PermInfo(notificationsView, 'Notifications', 'View notifications, outbox and support'),
    PermInfo(notificationsTemplates, 'Notifications', 'Edit notification templates'),
    PermInfo(notificationsSend, 'Notifications', 'Send announcements'),
    PermInfo(notificationsSupport, 'Notifications', 'Respond to support requests'),
    PermInfo(rolesView, 'Roles & Permissions', 'View roles and administrators'),
    PermInfo(rolesManage, 'Roles & Permissions', 'Manage roles, permissions and administrators'),
    PermInfo(auditView, 'Audit Logs', 'View audit logs'),
  ];

  /// Every permission code.
  static final List<String> all =
      catalogue.map((PermInfo p) => p.code).toList(growable: false);

  /// Catalogue entry for [code], or null when unknown.
  static PermInfo? info(String code) {
    for (final PermInfo p in catalogue) {
      if (p.code == code) return p;
    }
    return null;
  }

  /// Catalogue grouped by module, preserving order.
  static Map<String, List<PermInfo>> get byGroup {
    final Map<String, List<PermInfo>> out = <String, List<PermInfo>>{};
    for (final PermInfo p in catalogue) {
      out.putIfAbsent(p.group, () => <PermInfo>[]).add(p);
    }
    return out;
  }
}

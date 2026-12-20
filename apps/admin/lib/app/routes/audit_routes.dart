import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/audit/audit_detail_page.dart';
import '../../features/audit/audit_list_page.dart';
import 'app_route.dart';

/// Routes of the audit module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> auditRoutes = <AppRoute>[
  AppRoute(
    path: '/audit',
    title: 'Audit logs',
    permission: Perms.auditView,
    builder: (GoRouterState s) => const AuditListPage(),
  ),
  AppRoute(
    path: '/audit/:id',
    title: 'Audit entry',
    permission: Perms.auditView,
    parent: '/audit',
    builder: (GoRouterState s) => AuditDetailPage(id: s.pathParameters['id']!),
  ),
];

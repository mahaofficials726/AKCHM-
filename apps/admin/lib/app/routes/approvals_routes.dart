import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/approvals/approval_detail_page.dart';
import '../../features/approvals/approvals_list_page.dart';
import 'app_route.dart';

/// Routes of the approvals module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> approvalsRoutes = <AppRoute>[
  AppRoute(
    path: '/approvals',
    title: 'Approvals',
    permission: Perms.approvalsView,
    builder: (GoRouterState s) =>
        ApprovalsListPage(queue: s.uri.queryParameters['queue']),
  ),
  AppRoute(
    path: '/approvals/:id',
    title: 'Review registration',
    permission: Perms.approvalsView,
    parent: '/approvals',
    builder: (GoRouterState s) =>
        ApprovalDetailPage(id: s.pathParameters['id']!),
  ),
];

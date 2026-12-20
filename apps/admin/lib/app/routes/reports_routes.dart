import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/reports/report_view_page.dart';
import '../../features/reports/reports_page.dart';
import 'app_route.dart';

/// Routes of the reports module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> reportsRoutes = <AppRoute>[
  AppRoute(
    path: '/reports',
    title: 'Reports',
    permission: Perms.reportsView,
    builder: (GoRouterState s) => const ReportsPage(),
  ),
  AppRoute(
    path: '/reports/:type',
    title: 'Report',
    permission: Perms.reportsView,
    parent: '/reports',
    builder: (GoRouterState s) =>
        ReportViewPage(type: s.pathParameters['type']!),
  ),
];

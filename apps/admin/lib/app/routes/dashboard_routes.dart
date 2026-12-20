import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/dashboard/dashboard_page.dart';
import 'app_route.dart';

/// Routes of the dashboard module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> dashboardRoutes = <AppRoute>[
  AppRoute(
    path: '/dashboard',
    title: 'Dashboard',
    permission: Perms.dashboardView,
    builder: (GoRouterState s) => const DashboardPage(),
  ),
];

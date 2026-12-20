import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/outbox_page.dart';
import '../../features/notifications/support_requests_page.dart';
import '../../features/notifications/templates_page.dart';
import 'app_route.dart';

/// Routes of the notifications module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> notificationsRoutes = <AppRoute>[
  AppRoute(
    path: '/notifications/templates',
    title: 'Templates',
    permission: Perms.notificationsView,
    builder: (GoRouterState s) => const NotificationTemplatesPage(),
  ),
  AppRoute(
    path: '/notifications/outbox',
    title: 'Outbox',
    permission: Perms.notificationsView,
    builder: (GoRouterState s) => const OutboxPage(),
  ),
  AppRoute(
    path: '/notifications/support',
    title: 'Support requests',
    permission: Perms.notificationsView,
    builder: (GoRouterState s) => const SupportRequestsPage(),
  ),
];

import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/search/search_page.dart';
import 'app_route.dart';

/// Routes of the search module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> searchRoutes = <AppRoute>[
  AppRoute(
    path: '/search',
    title: 'Search results',
    permission: Perms.registrationsView,
    builder: (GoRouterState s) => SearchPage(query: s.uri.queryParameters['q']),
  ),
];

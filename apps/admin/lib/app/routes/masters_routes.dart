import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/masters/categories_page.dart';
import '../../features/masters/category_options_page.dart';
import '../../features/masters/id_format_page.dart';
import '../../features/masters/locations_page.dart';
import '../../features/masters/registration_fields_page.dart';
import '../../features/masters/workflow_page.dart';
import 'app_route.dart';

/// Routes of the masters module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> mastersRoutes = <AppRoute>[
  AppRoute(
    path: '/masters/locations',
    title: 'Locations',
    permission: Perms.mastersView,
    builder: (GoRouterState s) => const LocationsPage(),
  ),
  AppRoute(
    path: '/masters/categories',
    title: 'Member categories',
    permission: Perms.mastersView,
    builder: (GoRouterState s) => const CategoriesPage(),
  ),
  AppRoute(
    path: '/masters/categories/:key',
    title: 'Category options',
    permission: Perms.mastersView,
    parent: '/masters/categories',
    builder: (GoRouterState s) =>
        CategoryOptionsPage(categoryKey: s.pathParameters['key']!),
  ),
  AppRoute(
    path: '/masters/id-format',
    title: 'ID format',
    permission: Perms.mastersView,
    builder: (GoRouterState s) => const IdFormatPage(),
  ),
  AppRoute(
    path: '/masters/fields',
    title: 'Registration fields',
    permission: Perms.mastersView,
    builder: (GoRouterState s) => const RegistrationFieldsPage(),
  ),
  AppRoute(
    path: '/masters/workflow',
    title: 'Workflow',
    permission: Perms.mastersView,
    builder: (GoRouterState s) => const WorkflowPage(),
  ),
];

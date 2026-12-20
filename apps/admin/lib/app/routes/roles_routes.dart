import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/roles/administrators_page.dart';
import '../../features/roles/role_edit_page.dart';
import '../../features/roles/roles_list_page.dart';
import 'app_route.dart';

/// Routes of the roles module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> rolesRoutes = <AppRoute>[
  AppRoute(
    path: '/roles',
    title: 'Roles',
    permission: Perms.rolesView,
    builder: (GoRouterState s) => const RolesListPage(),
  ),
  AppRoute(
    path: '/roles/new',
    title: 'New role',
    permission: Perms.rolesManage,
    parent: '/roles',
    builder: (GoRouterState s) => const RoleEditPage(),
  ),
  AppRoute(
    path: '/roles/:id',
    title: 'Role',
    permission: Perms.rolesView,
    parent: '/roles',
    builder: (GoRouterState s) => RoleEditPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/administrators',
    title: 'Administrators',
    permission: Perms.rolesView,
    builder: (GoRouterState s) => const AdministratorsPage(),
  ),
];

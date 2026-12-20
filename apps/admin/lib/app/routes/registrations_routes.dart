import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/registrations/drafts_list_page.dart';
import '../../features/registrations/families_list_page.dart';
import '../../features/registrations/family_detail_page.dart';
import '../../features/registrations/member_detail_page.dart';
import '../../features/registrations/registration_create_page.dart';
import '../../features/registrations/registration_detail_page.dart';
import '../../features/registrations/registration_edit_page.dart';
import '../../features/registrations/registrations_list_page.dart';
import 'app_route.dart';

/// Routes of the registrations module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> registrationsRoutes = <AppRoute>[
  AppRoute(
    path: '/registrations',
    title: 'All registrations',
    permission: Perms.registrationsView,
    builder: (GoRouterState s) => const RegistrationsListPage(),
  ),
  AppRoute(
    path: '/registrations/new',
    title: 'New registration',
    permission: Perms.registrationsCreate,
    parent: '/registrations',
    builder: (GoRouterState s) => const RegistrationCreatePage(),
  ),
  AppRoute(
    path: '/registrations/:id',
    title: 'Registration details',
    permission: Perms.registrationsView,
    parent: '/registrations',
    builder: (GoRouterState s) =>
        RegistrationDetailPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/registrations/:id/edit',
    title: 'Edit registration',
    permission: Perms.registrationsEdit,
    parent: '/registrations/:id',
    builder: (GoRouterState s) =>
        RegistrationEditPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/families',
    title: 'Families',
    permission: Perms.registrationsView,
    builder: (GoRouterState s) => const FamiliesListPage(),
  ),
  AppRoute(
    path: '/families/:code',
    title: 'Family details',
    permission: Perms.registrationsView,
    parent: '/families',
    builder: (GoRouterState s) =>
        FamilyDetailPage(code: s.pathParameters['code']!),
  ),
  AppRoute(
    path: '/members/:code',
    title: 'Member details',
    permission: Perms.registrationsView,
    parent: '/families',
    builder: (GoRouterState s) =>
        MemberDetailPage(code: s.pathParameters['code']!),
  ),
  AppRoute(
    path: '/drafts',
    title: 'Drafts',
    permission: Perms.registrationsViewDrafts,
    builder: (GoRouterState s) => const DraftsListPage(),
  ),
];

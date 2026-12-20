import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/cms/announcements_page.dart';
import '../../features/cms/document_edit_page.dart';
import '../../features/cms/documents_page.dart';
import '../../features/cms/page_edit_page.dart';
import '../../features/cms/pages_list_page.dart';
import '../../features/cms/policies_list_page.dart';
import '../../features/cms/policy_acknowledgements_page.dart';
import '../../features/cms/policy_detail_page.dart';
import '../../features/cms/service_categories_page.dart';
import '../../features/cms/service_edit_page.dart';
import '../../features/cms/services_list_page.dart';
import 'app_route.dart';

/// Routes of the cms module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> cmsRoutes = <AppRoute>[
  AppRoute(
    path: '/cms/documents',
    title: 'Branding and documents',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const DocumentsPage(),
  ),
  AppRoute(
    path: '/cms/documents/:key',
    title: 'Edit document',
    permission: Perms.cmsView,
    parent: '/cms/documents',
    builder: (GoRouterState s) =>
        DocumentEditPage(docKey: s.pathParameters['key']!),
  ),
  AppRoute(
    path: '/cms/pages',
    title: 'Pages',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const PagesListPage(),
  ),
  AppRoute(
    path: '/cms/pages/new',
    title: 'New page',
    permission: Perms.cmsEdit,
    parent: '/cms/pages',
    builder: (GoRouterState s) => const PageEditPage(),
  ),
  AppRoute(
    path: '/cms/pages/:id',
    title: 'Edit page',
    permission: Perms.cmsView,
    parent: '/cms/pages',
    builder: (GoRouterState s) => PageEditPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/cms/announcements',
    title: 'Announcements',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const AnnouncementsPage(),
  ),
  AppRoute(
    path: '/cms/service-categories',
    title: 'Service categories',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const ServiceCategoriesPage(),
  ),
  AppRoute(
    path: '/cms/services',
    title: 'Services',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const ServicesListPage(),
  ),
  AppRoute(
    path: '/cms/services/new',
    title: 'New service',
    permission: Perms.cmsServices,
    parent: '/cms/services',
    builder: (GoRouterState s) => const ServiceEditPage(),
  ),
  AppRoute(
    path: '/cms/services/:id',
    title: 'Edit service',
    permission: Perms.cmsView,
    parent: '/cms/services',
    builder: (GoRouterState s) => ServiceEditPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/cms/policies',
    title: 'Policies',
    permission: Perms.cmsView,
    builder: (GoRouterState s) => const PoliciesListPage(),
  ),
  AppRoute(
    path: '/cms/policies/new',
    title: 'New policy',
    permission: Perms.cmsPolicies,
    parent: '/cms/policies',
    builder: (GoRouterState s) => const PolicyDetailPage(),
  ),
  AppRoute(
    path: '/cms/policies/:id',
    title: 'Policy',
    permission: Perms.cmsView,
    parent: '/cms/policies',
    builder: (GoRouterState s) => PolicyDetailPage(id: s.pathParameters['id']!),
  ),
  AppRoute(
    path: '/cms/policies/:id/acknowledgements',
    title: 'Acknowledgements',
    permission: Perms.cmsView,
    parent: '/cms/policies/:id',
    builder: (GoRouterState s) =>
        PolicyAcknowledgementsPage(id: s.pathParameters['id']!),
  ),
];

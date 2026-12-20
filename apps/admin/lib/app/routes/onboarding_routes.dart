import 'package:dmst_core/dmst_core.dart';
import 'package:go_router/go_router.dart';

import '../../features/onboarding/onboarding_detail_page.dart';
import '../../features/onboarding/onboarding_family_page.dart';
import '../../features/onboarding/onboardings_list_page.dart';
import 'app_route.dart';

/// Routes of the onboarding module. Order matters: fixed paths (`/x/new`)
/// come before parameter paths (`/x/:id`).
final List<AppRoute> onboardingRoutes = <AppRoute>[
  AppRoute(
    path: '/onboardings',
    title: 'Onboardings',
    permission: Perms.onboardingView,
    builder: (GoRouterState s) => const OnboardingsListPage(),
  ),
  AppRoute(
    path: '/onboardings/families/:code',
    title: 'Family onboarding',
    permission: Perms.onboardingView,
    parent: '/onboardings',
    builder: (GoRouterState s) =>
        OnboardingFamilyPage(code: s.pathParameters['code']!),
  ),
  AppRoute(
    path: '/onboardings/:memberId',
    title: 'Member onboarding',
    permission: Perms.onboardingView,
    parent: '/onboardings',
    builder: (GoRouterState s) =>
        OnboardingDetailPage(memberId: s.pathParameters['memberId']!),
  ),
];

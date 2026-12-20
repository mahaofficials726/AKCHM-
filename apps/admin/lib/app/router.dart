import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_page.dart';
import '../shared/auth/auth_controller.dart';
import 'navigation.dart';
import 'pages/forbidden_page.dart';
import 'pages/not_found_page.dart';
import 'routes/app_route.dart';
import 'routes/approvals_routes.dart';
import 'routes/audit_routes.dart';
import 'routes/cms_routes.dart';
import 'routes/dashboard_routes.dart';
import 'routes/example_routes.dart';
import 'routes/masters_routes.dart';
import 'routes/notifications_routes.dart';
import 'routes/onboarding_routes.dart';
import 'routes/registrations_routes.dart';
import 'routes/reports_routes.dart';
import 'routes/roles_routes.dart';
import 'routes/search_routes.dart';
import 'shell/admin_shell.dart';

/// Every screen inside the shell. Each module owns its own list in
/// `lib/app/routes/<module>_routes.dart`; nothing else needs editing to add
/// a route to an existing module.
final List<AppRoute> appRoutes = <AppRoute>[
  ...dashboardRoutes,
  ...searchRoutes,
  ...registrationsRoutes,
  ...approvalsRoutes,
  ...onboardingRoutes,
  ...reportsRoutes,
  ...mastersRoutes,
  ...cmsRoutes,
  ...notificationsRoutes,
  ...rolesRoutes,
  ...auditRoutes,
  ...exampleRoutes,
];

/// Sign-in screen path.
const String loginPath = '/login';

/// The route whose pattern matches [location] (a path without query), with
/// its parameters; null for unknown paths.
({AppRoute route, Map<String, String> params})? matchAppRoute(String location) {
  for (final AppRoute r in appRoutes) {
    final Map<String, String>? params = r.match(location);
    if (params != null) return (route: r, params: params);
  }
  return null;
}

/// The route with exactly this pattern.
AppRoute? appRouteByPath(String pattern) {
  for (final AppRoute r in appRoutes) {
    if (r.path == pattern) return r;
  }
  return null;
}

/// Only same-site paths are accepted as a post-sign-in destination.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  if (from == '/' || from.startsWith(loginPath)) return null;
  return from;
}

/// Decides where a navigation should really go, given the session.
///
/// * Signed out: everything goes to `/login?from=<intended location>`.
/// * Signed in: `/login` goes to the intended location, `/` to the first
///   screen the administrator may open.
/// * While the session is being restored nothing is redirected; the app
///   shows the splash on top and re-evaluates once the state is known.
String? authRedirect(AuthState auth, Uri uri) {
  final bool atLogin = uri.path == loginPath;
  switch (auth) {
    case AuthRestoring():
    case AuthRestoreFailed():
      return null;
    case AuthSignedOut():
      if (atLogin) return null;
      if (uri.path == '/') return loginPath;
      return Uri(
        path: loginPath,
        queryParameters: <String, String>{'from': uri.toString()},
      ).toString();
    case AuthSignedIn(:final AdminUser admin):
      // Resolve the final destination here rather than bouncing through `/`.
      if (atLogin) {
        return _safeFrom(uri.queryParameters['from']) ??
            homePathFor(admin) ??
            '/';
      }
      if (uri.path == '/') return homePathFor(admin);
      return null;
  }
}

/// The application router.
final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(
    authControllerProvider,
    (AuthState? _, AuthState _) => refresh.value++,
  );
  ref.onDispose(refresh.dispose);

  Page<void> page(GoRouterState state, Widget child) => NoTransitionPage<void>(
    key: state.pageKey,
    name: state.uri.path,
    child: child,
  );

  final GoRouter router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) =>
        authRedirect(ref.read(authControllerProvider), state.uri),
    routes: <RouteBase>[
      GoRoute(
        path: loginPath,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            page(state, const LoginPage()),
      ),
      ShellRoute(
        pageBuilder:
            (BuildContext context, GoRouterState state, Widget child) => page(
              state,
              AdminShell(
                location: state.uri.path,
                searchQuery: state.uri.path == '/search'
                    ? (state.uri.queryParameters['q'] ?? '')
                    : '',
                child: child,
              ),
            ),
        routes: <RouteBase>[
          // `/` redirects to the first permitted screen; this only shows
          // when the role grants none.
          GoRoute(
            path: '/',
            pageBuilder: (BuildContext context, GoRouterState state) =>
                page(state, const ForbiddenPage(noAccessAtAll: true)),
          ),
          for (final AppRoute r in appRoutes)
            GoRoute(
              path: r.path,
              pageBuilder: (BuildContext context, GoRouterState state) => page(
                state,
                Title(
                  title: '${r.title} | DMST Admin',
                  color: const Color(0xFF101B3A),
                  child: PermissionGate(
                    permission: r.permission,
                    child: r.builder(state),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
    errorPageBuilder: (BuildContext context, GoRouterState state) => page(
      state,
      ref.read(authControllerProvider) is AuthSignedIn
          ? AdminShell(location: state.uri.path, child: const NotFoundPage())
          : const Scaffold(body: NotFoundPage()),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

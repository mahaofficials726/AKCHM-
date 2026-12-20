import 'package:dmst_admin/app/navigation.dart';
import 'package:dmst_admin/app/router.dart';
import 'package:dmst_admin/app/routes/app_route.dart';
import 'package:dmst_admin/app/shell/breadcrumbs.dart';
import 'package:dmst_admin/shared/auth/auth_controller.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

AdminUser _admin(List<String> perms, {bool superAdmin = false}) => AdminUser(
  id: '1',
  name: 'Test Officer',
  email: 't@x.in',
  isSuperAdmin: superAdmin,
  role: 'Role',
  permissions: perms.toSet(),
);

void main() {
  group('navigation registry', () {
    test('every entry points at a route with the same permission', () {
      for (final NavItem item in allNavItems) {
        final AppRoute? route = appRouteByPath(item.path);
        expect(route, isNotNull, reason: 'No route for nav item ${item.path}');
        expect(route!.permission, item.permission, reason: item.path);
      }
    });

    test('paths and permissions are valid', () {
      final List<String> paths = allNavItems
          .map((NavItem i) => i.path)
          .toList();
      expect(paths.toSet().length, paths.length, reason: 'duplicate nav paths');
      for (final NavItem i in allNavItems) {
        expect(Perms.all, contains(i.permission), reason: i.path);
      }
    });

    test('is filtered by permission', () {
      final List<NavSection> officer = visibleNavFor(
        _admin(<String>[
          Perms.dashboardView,
          Perms.registrationsView,
          Perms.approvalsView,
        ]),
      );
      final List<String> labels = officer
          .expand((NavSection s) => s.items)
          .map((NavItem i) => i.label)
          .toList();
      expect(labels, <String>[
        'Dashboard',
        'All registrations',
        'Families',
        'Approvals',
      ]);
      expect(
        visibleNavFor(
          _admin(<String>[], superAdmin: true),
        ).expand((NavSection s) => s.items).length,
        allNavItems.length,
      );
      expect(visibleNavFor(_admin(<String>[])), isEmpty);
    });

    test('home path is the first permitted entry', () {
      expect(homePathFor(_admin(<String>[Perms.dashboardView])), '/dashboard');
      expect(homePathFor(_admin(<String>[Perms.reportsView])), '/reports');
      expect(homePathFor(_admin(<String>[])), isNull);
    });
  });

  group('route table', () {
    test('patterns are unique, parents exist, permissions are known', () {
      final List<String> patterns = appRoutes
          .map((AppRoute r) => r.path)
          .toList();
      expect(patterns.toSet().length, patterns.length);
      for (final AppRoute r in appRoutes) {
        if (r.parent != null) {
          expect(
            appRouteByPath(r.parent!),
            isNotNull,
            reason: 'parent of ${r.path}',
          );
        }
        if (r.permission != null) {
          expect(Perms.all, contains(r.permission), reason: r.path);
        }
      }
    });

    test('fixed paths win over parameter paths', () {
      expect(
        matchAppRoute('/registrations/new')!.route.title,
        'New registration',
      );
      expect(
        matchAppRoute('/registrations/abc')!.route.path,
        '/registrations/:id',
      );
      expect(matchAppRoute('/registrations/abc')!.params, <String, String>{
        'id': 'abc',
      });
      expect(
        matchAppRoute('/registrations/abc/edit')!.route.path,
        '/registrations/:id/edit',
      );
      expect(matchAppRoute('/cms/pages/new')!.route.title, 'New page');
      expect(matchAppRoute('/roles/new')!.route.permission, Perms.rolesManage);
      expect(
        matchAppRoute('/onboardings/families/F-1')!.route.path,
        '/onboardings/families/:code',
      );
      expect(
        matchAppRoute('/onboardings/m1')!.route.path,
        '/onboardings/:memberId',
      );
      expect(matchAppRoute('/nope'), isNull);
      expect(matchAppRoute('/registrations/a/b/c'), isNull);
    });

    test('locationFor fills parameters', () {
      final AppRoute r = appRouteByPath('/registrations/:id')!;
      expect(
        r.locationFor(<String, String>{'id': 'a b'}),
        '/registrations/a%20b',
      );
      expect(r.locationFor(<String, String>{}), isNull);
    });
  });

  group('breadcrumbs', () {
    test('section, parents and current screen', () {
      final List<Crumb> t = breadcrumbsFor('/registrations/r1/edit');
      expect(t.map((Crumb c) => c.label).toList(), <String>[
        'Registrations',
        'All registrations',
        'Registration details',
        'Edit registration',
      ]);
      expect(t.map((Crumb c) => c.path).toList(), <String?>[
        null,
        '/registrations',
        '/registrations/r1',
        null,
      ]);
    });

    test('stand-alone screens have a single crumb; unknown has none', () {
      expect(
        breadcrumbsFor('/dashboard').map((Crumb c) => c.label).toList(),
        <String>['Dashboard'],
      );
      expect(
        breadcrumbsFor('/approvals/x').map((Crumb c) => c.label).toList(),
        <String>['Approvals', 'Review registration'],
      );
      expect(breadcrumbsFor('/unknown'), isEmpty);
    });

    test('active sidebar entry follows the parent chain', () {
      expect(activeNavPathFor('/registrations'), '/registrations');
      expect(activeNavPathFor('/registrations/new'), '/registrations/new');
      expect(activeNavPathFor('/registrations/r1/edit'), '/registrations');
      expect(activeNavPathFor('/members/M-1'), '/families');
      expect(
        activeNavPathFor('/cms/policies/p1/acknowledgements'),
        '/cms/policies',
      );
      expect(activeNavPathFor('/search'), isNull);
    });
  });

  group('authRedirect', () {
    final AuthState signedIn = AuthSignedIn(
      _admin(<String>[Perms.reportsView]),
    );

    test('signed out goes to login and keeps the intended location', () {
      expect(
        authRedirect(
          const AuthSignedOut(),
          Uri.parse('/registrations/5?tab=history'),
        ),
        '/login?from=%2Fregistrations%2F5%3Ftab%3Dhistory',
      );
      expect(authRedirect(const AuthSignedOut(), Uri.parse('/')), '/login');
      expect(authRedirect(const AuthSignedOut(), Uri.parse('/login')), isNull);
    });

    test('signed in leaves login for the intended location', () {
      expect(
        authRedirect(
          signedIn,
          Uri.parse('/login?from=%2Fregistrations%2F5%3Ftab%3Dhistory'),
        ),
        '/registrations/5?tab=history',
      );
      expect(authRedirect(signedIn, Uri.parse('/login')), '/reports');
      expect(
        authRedirect(AuthSignedIn(_admin(<String>[])), Uri.parse('/login')),
        '/',
      );
      expect(
        authRedirect(
          signedIn,
          Uri.parse('/login?from=https%3A%2F%2Fevil.test'),
        ),
        '/reports',
      );
      expect(
        authRedirect(signedIn, Uri.parse('/login?from=%2F%2Fevil.test')),
        '/reports',
      );
    });

    test('root goes to the first permitted screen', () {
      expect(authRedirect(signedIn, Uri.parse('/')), '/reports');
      expect(
        authRedirect(AuthSignedIn(_admin(<String>[])), Uri.parse('/')),
        isNull,
      );
      expect(authRedirect(signedIn, Uri.parse('/audit')), isNull);
    });

    test('nothing moves while the session is being restored', () {
      expect(
        authRedirect(const AuthRestoring(), Uri.parse('/registrations/5')),
        isNull,
      );
      expect(
        authRedirect(
          const AuthRestoreFailed(ApiException.network()),
          Uri.parse('/x'),
        ),
        isNull,
      );
    });
  });
}

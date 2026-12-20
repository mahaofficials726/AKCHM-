import 'package:dmst_admin/features/roles/permission_matrix.dart';
import 'package:dmst_admin/features/roles/role_edit_page.dart';
import 'package:dmst_admin/features/roles/roles_repository.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'masters_roles_test_support.dart';

Finder _perm(String code) => find.byKey(ValueKey<String>('perm-$code'));
Finder _group(String name) => find.byKey(ValueKey<String>('group-$name'));

/// Pumps the matrix alone, holding the selection the way a form would.
Future<Set<String> Function()> _pumpMatrix(
  WidgetTester tester, {
  Set<String> initial = const <String>{},
  bool readOnly = false,
}) async {
  useDesktopSurface(tester, const Size(1280, 2400));
  Set<String> selected = initial;
  await tester.pumpWidget(
    MaterialApp(
      theme: DmstTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) =>
                PermissionMatrix(
                  selected: selected,
                  onChanged: readOnly
                      ? null
                      : (Set<String> next) => setState(() => selected = next),
                ),
          ),
        ),
      ),
    ),
  );
  return () => selected;
}

Map<String, dynamic> _role({
  String id = 'r1',
  String key = 'FIELD_VOLUNTEER',
  String name = 'Field Volunteer',
  bool isSystem = false,
  List<String> permissions = const <String>[Perms.dashboardView],
  int adminCount = 0,
}) => <String, dynamic>{
  'id': id,
  'key': key,
  'name': name,
  'description': 'Registers families at field camps.',
  'isSystem': isSystem,
  'createdAt': '2026-12-12T03:42:35.089Z',
  'updatedAt': '2026-12-12T03:42:42.897Z',
  'permissions': permissions,
  'adminCount': adminCount,
};

/// Pumps the role page inside a router, as `/roles/new` or `/roles/:id`.
Future<FakeBackend> _pumpRole(
  WidgetTester tester, {
  String? id,
  List<Map<String, dynamic>> roles = const <Map<String, dynamic>>[],
  List<String> permissions = const <String>[Perms.rolesView, Perms.rolesManage],
  Object? Function(FakeCall call)? onWrite,
}) async {
  useDesktopSurface(tester, const Size(1280, 2600));
  final FakeBackend backend = FakeBackend((FakeCall call) {
    if (call.method == 'GET' && call.path == '/admin/roles') {
      return <String, dynamic>{'items': roles};
    }
    if (call.path.startsWith('/admin/roles')) {
      return onWrite?.call(call) ?? <String, dynamic>{'ok': true};
    }
    return null;
  });
  final GoRouter router = GoRouter(
    initialLocation: id == null ? '/roles/new' : '/roles/$id',
    routes: <RouteBase>[
      GoRoute(
        path: '/roles',
        builder: (_, _) => const Scaffold(body: Text('Roles list')),
      ),
      GoRoute(
        path: '/roles/new',
        builder: (_, _) => const Scaffold(body: RoleEditPage()),
      ),
      GoRoute(
        path: '/roles/:id',
        builder: (_, GoRouterState s) =>
            Scaffold(body: RoleEditPage(id: s.pathParameters['id'])),
      ),
      GoRoute(
        path: '/administrators',
        builder: (_, _) => const Scaffold(body: Text('Administrators list')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: testOverrides(backend, testAdmin(permissions)),
      child: MaterialApp.router(theme: DmstTheme.light(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return backend;
}

void main() {
  group('PermissionMatrix', () {
    testWidgets('lists every permission under its module', (
      WidgetTester tester,
    ) async {
      await _pumpMatrix(tester);
      for (final String group in Perms.byGroup.keys) {
        expect(find.text(group), findsOneWidget);
        expect(_group(group), findsOneWidget);
      }
      for (final PermInfo p in Perms.catalogue) {
        expect(_perm(p.code), findsOneWidget);
      }
      expect(find.text('0 of 3'), findsOneWidget); // Reports
    });

    testWidgets('ticking one permission changes only that one', (
      WidgetTester tester,
    ) async {
      final Set<String> Function() selected = await _pumpMatrix(tester);
      await tester.tap(_perm(Perms.reportsView));
      await tester.pumpAndSettle();
      expect(selected(), <String>{Perms.reportsView});
      expect(find.text('1 of 3'), findsOneWidget);
      // Some but not all: the group box is in its mixed state.
      expect(tester.widget<Checkbox>(_group('Reports')).value, isNull);

      await tester.tap(_perm(Perms.reportsView));
      await tester.pumpAndSettle();
      expect(selected(), isEmpty);
    });

    testWidgets('the group box selects all, then clears all', (
      WidgetTester tester,
    ) async {
      final Set<String> Function() selected = await _pumpMatrix(
        tester,
        initial: <String>{Perms.dashboardView, Perms.approvalsNote},
      );
      final Set<String> approvals = <String>{
        for (final PermInfo p in Perms.byGroup['Approvals']!) p.code,
      };

      // From "some" a click selects the whole group.
      await tester.tap(_group('Approvals'));
      await tester.pumpAndSettle();
      expect(selected(), <String>{Perms.dashboardView, ...approvals});
      expect(tester.widget<Checkbox>(_group('Approvals')).value, isTrue);

      // From "all" it clears the group and leaves other groups alone.
      await tester.tap(_group('Approvals'));
      await tester.pumpAndSettle();
      expect(selected(), <String>{Perms.dashboardView});
      expect(tester.widget<Checkbox>(_group('Approvals')).value, isFalse);
    });

    testWidgets('warns when a module has permissions but not its view one', (
      WidgetTester tester,
    ) async {
      await _pumpMatrix(tester, initial: <String>{Perms.reportsExport});
      expect(
        find.textContaining('the Reports screens do not open'),
        findsOneWidget,
      );
      await tester.tap(_perm(Perms.reportsView));
      await tester.pumpAndSettle();
      expect(find.textContaining('screens do not open'), findsNothing);
    });

    testWidgets('read-only: nothing can be toggled', (
      WidgetTester tester,
    ) async {
      final Set<String> Function() selected = await _pumpMatrix(
        tester,
        initial: <String>{Perms.auditView},
        readOnly: true,
      );
      expect(tester.widget<Checkbox>(_group('Reports')).onChanged, isNull);
      expect(
        tester.widget<DmstCheckbox>(_perm(Perms.reportsView)).onChanged,
        isNull,
      );
      await tester.tap(_perm(Perms.reportsView), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(selected(), <String>{Perms.auditView});
    });
  });

  group('RoleEditPage', () {
    testWidgets('new role: validates, then posts the chosen permissions', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = await _pumpRole(tester);
      expect(find.text('New role'), findsOneWidget);
      expect(find.text('0 of ${Perms.catalogue.length} selected'), findsOne);

      await tester.tap(find.widgetWithText(DmstButton, 'Create role'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a role name of at least 2 characters.'),
        findsOneWidget,
      );
      expect(backend.callsTo('POST', '/admin/roles'), isEmpty);

      await tester.enterText(find.byType(TextField).at(0), 'Camp Helper');
      await tester.tap(_group('Reports'));
      await tester.pumpAndSettle();
      await tester.tap(_perm(Perms.dashboardView));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(DmstButton, 'Create role'));
      await tester.pumpAndSettle();

      expect(
        backend.callsTo('POST', '/admin/roles').single.body,
        <String, dynamic>{
          'key': 'CAMP_HELPER', // suggested from the name
          'name': 'Camp Helper',
          'description': null,
          'permissions': <String>[
            Perms.dashboardView,
            Perms.reportsView,
            Perms.reportsExport,
            Perms.reportsExportSensitive,
          ],
        },
      );
      expect(find.text('Roles list'), findsOneWidget);
    });

    testWidgets('existing role: save sends the replaced permission set', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = await _pumpRole(
        tester,
        id: 'r1',
        roles: <Map<String, dynamic>>[
          _role(permissions: <String>[Perms.dashboardView, Perms.auditView]),
        ],
      );
      expect(find.text('Field Volunteer'), findsWidgets);
      // Nothing changed yet.
      expect(
        tester
            .widget<DmstButton>(find.widgetWithText(DmstButton, 'Save role'))
            .onPressed,
        isNull,
      );

      await tester.tap(_perm(Perms.auditView));
      await tester.pumpAndSettle();
      await tester.tap(_perm(Perms.onboardingView));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(DmstButton, 'Save role'));
      await tester.pumpAndSettle();

      final FakeCall put = backend.callsTo('PUT', '/admin/roles/r1').single;
      expect((put.body! as Map<String, dynamic>)['permissions'], <String>[
        Perms.dashboardView,
        Perms.onboardingView,
      ]);
      expect((put.body! as Map<String, dynamic>).containsKey('key'), isFalse);
    });

    testWidgets('the Super Admin role is read-only', (
      WidgetTester tester,
    ) async {
      await _pumpRole(
        tester,
        id: 'sa',
        roles: <Map<String, dynamic>>[
          _role(
            id: 'sa',
            key: superAdminRoleKey,
            name: 'Super Admin',
            isSystem: true,
            permissions: Perms.all,
          ),
        ],
      );
      expect(find.textContaining('cannot be edited'), findsOneWidget);
      expect(find.text('Save role'), findsNothing);
      expect(find.text('Delete role'), findsNothing);
      expect(
        tester.widget<DmstCheckbox>(_perm(Perms.auditView)).onChanged,
        isNull,
      );
    });

    testWidgets('other system roles can be edited but not deleted', (
      WidgetTester tester,
    ) async {
      await _pumpRole(
        tester,
        id: 'r1',
        roles: <Map<String, dynamic>>[
          _role(key: 'REPORT_VIEWER', name: 'Report Viewer', isSystem: true),
        ],
      );
      expect(find.text('Save role'), findsOneWidget);
      expect(find.text('Delete role'), findsNothing);
      expect(
        tester.widget<DmstCheckbox>(_perm(Perms.auditView)).onChanged,
        isNotNull,
      );
    });

    testWidgets('without roles.manage the role is read-only', (
      WidgetTester tester,
    ) async {
      await _pumpRole(
        tester,
        id: 'r1',
        roles: <Map<String, dynamic>>[_role()],
        permissions: const <String>[Perms.rolesView],
      );
      expect(find.textContaining('view roles but not change'), findsOneWidget);
      expect(find.text('Save role'), findsNothing);
      expect(find.text('Delete role'), findsNothing);
    });

    testWidgets('a role in use explains why it cannot be deleted', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = await _pumpRole(
        tester,
        id: 'r1',
        roles: <Map<String, dynamic>>[_role(adminCount: 2)],
      );
      await tester.tap(find.widgetWithText(DmstButton, 'Delete role'));
      await tester.pumpAndSettle();
      expect(find.text('This role is in use'), findsOneWidget);
      expect(find.textContaining('held by 2 administrators'), findsOneWidget);
      expect(backend.callsTo('DELETE', '/admin/roles/r1'), isEmpty);
    });

    testWidgets('an unused custom role is deleted after confirmation', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = await _pumpRole(
        tester,
        id: 'r1',
        roles: <Map<String, dynamic>>[_role()],
      );
      await tester.tap(find.widgetWithText(DmstButton, 'Delete role'));
      await tester.pumpAndSettle();
      expect(find.text('Delete the role Field Volunteer?'), findsOneWidget);
      await tester.tap(find.widgetWithText(DmstButton, 'Delete role').last);
      await tester.pumpAndSettle();
      expect(backend.callsTo('DELETE', '/admin/roles/r1'), hasLength(1));
      expect(find.text('Roles list'), findsOneWidget);
    });

    testWidgets('an unknown id says the role no longer exists', (
      WidgetTester tester,
    ) async {
      await _pumpRole(
        tester,
        id: 'gone',
        roles: <Map<String, dynamic>>[_role()],
      );
      expect(find.text('This role no longer exists'), findsOneWidget);
    });
  });
}

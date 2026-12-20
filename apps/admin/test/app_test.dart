import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/app/app.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart' show DmstButton;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal fake backend.
class _Backend implements HttpClientAdapter {
  _Backend({required this.permissions});

  final List<String> permissions;
  final List<String> log = <String>[];

  Map<String, dynamic> get _admin => <String, dynamic>{
    'id': 'a1',
    'name': 'Meena Rao',
    'email': 'meena@dmst.local',
    'isSuperAdmin': false,
    'role': 'Approval Officer',
    'permissions': permissions,
  };

  ResponseBody _json(Object data, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final String path = o.uri.path.replaceFirst('/api/v1', '');
    log.add('${o.method} $path');
    switch (path) {
      case '/public/bootstrap':
        return _json(<String, dynamic>{'branding': null});
      case '/admin/auth/login':
        final Map<String, dynamic> b = o.data as Map<String, dynamic>;
        if (b['password'] != 'right') {
          return _json(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'INVALID_CREDENTIALS',
              'message': 'The email or password is incorrect.',
            },
          }, 401);
        }
        return _json(<String, dynamic>{
          'accessToken': 'acc',
          'refreshToken': 'ref-ref-ref-ref-ref-ref',
          'expiresIn': 900,
          'admin': _admin,
        });
      case '/admin/me':
        return _json(_admin);
      case '/admin/alerts':
        return _json(<String, dynamic>{
          'review': 4,
          'contact': 1,
          'correction': 0,
          'verified': 2,
          'onboardingPending': 3,
          'openTickets': 0,
        });
      case '/admin/auth/logout':
        return _json(<String, dynamic>{'ok': true});
      case '/admin/audit':
        return _json(<String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'log1',
              'actorType': 'ADMIN',
              'actorId': 'a1',
              'actorName': 'Meena Rao',
              'action': 'admin.login',
              'entityType': 'AdminUser',
              'entityId': 'a1',
              'summary': 'Signed in',
              'before': null,
              'after': null,
              'ip': '127.0.0.1',
              'createdAt': '2026-12-12T11:00:00.000Z',
            },
          ],
          'page': 1,
          'pageSize': 20,
          'total': 1,
          'pages': 1,
        });
    }
    return _json(<String, dynamic>{
      'error': <String, dynamic>{
        'code': 'NOT_FOUND',
        'message': 'Record not found.',
      },
    }, 404);
  }

  @override
  void close({bool force = false}) {}
}

Future<_Backend> _pump(
  WidgetTester tester, {
  List<String> permissions = const <String>[
    Perms.dashboardView,
    Perms.approvalsView,
    Perms.auditView,
  ],
  bool signedIn = false,
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final _Backend backend = _Backend(permissions: permissions);
  final TokenStore store = MemoryTokenStore(
    signedIn
        ? const AuthTokens(
            accessToken: 'acc',
            refreshToken: 'ref-ref-ref-ref-ref-ref',
          )
        : null,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWith(
          (Ref ref) => ApiClient(
            baseUrl: 'http://api.test',
            tokenStore: store,
            dio: Dio()..httpClientAdapter = backend,
          ),
        ),
      ],
      child: const DmstAdminApp(),
    ),
  );
  await tester.pumpAndSettle();
  return backend;
}

void main() {
  testWidgets('signed out: shows the sign-in screen', (
    WidgetTester tester,
  ) async {
    await _pump(tester);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign in to continue.'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets(
    'sign-in validates, reports wrong credentials, then opens the shell',
    (WidgetTester tester) async {
      final _Backend backend = await _pump(tester);

      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(backend.log.where((String l) => l.contains('login')), isEmpty);

      await tester.enterText(find.byType(TextField).at(0), 'meena@dmst.local');
      await tester.enterText(find.byType(TextField).at(1), 'wrong');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('The email or password is incorrect.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'right');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsNothing);
      // Sidebar shows only what the role allows.
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Approvals'), findsOneWidget);
      expect(find.text('Audit logs'), findsOneWidget);
      expect(find.text('All registrations'), findsNothing);
      expect(find.text('Roles'), findsNothing);
      // Profile and placeholder.
      expect(find.text('Meena Rao'), findsOneWidget);
      expect(find.text('Coming soon'), findsOneWidget);
      // Approvals badge = review + verified.
      expect(find.text('6'), findsWidgets);
      expect(backend.log, contains('GET /admin/alerts'));
    },
  );

  testWidgets('restores the session and renders the audit reference screen', (
    WidgetTester tester,
  ) async {
    final _Backend backend = await _pump(tester, signedIn: true);
    expect(backend.log, contains('GET /admin/me'));
    // `/` lands on the first permitted screen.
    expect(find.text('Coming soon'), findsOneWidget);
    await tester.tap(find.text('Audit logs'));
    await tester.pumpAndSettle();
    expect(find.text('Signed in'), findsOneWidget);
    expect(find.text('12 Dec 2026, 4:30 PM'), findsOneWidget);
    expect(find.text('1–1 of 1'), findsOneWidget);
  });

  testWidgets('profile menu signs out', (WidgetTester tester) async {
    final _Backend backend = await _pump(tester, signedIn: true);
    await tester.tap(find.text('Meena Rao'));
    await tester.pumpAndSettle();
    expect(find.text('Change password'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(backend.log, contains('POST /admin/auth/logout'));
  });

  testWidgets('change password dialog validates before calling the server', (
    WidgetTester tester,
  ) async {
    final _Backend backend = await _pump(tester, signedIn: true);
    await tester.tap(find.text('Meena Rao'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    expect(find.text('Current password'), findsOneWidget);
    await tester.tap(find.widgetWithText(DmstButton, 'Change password'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your current password.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(
      backend.log.where((String l) => l.contains('change-password')),
      isEmpty,
    );
  });

  testWidgets('a role without any screen sees the no-access page', (
    WidgetTester tester,
  ) async {
    await _pump(tester, signedIn: true, permissions: const <String>[]);
    expect(find.text('Your role has no access yet'), findsOneWidget);
  });

  testWidgets('below 1024 px the sidebar becomes a drawer', (
    WidgetTester tester,
  ) async {
    await _pump(tester, signedIn: true, size: const Size(800, 900));
    expect(find.text('Audit logs'), findsNothing);
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    expect(find.text('Audit logs'), findsOneWidget);
  });
}

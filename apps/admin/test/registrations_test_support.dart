import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/features/dashboard/dashboard_page.dart';
import 'package:dmst_admin/features/registrations/registration_create_page.dart';
import 'package:dmst_admin/features/registrations/registrations_list_page.dart';
import 'package:dmst_admin/features/search/search_page.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// An error answer of the fake backend.
class FakeError {
  /// Creates an error with the API envelope.
  FakeError(this.status, this.code, this.message, [this.fields]);

  /// HTTP status.
  final int status;

  /// Error code.
  final String code;

  /// Message for the user.
  final String message;

  /// `details.fields`.
  final Map<String, String>? fields;
}

/// Answers a request: a JSON-encodable object or a [FakeError].
typedef FakeHandler = Object Function(RequestOptions request);

/// Fake backend for the dashboard, search and registrations screens.
/// Handlers are keyed by `METHOD /path` (path without `/api/v1`).
class FakeBackend implements HttpClientAdapter {
  /// Creates the backend.
  FakeBackend(this.handlers);

  /// Request handlers.
  final Map<String, FakeHandler> handlers;

  /// Every request received, in order.
  final List<RequestOptions> requests = <RequestOptions>[];

  /// Requests for `METHOD /path`.
  List<RequestOptions> calls(String key) => requests
      .where(
        (RequestOptions o) =>
            '${o.method} ${o.uri.path.replaceFirst('/api/v1', '')}' == key,
      )
      .toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    final String key = '${o.method} ${o.uri.path.replaceFirst('/api/v1', '')}';
    final FakeHandler? h = handlers[key];
    final Object answer = h == null
        ? FakeError(404, 'NOT_FOUND', 'Record not found.')
        : h(o);
    final Map<String, List<String>> headers = <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    };
    if (answer is FakeError) {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{
            'code': answer.code,
            'message': answer.message,
            if (answer.fields != null)
              'details': <String, dynamic>{'fields': answer.fields},
          },
        }),
        answer.status,
        headers: headers,
      );
    }
    return ResponseBody.fromString(jsonEncode(answer), 200, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

/// Location lookups shared by the tests.
Map<String, FakeHandler> locationHandlers() => <String, FakeHandler>{
  'GET /public/locations/districts': (_) => <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{'id': 'd1', 'name': 'Mysuru', 'code': 'MYS'},
    ],
  },
  'GET /public/locations/taluks': (_) => <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{'id': 't1', 'name': 'Hunsur', 'code': 'HNS'},
    ],
  },
  'GET /admin/alerts': (_) => <String, dynamic>{},
};

/// Pumps the screens under test inside a small router at [location], signed
/// in as an administrator holding [permissions]. Other paths render
/// `route: <location>` so navigation can be asserted.
Future<GoRouter> pumpAt(
  WidgetTester tester, {
  required FakeBackend backend,
  required String location,
  List<String> permissions = const <String>[],
  Size size = const Size(1440, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final TokenStore store = MemoryTokenStore(
    const AuthTokens(
      accessToken: 'acc',
      refreshToken: 'ref-ref-ref-ref-ref-ref',
    ),
  );
  Widget frame(Widget page) => Scaffold(body: page);
  final GoRouter router = GoRouter(
    initialLocation: location,
    routes: <RouteBase>[
      GoRoute(
        path: '/dashboard',
        builder: (_, _) => frame(const DashboardPage()),
      ),
      GoRoute(
        path: '/search',
        builder: (_, GoRouterState s) =>
            frame(SearchPage(query: s.uri.queryParameters['q'])),
      ),
      GoRoute(
        path: '/registrations',
        builder: (_, _) => frame(const RegistrationsListPage()),
      ),
      GoRoute(
        path: '/registrations/new',
        builder: (_, _) => frame(const RegistrationCreatePage()),
      ),
    ],
    errorBuilder: (_, GoRouterState s) =>
        Scaffold(body: Text('route: ${s.uri}')),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWith(
          (Ref ref) => ApiClient(
            baseUrl: 'http://api.test',
            tokenStore: store,
            dio: Dio()..httpClientAdapter = backend,
          ),
        ),
        currentAdminProvider.overrideWithValue(
          AdminUser(
            id: 'a1',
            name: 'Deepa Narayan',
            email: 'deepa@dmst.local',
            isSuperAdmin: false,
            role: 'Registration Officer',
            permissions: permissions.toSet(),
          ),
        ),
      ],
      child: MaterialApp.router(theme: DmstTheme.light(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

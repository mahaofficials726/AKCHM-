// Shared fake backend for the approvals, onboarding, reports and
// notifications widget tests.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/app/app.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers `METHOD /path` (path without `/api/v1`) from [routes]; anything
/// else is a 404 in the API's error envelope.
class FakeBackend implements HttpClientAdapter {
  FakeBackend({required this.permissions, required this.routes});

  final List<String> permissions;

  /// `'GET /admin/reports'` → JSON body, or a function of the request.
  final Map<String, Object> routes;

  /// Every request as `METHOD /path`.
  final List<String> log = <String>[];

  /// Query parameters of the last request per `METHOD /path`.
  final Map<String, Map<String, String>> queries =
      <String, Map<String, String>>{};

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
    final String key = '${o.method} $path';
    log.add(key);
    queries[key] = o.uri.queryParameters;
    final Object? route = routes[key];
    if (route is Object Function(RequestOptions)) return _json(route(o));
    if (route != null) return _json(route);
    switch (path) {
      case '/public/bootstrap':
        return _json(<String, dynamic>{'branding': null});
      case '/admin/me':
        return _json(<String, dynamic>{
          'id': 'a1',
          'name': 'Meena Rao',
          'email': 'meena@dmst.local',
          'isSuperAdmin': false,
          'role': 'Officer',
          'permissions': permissions,
        });
      case '/admin/alerts':
        return _json(<String, dynamic>{});
    }
    if (path.startsWith('/public/locations/')) {
      return _json(<String, dynamic>{'items': <dynamic>[]});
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

/// Starts the app signed in with [permissions]. The app lands on the first
/// screen the permissions allow.
Future<FakeBackend> pumpAdmin(
  WidgetTester tester, {
  required List<String> permissions,
  required Map<String, Object> routes,
  Size size = const Size(1440, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final FakeBackend backend = FakeBackend(
    permissions: permissions,
    routes: routes,
  );
  final TokenStore store = MemoryTokenStore(
    const AuthTokens(
      accessToken: 'acc',
      refreshToken: 'ref-ref-ref-ref-ref-ref',
    ),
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

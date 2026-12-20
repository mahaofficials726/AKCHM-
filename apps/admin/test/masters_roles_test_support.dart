import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A request the fake backend received.
class FakeCall {
  /// Creates the record.
  FakeCall(this.method, this.path, this.body);

  /// HTTP method.
  final String method;

  /// Path below `/api/v1`.
  final String path;

  /// Decoded JSON body, when there was one.
  final Object? body;

  @override
  String toString() => '$method $path';
}

/// Fake backend for the masters and roles widget tests: answers each
/// request with whatever [handler] returns (`null` → 404).
class FakeBackend implements HttpClientAdapter {
  /// Creates the backend.
  FakeBackend(this.handler);

  /// Returns the JSON answer for a call, or `(status, json)` for an error.
  final Object? Function(FakeCall call) handler;

  /// Every request, in order.
  final List<FakeCall> calls = <FakeCall>[];

  /// Calls of one kind: `callsTo('PUT', '/admin/masters/fields')`.
  List<FakeCall> callsTo(String method, String path) => calls
      .where((FakeCall c) => c.method == method && c.path == path)
      .toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final FakeCall call = FakeCall(
      o.method,
      o.uri.path.replaceFirst('/api/v1', ''),
      o.data,
    );
    calls.add(call);
    final Object? answer = handler(call);
    final (int status, Object json) = switch (answer) {
      null => (
        404,
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'NOT_FOUND',
            'message': 'Record not found.',
          },
        },
      ),
      (final int s, final Object j) => (s, j),
      _ => (200, answer),
    };
    return ResponseBody.fromString(
      jsonEncode(json),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// An administrator holding [permissions].
AdminUser testAdmin(List<String> permissions, {String role = 'Tester'}) =>
    AdminUser(
      id: 'me',
      name: 'Meena Rao',
      email: 'meena@dmst.local',
      isSuperAdmin: false,
      role: role,
      permissions: permissions.toSet(),
    );

/// Provider overrides wiring [backend] and the signed-in [admin].
List<Override> testOverrides(FakeBackend backend, AdminUser admin) {
  final TokenStore store = MemoryTokenStore(
    const AuthTokens(
      accessToken: 'acc',
      refreshToken: 'ref-ref-ref-ref-ref-ref',
    ),
  );
  return <Override>[
    tokenStoreProvider.overrideWithValue(store),
    apiClientProvider.overrideWith(
      (Ref ref) => ApiClient(
        baseUrl: 'http://api.test',
        tokenStore: store,
        dio: Dio()..httpClientAdapter = backend,
      ),
    ),
    currentAdminProvider.overrideWithValue(admin),
  ];
}

/// Sets a desktop-sized surface for the test.
void useDesktopSurface(
  WidgetTester tester, [
  Size size = const Size(1280, 900),
]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps [page] as the body of a themed app, as the shell would host it.
Future<void> pumpPage(
  WidgetTester tester,
  Widget page, {
  required FakeBackend backend,
  required AdminUser admin,
}) async {
  useDesktopSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: testOverrides(backend, admin),
      child: MaterialApp(
        theme: DmstTheme.light(),
        home: Scaffold(body: page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

const Map<String, dynamic> _admin = <String, dynamic>{
  'id': 'adm1',
  'name': 'Super Admin',
  'email': 'superadmin@dmst.local',
  'isSuperAdmin': true,
  'role': 'Super Admin',
  'permissions': <String>['audit.view', 'dashboard.view'],
};

Map<String, dynamic> _session(String n) => <String, dynamic>{
      'accessToken': 'access-$n',
      'refreshToken': 'refresh-$n-padding-padding',
      'expiresIn': 900,
      'admin': _admin,
    };

String? _bearer(RequestOptions o) => o.headers['Authorization'] as String?;

void main() {
  late MemoryTokenStore store;
  late FakeAdapter adapter;
  late ApiClient api;
  late int expiredCalls;

  ApiClient build(FakeHandler handler, {AuthTokens? tokens}) {
    store = MemoryTokenStore(tokens);
    adapter = FakeAdapter(handler);
    expiredCalls = 0;
    final Dio dio = Dio()..httpClientAdapter = adapter;
    return api = ApiClient(
      baseUrl: 'http://api.test/',
      tokenStore: store,
      dio: dio,
      onSessionExpired: () => expiredCalls++,
    );
  }

  const AuthTokens old = AuthTokens(accessToken: 'access-old', refreshToken: 'refresh-old-padding-padding');

  test('resolves paths and injects the bearer token', () async {
    build((RequestOptions o) async => jsonBody(<String, dynamic>{'ok': true}), tokens: old);
    await api.get('/admin/me', query: <String, dynamic>{'a': 1, 'b': null, 'c': ''});
    final RequestOptions r = adapter.requests.single;
    expect(r.uri.toString(), 'http://api.test/api/v1/admin/me?a=1');
    expect(_bearer(r), 'Bearer access-old');
    expect(api.resolve('/files/1/a.png', root: true), 'http://api.test/files/1/a.png');
    expect(api.resolve('https://cdn.test/x.png'), 'https://cdn.test/x.png');
  });

  test('auth:false sends no token and a 401 does not trigger refresh', () async {
    build(
      (RequestOptions o) async => errorBody(401, 'INVALID_CREDENTIALS', 'The email or password is incorrect.'),
      tokens: old,
    );
    await expectLater(
      api.post('/admin/auth/login', auth: false, body: <String, dynamic>{}),
      throwsA(isA<ApiException>().having((ApiException e) => e.code, 'code', 'INVALID_CREDENTIALS')),
    );
    expect(adapter.requests, hasLength(1));
    expect(_bearer(adapter.requests.single), isNull);
    expect(await store.read(), old);
  });

  test('401 then refresh then retry with the new token', () async {
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) {
        expect((o.data as Map<String, dynamic>)['refreshToken'], 'refresh-old-padding-padding');
        expect(_bearer(o), isNull);
        return jsonBody(_session('new'));
      }
      if (_bearer(o) == 'Bearer access-new') return jsonBody(_admin);
      return errorBody(401, 'UNAUTHORIZED', 'Your session has expired. Please sign in again.');
    }, tokens: old);

    final Map<String, dynamic> me = await api.getMap('/admin/me');
    expect(me['id'], 'adm1');
    expect(adapter.count('/admin/auth/refresh'), 1);
    expect(adapter.count('/admin/me'), 2);
    expect((await store.read())!.accessToken, 'access-new');
    expect(expiredCalls, 0);
  });

  test('parallel 401s share a single refresh call', () async {
    final Completer<void> gate = Completer<void>();
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) {
        await gate.future;
        return jsonBody(_session('new'));
      }
      if (_bearer(o) == 'Bearer access-new') {
        return jsonBody(<String, dynamic>{'path': o.uri.path});
      }
      return errorBody(401, 'UNAUTHORIZED', 'expired');
    }, tokens: old);

    final Future<List<dynamic>> all = Future.wait(<Future<dynamic>>[
      api.get('/admin/a'),
      api.get('/admin/b'),
      api.get('/admin/c'),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    final List<dynamic> results = await all;
    expect(results.map((dynamic r) => (r as Map<String, dynamic>)['path']).toSet(),
        <String>{'/api/v1/admin/a', '/api/v1/admin/b', '/api/v1/admin/c'});
    expect(adapter.count('/admin/auth/refresh'), 1);
  });

  test('failed refresh clears tokens, notifies once and throws the 401', () async {
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) {
        return errorBody(401, 'UNAUTHORIZED', 'Your session has ended. Please sign in again.');
      }
      return errorBody(401, 'UNAUTHORIZED', 'Your session has expired. Please sign in again.');
    }, tokens: old);

    await expectLater(
      api.get('/admin/me'),
      throwsA(isA<ApiException>().having((ApiException e) => e.statusCode, 'status', 401)),
    );
    expect(await store.read(), isNull);
    expect(expiredCalls, 1);
    expect(adapter.count('/admin/me'), 1);
  });

  test('a retry that still fails is not refreshed again', () async {
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) return jsonBody(_session('new'));
      return errorBody(401, 'UNAUTHORIZED', 'nope');
    }, tokens: old);
    await expectLater(api.get('/admin/me'), throwsA(isA<ApiException>()));
    expect(adapter.count('/admin/auth/refresh'), 1);
    expect(adapter.count('/admin/me'), 2);
  });

  test('network failure during refresh keeps the session', () async {
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) {
        throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
      }
      return errorBody(401, 'UNAUTHORIZED', 'expired');
    }, tokens: old);
    await expectLater(
      api.get('/admin/me'),
      throwsA(isA<ApiException>().having((ApiException e) => e.kind, 'kind', ApiErrorKind.network)),
    );
    expect(await store.read(), old);
    expect(expiredCalls, 0);
  });

  test('non-401 errors surface as ApiException without refresh', () async {
    build(
      (RequestOptions o) async => errorBody(422, 'VALIDATION_FAILED', 'Please correct the highlighted fields.',
          <String, dynamic>{
            'fields': <String, dynamic>{'name': 'Enter at least 2 characters.'},
          }),
      tokens: old,
    );
    await expectLater(
      api.post('/admin/roles', body: <String, dynamic>{'name': ''}),
      throwsA(isA<ApiException>()
          .having((ApiException e) => e.fieldError('name'), 'field', 'Enter at least 2 characters.')),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('getPage sends ListQuery and parses Paged', () async {
    build((RequestOptions o) async => jsonBody(<String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{'id': '1'},
          ],
          'page': 2,
          'pageSize': 10,
          'total': 11,
          'pages': 2,
        }), tokens: old);
    final Paged<String> page = await api.getPage<String>(
      '/admin/audit',
      query: const ListQuery(page: 2, pageSize: 10, search: 'login', filters: <String, Object?>{'actorType': 'ADMIN'}),
      fromJson: (Map<String, dynamic> j) => j['id'] as String,
    );
    expect(page.items, <String>['1']);
    expect(page.total, 11);
    expect(adapter.requests.single.uri.queryParameters,
        <String, String>{'page': '2', 'pageSize': '10', 'q': 'login', 'actorType': 'ADMIN'});
  });

  test('getItems parses unpaged lists', () async {
    build((RequestOptions o) async => jsonBody(<String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{'name': 'A'},
            <String, dynamic>{'name': 'B'},
          ],
        }), tokens: old);
    expect(
      await api.getItems<String>('/admin/roles', fromJson: (Map<String, dynamic> j) => j['name'] as String),
      <String>['A', 'B'],
    );
  });

  test('download returns bytes and the Content-Disposition file name', () async {
    build(
      (RequestOptions o) async => ResponseBody.fromBytes(
        <int>[1, 2, 3],
        200,
        headers: <String, List<String>>{
          'content-disposition': <String>['attachment; filename="members-report-2026-12-12.xlsx"'],
          'content-type': <String>['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'],
        },
      ),
      tokens: old,
    );
    final DownloadedFile f =
        await api.download('/admin/reports/members/export', query: <String, dynamic>{'format': 'xlsx'});
    expect(f.bytes, Uint8List.fromList(<int>[1, 2, 3]));
    expect(f.filename, 'members-report-2026-12-12.xlsx');
    expect(f.contentType, startsWith('application/vnd'));
    expect(adapter.requests.single.uri.queryParameters['format'], 'xlsx');
  });

  test('download errors are decoded from bytes', () async {
    build(
      (RequestOptions o) async => ResponseBody.fromBytes(
        utf8.encode(jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{'code': 'FORBIDDEN', 'message': 'You may not export contact details.'},
        })),
        403,
        headers: <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      ),
      tokens: old,
    );
    await expectLater(
      api.download('/admin/reports/members/export'),
      throwsA(isA<ApiException>()
          .having((ApiException e) => e.message, 'message', 'You may not export contact details.')),
    );
  });

  test('upload sends multipart and survives a refresh retry', () async {
    int uploads = 0;
    build((RequestOptions o) async {
      if (o.uri.path.endsWith('/admin/auth/refresh')) return jsonBody(_session('new'));
      uploads++;
      expect(o.data, isA<FormData>());
      expect(o.uri.queryParameters['purpose'], 'logo');
      if (_bearer(o) != 'Bearer access-new') return errorBody(401, 'UNAUTHORIZED', 'expired');
      return jsonBody(<String, dynamic>{'id': 'up1', 'url': 'http://api.test/files/up1/x.png'});
    }, tokens: old);
    final Map<String, dynamic> res = await api.upload(
      '/admin/uploads',
      bytes: <int>[137, 80, 78, 71],
      filename: 'logo.png',
      mimeType: 'image/png',
      query: <String, dynamic>{'purpose': 'logo'},
    );
    expect(res['id'], 'up1');
    expect(uploads, 2);
  });

  test('filenameFromContentDisposition variants', () {
    expect(DownloadedFile.filenameFromContentDisposition('attachment; filename=a.csv'), 'a.csv');
    expect(DownloadedFile.filenameFromContentDisposition("attachment; filename*=UTF-8''a%20b.pdf"), 'a b.pdf');
    expect(DownloadedFile.filenameFromContentDisposition('inline'), isNull);
    expect(DownloadedFile.filenameFromContentDisposition(null), isNull);
  });

  group('AdminAuthRepository', () {
    test('login stores tokens and returns the admin', () async {
      build((RequestOptions o) async {
        expect(o.uri.path, '/api/v1/admin/auth/login');
        expect(o.data, <String, dynamic>{'email': 'a@b.co', 'password': 'pw'});
        return jsonBody(_session('1'));
      });
      final AdminUser u = await AdminAuthRepository(api).login(email: ' a@b.co ', password: 'pw');
      expect(u.role, 'Super Admin');
      expect(u.can(Perms.auditView), isTrue);
      expect(u.initials, 'SA');
      expect((await store.read())!.accessToken, 'access-1');
    });

    test('me, changePassword and logout', () async {
      build((RequestOptions o) async {
        if (o.uri.path.endsWith('/me')) return jsonBody(_admin);
        if (o.uri.path.endsWith('/me/change-password')) {
          return errorBody(400, 'BAD_REQUEST', 'Your current password is incorrect.', <String, dynamic>{
            'fields': <String, dynamic>{'currentPassword': 'Incorrect password.'},
          });
        }
        return jsonBody(<String, dynamic>{'ok': true});
      }, tokens: old);
      final AdminAuthRepository repo = AdminAuthRepository(api);
      expect((await repo.me()).email, 'superadmin@dmst.local');
      await expectLater(
        repo.changePassword(currentPassword: 'x', newPassword: 'Abcd1234'),
        throwsA(isA<ApiException>()
            .having((ApiException e) => e.fieldError('currentPassword'), 'field', 'Incorrect password.')),
      );
      await repo.logout();
      expect(await store.read(), isNull);
      expect(adapter.count('/admin/auth/logout'), 1);
    });

    test('logout clears tokens even when the call fails', () async {
      build((RequestOptions o) async => errorBody(500, 'INTERNAL', 'x'), tokens: old);
      await AdminAuthRepository(api).logout();
      expect(await store.read(), isNull);
    });
  });

  test('AdminUser permission checks', () {
    final AdminUser officer = AdminUser.fromJson(<String, dynamic>{
      'id': '1',
      'name': 'Ravi',
      'email': 'r@x.in',
      'isSuperAdmin': false,
      'role': null,
      'permissions': <String>['registrations.view'],
    });
    expect(officer.can(Perms.registrationsView), isTrue);
    expect(officer.can(Perms.rolesManage), isFalse);
    expect(officer.can(null), isTrue);
    expect(officer.canAny(<String>[Perms.rolesManage, Perms.registrationsView]), isTrue);
    expect(officer.canAll(<String>[Perms.rolesManage, Perms.registrationsView]), isFalse);
    expect(officer.initials, 'R');
    expect(Perms.all, hasLength(37));
    expect(Perms.info(Perms.cmsPoliciesPublish)!.group, 'Settings & CMS');
  });
}

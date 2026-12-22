import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A recorded request.
class Call {
  /// Creates a record.
  Call(this.method, this.path, this.body);

  /// HTTP method.
  final String method;

  /// Path without `/api/v1`.
  final String path;

  /// Decoded JSON body.
  final Object? body;

  @override
  String toString() => '$method $path';
}

/// Handler result: status and JSON body.
typedef Reply = (int, Object?);

/// In-memory stand-in for the DMST backend, plugged into Dio.
class FakeBackend implements HttpClientAdapter {
  /// Creates the fake with the default happy-path routes.
  FakeBackend() {
    _defaults();
  }

  final List<(String, RegExp, FutureOr<Reply> Function(Call c))> _routes =
      <(String, RegExp, FutureOr<Reply> Function(Call c))>[];

  /// Every request, in order.
  final List<Call> calls = <Call>[];

  /// Registers (or replaces) a route. `:param` segments match anything.
  void on(
    String method,
    String path,
    FutureOr<Reply> Function(Call c) handler,
  ) {
    final RegExp re = RegExp('^${path.replaceAll(RegExp(r':\w+'), '[^/]+')}\$');
    _routes.removeWhere(
      ((String, RegExp, FutureOr<Reply> Function(Call)) r) =>
          r.$1 == method && r.$2.pattern == re.pattern,
    );
    _routes.insert(0, (method, re, handler));
  }

  /// Calls to [method] [path].
  List<Call> callsTo(String method, String path) =>
      calls.where((Call c) => c.method == method && c.path == path).toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final String path = options.uri.path.replaceFirst('/api/v1', '');
    final Call call = Call(options.method, path, options.data);
    calls.add(call);
    for (final (String m, RegExp re, FutureOr<Reply> Function(Call) h)
        in _routes) {
      if (m == options.method && re.hasMatch(path)) {
        final (int status, Object? body) = await h(call);
        return ResponseBody.fromString(
          body == null ? '' : jsonEncode(body),
          status,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      }
    }
    return ResponseBody.fromString(
      jsonEncode(<String, Object>{
        'error': <String, String>{
          'code': 'NOT_FOUND',
          'message': 'No fake for $call',
        },
      }),
      404,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  // ───── Default data ─────

  /// Account returned by sign-in and /me.
  static const Map<String, Object?> account = <String, Object?>{
    'id': 'acc1',
    'displayName': 'Asha Nair',
    'mobile': '9845012301',
    'email': 'asha@example.com',
    'mobileVerified': true,
    'emailVerified': false,
    'createdAt': '2026-12-01T10:00:00Z',
  };

  /// A session response.
  static Map<String, Object?> session() => <String, Object?>{
    'accessToken': 'access-token',
    'refreshToken': 'refresh-token-123456789',
    'expiresIn': 900,
    'account': account,
  };

  static List<Map<String, String>> _opts(
    String prefix,
    List<(String, String)> items,
  ) => <Map<String, String>>[
    for (final (String code, String label) in items)
      <String, String>{'id': '$prefix-$code', 'code': code, 'label': label},
  ];

  /// `/public/registration-config`.
  static Map<String, Object?> config() => <String, Object?>{
    'fields': <Map<String, Object?>>[
      for (final (String key, String label, bool required)
          in <(String, String, bool)>[
            ('districtId', 'Present district', true),
            ('talukId', 'Present taluk', true),
            ('gramPanchayatId', 'Present gram panchayat', false),
            ('villageId', 'Present village', false),
            ('pincode', 'PIN code', false),
            ('fullName', 'Full name', true),
            ('genderId', 'Gender', true),
            ('dateOfBirth', 'Date of birth', true),
            ('fatherOrGuardianName', 'Father / Husband name', true),
            ('mobile', 'Mobile number', false),
            ('email', 'Email', false),
            ('aadhaar', 'Aadhaar number', false),
            ('casteCategoryId', 'Caste', true),
            ('nativeDistrictId', 'Native district', true),
            ('nativeTalukId', 'Native taluk', true),
            ('nativeGramPanchayatId', 'Native gram panchayat', false),
            ('nativeVillageId', 'Native village', false),
            ('gotraBedagu', 'Gotra / Bedagu', false),
            ('educationId', 'Qualification', false),
            ('occupationId', 'Job', false),
            ('maritalStatusId', 'Marital status', false),
            ('dateOfMarriage', 'Date of marriage', false),
            ('agricultureLand', 'Agriculture land', false),
            ('ownSite', 'Own site', false),
            ('ownBuilding', 'Own building', false),
            ('rdNumber', 'RD No.', false),
            ('postalAddress', 'Postal address', false),
            ('remarks', 'Remarks', false),
          ])
        <String, Object?>{
          'key': key,
          'label': label,
          'visible': true,
          'required': required,
          'helpText': null,
        },
      <String, Object?>{
        'key': 'gotraId',
        'label': 'Gotra',
        'visible': false,
        'required': false,
      },
    ],
    'options': <String, Object?>{
      'GENDER': _opts('g', <(String, String)>[
        ('MALE', 'Male'),
        ('FEMALE', 'Female'),
        ('OTHER', 'Other'),
      ]),
      'CASTE': _opts('c', <(String, String)>[
        ('CHANNA_DASAR', 'Channa Dasar'),
        ('BOLEYA_DASAR', 'Holeya Dasar'),
        ('MALA_DASARI', 'Mala Dasari'),
        ('HOLEYA_DASARI', 'Holeya Dasari'),
      ]),
      'EDUCATION': _opts('e', <(String, String)>[
        ('PUC', 'Pre-university (PUC)'),
        ('GRADUATE', 'Graduate'),
      ]),
      'OCCUPATION': _opts('o', <(String, String)>[
        ('GOVT', 'Government'),
        ('AGRICULTURIST', 'Agriculturist'),
      ]),
      'MARITAL_STATUS': _opts('m', <(String, String)>[
        ('MARRIED', 'Married'),
        ('UNMARRIED', 'Unmarried'),
      ]),
      'RELATIONSHIP': _opts('r', <(String, String)>[
        ('SON', 'Son'),
        ('DAUGHTER', 'Daughter'),
      ]),
    },
    'workflow': <String, Object?>{
      'registrationOpen': true,
      'minimumAgeYears': 0,
      'otpEnabled': true,
    },
  };

  void _defaults() {
    on('POST', '/member/auth/login', (Call c) {
      final Map<dynamic, dynamic> b = c.body! as Map<dynamic, dynamic>;
      if (b['password'] == 'Member@2026') return (200, session());
      return (
        401,
        <String, Object>{
          'error': <String, String>{
            'code': 'INVALID_CREDENTIALS',
            'message': 'The mobile number or password is incorrect.',
          },
        },
      );
    });
    on('POST', '/member/auth/logout', (_) => (200, <String, bool>{'ok': true}));
    on(
      'POST',
      '/member/auth/register',
      (Call c) => (
        200,
        <String, Object?>{
          'requiresVerification': true,
          'mobile': (c.body! as Map<dynamic, dynamic>)['mobile'],
          'otp': <String, Object>{
            'challengeId': 'ch',
            'expiresInSeconds': 600,
            'devCode': '246810',
          },
        },
      ),
    );
    on('POST', '/member/auth/verify-account', (Call c) {
      if ((c.body! as Map<dynamic, dynamic>)['code'] == '246810')
        return (200, session());
      return (
        400,
        <String, Object>{
          'error': <String, String>{
            'code': 'BAD_REQUEST',
            'message': 'The code you entered is incorrect.',
          },
        },
      );
    });
    on(
      'POST',
      '/member/auth/forgot-password',
      (_) => (
        200,
        <String, Object?>{
          'sent': true,
          'otp': <String, Object>{'devCode': '135790'},
        },
      ),
    );
    on(
      'POST',
      '/member/auth/reset-password',
      (_) => (200, <String, bool>{'ok': true}),
    );
    on(
      'POST',
      '/member/auth/resend-otp',
      (_) => (200, <String, bool>{'sent': true}),
    );
    on(
      'GET',
      '/me',
      (_) => (
        200,
        <String, Object?>{
          'account': account,
          'self': null,
          'registrationStatus': 'NOT_REGISTERED',
          'families': <Object>[],
          'registrations': <String, int>{},
          'unreadNotifications': 0,
          'pendingPolicies': <Object>[],
        },
      ),
    );
    on(
      'PATCH',
      '/me',
      (Call c) => (
        200,
        <String, Object?>{
          'account': <String, Object?>{
            ...account,
            ...(c.body! as Map<String, dynamic>),
          },
          'self': null,
          'registrationStatus': 'NOT_REGISTERED',
          'families': <Object>[],
          'registrations': <String, int>{},
        },
      ),
    );
    on(
      'GET',
      '/me/notification-preferences',
      (_) => (
        200,
        <String, bool>{
          'push': true,
          'email': true,
          'sms': true,
          'announcements': true,
        },
      ),
    );
    on(
      'PATCH',
      '/me/notification-preferences',
      (_) => (
        200,
        <String, bool>{
          'push': true,
          'email': true,
          'sms': true,
          'announcements': true,
        },
      ),
    );
    on('GET', '/public/registration-config', (_) => (200, config()));
    on(
      'GET',
      '/public/locations/districts',
      (_) => (
        200,
        <String, Object>{
          'items': <Map<String, String>>[
            <String, String>{
              'id': 'd-beng',
              'name': 'Bengaluru Urban',
              'code': 'BENG',
            },
            <String, String>{'id': 'd-mysu', 'name': 'Mysuru', 'code': 'MYSU'},
          ],
        },
      ),
    );
    on(
      'GET',
      '/public/locations/taluks',
      (_) => (
        200,
        <String, Object>{
          'items': <Map<String, String>>[
            <String, String>{'id': 't-anek', 'name': 'Anekal', 'code': 'ANEK'},
          ],
        },
      ),
    );
    on(
      'GET',
      '/public/locations/gram-panchayats',
      (_) => (
        200,
        <String, Object>{
          'items': <Map<String, String>>[
            <String, String>{'id': 'gp-1', 'name': 'Attibele'},
          ],
        },
      ),
    );
    on(
      'GET',
      '/public/locations/villages',
      (_) => (
        200,
        <String, Object>{
          'items': <Map<String, String>>[
            <String, String>{
              'id': 'v-1',
              'name': 'Attibele',
              'pincode': '562107',
            },
          ],
        },
      ),
    );
    on(
      'POST',
      '/registrations',
      (_) => (
        200,
        <String, Object>{
          'registrationId': 'reg1',
          'regNo': 'REG-2026-000045',
          'memberCode': 'BENG-ANEK-0001-01',
          'familyCode': 'BENG-ANEK-0001',
          'memberNumber': 1,
          'warnings': <Object>[],
        },
      ),
    );
    on(
      'GET',
      '/me/registrations',
      (_) => (200, <String, Object>{'items': <Object>[]}),
    );
    on(
      'GET',
      '/me/drafts',
      (_) => (200, <String, Object>{'items': <Object>[]}),
    );
    on(
      'POST',
      '/me/drafts',
      (Call c) => (
        200,
        <String, Object?>{'id': 'draft1', ...(c.body! as Map<String, dynamic>)},
      ),
    );
    on(
      'PUT',
      '/me/drafts/:id',
      (Call c) => (
        200,
        <String, Object?>{'id': 'draft1', ...(c.body! as Map<String, dynamic>)},
      ),
    );
    on(
      'GET',
      '/public/policies',
      (_) => (
        200,
        <String, Object>{
          'items': <Map<String, Object?>>[
            <String, Object?>{
              'slug': 'terms-and-conditions',
              'title': 'Terms & Conditions',
              'linkUrl': null,
            },
            <String, Object?>{
              'slug': 'privacy-policy',
              'title': 'Privacy Policy',
              'linkUrl': null,
            },
          ],
        },
      ),
    );
    on('GET', '/public/policies/:slug', (Call c) {
      final bool terms = c.path.endsWith('terms-and-conditions');
      return (
        200,
        <String, Object?>{
          'slug': terms ? 'terms-and-conditions' : 'privacy-policy',
          'title': terms ? 'Terms & Conditions' : 'Privacy Policy',
          'content': terms ? 'Be accurate.' : 'We keep your details safe.',
          'linkUrl': null,
        },
      );
    });
  }
}

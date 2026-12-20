import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/app/app.dart';
import 'package:dmst_admin/features/approvals/approval_models.dart';
import 'package:dmst_admin/features/approvals/review_actions.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart' show DmstButton;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<String> _allApprovalPerms = <String>[
  Perms.approvalsView,
  Perms.approvalsVerify,
  Perms.approvalsApprove,
  Perms.approvalsReject,
  Perms.approvalsRequestCorrection,
  Perms.approvalsNote,
  Perms.approvalsIdentity,
];

/// Registration detail in the shape `GET /admin/approvals/:id` returns.
Map<String, dynamic> _detail({
  String id = 'r1',
  String status = 'SUBMITTED',
  String channel = 'APP',
  String contact = 'VERIFIED',
  String identity = 'NOT_REQUIRED',
  bool requireContact = true,
  bool identityEnabled = false,
  bool canDecide = true,
  String? mobile = '9845012304',
}) => <String, dynamic>{
  'id': id,
  'regNo': 'REG-2026-000031',
  'status': status,
  'type': 'EXISTING_FAMILY',
  'channel': channel,
  'submittedAt': '2026-12-11T00:48:15.059Z',
  'updatedAt': '2026-12-11T00:48:15.059Z',
  'decidedAt': null,
  'correctionReason': null,
  'rejectionReason': status == 'REJECTED'
      ? 'Not a resident of the taluk.'
      : null,
  'warnings': <dynamic>[
    <String, dynamic>{
      'code': 'POSSIBLE_DUPLICATE',
      'refs': <String>['DMST-MYS-HNS-0001-03'],
      'message':
          'A member with the same name and date of birth exists in another family.',
    },
  ],
  'submittedBy': <String, dynamic>{
    'kind': 'MEMBER_ACCOUNT',
    'name': 'Savitha Rao',
    'mobile': '9845012304',
  },
  'member': <String, dynamic>{
    'id': 'm1',
    'memberCode': 'DMST-MDY-SRP-0001-03',
    'familyCode': 'DMST-MDY-SRP-0001',
    'isHead': false,
    'fullName': 'Meghana Rao',
    'gender': 'Female',
    'dateOfBirth': '2006-09-15',
    'relationship': 'Daughter',
    'mobile': mobile,
    'email': null,
    'aadhaar': 'XXXX XXXX 7857',
    'extra': null,
    'lifecycle': 'PENDING',
    'contactVerification': contact,
    'identityVerification': identity,
    'location': <String, dynamic>{
      'district': 'Mandya',
      'taluk': 'Srirangapatna',
      'gramPanchayat': 'Belagola',
      'village': null,
      'addressLine': '88, Canal Road',
      'pincode': '571606',
    },
  },
  'family': <String, dynamic>{
    'familyCode': 'DMST-MDY-SRP-0001',
    'createdAt': '2026-11-16T20:48:15.059Z',
    'members': <dynamic>[
      <String, dynamic>{
        'memberCode': 'DMST-MDY-SRP-0001-01',
        'fullName': 'Savitha Rao',
        'isHead': true,
        'relationship': null,
        'lifecycle': 'ACTIVE',
        'registrationId': 'r0',
        'registrationStatus': 'APPROVED',
      },
    ],
  },
  'history': <dynamic>[
    <String, dynamic>{
      'id': 'h1',
      'action': 'SUBMITTED',
      'by': 'Savitha Rao',
      'at': '2026-12-11T00:48:15.059Z',
      'reason': null,
      'internal': false,
      'fromStatus': null,
      'toStatus': 'SUBMITTED',
      'changes': null,
    },
  ],
  'workflow': <String, dynamic>{
    'requireContactVerification': requireContact,
    'identityVerificationEnabled': identityEnabled,
  },
  'canDecide': canDecide,
};

Map<String, dynamic> _row(String id, String regNo, String name) =>
    <String, dynamic>{
      'id': id,
      'regNo': regNo,
      'familyCode': 'DMST-MDY-SRP-0001',
      'memberCode': 'DMST-MDY-SRP-0001-03',
      'memberName': name,
      'isHead': false,
      'mobile': null,
      'location': <String, dynamic>{
        'district': 'Mandya',
        'taluk': 'Srirangapatna',
        'village': null,
      },
      'submittedAt': '2026-12-11T00:48:15.059Z',
      'updatedAt': '2026-12-11T00:48:15.059Z',
      'status': 'SUBMITTED',
      'type': 'EXISTING_FAMILY',
      'channel': 'APP',
      'contactVerification': 'VERIFIED',
      'identityVerification': 'NOT_REQUIRED',
      'warningCount': id == 'r1' ? 1 : 0,
    };

/// Fake backend for the approvals screens.
class _Backend implements HttpClientAdapter {
  _Backend({required this.permissions, required this.detail});

  final List<String> permissions;
  Map<String, dynamic> detail;
  final List<String> log = <String>[];
  final Map<String, Object?> bodies = <String, Object?>{};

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
    if (o.method == 'POST') bodies[path] = o.data;
    switch (path) {
      case '/public/bootstrap':
        return _json(<String, dynamic>{'branding': null});
      case '/admin/me':
        return _json(<String, dynamic>{
          'id': 'a1',
          'name': 'Meena Rao',
          'email': 'meena@dmst.local',
          'isSuperAdmin': false,
          'role': 'Approval Officer',
          'permissions': permissions,
        });
      case '/admin/alerts':
        return _json(<String, dynamic>{'review': 2, 'verified': 0});
      case '/public/locations/districts':
        return _json(<String, dynamic>{'items': <dynamic>[]});
      case '/admin/approvals/counts':
        return _json(<String, dynamic>{
          'pending': 2,
          'contact': 4,
          'correction': 1,
          'verified': 3,
          'approved': 14,
          'rejected': 5,
        });
      case '/admin/approvals':
        return _json(<String, dynamic>{
          'items': <dynamic>[
            _row('r1', 'REG-2026-000031', 'Meghana Rao'),
            _row('r2', 'REG-2026-000032', 'Suresh Gowda'),
          ],
          'total': 2,
          'page': 1,
          'pageSize': 20,
        });
      case '/admin/approvals/r1':
        return _json(detail);
      case '/admin/approvals/r1/reject':
        detail = _detail(status: 'REJECTED');
        return _json(detail);
      case '/admin/approvals/r1/approve':
        detail = _detail(status: 'APPROVED');
        return _json(detail);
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
  required List<String> permissions,
  Map<String, dynamic>? detail,
  Size size = const Size(1440, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final _Backend backend = _Backend(
    permissions: permissions,
    detail: detail ?? _detail(),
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

/// Opens the review page of the first row. With only approvals
/// permissions the app lands on `/approvals`.
Future<void> _openFirst(WidgetTester tester) async {
  await tester.tap(find.text('REG-2026-000031'));
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.widgetWithText(DmstButton, label);

ReviewActions _gates(
  Map<String, dynamic> json, [
  List<String> perms = _allApprovalPerms,
]) => ReviewActions(ReviewRecord.fromJson(json), perms.contains);

void main() {
  group('ReviewActions', () {
    test('each action needs its own permission', () {
      final ReviewActions none = _gates(_detail(), const <String>[
        Perms.approvalsView,
      ]);
      expect(none.nothingOffered, isTrue);

      final ReviewActions noteOnly = _gates(_detail(), const <String>[
        Perms.approvalsView,
        Perms.approvalsNote,
      ]);
      expect(noteOnly.note.enabled, isTrue);
      expect(noteOnly.verify.visible, isFalse);
      expect(noteOnly.approve.visible, isFalse);
      expect(noteOnly.reject.visible, isFalse);
      expect(noteOnly.requestCorrection.visible, isFalse);

      final ReviewActions all = _gates(_detail());
      expect(all.verify.enabled, isTrue);
      expect(all.approve.enabled, isTrue);
      expect(all.reject.enabled, isTrue);
      expect(all.requestCorrection.enabled, isTrue);
    });

    test('the status decides which actions are offered', () {
      final ReviewActions verified = _gates(_detail(status: 'VERIFIED'));
      expect(verified.verify.visible, isFalse);
      expect(verified.approve.enabled, isTrue);
      expect(verified.requestCorrection.enabled, isTrue);

      final ReviewActions sentBack = _gates(
        _detail(status: 'CORRECTION_REQUESTED'),
      );
      expect(sentBack.verify.visible, isFalse);
      expect(sentBack.approve.visible, isFalse);
      expect(sentBack.requestCorrection.visible, isFalse);
      expect(sentBack.reject.enabled, isTrue);

      for (final String s in <String>['APPROVED', 'REJECTED']) {
        final ReviewActions done = _gates(_detail(status: s));
        expect(done.verify.visible, isFalse);
        expect(done.approve.visible, isFalse);
        expect(done.reject.visible, isFalse);
        expect(done.requestCorrection.visible, isFalse);
        expect(done.verifyMobile.visible, isFalse);
        expect(done.note.enabled, isTrue, reason: 'notes work in any status');
      }
    });

    test('workflow settings block verify and approve with a reason', () {
      final ReviewActions unverified = _gates(_detail(contact: 'UNVERIFIED'));
      expect(unverified.verify.visible, isTrue);
      expect(unverified.verify.enabled, isFalse);
      expect(unverified.verify.blockedReason, contains('mobile number'));
      expect(unverified.approve.enabled, isFalse);
      expect(unverified.reject.enabled, isTrue);
      expect(unverified.verifyMobile.enabled, isTrue);

      // The same record when the workflow does not require a verified mobile.
      final ReviewActions notRequired = _gates(
        _detail(contact: 'UNVERIFIED', requireContact: false),
      );
      expect(notRequired.verify.enabled, isTrue);
      expect(notRequired.approve.enabled, isTrue);

      final ReviewActions noMobile = _gates(
        _detail(contact: 'UNVERIFIED', mobile: null),
      );
      expect(noMobile.verifyMobile.enabled, isFalse);
      expect(noMobile.verifyMobile.blockedReason, contains('no mobile'));

      final ReviewActions identity = _gates(
        _detail(identityEnabled: true, identity: 'PENDING'),
      );
      expect(identity.identity.enabled, isTrue);
      expect(identity.verify.enabled, isTrue);
      expect(identity.approve.enabled, isFalse);
      expect(identity.approve.blockedReason, contains('identity'));
      expect(
        _gates(
          _detail(identityEnabled: true, identity: 'VERIFIED'),
        ).approve.enabled,
        isTrue,
      );
      expect(_gates(_detail()).identity.visible, isFalse);
    });

    test('four-eyes and officer-entered registrations', () {
      final ReviewActions own = _gates(_detail(canDecide: false));
      expect(own.verify.enabled, isFalse);
      expect(own.approve.enabled, isFalse);
      expect(own.reject.enabled, isFalse);
      expect(own.reject.blockedReason, contains('another officer'));

      final ReviewActions entered = _gates(_detail(channel: 'ADMIN'));
      expect(entered.requestCorrection.visible, isTrue);
      expect(entered.requestCorrection.enabled, isFalse);
      expect(entered.requestCorrection.blockedReason, contains('Edit'));
    });

    test('a registration knows its queue', () {
      ApprovalQueue queue(Map<String, dynamic> j) =>
          ReviewRecord.fromJson(j).queue;
      expect(queue(_detail()), ApprovalQueue.pending);
      expect(queue(_detail(contact: 'UNVERIFIED')), ApprovalQueue.contact);
      expect(queue(_detail(status: 'VERIFIED')), ApprovalQueue.verified);
      expect(
        queue(_detail(status: 'CORRECTION_REQUESTED')),
        ApprovalQueue.correction,
      );
      expect(ApprovalQueue.parse('verified'), ApprovalQueue.verified);
      expect(ApprovalQueue.parse(null), ApprovalQueue.pending);
      expect(ApprovalQueue.parse('nonsense'), ApprovalQueue.pending);
    });
  });

  testWidgets('approvals list shows the queues with counts and the rows', (
    WidgetTester tester,
  ) async {
    final _Backend backend = await _pump(
      tester,
      permissions: const <String>[Perms.approvalsView],
    );
    expect(backend.log, contains('GET /admin/approvals/counts'));
    expect(backend.log, contains('GET /admin/approvals'));
    for (final String tab in <String>[
      'Ready for review',
      'Mobile not verified',
      'Corrections',
      'Awaiting approval',
      'Approved',
      'Rejected',
    ]) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('14'), findsOneWidget);
    expect(find.text('REG-2026-000031'), findsOneWidget);
    expect(find.text('Meghana Rao'), findsOneWidget);
    expect(find.text('Suresh Gowda'), findsOneWidget);
    expect(find.text('1 warning'), findsOneWidget);
    expect(find.text('11 Dec 2026, 6:18 AM'), findsNWidgets(2));
    expect(find.text('1–2 of 2'), findsOneWidget);
  });

  testWidgets('review page hides every action without its permission', (
    WidgetTester tester,
  ) async {
    await _pump(tester, permissions: const <String>[Perms.approvalsView]);
    await _openFirst(tester);

    expect(find.text('Review REG-2026-000031'), findsOneWidget);
    expect(find.text('Possible duplicate'), findsOneWidget);
    expect(find.text('DMST-MYS-HNS-0001-03'), findsOneWidget);
    expect(
      find.text('Your role can view this registration but not act on it.'),
      findsOneWidget,
    );
    for (final String label in <String>[
      'Verify registration',
      'Approve registration',
      'Request correction',
      'Reject registration',
      'Add note',
      'Record identity verification',
      'Verify mobile number',
    ]) {
      expect(_button(label), findsNothing, reason: label);
    }
  });

  testWidgets('review page offers what permissions and status allow', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      permissions: _allApprovalPerms,
      detail: _detail(contact: 'UNVERIFIED', channel: 'ADMIN'),
    );
    await _openFirst(tester);

    // Mobile not verified while the workflow requires it: verify and approve
    // are shown but disabled, with the reason.
    expect(
      tester.widget<DmstButton>(_button('Verify registration')).onPressed,
      isNull,
    );
    expect(
      tester.widget<DmstButton>(_button('Approve registration')).onPressed,
      isNull,
    );
    expect(
      find.textContaining('Verify the mobile number first.'),
      findsNWidgets(2),
    );
    // Officer-entered: cannot be sent back.
    expect(
      tester.widget<DmstButton>(_button('Request correction')).onPressed,
      isNull,
    );
    expect(
      find.textContaining('Edit the registration instead.'),
      findsOneWidget,
    );
    // Still possible.
    expect(
      tester.widget<DmstButton>(_button('Verify mobile number')).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<DmstButton>(_button('Reject registration')).onPressed,
      isNotNull,
    );
    expect(_button('Add note'), findsOneWidget);
    // Identity verification is off in the workflow settings.
    expect(_button('Record identity verification'), findsNothing);
  });

  testWidgets('reject needs a reason, names the record, then offers the next', (
    WidgetTester tester,
  ) async {
    final _Backend backend = await _pump(
      tester,
      permissions: _allApprovalPerms,
    );
    await _openFirst(tester);

    await tester.tap(_button('Reject registration'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reject registration REG-2026-000031 for Meghana Rao?'),
      findsOneWidget,
    );

    // The confirm button stays disabled until 10 characters are typed.
    final Finder confirm = _button('Reject registration').last;
    expect(tester.widget<DmstButton>(confirm).onPressed, isNull);
    final Finder reason = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(reason, 'Too short');
    await tester.pumpAndSettle();
    expect(tester.widget<DmstButton>(confirm).onPressed, isNull);
    expect(backend.log.where((String l) => l.startsWith('POST')), isEmpty);

    await tester.enterText(reason, 'Not a resident of the taluk.');
    await tester.pumpAndSettle();
    final int alertsBefore = backend.log
        .where((String l) => l == 'GET /admin/alerts')
        .length;
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(backend.log, contains('POST /admin/approvals/r1/reject'));
    expect(backend.bodies['/admin/approvals/r1/reject'], <String, dynamic>{
      'reason': 'Not a resident of the taluk.',
    });
    // Toast and banner are named after the action; the record refreshed.
    expect(find.text('Registration rejected'), findsWidgets);
    expect(_button('Reject registration'), findsNothing);
    expect(_button('Approve registration'), findsNothing);
    expect(find.text('Not a resident of the taluk.'), findsWidgets);
    // Bell counts were refreshed and the next registration is offered.
    expect(
      backend.log.where((String l) => l == 'GET /admin/alerts').length,
      greaterThan(alertsBefore),
    );
    expect(find.text('Next in queue'), findsOneWidget);
  });

  testWidgets('list and review page lay out at 1024 px', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      permissions: _allApprovalPerms,
      size: const Size(1024, 768),
    );
    expect(find.text('REG-2026-000031'), findsOneWidget);
    await _openFirst(tester);
    expect(find.text('Review REG-2026-000031'), findsOneWidget);
    expect(_button('Approve registration'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
  });
}

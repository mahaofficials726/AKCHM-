import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart' show DmstButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'approvals_fake_backend.dart';

Map<String, dynamic> _item(String key, String label, String status) =>
    <String, dynamic>{
      'key': key,
      'label': label,
      'status': status,
      'note': status == 'FAILED' ? 'The number is switched off.' : null,
      'completedAt': status == 'DONE' ? '2026-12-12T03:48:20.805Z' : null,
      'updatedAt': '2026-12-12T03:48:20.807Z',
    };

final Map<String, Object> _routes = <String, Object>{
  'GET /admin/onboardings': <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{
        'memberId': 'm1',
        'memberCode': 'DMST-MDY-SRP-0001-02',
        'familyCode': 'DMST-MDY-SRP-0001',
        'fullName': 'Anand Rao',
        'location': 'Srirangapatna, Mandya',
        'status': 'FAILED',
        'done': 3,
        'totalSteps': 5,
        'approvedAt': '2026-11-19T11:48:15.059Z',
        'updatedAt': '2026-12-12T03:48:20.899Z',
      },
    ],
    'total': 1,
    'page': 1,
    'pageSize': 20,
    // A status with no members is absent from the object.
    'counts': <String, dynamic>{'COMPLETED': 5, 'FAILED': 1},
  },
  'GET /admin/onboardings/m1': <String, dynamic>{
    'member': <String, dynamic>{
      'id': 'm1',
      'memberCode': 'DMST-MDY-SRP-0001-02',
      'familyCode': 'DMST-MDY-SRP-0001',
      'isHead': false,
      'fullName': 'Anand Rao',
      'mobile': '9845013411',
      'email': null,
      'onboardingStatus': 'FAILED',
      'location': <String, dynamic>{'district': 'Mandya', 'village': null},
    },
    'registrationId': 'r9',
    'approvedAt': '2026-11-19T11:48:15.059Z',
    'items': <dynamic>[
      _item('ACCOUNT_ACCESS', 'Account access', 'DONE'),
      _item('WELCOME_SENT', 'Welcome communication', 'FAILED'),
      _item('FIRST_LOGIN', 'First sign-in', 'DONE'),
      _item('PROFILE_COMPLETED', 'Profile completed', 'DONE'),
      _item('POLICIES_ACKNOWLEDGED', 'Terms & privacy acknowledged', 'PENDING'),
    ],
    'accounts': <dynamic>[
      <String, dynamic>{
        'name': 'Savitha Rao',
        'mobile': '9845012304',
        'access': 'OWNER',
        'lastLoginAt': null,
      },
    ],
    'familyProgress': <dynamic>[
      <String, dynamic>{
        'id': 'm1',
        'memberCode': 'DMST-MDY-SRP-0001-02',
        'fullName': 'Anand Rao',
        'onboardingStatus': 'FAILED',
        'isHead': false,
      },
    ],
  },
};

Future<void> _openMember(WidgetTester tester) async {
  await tester.tap(find.text('Anand Rao'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('onboardings list renders rows from the API', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = await pumpAdmin(
      tester,
      permissions: const <String>[Perms.onboardingView],
      routes: _routes,
      size: const Size(1024, 768),
    );
    expect(backend.log, contains('GET /admin/onboardings'));
    expect(find.text('Anand Rao'), findsOneWidget);
    expect(find.text('DMST-MDY-SRP-0001-02'), findsOneWidget);
    expect(find.text('1–1 of 1'), findsOneWidget);
  });

  testWidgets('view-only officers see the checklist without actions', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.onboardingView],
      routes: _routes,
    );
    await _openMember(tester);
    expect(find.text('2. Welcome communication'), findsOneWidget);
    expect(find.text('5. Terms & privacy acknowledged'), findsOneWidget);
    expect(find.text('The number is switched off.'), findsOneWidget);
    expect(find.textContaining('but not change it'), findsOneWidget);
    for (final String label in <String>[
      'Send welcome message',
      'Resend welcome message',
      'Create app access',
      'Mark as done',
    ]) {
      expect(find.widgetWithText(DmstButton, label), findsNothing);
    }
  });

  testWidgets('onboarding.manage shows the checklist actions', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.onboardingView, Perms.onboardingManage],
      routes: _routes,
    );
    await _openMember(tester);
    expect(find.textContaining('but not change it'), findsNothing);
    expect(find.textContaining('welcome message'), findsWidgets);
    expect(find.text('Create app access'), findsOneWidget);
  });
}

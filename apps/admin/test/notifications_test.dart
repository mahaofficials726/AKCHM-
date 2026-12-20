import 'package:dio/dio.dart' show RequestOptions;
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart' show DmstButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'approvals_fake_backend.dart';

final Map<String, Object> _routes = <String, Object>{
  'GET /admin/notifications/templates': <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{
        'key': 'CORRECTION_REQUESTED',
        'name': 'Correction requested',
        'description':
            'Sent when an officer sends a registration back for correction.',
        'variables': <String>['name', 'regNo', 'reason', 'orgName'],
        'smsEnabled': true,
        'smsBody':
            '{{orgName}}: registration {{regNo}} for {{name}} needs a '
            'correction: {{reason}}.',
        'emailEnabled': false,
        'emailSubject': null,
        'emailBody': null,
        'pushEnabled': true,
        'pushTitle': 'Correction needed',
        'pushBody': '{{regNo}} for {{name}}: {{reason}}',
        'updatedAt': '2026-12-12T03:42:37.281Z',
      },
    ],
  },
  'GET /admin/notifications/support': <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{
        'id': 't1',
        'ticketNo': 'SR-000001',
        'accountId': 'acc1',
        'category': 'DATA_CORRECTION',
        'subject': 'Wrong date of birth for my son',
        'message': 'It should be 2004. How do I change it?',
        'status': 'OPEN',
        'adminReply': null,
        'createdAt': '2026-12-11T03:48:15.059Z',
        'updatedAt': '2026-12-12T03:48:24.689Z',
        'account': <String, dynamic>{
          'id': 'acc1',
          'displayName': 'Manjunath Hegde',
          'mobile': '9845012303',
          'email': null,
        },
      },
    ],
    'page': 1,
    'pageSize': 20,
    'total': 1,
    'pages': 1,
  },
  'GET /admin/notifications/outbox': <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{
        'id': 'o1',
        'channel': 'sms',
        'recipient': '••••••3411',
        'templateKey': 'ONBOARDING_WELCOME',
        'subject': null,
        'body': 'Welcome to DMST Community Trust, Anand Rao!',
        'status': 'FAILED',
        'provider': 'console',
        'error': 'Handset unreachable',
        'createdAt': '2026-12-09T03:48:15.059Z',
      },
    ],
    'page': 1,
    'pageSize': 20,
    'total': 1,
    'pages': 1,
  },
};

void main() {
  testWidgets('templates are read-only without notifications.templates', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.notificationsView],
      routes: _routes,
    );
    expect(find.text('Correction requested'), findsOneWidget);
    expect(find.text('SMS on'), findsOneWidget);
    expect(find.text('App notification on'), findsOneWidget);

    await tester.tap(find.text('Correction requested'));
    await tester.pumpAndSettle();
    expect(find.text('Preview with sample values'), findsOneWidget);
    // The preview fills the placeholders with sample values.
    expect(
      find.textContaining('REG-2026-000412 for Lakshmi Devi'),
      findsOneWidget,
    );
    expect(find.widgetWithText(DmstButton, 'Save template'), findsNothing);
    expect(find.textContaining('but not change it'), findsOneWidget);
  });

  testWidgets('template editor saves the whole template', (
    WidgetTester tester,
  ) async {
    Object? sent;
    final FakeBackend backend = await pumpAdmin(
      tester,
      permissions: const <String>[
        Perms.notificationsView,
        Perms.notificationsTemplates,
      ],
      routes: <String, Object>{
        ..._routes,
        'PUT /admin/notifications/templates/CORRECTION_REQUESTED':
            (RequestOptions o) {
              sent = o.data;
              return <String, dynamic>{
                ...(sent! as Map<String, dynamic>),
                'key': 'CORRECTION_REQUESTED',
                'updatedAt': '2026-12-12T05:00:00.000Z',
              };
            },
      },
      size: const Size(1024, 900),
    );
    await tester.tap(find.text('Correction requested'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(DmstButton, 'Save template'),
    );
    await tester.tap(find.widgetWithText(DmstButton, 'Save template'));
    await tester.pumpAndSettle();
    expect(
      backend.log,
      contains('PUT /admin/notifications/templates/CORRECTION_REQUESTED'),
    );
    final Map<String, dynamic> body = sent! as Map<String, dynamic>;
    expect(body['name'], 'Correction requested');
    expect(body['variables'], <String>['name', 'regNo', 'reason', 'orgName']);
    expect(body['smsEnabled'], isTrue);
    expect(body['emailEnabled'], isFalse);
    expect(body['emailBody'], isNull);
    expect(body['pushTitle'], 'Correction needed');
    expect(find.text('Template saved'), findsOneWidget);
  });

  testWidgets('support list renders; replying needs notifications.support', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.notificationsView],
      routes: _routes,
    );
    await tester.tap(find.text('Support requests'));
    await tester.pumpAndSettle();
    expect(find.text('SR-000001'), findsOneWidget);
    expect(find.text('Wrong date of birth for my son'), findsOneWidget);
    expect(find.text('Manjunath Hegde'), findsOneWidget);

    await tester.tap(find.text('Wrong date of birth for my son'));
    await tester.pumpAndSettle();
    expect(find.text('It should be 2004. How do I change it?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );
    expect(find.textContaining('but not answer'), findsOneWidget);
  });

  testWidgets('outbox lists messages with their status', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.notificationsView],
      routes: _routes,
      size: const Size(1024, 768),
    );
    await tester.tap(find.text('Outbox'));
    await tester.pumpAndSettle();
    expect(find.text('••••••3411'), findsOneWidget);
    expect(find.text('Handset unreachable'), findsOneWidget);
    expect(find.text('1–1 of 1'), findsOneWidget);
  });
}

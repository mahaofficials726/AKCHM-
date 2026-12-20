import 'dart:ui' show Size;

import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'registrations_test_support.dart';

Map<String, dynamic> _dashboard() => <String, dynamic>{
  'filters': <String, dynamic>{'from': '2026-12-10', 'to': '2026-12-12'},
  'kpis': <String, dynamic>{
    'totalMembers': 14,
    'totalFamilies': 6,
    'todayRegistrations': 3,
    'monthlyRegistrations': 20,
    'pendingApprovals': 13,
    'approvedRegistrations': 11,
    'rejectedRegistrations': 4,
    'onboardingCompleted': 5,
    'onboardingPending': 9,
  },
  'growth': <dynamic>[
    <String, dynamic>{'date': '2026-12-10', 'count': 2},
    <String, dynamic>{'date': '2026-12-11', 'count': 0},
    <String, dynamic>{'date': '2026-12-12', 'count': 3},
  ],
  'byDistrict': <dynamic>[
    <String, dynamic>{'id': 'd1', 'name': 'Mysuru', 'count': 8},
  ],
  'byTaluk': <dynamic>[
    <String, dynamic>{
      'id': 't1',
      'name': 'Hunsur',
      'district': 'Mysuru',
      'count': 8,
    },
  ],
  'latestRegistrations': <dynamic>[
    <String, dynamic>{
      'id': 'r35',
      'regNo': 'REG-2026-000035',
      'memberName': 'Naveen Shivanna',
      'memberCode': 'DMST-MDY-MDR-0003-03',
      'familyCode': 'DMST-MDY-MDR-0003',
      'location': 'Maddur, Mandya',
      'status': 'REJECTED',
      'submittedAt': '2026-12-12T03:52:01.152Z',
    },
  ],
  'latestApprovalActivity': <dynamic>[
    <String, dynamic>{
      'id': 'a1',
      'registrationId': 'r26',
      'regNo': 'REG-2026-000026',
      'memberName': 'Shantha Nagaraj',
      'action': 'CORRECTION_REQUESTED',
      'by': 'Super Admin',
      'reason': 'Please add the mobile number of the member.',
      'at': '2026-12-12T03:52:15.152Z',
    },
  ],
  'pendingActions': <String, dynamic>{
    'review': 6,
    'contact': 4,
    'correction': 2,
    'verified': 3,
    'onboardingPending': 9,
    'openTickets': 7,
  },
  'recentAdminActivity': <dynamic>[
    <String, dynamic>{
      'id': 'log1',
      'actor': 'Super Admin',
      'action': 'master.workflow',
      'summary': 'Updated workflow settings',
      'at': '2026-12-12T03:57:45.533Z',
    },
  ],
};

FakeBackend _backend() => FakeBackend(<String, FakeHandler>{
  ...locationHandlers(),
  'GET /admin/dashboard': (_) => _dashboard(),
  'GET /admin/search': (RequestOptions o) => o.uri.queryParameters['q'] == 'zzz'
      ? <String, dynamic>{'registrations': <dynamic>[], 'families': <dynamic>[]}
      : <String, dynamic>{
          'registrations': <dynamic>[
            <String, dynamic>{
              'id': 'r30',
              'regNo': 'REG-2026-000030',
              'memberName': 'Arjun Ramesh',
              'memberCode': 'DMST-MYS-TNP-0001-02',
              'status': 'SUBMITTED',
            },
          ],
          'families': <dynamic>[
            <String, dynamic>{
              'familyCode': 'DMST-MYS-HNS-0001',
              'location': 'Hunsur, Mysuru',
            },
          ],
        },
});

void main() {
  group('dashboard', () {
    testWidgets('an approval officer sees the review queues first and each '
        'tile opens its list', (WidgetTester tester) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/dashboard',
        permissions: const <String>[
          Perms.dashboardView,
          Perms.registrationsView,
          Perms.approvalsView,
        ],
        size: const Size(1440, 2200),
      );
      expect(find.text('Waiting for action'), findsOneWidget);
      expect(find.text('Ready for review'), findsOneWidget);
      expect(find.text('Awaiting approval'), findsOneWidget);
      expect(find.text('Mobile not verified'), findsOneWidget);
      expect(find.text('Corrections due'), findsOneWidget);
      // No onboarding or notifications permission: those tiles are hidden.
      expect(find.text('Onboarding pending'), findsNothing);
      expect(find.text('Open support requests'), findsNothing);
      // Trend, breakdown and activity.
      expect(find.text('Per day, 10 Dec 2026 to 12 Dec 2026'), findsOneWidget);
      expect(find.text('Hunsur, Mysuru'), findsOneWidget);
      expect(find.text('Naveen Shivanna'), findsOneWidget);
      expect(find.text('Updated workflow settings'), findsOneWidget);
      expect(find.text('See audit logs'), findsNothing);

      await tester.tap(find.text('Awaiting approval'));
      await tester.pumpAndSettle();
      expect(find.text('route: /approvals?queue=verified'), findsOneWidget);
    });

    testWidgets('without approvals access the queues open the registrations '
        'list; a report viewer sees no queue tiles', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/dashboard',
        permissions: const <String>[
          Perms.dashboardView,
          Perms.registrationsView,
          Perms.onboardingView,
        ],
        size: const Size(1024, 2600),
      );
      expect(find.text('Onboarding pending'), findsOneWidget);
      await tester.tap(find.text('Corrections due'));
      await tester.pumpAndSettle();
      // The registrations list takes over the queue filter from the URL.
      expect(find.text('All registrations'), findsOneWidget);
    });

    testWidgets('a report viewer sees figures but no queue tiles', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/dashboard',
        permissions: const <String>[Perms.dashboardView],
        size: const Size(1440, 2200),
      );
      expect(find.text('Waiting for action'), findsNothing);
      expect(find.text('Ready for review'), findsNothing);
      expect(find.text('Registrations submitted'), findsOneWidget);
      expect(find.text('See all registrations'), findsNothing);
    });

    testWidgets('a failed load can be retried', (WidgetTester tester) async {
      bool failing = true;
      await pumpAt(
        tester,
        backend: FakeBackend(<String, FakeHandler>{
          ...locationHandlers(),
          'GET /admin/dashboard': (_) {
            if (failing) {
              failing = false;
              return FakeError(500, 'INTERNAL', 'The server could not answer.');
            }
            return _dashboard();
          },
        }),
        location: '/dashboard',
        permissions: const <String>[Perms.dashboardView],
        size: const Size(1440, 2200),
      );
      expect(find.text('The server could not answer.'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Registrations submitted'), findsOneWidget);
    });
  });

  group('search', () {
    testWidgets('groups results by type and links each to its page', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/search?q=HNS',
        permissions: const <String>[Perms.registrationsView],
      );
      expect(find.text('Results for "HNS"'), findsOneWidget);
      expect(find.text('1 registration'), findsOneWidget);
      expect(find.text('Arjun Ramesh'), findsOneWidget);
      expect(
        find.text('REG-2026-000030, DMST-MYS-TNP-0001-02'),
        findsOneWidget,
      );
      expect(find.text('1 family'), findsOneWidget);
      await tester.tap(find.text('DMST-MYS-HNS-0001'));
      await tester.pumpAndSettle();
      expect(find.text('route: /families/DMST-MYS-HNS-0001'), findsOneWidget);
    });

    testWidgets('asks for two characters before calling the server', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = _backend();
      await pumpAt(
        tester,
        backend: backend,
        location: '/search?q=H',
        permissions: const <String>[Perms.registrationsView],
      );
      expect(find.text('Type at least 2 characters'), findsOneWidget);
      expect(backend.calls('GET /admin/search'), isEmpty);
    });

    testWidgets('says so when nothing matches, and when no text was given', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/search?q=zzz',
        permissions: const <String>[Perms.registrationsView],
      );
      expect(find.text('Nothing matches "zzz"'), findsOneWidget);
      expect(find.text('Search in all registrations'), findsOneWidget);
    });

    testWidgets('without a query it explains what can be searched', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        backend: _backend(),
        location: '/search',
        permissions: const <String>[Perms.registrationsView],
      );
      expect(find.text('Search registrations and families'), findsOneWidget);
    });
  });
}

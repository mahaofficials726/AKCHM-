import 'dart:ui' show Size;

import 'package:dio/dio.dart';
import 'package:dmst_admin/features/registrations/registrations_list_page.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'registrations_test_support.dart';

Map<String, dynamic> _row(String n, String name, String status) =>
    <String, dynamic>{
      'id': 'r$n',
      'regNo': 'REG-2026-00000$n',
      'familyCode': 'DMST-MYS-HNS-0001',
      'memberCode': 'DMST-MYS-HNS-0001-0$n',
      'memberName': name,
      'isHead': n == '1',
      'mobile': n == '1' ? '9845012301' : null,
      'location': <String, dynamic>{
        'district': 'Mysuru',
        'taluk': 'Hunsur',
        'village': null,
      },
      'submittedAt': '2026-12-11T00:48:15.059Z',
      'updatedAt': '2026-12-11T00:48:15.059Z',
      'status': status,
      'type': 'NEW_FAMILY',
      'channel': 'ADMIN',
      'contactVerification': 'UNVERIFIED',
      'identityVerification': 'NOT_REQUIRED',
      'warningCount': 0,
    };

FakeBackend _backend({bool fail = false, bool empty = false}) {
  bool failing = fail;
  return FakeBackend(<String, FakeHandler>{
    ...locationHandlers(),
    'GET /admin/registrations/counts': (_) => <String, dynamic>{
      'all': 35,
      'new': 9,
      'incomplete': 8,
      'families': 14,
      'members': 21,
      'drafts': 3,
    },
    'GET /admin/registrations': (RequestOptions o) {
      if (failing) {
        failing = false;
        return FakeError(500, 'INTERNAL', 'The server could not answer.');
      }
      final String? status = o.uri.queryParameters['status'];
      final List<Map<String, dynamic>> items = empty
          ? <Map<String, dynamic>>[]
          : <Map<String, dynamic>>[
              if (status == null || status == 'SUBMITTED')
                _row('1', 'Ramesh Gowda', 'SUBMITTED'),
              if (status == null || status == 'APPROVED')
                _row('2', 'Sunitha Ramesh', 'APPROVED'),
            ];
      // The real endpoint omits `pages`.
      return <String, dynamic>{
        'items': items,
        'total': items.length,
        'page': 1,
        'pageSize': 20,
      };
    },
  });
}

void main() {
  test('list query and URL parameters convert both ways', () {
    final ListQuery q = registrationsQueryFromUrl(<String, String>{
      'status': 'APPROVED',
      'districtId': 'd1',
      'from': '2026-12-01',
      'q': 'ramesh',
      'sort': 'memberName',
      'dir': 'asc',
      'page': '2',
      'view': 'bogus',
    });
    expect(q.filter('status'), 'APPROVED');
    expect(q.filter('from'), DateTime(2026, 12));
    expect(q.filter('view'), isNull, reason: 'unknown values are dropped');
    expect(q.sort, 'memberName');
    expect(q.dir, SortDir.asc);
    expect(q.page, 2);
    expect(registrationsQueryToUrl(q), <String, String>{
      'q': 'ramesh',
      'status': 'APPROVED',
      'districtId': 'd1',
      'from': '2026-12-01',
      'sort': 'memberName',
      'dir': 'asc',
      'page': '2',
    });
    // Defaults leave the URL clean.
    expect(
      registrationsQueryToUrl(registrationsQueryFromUrl(<String, String>{})),
      isEmpty,
    );
  });

  testWidgets('shows registrations with status, IDs and view counts', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = _backend();
    await pumpAt(
      tester,
      backend: backend,
      location: '/registrations',
      permissions: const <String>[Perms.registrationsView],
    );
    expect(find.text('All registrations'), findsOneWidget);
    expect(find.text('REG-2026-000001'), findsOneWidget);
    expect(find.text('Ramesh Gowda'), findsOneWidget);
    expect(find.text('Head of family, +91 98450 12301'), findsOneWidget);
    expect(find.text('DMST-MYS-HNS-0001-02'), findsOneWidget);
    expect(find.text('Hunsur, Mysuru'), findsNWidgets(2));
    expect(find.text('11 Dec 2026, 6:18 AM'), findsNWidgets(2));
    expect(find.text('Submitted'), findsWidgets);
    expect(find.text('Approved'), findsWidgets);
    expect(find.text('1–2 of 2'), findsOneWidget);
    expect(find.byTooltip('Mobile number not verified'), findsOneWidget);
    // Without registrations.create there is no way to start one.
    expect(find.text('New registration'), findsNothing);
    final RequestOptions first = backend
        .calls('GET /admin/registrations')
        .first;
    expect(first.uri.queryParameters['sort'], 'submittedAt');
    expect(first.uri.queryParameters['dir'], 'desc');
  });

  testWidgets('a deep link filters the list and the list follows the URL', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = _backend();
    final GoRouter router = await pumpAt(
      tester,
      backend: backend,
      location: '/registrations?status=APPROVED',
      permissions: const <String>[
        Perms.registrationsView,
        Perms.registrationsCreate,
      ],
    );
    expect(find.text('Sunitha Ramesh'), findsOneWidget);
    expect(find.text('Ramesh Gowda'), findsNothing);
    expect(
      backend
          .calls('GET /admin/registrations')
          .last
          .uri
          .queryParameters['status'],
      'APPROVED',
    );
    expect(find.text('Clear filters'), findsOneWidget);
    expect(find.text('New registration'), findsOneWidget);

    router.go('/registrations?status=SUBMITTED');
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Gowda'), findsOneWidget);
    expect(find.text('Sunitha Ramesh'), findsNothing);

    // Clearing the filters cleans the URL too.
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/registrations');
    expect(find.text('Sunitha Ramesh'), findsOneWidget);

    await tester.tap(find.text('Ramesh Gowda'));
    await tester.pumpAndSettle();
    expect(find.text('route: /registrations/r1'), findsOneWidget);
  });

  testWidgets('a failed load says why and can be retried', (
    WidgetTester tester,
  ) async {
    await pumpAt(
      tester,
      backend: _backend(fail: true),
      location: '/registrations',
      permissions: const <String>[Perms.registrationsView],
    );
    expect(find.text('The server could not answer.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Gowda'), findsOneWidget);
  });

  testWidgets('an empty registry offers the next step', (
    WidgetTester tester,
  ) async {
    await pumpAt(
      tester,
      backend: _backend(empty: true),
      location: '/registrations',
      permissions: const <String>[
        Perms.registrationsView,
        Perms.registrationsCreate,
      ],
      size: const Size(1024, 900),
    );
    expect(find.text('No registrations yet'), findsOneWidget);
    // Header button and empty-state button.
    expect(find.text('New registration'), findsNWidgets(2));
  });
}

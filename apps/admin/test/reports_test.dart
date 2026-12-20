import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart' show DmstButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'approvals_fake_backend.dart';

final Map<String, Object> _routes = <String, Object>{
  'GET /admin/reports': <String, dynamic>{
    'items': <dynamic>[
      <String, dynamic>{
        'type': 'members',
        'title': 'Total member report',
        'group': 'Members',
      },
      <String, dynamic>{
        'type': 'district',
        'title': 'District-wise report',
        'group': 'Location',
      },
    ],
  },
  'GET /admin/reports/members': <String, dynamic>{
    'type': 'members',
    'title': 'Total member report',
    'summary': <dynamic>[
      <String, dynamic>{'label': 'Approved members', 'value': 14},
      <String, dynamic>{'label': 'Families', 'value': 6},
    ],
    'chart': null,
    'columns': <dynamic>[
      <String, dynamic>{'key': 'memberCode', 'label': 'Member ID'},
      <String, dynamic>{'key': 'fullName', 'label': 'Name'},
      <String, dynamic>{'key': 'dateOfBirth', 'label': 'Date of birth'},
      <String, dynamic>{'key': 'mobile', 'label': 'Mobile'},
    ],
    'rows': <dynamic>[
      <String, dynamic>{
        'memberCode': 'DMST-MDY-MDR-0001-01',
        'fullName': 'Manjunath Hegde',
        'dateOfBirth': '1971-07-19',
        'mobile': '••••••2303',
        'ignored': true,
      },
    ],
    'total': 14,
    'page': 1,
    'pageSize': 25,
  },
  'GET /admin/reports/district': <String, dynamic>{
    'type': 'district',
    'title': 'District-wise members',
    'summary': <dynamic>[
      <String, dynamic>{'label': 'Largest group', 'value': 'Mandya'},
    ],
    'chart': <String, dynamic>{
      'kind': 'bar',
      'series': <dynamic>[
        <String, dynamic>{'label': 'Mandya', 'value': 6},
      ],
    },
    'columns': <dynamic>[
      <String, dynamic>{'key': 'label', 'label': 'District'},
      <String, dynamic>{'key': 'members', 'label': 'Members', 'numeric': true},
    ],
    'rows': <dynamic>[
      <String, dynamic>{'label': 'Mandya', 'members': 6},
    ],
    'total': 1,
    'page': 1,
    'pageSize': 1,
  },
};

void main() {
  testWidgets('catalogue lists the reports; a viewer cannot export', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = await pumpAdmin(
      tester,
      permissions: const <String>[Perms.reportsView],
      routes: _routes,
    );
    expect(find.text('Members'), findsOneWidget);
    expect(find.text('Total member report'), findsOneWidget);
    expect(find.text('District-wise report'), findsOneWidget);

    await tester.tap(find.text('Total member report'));
    await tester.pumpAndSettle();
    expect(backend.queries['GET /admin/reports/members'], <String, String>{
      'page': '1',
      'pageSize': '25',
    });
    expect(find.text('Approved members'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('DMST-MDY-MDR-0001-01'), findsOneWidget);
    expect(find.text('Manjunath Hegde'), findsOneWidget);
    expect(find.text('19 Jul 1971'), findsOneWidget);
    expect(find.widgetWithText(DmstButton, 'Export to Excel'), findsNothing);
    expect(find.text('Include contact details in the export'), findsNothing);
  });

  testWidgets('export needs reports.export; contact details need more', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[Perms.reportsView, Perms.reportsExport],
      routes: _routes,
    );
    await tester.tap(find.text('Total member report'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(DmstButton, 'Export to Excel'), findsOneWidget);
    expect(find.text('Other formats'), findsOneWidget);
    expect(find.text('Include contact details in the export'), findsNothing);
  });

  testWidgets('sensitive export option and grouped report at 1024 px', (
    WidgetTester tester,
  ) async {
    await pumpAdmin(
      tester,
      permissions: const <String>[
        Perms.reportsView,
        Perms.reportsExport,
        Perms.reportsExportSensitive,
      ],
      routes: _routes,
      size: const Size(1024, 768),
    );
    await tester.tap(find.text('Total member report'));
    await tester.pumpAndSettle();
    expect(find.text('Include contact details in the export'), findsOneWidget);

    await tester.tap(find.text('Reports').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('District-wise report'));
    await tester.pumpAndSettle();
    expect(find.text('District-wise members'), findsOneWidget);
    expect(find.text('Breakdown'), findsOneWidget);
    // Grouped reports ignore search and have no contact column.
    expect(find.text('Search by name or Member ID'), findsNothing);
    expect(find.text('Include contact details in the export'), findsNothing);
  });
}

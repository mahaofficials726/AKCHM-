import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('maps backend statuses to tone and sentence-case label', () {
    const Map<String, (DmstTone, String)> expected =
        <String, (DmstTone, String)>{
      'SUBMITTED': (DmstTone.info, 'Submitted'),
      'CORRECTION_REQUESTED': (DmstTone.warning, 'Correction requested'),
      'VERIFIED': (DmstTone.success, 'Verified'),
      'APPROVED': (DmstTone.success, 'Approved'),
      'REJECTED': (DmstTone.danger, 'Rejected'),
      'PENDING': (DmstTone.warning, 'Pending'),
      'ACTIVE': (DmstTone.success, 'Active'),
      'INACTIVE': (DmstTone.neutral, 'Inactive'),
      'DISABLED': (DmstTone.neutral, 'Disabled'),
      'UNVERIFIED': (DmstTone.neutral, 'Not verified'),
      'NOT_REQUIRED': (DmstTone.neutral, 'Not required'),
      'FAILED': (DmstTone.danger, 'Failed'),
      'NOT_STARTED': (DmstTone.neutral, 'Not started'),
      'IN_PROGRESS': (DmstTone.info, 'In progress'),
      'COMPLETED': (DmstTone.success, 'Completed'),
      'DONE': (DmstTone.success, 'Done'),
      'SKIPPED': (DmstTone.neutral, 'Skipped'),
      'DRAFT': (DmstTone.neutral, 'Draft'),
      'PUBLISHED': (DmstTone.success, 'Published'),
      'ARCHIVED': (DmstTone.neutral, 'Archived'),
      'OPEN': (DmstTone.info, 'Open'),
      'RESOLVED': (DmstTone.success, 'Resolved'),
      'CLOSED': (DmstTone.neutral, 'Closed'),
    };
    expected.forEach((String status, (DmstTone, String) want) {
      final DmstStatusStyle got = DmstStatusChip.describe(status);
      expect(got.tone, want.$1, reason: status);
      expect(got.label, want.$2, reason: status);
    });
  });

  test('accepts any casing and separators; unknown values are neutral', () {
    for (final String s in <String>[
      'correction_requested',
      'Correction Requested',
      'correction-requested',
      'correctionRequested',
      ' CORRECTION_REQUESTED ',
    ]) {
      expect(DmstStatusChip.describe(s).label, 'Correction requested');
      expect(DmstStatusChip.describe(s).tone, DmstTone.warning);
    }
    final DmstStatusStyle unknown = DmstStatusChip.describe('ON_HOLD_BY_ADMIN');
    expect(unknown.tone, DmstTone.neutral);
    expect(unknown.label, 'On hold by admin');
    expect(DmstStatusChip.describe('').label, 'Unknown');
  });

  testWidgets('always renders text, coloured by tone, in both themes',
      (tester) async {
    for (final bool dark in <bool>[false, true]) {
      await tester.pumpWidget(
        host(
          const Column(
            children: <Widget>[
              DmstStatusChip('APPROVED'),
              DmstStatusChip('REJECTED', label: 'Rejected by officer'),
              DmstStatusChip.tone(label: 'Awaiting payment', tone: DmstTone.warning),
            ],
          ),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Rejected by officer'), findsOneWidget);
      expect(find.text('Awaiting payment'), findsOneWidget);

      final BuildContext context = tester.element(find.text('Approved'));
      final DmstTokens t = context.dmst;
      Color chipFill(String label) => (tester
              .widget<Container>(
                find
                    .ancestor(
                      of: find.text(label),
                      matching: find.byType(Container),
                    )
                    .first,
              )
              .decoration! as BoxDecoration)
          .color!;
      expect(chipFill('Approved'), t.successSoft);
      expect(chipFill('Rejected by officer'), t.dangerSoft);
      expect(chipFill('Awaiting payment'), t.warningSoft);
      expect(
        tester.widget<Text>(find.text('Approved')).style!.color,
        t.onSoft(t.success),
      );
    }
  });
}

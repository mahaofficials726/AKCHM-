import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  DmstConfirmResult? result;

  Widget launcher({
    bool destructive = false,
    bool requireReason = false,
    bool allowReason = false,
    int reasonMinLength = 1,
  }) =>
      host(
        Builder(
          builder: (BuildContext context) => DmstButton(
            label: 'Open',
            onPressed: () async {
              result = await confirmDmst(
                context,
                title: 'Reject registration R-00412 for Lakshmi Devi?',
                message: 'The family is told why.',
                confirmLabel: 'Reject registration',
                destructive: destructive,
                requireReason: requireReason,
                allowReason: allowReason,
                reasonMinLength: reasonMinLength,
              );
            },
          ),
        ),
      );

  setUp(() => result = null);

  testWidgets('confirm returns confirmed with no reason', (tester) async {
    await tester.pumpWidget(launcher());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reject registration R-00412 for Lakshmi Devi?'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(result!.confirmed, isTrue);
    expect(result!.reason, isNull);
  });

  testWidgets('cancel and barrier dismiss return not confirmed',
      (tester) async {
    await tester.pumpWidget(launcher(destructive: true));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result!.confirmed, isFalse);

    result = null;
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(result!.confirmed, isFalse);
    expect(result!.reason, isNull);
  });

  testWidgets('required reason blocks confirm until typed and is returned',
      (tester) async {
    await tester.pumpWidget(
      launcher(destructive: true, requireReason: true, reasonMinLength: 5),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Enter at least 5 characters.'), findsOneWidget);

    // Disabled: tapping does nothing and the dialog stays open.
    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.byType(DmstDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  abc ');
    await tester.pump();
    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.enterText(find.byType(TextField), '  Photo is unclear  ');
    await tester.pump();
    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(result!.confirmed, isTrue);
    expect(result!.reason, 'Photo is unclear');
    expect(find.byType(DmstDialog), findsNothing);
  });

  testWidgets('optional reason can be left empty', (tester) async {
    await tester.pumpWidget(launcher(allowReason: true));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(result!.confirmed, isTrue);
    expect(result!.reason, isNull);
  });
}

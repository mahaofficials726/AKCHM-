import 'package:dmst_member/shared/widgets/exit_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('back on a root screen asks before exiting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ExitGuard(child: Scaffold(body: Text('Home')))),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Are you sure you want to exit?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Are you sure you want to exit?'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('onBack can handle the press without asking', (
    WidgetTester tester,
  ) async {
    int handled = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ExitGuard(
          onBack: () {
            handled++;
            return true;
          },
          child: const Scaffold(body: Text('Services')),
        ),
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(handled, 1);
    expect(find.text('Are you sure you want to exit?'), findsNothing);
  });
}

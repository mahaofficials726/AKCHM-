import 'package:dmst_ui/dmst_ui.dart';
import 'package:example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final Size size in const <Size>[Size(1440, 900), Size(390, 844)]) {
    testWidgets('gallery builds in light and dark at ${size.width.toInt()} px',
        (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const GalleryApp(networkImages: false));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.byType(DmstPageHeader), findsOneWidget);
      expect(Theme.of(tester.element(find.byType(GalleryPage))).brightness,
          Brightness.light);

      await tester.tap(find.text('Dark'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(Theme.of(tester.element(find.byType(GalleryPage))).brightness,
          Brightness.dark);
    });
  }
}

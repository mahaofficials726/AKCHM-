import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const List<DmstOption<int>> _districts = <DmstOption<int>>[
  DmstOption<int>(value: 1, label: 'Chennai'),
  DmstOption<int>(value: 2, label: 'Coimbatore'),
  DmstOption<int>(value: 3, label: 'Madurai'),
];

void main() {
  testWidgets('filters fixed options and reports the choice', (tester) async {
    int? value;
    DmstOption<int>? option;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstSearchSelect<int>(
            label: 'District',
            hint: 'Select district',
            options: _districts,
            value: value,
            onChanged: (int? v) => setState(() => value = v),
            onOptionSelected: (DmstOption<int>? o) => option = o,
            clearable: true,
          ),
        ),
      ),
    );
    expect(find.text('Select district'), findsOneWidget);

    await tester.tap(find.text('Select district'));
    await tester.pumpAndSettle();
    expect(find.text('Chennai'), findsOneWidget);
    expect(find.text('Madurai'), findsOneWidget);
    // Wide layout: an overlay, not a bottom sheet.
    expect(find.byType(BottomSheet), findsNothing);

    await tester.enterText(find.byType(TextField), 'c');
    await tester.pump();
    expect(find.text('Chennai'), findsOneWidget);
    expect(find.text('Coimbatore'), findsOneWidget);
    expect(find.text('Madurai'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No matches found'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'coim');
    await tester.pump();
    await tester.tap(find.text('Coimbatore'));
    await tester.pumpAndSettle();
    expect(value, 2);
    expect(option?.label, 'Coimbatore');
    expect(find.text('Coimbatore'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byTooltip('Clear selection'));
    await tester.pumpAndSettle();
    expect(value, isNull);
    expect(option, isNull);
    expect(find.text('Select district'), findsOneWidget);
  });

  testWidgets('async loader: loading, debounced search, chosen label',
      (tester) async {
    final List<String> queries = <String>[];
    Future<List<DmstOption<int>>> loader(String q) async {
      queries.add(q);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return _districts
          .where((DmstOption<int> o) =>
              o.label.toLowerCase().contains(q.toLowerCase()))
          .toList();
    }

    int? value;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstSearchSelect<int>(
            label: 'District',
            loader: loader,
            value: value,
            onChanged: (int? v) => setState(() => value = v),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Select'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.bySemanticsLabel('Loading options'), findsOneWidget);
    expect(queries, <String>['']);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Chennai'), findsOneWidget);

    // Typing is debounced: one request for the final text.
    await tester.enterText(find.byType(TextField), 'm');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'mad');
    await tester.pump(const Duration(milliseconds: 100));
    expect(queries, <String>['']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(queries, <String>['', 'mad']);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Madurai'), findsOneWidget);
    expect(find.text('Chennai'), findsNothing);

    await tester.tap(find.text('Madurai'));
    await tester.pumpAndSettle();
    expect(value, 3);
    // The label of an async choice is remembered by the field.
    expect(find.text('Madurai'), findsOneWidget);
  });

  testWidgets('async loader failure offers a retry', (tester) async {
    int calls = 0;
    Future<List<DmstOption<int>>> loader(String q) async {
      calls++;
      if (calls == 1) throw StateError('offline');
      return _districts;
    }

    await tester.pumpWidget(
      host(
        DmstSearchSelect<int>(
          loader: loader,
          value: null,
          onChanged: (int? _) {},
        ),
      ),
    );
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Chennai'), findsOneWidget);
  });

  testWidgets('valueLabel shows for a server value not in options',
      (tester) async {
    await tester.pumpWidget(
      host(
        DmstSearchSelect<int>(
          loader: (String q) async => _districts,
          value: 42,
          valueLabel: 'Salem',
          onChanged: (int? _) {},
        ),
      ),
    );
    expect(find.text('Salem'), findsOneWidget);
  });

  testWidgets('opens a bottom sheet on narrow widths', (tester) async {
    setViewSize(tester, const Size(390, 800));
    int? value;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstSearchSelect<int>(
            label: 'District',
            options: _districts,
            value: value,
            onChanged: (int? v) => setState(() => value = v),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tap(find.text('Chennai'));
    await tester.pumpAndSettle();
    expect(value, 1);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('dropdown picks a value and validates in a form',
      (tester) async {
    final GlobalKey<FormState> form = GlobalKey<FormState>();
    int? value;
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) =>
                DmstDropdown<int>(
              label: 'District',
              items: _districts,
              value: value,
              onChanged: (int? v) => setState(() => value = v),
              validator: (int? v) => v == null ? 'Select a district.' : null,
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Select a district.'), findsOneWidget);

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Madurai'));
    await tester.pumpAndSettle();
    expect(value, 3);
    expect(form.currentState!.validate(), isTrue);
    await tester.pump();
    expect(find.text('Select a district.'), findsNothing);
  });
}

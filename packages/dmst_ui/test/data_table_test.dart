import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Member {
  const _Member(this.id, this.name, this.age);
  final String id;
  final String name;
  final int age;
}

const List<_Member> _members = <_Member>[
  _Member('M-001', 'Lakshmi Devi', 41),
  _Member('M-002', 'Ravi Kumar', 36),
  _Member('M-003', 'Anitha Rao', 29),
];

final List<DmstColumn<_Member>> _columns = <DmstColumn<_Member>>[
  DmstColumn<_Member>.text(
    label: 'Member ID',
    text: (_Member m) => m.id,
    width: 140,
  ),
  DmstColumn<_Member>.text(
    label: 'Name',
    text: (_Member m) => m.name,
    sortKey: 'name',
    flex: 2,
  ),
  DmstColumn<_Member>(
    label: 'Age',
    cell: (BuildContext context, _Member m) => Text('${m.age}'),
    sortKey: 'age',
    numeric: true,
    width: 100,
  ),
];

void main() {
  testWidgets('renders headers in caps and row cells', (tester) async {
    await tester.pumpWidget(
      host(DmstDataTable<_Member>(columns: _columns, rows: _members)),
    );
    expect(find.text('MEMBER ID'), findsOneWidget);
    expect(find.text('NAME'), findsOneWidget);
    expect(find.text('Lakshmi Devi'), findsOneWidget);
    expect(find.text('M-003'), findsOneWidget);
    // No footer without total + onPageChanged.
    expect(find.byType(DmstPagination), findsNothing);
  });

  testWidgets('sortable headers report controlled sort changes',
      (tester) async {
    final List<DmstSort> calls = <DmstSort>[];
    DmstSort? sort;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstDataTable<_Member>(
            columns: _columns,
            rows: _members,
            sort: sort,
            onSortChanged: (DmstSort s) {
              calls.add(s);
              setState(() => sort = s);
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('NAME'));
    await tester.pump();
    expect(calls.last, const DmstSort('name'));

    await tester.tap(find.text('NAME'));
    await tester.pump();
    expect(calls.last, const DmstSort('name', ascending: false));

    await tester.tap(find.text('AGE'));
    await tester.pump();
    expect(calls.last, const DmstSort('age'));

    // A column without a sort key is inert.
    await tester.tap(find.text('MEMBER ID'));
    await tester.pump();
    expect(calls, hasLength(3));
  });

  testWidgets('pagination footer reports page and page size', (tester) async {
    final List<int> pages = <int>[];
    final List<int> sizes = <int>[];
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: _members,
          page: 2,
          pageSize: 20,
          total: 45,
          onPageChanged: pages.add,
          onPageSizeChanged: sizes.add,
        ),
      ),
    );
    expect(find.text('21–40 of 45'), findsOneWidget);
    expect(find.text('Page 2 of 3'), findsOneWidget);
    expect(find.text('Rows per page'), findsOneWidget);

    await tester.tap(find.byTooltip('Next page'));
    await tester.tap(find.byTooltip('Previous page'));
    expect(pages, <int>[3, 1]);

    await tester.tap(find.byTooltip('Rows per page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('50').last);
    await tester.pumpAndSettle();
    expect(sizes, <int>[50]);
  });

  testWidgets('previous is disabled on the first page, next on the last',
      (tester) async {
    final List<int> pages = <int>[];
    Widget table(int page) => host(
          DmstDataTable<_Member>(
            columns: _columns,
            rows: _members,
            page: page,
            pageSize: 20,
            total: 45,
            onPageChanged: pages.add,
          ),
        );
    await tester.pumpWidget(table(1));
    await tester.tap(find.byTooltip('Previous page'));
    expect(pages, isEmpty);
    // No page-size callback: the menu is hidden.
    expect(find.text('Rows per page'), findsNothing);

    await tester.pumpWidget(table(3));
    expect(find.text('41–45 of 45'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    expect(pages, isEmpty);
  });

  testWidgets('selection toggles rows and select-all by row id',
      (tester) async {
    Set<Object> selected = <Object>{'M-900'};
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstDataTable<_Member>(
            columns: _columns,
            rows: _members,
            rowId: (_Member m) => m.id,
            selectable: true,
            selectedIds: selected,
            onSelectionChanged: (Set<Object> s) =>
                setState(() => selected = s),
            total: 3,
            onPageChanged: (int _) {},
          ),
        ),
      ),
    );
    expect(find.byType(Checkbox), findsNWidgets(4));
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).at(2));
    await tester.pump();
    expect(selected, <Object>{'M-900', 'M-002'});

    // Header checkbox selects the whole page and keeps other pages' ids.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(selected, <Object>{'M-900', 'M-001', 'M-002', 'M-003'});
    expect(find.text('4 selected'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(selected, <Object>{'M-900'});
  });

  testWidgets('row tap reports the row', (tester) async {
    _Member? tapped;
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: _members,
          onRowTap: (_Member m) => tapped = m,
        ),
      ),
    );
    await tester.tap(find.text('Ravi Kumar'));
    expect(tapped?.id, 'M-002');
  });

  testWidgets('loading shows skeleton rows instead of the empty state',
      (tester) async {
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: const <_Member>[],
          loading: true,
          skeletonRows: 5,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel('Loading rows'), findsOneWidget);
    expect(find.byType(DmstSkeleton), findsNWidgets(15));
    expect(find.text('No records found'), findsNothing);
  });

  testWidgets('skeleton does not animate when reduce-motion is on',
      (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: host(
          DmstDataTable<_Member>(
            columns: _columns,
            rows: const <_Member>[],
            loading: true,
          ),
        ),
      ),
    );
    // Settles only if nothing keeps scheduling frames.
    await tester.pumpAndSettle();
    expect(find.byType(DmstSkeleton), findsWidgets);
  });

  testWidgets('empty state: default text and custom slot', (tester) async {
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(columns: _columns, rows: const <_Member>[]),
      ),
    );
    expect(find.text('No records found'), findsOneWidget);

    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: const <_Member>[],
          emptyState: const DmstEmptyState(
            title: 'No drafts yet',
            message: 'Registrations started but not submitted appear here.',
          ),
        ),
      ),
    );
    expect(find.text('No drafts yet'), findsOneWidget);
    expect(find.text('No records found'), findsNothing);
  });

  testWidgets('error state shows the message and retries', (tester) async {
    int retries = 0;
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: _members,
          errorMessage: 'The members could not be loaded.',
          onRetry: () => retries++,
        ),
      ),
    );
    expect(find.text('The members could not be loaded.'), findsOneWidget);
    expect(find.text('Lakshmi Devi'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('scrolls horizontally on narrow widths without overflow',
      (tester) async {
    setViewSize(tester, const Size(320, 640));
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: _members,
          selectable: true,
          total: 3,
          onPageChanged: (int _) {},
          onPageSizeChanged: (int _) {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final Finder scroller = find.byWidgetPredicate(
      (Widget w) =>
          w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
    );
    expect(scroller, findsOneWidget);
    await tester.drag(scroller, const Offset(-150, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the header visible while rows scroll in a bounded box',
      (tester) async {
    final List<_Member> many = <_Member>[
      for (int i = 0; i < 60; i++) _Member('M-$i', 'Member $i', 20 + i),
    ];
    await tester.pumpWidget(
      host(
        SizedBox(
          height: 320,
          child: DmstDataTable<_Member>(
            columns: _columns,
            rows: many,
            total: 60,
            onPageChanged: (int _) {},
          ),
        ),
      ),
    );
    expect(find.text('Member 59'), findsNothing);
    await tester.drag(find.text('Member 2'), const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(find.text('Member 59'), findsOneWidget);
    expect(find.text('NAME'), findsOneWidget);
    expect(find.text('Page 1 of 3'), findsOneWidget);
  });

  testWidgets('shrink-wraps inside a scroll view', (tester) async {
    await tester.pumpWidget(
      host(
        DmstDataTable<_Member>(
          columns: _columns,
          rows: _members,
          total: 3,
          onPageChanged: (int _) {},
        ),
        scroll: true,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Anitha Rao'), findsOneWidget);
    expect(find.text('1–3 of 3'), findsOneWidget);
  });

  test('DmstPagination.pageCount', () {
    expect(DmstPagination.pageCount(0, 20), 1);
    expect(DmstPagination.pageCount(20, 20), 1);
    expect(DmstPagination.pageCount(21, 20), 2);
    expect(DmstPagination.pageCount(45, 20), 3);
  });
}

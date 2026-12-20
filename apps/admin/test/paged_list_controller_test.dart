import 'dart:async';

import 'package:dmst_admin/shared/errors.dart';
import 'package:dmst_admin/shared/paged_list_controller.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Paged<String> _page(ListQuery q, {int total = 45}) => Paged<String>(
  items: <String>['${q.search}#${q.page}'],
  page: q.page,
  pageSize: q.pageSize,
  total: total,
  pages: (total / q.pageSize).ceil(),
);

void main() {
  late List<ListQuery> calls;
  late ProviderContainer container;

  PagedListProvider<String> make(
    Future<Paged<String>> Function(ListQuery q) fetch,
  ) => pagedListProvider<String>((Ref ref, ListQuery q) {
    calls.add(q);
    return fetch(q);
  });

  setUp(() {
    calls = <ListQuery>[];
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  PagedListController<String> open(PagedListProvider<String> p) {
    container.listen(p, (_, _) {});
    return container.read(p.notifier);
  }

  test('loads the first page on creation', () async {
    final PagedListProvider<String> p = make((ListQuery q) async => _page(q));
    open(p);
    expect(container.read(p).isLoading, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(p).items, <String>['#1']);
    expect(calls.single, const ListQuery());
  });

  test('search is debounced and resets the page', () async {
    final PagedListProvider<String> p = make((ListQuery q) async => _page(q));
    final PagedListController<String> c = open(p);
    await Future<void>.delayed(Duration.zero);
    c.setPage(3);
    await Future<void>.delayed(Duration.zero);

    c.setSearch('l');
    c.setSearch('la');
    c.setSearch('lak');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(calls, hasLength(2), reason: 'no request while typing');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(calls, hasLength(3));
    expect(calls.last.search, 'lak');
    expect(calls.last.page, 1);
    expect(container.read(p).items, <String>['lak#1']);
  });

  test('filters, sort and paging each trigger one request', () async {
    final PagedListProvider<String> p = make((ListQuery q) async => _page(q));
    final PagedListController<String> c = open(p);
    await Future<void>.delayed(Duration.zero);

    c.setFilter('status', 'APPROVED');
    expect(calls.last.filters, <String, Object?>{'status': 'APPROVED'});
    c.setFilter('status', 'APPROVED'); // unchanged: no request
    expect(calls, hasLength(2));

    c.setSort('regNo');
    expect(calls.last.sort, 'regNo');
    expect(calls.last.dir, SortDir.asc);
    c.setSort('regNo');
    expect(calls.last.dir, SortDir.desc);

    c.setPage(2);
    expect(calls.last.page, 2);
    c.setFilters(<String, Object?>{'districtId': 'd1', 'talukId': null});
    expect(calls.last.page, 1);
    expect(calls.last.filters, <String, Object?>{
      'status': 'APPROVED',
      'districtId': 'd1',
    });

    c.setPageSize(50);
    expect(calls.last.pageSize, 50);
    c.clearFilters();
    expect(calls.last.hasCriteria, isFalse);
    final int before = calls.length;
    await c.refresh();
    expect(calls, hasLength(before + 1));
  });

  test('a slow, outdated response never replaces a newer one', () async {
    final Map<int, Completer<Paged<String>>> pending =
        <int, Completer<Paged<String>>>{};
    final PagedListProvider<String> p = make((ListQuery q) {
      final Completer<Paged<String>> c = Completer<Paged<String>>();
      pending[q.page] = c;
      return c.future;
    });
    final PagedListController<String> c = open(p);
    c.setPage(2);
    pending[2]!.complete(_page(const ListQuery(page: 2)));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(p).items, <String>['#2']);
    pending[1]!.complete(_page(const ListQuery()));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(p).items, <String>['#2']);
  });

  test(
    'errors are exposed as ApiException and previous rows stay while reloading',
    () async {
      bool fail = false;
      final PagedListProvider<String> p = make((ListQuery q) async {
        if (fail) throw const ApiException.network();
        return _page(q);
      });
      final PagedListController<String> c = open(p);
      await Future<void>.delayed(Duration.zero);

      fail = true;
      final Future<void> reload = c.refresh();
      expect(container.read(p).isLoading, isTrue);
      expect(container.read(p).items, <String>[
        '#1',
      ], reason: 'previous page kept while loading');
      await reload;
      final AsyncValue<Paged<String>> page = container.read(p).page;
      expect(page.hasError, isTrue);
      expect(page.error, isA<ApiException>());
      expect(errorMessage(page.error!), contains('Could not reach the server'));
    },
  );

  group('FormSubmitController', () {
    test('maps field errors and reports success', () async {
      final FormSubmitController form = FormSubmitController(
        fields: <String>{'name'},
      );
      int notified = 0;
      form.addListener(() => notified++);

      expect(await form.run(() async {}), isTrue);
      expect(form.hasErrors, isFalse);

      final bool ok = await form.run(
        () async => throw ApiException.fromResponse(422, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'VALIDATION_FAILED',
            'message': 'Please correct the highlighted fields.',
            'details': <String, dynamic>{
              'fields': <String, dynamic>{
                'name': 'Enter at least 2 characters.',
              },
            },
          },
        }),
      );
      expect(ok, isFalse);
      expect(form['name'], 'Enter at least 2 characters.');
      expect(form.message, isNull, reason: 'the field shows the message');
      expect(form.submitting, isFalse);
      form.clear('name');
      expect(form['name'], isNull);
      expect(notified, greaterThan(3));
    });

    test(
      'messages for fields the form does not render go to the banner',
      () async {
        final FormSubmitController form = FormSubmitController(
          fields: <String>{'name'},
        );
        await form.run(
          () async => throw ApiException.fromResponse(422, <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'VALIDATION_FAILED',
              'message': 'Please correct the highlighted fields.',
              'details': <String, dynamic>{
                'fields': <String, dynamic>{'sortOrder': 'Expected a number.'},
              },
            },
          }),
        );
        expect(
          form.message,
          'Please correct the highlighted fields. Expected a number.',
        );
      },
    );

    test('non-validation errors show the server message', () async {
      final FormSubmitController form = FormSubmitController();
      await form.run(
        () async => throw ApiException.fromResponse(400, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'BAD_REQUEST',
            'message': 'Your current password is incorrect.',
            'details': <String, dynamic>{
              'fields': <String, dynamic>{
                'currentPassword': 'Incorrect password.',
              },
            },
          },
        }),
      );
      expect(form.message, 'Your current password is incorrect.');
      expect(form['currentPassword'], 'Incorrect password.');
    });
  });
}

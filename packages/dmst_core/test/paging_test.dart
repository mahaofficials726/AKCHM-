import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Status { approved }

void main() {
  group('ListQuery', () {
    test('defaults send only paging', () {
      expect(const ListQuery().toQueryParameters(), <String, String>{'page': '1', 'pageSize': '20'});
      expect(const ListQuery().toQueryParameters(paging: false), isEmpty);
      expect(const ListQuery().hasCriteria, isFalse);
    });

    test('search, sort and filters use backend parameter names', () {
      final ListQuery q = ListQuery(
        page: 3,
        pageSize: 50,
        search: '  lakshmi ',
        sort: 'memberName',
        dir: SortDir.asc,
        filters: <String, Object?>{
          'status': 'APPROVED',
          'districtId': null,
          'talukId': '',
          'from': DateTime(2026, 1, 5),
          'includeInactive': false,
          'enum': _Status.approved,
          'n': 7,
        },
      );
      expect(q.toQueryParameters(), <String, String>{
        'page': '3',
        'pageSize': '50',
        'q': 'lakshmi',
        'sort': 'memberName',
        'dir': 'asc',
        'status': 'APPROVED',
        'from': '2026-01-05',
        'includeInactive': 'false',
        'enum': 'approved',
        'n': '7',
      });
      expect(q.hasCriteria, isTrue);
    });

    test('dir is omitted without a sort column', () {
      expect(const ListQuery(dir: SortDir.asc).toQueryParameters().containsKey('dir'), isFalse);
    });

    test('withFilter sets, removes and resets the page', () {
      final ListQuery a = const ListQuery(page: 4).withFilter('status', 'REJECTED');
      expect(a.page, 1);
      expect(a.filter('status'), 'REJECTED');
      final ListQuery b = a.copyWith(page: 2).withFilter('status', null);
      expect(b.filters.containsKey('status'), isFalse);
      expect(b.page, 1);
    });

    test('equality and copyWith', () {
      const ListQuery a = ListQuery(search: 'x', filters: <String, Object?>{'s': 1});
      expect(a, const ListQuery(search: 'x', filters: <String, Object?>{'s': 1}));
      expect(a.hashCode, const ListQuery(search: 'x', filters: <String, Object?>{'s': 1}).hashCode);
      expect(a == a.copyWith(page: 2), isFalse);
      expect(a.copyWith(sort: 'regNo').copyWith(clearSort: true).sort, isNull);
      expect(SortDir.asc.toggled, SortDir.desc);
    });
  });

  group('Paged', () {
    test('parses the backend list shape', () {
      final Paged<String> p = Paged<String>.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{'id': 'a'},
          <String, dynamic>{'id': 'b'},
        ],
        'page': 2,
        'pageSize': 2,
        'total': 5,
        'pages': 3,
      }, (Map<String, dynamic> j) => j['id'] as String);
      expect(p.items, <String>['a', 'b']);
      expect(p.page, 2);
      expect(p.total, 5);
      expect(p.pages, 3);
      expect(p.hasNext, isTrue);
      expect(p.hasPrevious, isTrue);
      expect(p.firstRow, 3);
      expect(p.lastRow, 4);
      expect(p.rangeLabel, '3–4 of 5');
      expect(p.map((String s) => s.toUpperCase()).items, <String>['A', 'B']);
    });

    test('accepts unpaged {items}', () {
      final Paged<int> p = Paged<int>.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{'n': 1},
          <String, dynamic>{'n': 2},
          <String, dynamic>{'n': 3},
        ],
      }, (Map<String, dynamic> j) => j['n'] as int);
      expect(p.total, 3);
      expect(p.page, 1);
      expect(p.pages, 1);
      expect(p.hasNext, isFalse);
    });

    test('rejects other shapes', () {
      expect(() => Paged<int>.fromJson(<dynamic>[], (_) => 1), throwsFormatException);
      expect(() => Paged<int>.fromJson(<String, dynamic>{'x': 1}, (_) => 1), throwsFormatException);
    });

    test('empty', () {
      const Paged<int> p = Paged<int>.empty();
      expect(p.isEmpty, isTrue);
      expect(p.rangeLabel, '0 of 0');
    });
  });
}

import 'package:flutter/foundation.dart';

import '../util/format.dart';

/// Sort direction (`dir` query parameter).
enum SortDir {
  /// Ascending.
  asc,

  /// Descending.
  desc;

  /// The opposite direction.
  SortDir get toggled => this == asc ? desc : asc;
}

/// Query of a backend list endpoint.
///
/// Serialises to the conventions used by every admin list route:
/// `page`, `pageSize`, `q` (search), `sort`, `dir` and any number of
/// endpoint-specific filters (`status`, `districtId`, `from`, `to`, …).
@immutable
class ListQuery {
  /// Creates a query.
  const ListQuery({
    this.page = 1,
    this.pageSize = 20,
    this.search = '',
    this.sort,
    this.dir = SortDir.desc,
    this.filters = const <String, Object?>{},
  });

  /// 1-based page.
  final int page;

  /// Rows per page (backend max is 100 for most lists, 200 for audit).
  final int pageSize;

  /// Free-text search, sent as `q`.
  final String search;

  /// Sort column key as the endpoint names it; null keeps the server default.
  final String? sort;

  /// Sort direction; only sent when [sort] is set.
  final SortDir dir;

  /// Endpoint-specific filters. Null and empty-string values are dropped.
  /// `DateTime` values are sent as `yyyy-MM-dd`, `bool` as `true`/`false`,
  /// `Enum` values by name.
  final Map<String, Object?> filters;

  /// Value of one filter.
  Object? filter(String key) => filters[key];

  /// True when a search or any filter is active.
  bool get hasCriteria =>
      search.trim().isNotEmpty ||
      filters.values.any((Object? v) => v != null && v != '');

  /// Copy with changes. Pass [clearSort] to go back to the server default.
  ListQuery copyWith({
    int? page,
    int? pageSize,
    String? search,
    String? sort,
    SortDir? dir,
    Map<String, Object?>? filters,
    bool clearSort = false,
  }) =>
      ListQuery(
        page: page ?? this.page,
        pageSize: pageSize ?? this.pageSize,
        search: search ?? this.search,
        sort: clearSort ? null : (sort ?? this.sort),
        dir: dir ?? this.dir,
        filters: filters ?? this.filters,
      );

  /// Copy with one filter set (null/empty removes it) and the page reset to 1.
  ListQuery withFilter(String key, Object? value) {
    final Map<String, Object?> next = Map<String, Object?>.of(filters);
    if (value == null || value == '') {
      next.remove(key);
    } else {
      next[key] = value;
    }
    return copyWith(filters: next, page: 1);
  }

  /// Query parameters for the request.
  ///
  /// With [paging] false, `page` and `pageSize` are omitted (for endpoints
  /// that return the whole `{items}` list, such as masters).
  Map<String, String> toQueryParameters({bool paging = true}) {
    final Map<String, String> out = <String, String>{};
    if (paging) {
      out['page'] = '$page';
      out['pageSize'] = '$pageSize';
    }
    final String q = search.trim();
    if (q.isNotEmpty) out['q'] = q;
    if (sort != null && sort!.isNotEmpty) {
      out['sort'] = sort!;
      out['dir'] = dir.name;
    }
    filters.forEach((String key, Object? value) {
      final String? encoded = encodeValue(value);
      if (encoded != null) out[key] = encoded;
    });
    return out;
  }

  /// Encodes one filter value; null means "do not send".
  static String? encodeValue(Object? value) {
    if (value == null) return null;
    if (value is String) return value.trim().isEmpty ? null : value.trim();
    if (value is DateTime) return DmstFormat.apiDate(value);
    if (value is Enum) return value.name;
    if (value is Iterable) {
      final String joined = value
          .map(encodeValue)
          .whereType<String>()
          .join(',');
      return joined.isEmpty ? null : joined;
    }
    return value.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is ListQuery &&
      other.page == page &&
      other.pageSize == pageSize &&
      other.search == search &&
      other.sort == sort &&
      other.dir == dir &&
      mapEquals(other.filters, filters);

  @override
  int get hashCode => Object.hash(
        page,
        pageSize,
        search,
        sort,
        dir,
        Object.hashAllUnordered(
          filters.entries.map(
            (MapEntry<String, Object?> e) => Object.hash(e.key, e.value),
          ),
        ),
      );

  @override
  String toString() => 'ListQuery(${toQueryParameters()})';
}

/// One page of a backend list: `{items, page, pageSize, total, pages}`.
@immutable
class Paged<T> {
  /// Creates a page.
  const Paged({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.pages,
  });

  /// An empty first page.
  const Paged.empty({this.pageSize = 20})
      : items = const <Never>[],
        page = 1,
        total = 0,
        pages = 0;

  /// Parses a list response.
  ///
  /// Endpoints that return only `{items: [...]}` (no paging) are accepted
  /// too: they become a single page holding everything.
  factory Paged.fromJson(
    Object? json,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    if (json is! Map) {
      throw const FormatException('Expected a list response object.');
    }
    final Object? raw = json['items'];
    if (raw is! List) {
      throw const FormatException('List response has no "items" array.');
    }
    final List<T> items = raw
        .map((dynamic e) => fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(growable: false);
    int n(String key, int fallback) {
      final Object? v = json[key];
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }

    final int total = n('total', items.length);
    final int pageSize = n('pageSize', items.isEmpty ? 20 : items.length);
    return Paged<T>(
      items: items,
      page: n('page', 1),
      pageSize: pageSize,
      total: total,
      pages: n('pages', pageSize == 0 ? 0 : (total / pageSize).ceil()),
    );
  }

  /// Rows of this page.
  final List<T> items;

  /// 1-based page number.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// Total matching rows across all pages.
  final int total;

  /// Total page count.
  final int pages;

  /// No rows on this page.
  bool get isEmpty => items.isEmpty;

  /// True when a later page exists.
  bool get hasNext => page < pages;

  /// True when an earlier page exists.
  bool get hasPrevious => page > 1;

  /// 1-based index of the first row on this page (0 when empty).
  int get firstRow => items.isEmpty ? 0 : (page - 1) * pageSize + 1;

  /// 1-based index of the last row on this page (0 when empty).
  int get lastRow => items.isEmpty ? 0 : (page - 1) * pageSize + items.length;

  /// "1–20 of 134".
  String get rangeLabel =>
      items.isEmpty ? '0 of $total' : '$firstRow–$lastRow of $total';

  /// Maps the rows, keeping the paging info.
  Paged<R> map<R>(R Function(T item) convert) => Paged<R>(
        items: items.map(convert).toList(growable: false),
        page: page,
        pageSize: pageSize,
        total: total,
        pages: pages,
      );
}

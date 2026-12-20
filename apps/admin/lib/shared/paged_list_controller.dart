import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Loads one page for [query].
typedef PageFetcher<T> = Future<Paged<T>> Function(Ref ref, ListQuery query);

/// State of a paged list screen: the query and the page it produced.
@immutable
class PagedListState<T> {
  /// Creates the state.
  const PagedListState({required this.query, required this.page});

  /// Current search, filters, sort and page.
  final ListQuery query;

  /// The loaded page. While a new page loads, the previous one stays
  /// available through `page.valueOrNull` so tables do not flash.
  final AsyncValue<Paged<T>> page;

  /// True while a request is in flight.
  bool get isLoading => page.isLoading;

  /// Rows of the latest loaded page (empty until the first load).
  List<T> get items => page.valueOrNull?.items ?? <T>[];

  /// Copy with changes.
  PagedListState<T> copyWith({ListQuery? query, AsyncValue<Paged<T>>? page}) =>
      PagedListState<T>(query: query ?? this.query, page: page ?? this.page);
}

/// Holds a [ListQuery] and the matching `AsyncValue<Paged<T>>`, and reloads
/// whenever the query changes. Create one per list with [pagedListProvider].
class PagedListController<T> extends StateNotifier<PagedListState<T>> {
  /// Creates the controller and loads the first page.
  PagedListController(
    this._ref,
    this._fetch, {
    ListQuery initial = const ListQuery(),
    this.searchDebounce = const Duration(milliseconds: 350),
  }) : super(
         PagedListState<T>(
           query: initial,
           page: AsyncValue<Paged<T>>.loading(),
         ),
       ) {
    _load();
  }

  final Ref _ref;
  final PageFetcher<T> _fetch;

  /// Delay between the last keystroke and the search request.
  final Duration searchDebounce;

  Timer? _debounce;
  int _requestId = 0;

  /// Sets the search text; the request is sent after [searchDebounce].
  void setSearch(String text) {
    _debounce?.cancel();
    if (text.trim() == state.query.search.trim()) return;
    _debounce = Timer(searchDebounce, () {
      if (!mounted) return;
      _apply(state.query.copyWith(search: text, page: 1));
    });
  }

  /// Sets one filter (null or '' removes it) and goes back to page 1.
  void setFilter(String key, Object? value) =>
      _apply(state.query.withFilter(key, value));

  /// Sets several filters at once and goes back to page 1.
  void setFilters(Map<String, Object?> values) {
    ListQuery q = state.query;
    values.forEach((String k, Object? v) => q = q.withFilter(k, v));
    _apply(q);
  }

  /// Removes the search text and every filter.
  void clearFilters() {
    _debounce?.cancel();
    _apply(
      state.query.copyWith(
        search: '',
        filters: const <String, Object?>{},
        page: 1,
      ),
    );
  }

  /// Sorts by [column]. Without [dir], selecting the current column flips
  /// its direction and a new column starts ascending.
  void setSort(String column, [SortDir? dir]) {
    final ListQuery q = state.query;
    final SortDir next =
        dir ?? (q.sort == column ? q.dir.toggled : SortDir.asc);
    _apply(q.copyWith(sort: column, dir: next, page: 1));
  }

  /// Goes to [page] (1-based).
  void setPage(int page) {
    if (page < 1 || page == state.query.page) return;
    _apply(state.query.copyWith(page: page));
  }

  /// Changes the page size and goes back to page 1.
  void setPageSize(int pageSize) =>
      _apply(state.query.copyWith(pageSize: pageSize, page: 1));

  /// Replaces the whole query.
  void setQuery(ListQuery query) => _apply(query);

  /// Reloads the current page (after a create, edit or delete).
  Future<void> refresh() => _load();

  void _apply(ListQuery query) {
    if (query == state.query) return;
    state = state.copyWith(query: query);
    _load();
  }

  Future<void> _load() async {
    final int id = ++_requestId;
    state = state.copyWith(
      page: AsyncValue<Paged<T>>.loading().copyWithPrevious(state.page),
    );
    try {
      final Paged<T> page = await _fetch(_ref, state.query);
      // A newer request was started meanwhile: drop this answer.
      if (!mounted || id != _requestId) return;
      state = state.copyWith(page: AsyncValue<Paged<T>>.data(page));
    } on Object catch (e, st) {
      if (!mounted || id != _requestId) return;
      state = state.copyWith(
        page: AsyncValue<Paged<T>>.error(ApiException.from(e), st),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

/// Provider type returned by [pagedListProvider].
typedef PagedListProvider<T> =
    AutoDisposeStateNotifierProvider<PagedListController<T>, PagedListState<T>>;

/// Declares the controller of one list screen.
///
/// ```dart
/// final auditListProvider = pagedListProvider<AuditEntry>(
///   (ref, query) => ref.read(apiClientProvider).getPage(
///         '/admin/audit', query: query, fromJson: AuditEntry.fromJson),
///   initial: const ListQuery(pageSize: 25),
/// );
///
/// // In the page:
/// final state = ref.watch(auditListProvider);
/// final list = ref.read(auditListProvider.notifier);
/// ```
PagedListProvider<T> pagedListProvider<T>(
  PageFetcher<T> fetch, {
  ListQuery initial = const ListQuery(),
  String? name,
}) =>
    StateNotifierProvider.autoDispose<
      PagedListController<T>,
      PagedListState<T>
    >(
      (Ref ref) => PagedListController<T>(ref, fetch, initial: initial),
      name: name,
    );

/// Family variant for lists scoped by an argument (a parent id, a queue):
///
/// ```dart
/// final approvalsProvider = pagedListFamily<Reg, String>(
///   (ref, query, queue) => api(ref).getPage('/admin/approvals',
///       query: query, extra: {'queue': queue}, fromJson: Reg.fromJson),
/// );
/// ref.watch(approvalsProvider('pending'));
/// ```
AutoDisposeStateNotifierProviderFamily<
  PagedListController<T>,
  PagedListState<T>,
  Arg
>
pagedListFamily<T, Arg>(
  Future<Paged<T>> Function(Ref ref, ListQuery query, Arg arg) fetch, {
  ListQuery Function(Arg arg)? initial,
}) => StateNotifierProvider.autoDispose
    .family<PagedListController<T>, PagedListState<T>, Arg>(
      (Ref ref, Arg arg) => PagedListController<T>(
        ref,
        (Ref r, ListQuery q) => fetch(r, q, arg),
        initial: initial?.call(arg) ?? const ListQuery(),
      ),
    );

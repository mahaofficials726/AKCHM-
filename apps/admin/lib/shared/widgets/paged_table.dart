import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../paged_list_controller.dart';
import 'state_views.dart';

/// One column of an [AdminPagedTable].
class AdminColumn<T> {
  /// Creates a column. Give either [width] (fixed px) or [flex].
  const AdminColumn({
    required this.label,
    required this.cell,
    this.sortKey,
    this.width,
    this.flex = 1,
    this.numeric = false,
  });

  /// Text column: [value] is rendered as one ellipsised line.
  AdminColumn.text({
    required this.label,
    required String? Function(T row) value,
    this.sortKey,
    this.width,
    this.flex = 1,
    this.numeric = false,
  }) : cell = ((BuildContext context, T row) =>
           AdminCellText(value(row), numeric: numeric));

  /// Header label (sentence case).
  final String label;

  /// Builds the cell for a row.
  final Widget Function(BuildContext context, T row) cell;

  /// The endpoint's `sort` value for this column; null means not sortable.
  final String? sortKey;

  /// Fixed width in px.
  final double? width;

  /// Share of the remaining width when [width] is null.
  final int flex;

  /// Right-aligns counts and amounts.
  final bool numeric;
}

/// Standard one-line cell text.
class AdminCellText extends StatelessWidget {
  /// Creates cell text; null or blank renders "—".
  const AdminCellText(
    this.text, {
    super.key,
    this.numeric = false,
    this.strong = false,
    this.muted = false,
  });

  /// Cell value.
  final String? text;

  /// Right-aligned with tabular figures.
  final bool numeric;

  /// SemiBold (the row's main identifier).
  final bool strong;

  /// Secondary text colour.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String v = (text == null || text!.trim().isEmpty) ? '—' : text!;
    return Text(
      v,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: numeric ? TextAlign.end : TextAlign.start,
      style: DmstTypography.body.copyWith(
        color: muted ? t.textSecondary : t.textPrimary,
        fontWeight: strong ? FontWeight.w600 : null,
        fontFeatures: numeric
            ? const <FontFeature>[FontFeature.tabularFigures()]
            : null,
      ),
    );
  }
}

/// Table for a paged list, wired to a [PagedListController]: sortable
/// headers, row hover and tap, loading / empty / error states and the
/// pagination footer. Sits in one bordered container and scrolls
/// horizontally below [minWidth].
///
/// ```dart
/// AdminPagedTable<AuditEntry>(
///   state: ref.watch(auditListProvider),
///   controller: ref.read(auditListProvider.notifier),
///   what: 'audit entries',
///   emptyTitle: 'No audit entries match',
///   columns: [...],
///   onRowTap: (e) => context.go('/audit/${e.id}'),
/// )
/// ```
class AdminPagedTable<T> extends StatelessWidget {
  /// Creates the table.
  const AdminPagedTable({
    super.key,
    required this.state,
    required this.controller,
    required this.columns,
    required this.emptyTitle,
    this.emptyMessage,
    this.emptyAction,
    this.filteredEmptyTitle,
    this.onRowTap,
    this.what,
    this.minWidth = 760,
    this.rowHeight = 52,
    this.pageSizes = const <int>[10, 20, 50, 100],
    this.showFooter = true,
  });

  /// `ref.watch(provider)`.
  final PagedListState<T> state;

  /// `ref.read(provider.notifier)`.
  final PagedListController<T> controller;

  /// Columns, left to right.
  final List<AdminColumn<T>> columns;

  /// Title when the list has no rows at all ("No drafts yet").
  final String emptyTitle;

  /// What would appear here and what to do next.
  final String? emptyMessage;

  /// Button for the next step, when the administrator may take it.
  final Widget? emptyAction;

  /// Title when a search or filter matches nothing; defaults to
  /// "No results match your search or filters".
  final String? filteredEmptyTitle;

  /// Opens the row; null makes rows non-interactive.
  final void Function(T row)? onRowTap;

  /// What the rows are, lower case plural ("registrations"), for messages.
  final String? what;

  /// Below this width the table scrolls horizontally.
  final double minWidth;

  /// Row height.
  final double rowHeight;

  /// Choices of the rows-per-page menu.
  final List<int> pageSizes;

  /// Hides the pagination footer (unpaged lists).
  final bool showFooter;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Paged<T>? page = state.page.valueOrNull;
    final bool failed = state.page.hasError && !state.page.isLoading;

    Widget body;
    if (failed) {
      body = AdminErrorView(
        error: state.page.error!,
        onRetry: controller.refresh,
        what: what,
      );
    } else if (page == null) {
      body = AdminLoadingView(label: what == null ? null : 'Loading $what');
    } else if (page.items.isEmpty) {
      body = state.query.hasCriteria
          ? AdminEmptyView(
              icon: LucideIcons.search,
              title:
                  filteredEmptyTitle ??
                  'No results match your search or filters',
              message: 'Change or clear them to see more.',
              action: DmstButton.secondary(
                label: 'Clear search and filters',
                size: DmstButtonSize.md,
                onPressed: controller.clearFilters,
              ),
            )
          : AdminEmptyView(
              title: emptyTitle,
              message: emptyMessage,
              action: emptyAction,
            );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < page.items.length; i++)
            _Row<T>(
              row: page.items[i],
              columns: columns,
              height: rowHeight,
              onTap: onRowTap,
              last: i == page.items.length - 1,
            ),
        ],
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: DmstRadius.brLg,
        border: Border.all(color: t.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final double width = c.maxWidth < minWidth
                  ? minWidth
                  : c.maxWidth;
              final Widget table = SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Header<T>(
                      columns: columns,
                      query: state.query,
                      onSort: controller.setSort,
                    ),
                    SizedBox(
                      height: 2,
                      child: state.isLoading && page != null
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                    body,
                  ],
                ),
              );
              return c.maxWidth < minWidth
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: table,
                    )
                  : table;
            },
          ),
          if (showFooter && page != null && page.total > 0)
            _Footer(
              page: page,
              pageSizes: pageSizes,
              busy: state.isLoading,
              onPage: controller.setPage,
              onPageSize: controller.setPageSize,
            ),
        ],
      ),
    );
  }
}

Widget _cellBox<T>(AdminColumn<T> c, Widget child) {
  final Widget aligned = Align(
    alignment: c.numeric ? Alignment.centerRight : Alignment.centerLeft,
    child: child,
  );
  final Widget padded = Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: aligned,
  );
  return c.width != null
      ? SizedBox(width: c.width, child: padded)
      : Expanded(flex: c.flex, child: padded);
}

class _Header<T> extends StatelessWidget {
  const _Header({
    required this.columns,
    required this.query,
    required this.onSort,
  });

  final List<AdminColumn<T>> columns;
  final ListQuery query;
  final void Function(String column, [SortDir? dir]) onSort;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle style = DmstTypography.overline.copyWith(
      color: t.textSecondary,
    );
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: t.isDark ? t.surfaceRaised : t.background.withValues(alpha: 0.6),
      ),
      child: Row(
        children: <Widget>[
          for (final AdminColumn<T> c in columns)
            _cellBox<T>(
              c,
              c.sortKey == null
                  ? Text(
                      c.label.toUpperCase(),
                      style: style,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : _SortHeader(
                      label: c.label,
                      style: style,
                      active: query.sort == c.sortKey,
                      dir: query.dir,
                      onTap: () => onSort(c.sortKey!),
                    ),
            ),
        ],
      ),
    );
  }
}

class _SortHeader extends StatelessWidget {
  const _SortHeader({
    required this.label,
    required this.style,
    required this.active,
    required this.dir,
    required this.onTap,
  });

  final String label;
  final TextStyle style;
  final bool active;
  final SortDir dir;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String next = active && dir == SortDir.asc
        ? 'descending'
        : 'ascending';
    return Tooltip(
      message: 'Sort by ${label.toLowerCase()}, $next',
      child: InkWell(
        onTap: onTap,
        borderRadius: DmstRadius.brXs,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: active ? style.copyWith(color: t.textPrimary) : style,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                !active
                    ? LucideIcons.arrowUpDown
                    : (dir == SortDir.asc
                          ? LucideIcons.arrowUp
                          : LucideIcons.arrowDown),
                size: 13,
                color: active ? t.royal : t.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row<T> extends StatelessWidget {
  const _Row({
    required this.row,
    required this.columns,
    required this.height,
    required this.onTap,
    required this.last,
  });

  final T row;
  final List<AdminColumn<T>> columns;
  final double height;
  final void Function(T row)? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget content = Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          for (final AdminColumn<T> c in columns)
            _cellBox<T>(c, c.cell(context, row)),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => onTap!(row),
        hoverColor: t.hover,
        child: content,
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.page,
    required this.pageSizes,
    required this.busy,
    required this.onPage,
    required this.onPageSize,
  });

  final Paged<Object?> page;
  final List<int> pageSizes;
  final bool busy;
  final void Function(int page) onPage;
  final void Function(int size) onPageSize;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle style = DmstTypography.caption.copyWith(
      color: t.textSecondary,
    );
    final List<int> sizes = <int>{...pageSizes, page.pageSize}.toList()..sort();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        children: <Widget>[
          Text(page.rangeLabel, style: style),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('Rows per page', style: style),
              const SizedBox(width: 8),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: page.pageSize,
                  isDense: true,
                  borderRadius: DmstRadius.brMd,
                  style: DmstTypography.caption.copyWith(color: t.textPrimary),
                  items: <DropdownMenuItem<int>>[
                    for (final int s in sizes)
                      DropdownMenuItem<int>(value: s, child: Text('$s')),
                  ],
                  onChanged: (int? v) => v == null ? null : onPageSize(v),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Page ${page.page} of ${page.pages < 1 ? 1 : page.pages}',
                style: style,
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Previous page',
                icon: const Icon(LucideIcons.chevronLeft, size: 18),
                onPressed: page.hasPrevious && !busy
                    ? () => onPage(page.page - 1)
                    : null,
              ),
              IconButton(
                tooltip: 'Next page',
                icon: const Icon(LucideIcons.chevronRight, size: 18),
                onPressed: page.hasNext && !busy
                    ? () => onPage(page.page + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

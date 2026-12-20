import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'empty_state.dart';
import 'error_state.dart';
import 'internal/platform.dart';
import 'loading.dart';
import 'pagination.dart';

/// Builds one cell of a [DmstDataTable] row.
typedef DmstCellBuilder<T> = Widget Function(BuildContext context, T row);

/// Column definition of a [DmstDataTable].
@immutable
class DmstColumn<T> {
  /// Creates a column with a custom [cell] builder.
  const DmstColumn({
    required this.label,
    required this.cell,
    this.sortKey,
    this.width,
    this.flex = 1,
    this.minWidth = 120,
    this.numeric = false,
    this.tooltip,
  });

  /// Creates a plain-text column; null or empty text renders an en dash.
  DmstColumn.text({
    required this.label,
    required String? Function(T row) text,
    this.sortKey,
    this.width,
    this.flex = 1,
    this.minWidth = 120,
    this.numeric = false,
    this.tooltip,
  }) : cell = ((BuildContext context, T row) {
          final String? value = text(row);
          return Text(value == null || value.isEmpty ? '–' : value);
        });

  /// Header label, sentence case (rendered in overline caps).
  final String label;

  /// Cell builder. Text is ellipsised to one line by default.
  final DmstCellBuilder<T> cell;

  /// Server sort key; a non-null key makes the header sortable.
  final String? sortKey;

  /// Fixed width in pixels; null makes the column flexible.
  final double? width;

  /// Share of the spare width a flexible column takes (0 keeps
  /// [minWidth]).
  final int flex;

  /// Minimum width of a flexible column; the table scrolls horizontally
  /// when the columns do not fit.
  final double minWidth;

  /// Right-aligns header and cells and uses tabular figures (amounts and
  /// counts; keep IDs left-aligned).
  final bool numeric;

  /// Header tooltip.
  final String? tooltip;
}

/// Sort state of a [DmstDataTable]: a column [key] and a direction.
@immutable
class DmstSort {
  /// Creates a sort state.
  const DmstSort(this.key, {this.ascending = true});

  /// The [DmstColumn.sortKey] being sorted by.
  final String key;

  /// True for ascending order.
  final bool ascending;

  @override
  bool operator ==(Object other) =>
      other is DmstSort && other.key == key && other.ascending == ascending;

  @override
  int get hashCode => Object.hash(key, ascending);

  @override
  String toString() => 'DmstSort($key, ${ascending ? 'asc' : 'desc'})';
}

/// Admin data table: sortable headers, row hover, optional row tap and
/// selection, loading skeleton rows, empty and error states, sticky header,
/// horizontal scroll when the columns do not fit, and a pagination footer.
///
/// The table never owns the data. [rows] is the current page as returned by
/// the server; [sort], [page], [pageSize], [total] and [selectedIds] are
/// controlled values, and the callbacks report what the user asked for so
/// the screen can refetch.
///
/// With a bounded height (e.g. inside `Expanded`) the header stays put and
/// the rows scroll; with an unbounded height the table shrink-wraps its
/// rows.
class DmstDataTable<T> extends StatefulWidget {
  /// Creates a data table.
  const DmstDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.rowId,
    this.sort,
    this.onSortChanged,
    this.onRowTap,
    this.selectable = false,
    this.selectedIds = const <Object>{},
    this.onSelectionChanged,
    this.loading = false,
    this.skeletonRows,
    this.errorMessage,
    this.onRetry,
    this.errorState,
    this.emptyTitle = 'No records found',
    this.emptyMessage,
    this.emptyState,
    this.page = 1,
    this.pageSize = 20,
    this.total,
    this.onPageChanged,
    this.onPageSizeChanged,
    this.pageSizeOptions = const <int>[10, 20, 50, 100],
    this.toolbar,
    this.rowHeight = 52,
    this.bordered = true,
  });

  /// Column definitions.
  final List<DmstColumn<T>> columns;

  /// Rows of the current page.
  final List<T> rows;

  /// Stable identity of a row, used for selection and keys; defaults to the
  /// row object itself.
  final Object Function(T row)? rowId;

  /// Current sort; null when unsorted.
  final DmstSort? sort;

  /// Called when a sortable header is tapped: ascending first, then toggles
  /// direction. Refetch with the new sort.
  final ValueChanged<DmstSort>? onSortChanged;

  /// Makes rows tappable.
  final ValueChanged<T>? onRowTap;

  /// Shows the checkbox column and the select-all header checkbox.
  final bool selectable;

  /// Ids ([rowId]) of the selected rows; may include rows of other pages.
  final Set<Object> selectedIds;

  /// Called with the new selection set.
  final ValueChanged<Set<Object>>? onSelectionChanged;

  /// Shows skeleton rows when [rows] is empty, or dims the current rows
  /// while the next page loads.
  final bool loading;

  /// Number of skeleton rows; defaults to [pageSize] capped at 8.
  final int? skeletonRows;

  /// Shows the error state with this message instead of rows.
  final String? errorMessage;

  /// Retry handler of the default error state.
  final VoidCallback? onRetry;

  /// Error slot; replaces the default error state when [errorMessage] is
  /// set.
  final Widget? errorState;

  /// Title of the default empty state.
  final String emptyTitle;

  /// Message of the default empty state.
  final String? emptyMessage;

  /// Empty slot; replaces the default empty state.
  final Widget? emptyState;

  /// Current page, 1-based.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// Total rows on the server; the footer shows when this and
  /// [onPageChanged] are set.
  final int? total;

  /// Called with the new 1-based page.
  final ValueChanged<int>? onPageChanged;

  /// Called with the new page size; null hides the rows-per-page menu.
  final ValueChanged<int>? onPageSizeChanged;

  /// Choices of the rows-per-page menu.
  final List<int> pageSizeOptions;

  /// Widget shown above the header inside the container (e.g. a
  /// `DmstFilterBar`).
  final Widget? toolbar;

  /// Minimum row height.
  final double rowHeight;

  /// Draws the bordered, rounded container; false when the table is placed
  /// inside a card.
  final bool bordered;

  @override
  State<DmstDataTable<T>> createState() => _DmstDataTableState<T>();
}

class _DmstDataTableState<T> extends State<DmstDataTable<T>> {
  static const double _checkWidth = 52;
  static const double _headerHeight = 44;

  final ScrollController _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  Object _id(T row) => widget.rowId?.call(row) ?? row as Object;

  void _toggleRow(T row) {
    final Set<Object> next = <Object>{...widget.selectedIds};
    final Object id = _id(row);
    if (!next.remove(id)) next.add(id);
    widget.onSelectionChanged?.call(next);
  }

  void _toggleAll(bool allSelected) {
    final Set<Object> next = <Object>{...widget.selectedIds};
    final Iterable<Object> ids = widget.rows.map(_id);
    if (allSelected) {
      next.removeAll(ids);
    } else {
      next.addAll(ids);
    }
    widget.onSelectionChanged?.call(next);
  }

  void _sortBy(String key) {
    final DmstSort? current = widget.sort;
    widget.onSortChanged?.call(
      current != null && current.key == key
          ? DmstSort(key, ascending: !current.ascending)
          : DmstSort(key),
    );
  }

  Widget _headerCell(DmstTokens t, DmstColumn<T> col, double width) {
    final bool sortable = col.sortKey != null && widget.onSortChanged != null;
    final bool sorted = sortable && widget.sort?.key == col.sortKey;
    final bool asc = widget.sort?.ascending ?? true;
    final Color fg = sorted ? t.textPrimary : t.textSecondary;
    Widget content = Row(
      mainAxisAlignment:
          col.numeric ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: <Widget>[
        Flexible(
          child: Text(
            col.label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DmstTypography.overline.copyWith(color: fg),
          ),
        ),
        if (sortable) ...<Widget>[
          const SizedBox(width: 4),
          Icon(
            sorted
                ? (asc ? LucideIcons.arrowUp : LucideIcons.arrowDown)
                : LucideIcons.chevronsUpDown,
            size: 14,
            color: fg,
          ),
        ],
      ],
    );
    content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: DmstSpacing.md),
      child: content,
    );
    if (sortable) {
      content = Semantics(
        button: true,
        label: sorted
            ? '${col.label}, sorted ${asc ? 'ascending' : 'descending'}'
            : '${col.label}, not sorted',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => _sortBy(col.sortKey!),
          child: content,
        ),
      );
    }
    final String? tip =
        col.tooltip ?? (sortable ? 'Sort by ${col.label.toLowerCase()}' : null);
    if (tip != null) content = Tooltip(message: tip, child: content);
    return SizedBox(width: width, height: _headerHeight, child: content);
  }

  Widget _row(
    BuildContext context,
    DmstTokens t,
    T row,
    List<double> widths,
    double minHeight, {
    required bool last,
  }) {
    final bool selected =
        widget.selectable && widget.selectedIds.contains(_id(row));
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!;
    return _HoverRow(
      key: ValueKey<Object>(_id(row)),
      selected: selected,
      divider: !last,
      onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(row),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Row(
          children: <Widget>[
            if (widget.selectable)
              SizedBox(
                width: _checkWidth,
                child: Center(
                  child: Checkbox(
                    value: selected,
                    semanticLabel: 'Select row',
                    onChanged: widget.onSelectionChanged == null
                        ? null
                        : (bool? _) => _toggleRow(row),
                  ),
                ),
              ),
            for (int i = 0; i < widget.columns.length; i++)
              Container(
                width: widths[i],
                padding: const EdgeInsets.symmetric(
                  horizontal: DmstSpacing.md,
                  vertical: DmstSpacing.xxs,
                ),
                alignment: widget.columns[i].numeric
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: DefaultTextStyle.merge(
                  style: body.copyWith(
                    color: t.textPrimary,
                    fontFeatures: widget.columns[i].numeric
                        ? DmstTypography.monoNum.fontFeatures
                        : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: widget.columns[i].cell(context, row),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _skeleton(DmstTokens t, List<double> widths, double minHeight) {
    final int count =
        widget.skeletonRows ?? math.min(math.max(widget.pageSize, 1), 8);
    return Semantics(
      label: 'Loading rows',
      liveRegion: true,
      child: ExcludeSemantics(
        child: DmstShimmer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int r = 0; r < count; r++)
                Container(
                  height: minHeight,
                  decoration: BoxDecoration(
                    border: r == count - 1
                        ? null
                        : Border(bottom: BorderSide(color: t.border)),
                  ),
                  child: Row(
                    children: <Widget>[
                      if (widget.selectable)
                        const SizedBox(
                          width: _checkWidth,
                          child: Center(
                            child: DmstSkeleton(width: 18, height: 18),
                          ),
                        ),
                      for (int i = 0; i < widths.length; i++)
                        Container(
                          width: widths[i],
                          padding: const EdgeInsets.symmetric(
                            horizontal: DmstSpacing.md,
                          ),
                          alignment: widget.columns[i].numeric
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: DmstSkeleton(
                            width: math.max(
                              24,
                              (widths[i] - DmstSpacing.md * 2) *
                                  (0.45 + ((r * 3 + i * 5) % 5) * 0.1),
                            ),
                            height: 12,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<DmstColumn<T>> cols = widget.columns;
    final double minHeight = dmstTouchPlatform
        ? math.max(widget.rowHeight, 48)
        : widget.rowHeight;
    final bool showFooter =
        widget.total != null && widget.onPageChanged != null;
    final int selectedCount = widget.selectedIds.length;

    final Widget table = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool bounded = c.hasBoundedHeight;
        final double checkW = widget.selectable ? _checkWidth : 0;
        double minTotal = checkW;
        int totalFlex = 0;
        for (final DmstColumn<T> col in cols) {
          minTotal += col.width ?? col.minWidth;
          if (col.width == null) totalFlex += col.flex;
        }
        final double viewport = c.maxWidth.isFinite ? c.maxWidth : minTotal;
        final double tableWidth = math.max(viewport, minTotal);
        final double extra = tableWidth - minTotal;
        final List<double> widths = <double>[
          for (final DmstColumn<T> col in cols)
            col.width ??
                col.minWidth +
                    (totalFlex > 0 ? extra * col.flex / totalFlex : 0),
        ];

        final List<Object> pageIds = widget.rows.map(_id).toList();
        final int onPage =
            pageIds.where(widget.selectedIds.contains).length;
        final bool allSelected = pageIds.isNotEmpty && onPage == pageIds.length;

        final Widget header = Container(
          height: _headerHeight,
          decoration: BoxDecoration(
            color: t.disabledFill,
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          child: Row(
            children: <Widget>[
              if (widget.selectable)
                SizedBox(
                  width: _checkWidth,
                  child: Center(
                    child: Checkbox(
                      tristate: true,
                      value: allSelected ? true : (onPage > 0 ? null : false),
                      semanticLabel: 'Select all rows on this page',
                      onChanged: widget.onSelectionChanged == null ||
                              pageIds.isEmpty
                          ? null
                          : (bool? _) => _toggleAll(allSelected),
                    ),
                  ),
                ),
              for (int i = 0; i < cols.length; i++)
                _headerCell(t, cols[i], widths[i]),
            ],
          ),
        );

        // Empty, error and loading slots stay as wide as the viewport so
        // they remain centred when the table is wider than the screen.
        Widget slot(Widget child) {
          final Widget padded = Padding(
            padding: const EdgeInsets.symmetric(vertical: DmstSpacing.md),
            child: child,
          );
          return Align(
            alignment: bounded ? Alignment.centerLeft : Alignment.topLeft,
            child: SizedBox(
              width: viewport,
              child: bounded ? SingleChildScrollView(child: padded) : padded,
            ),
          );
        }

        Widget body;
        if (widget.errorMessage != null) {
          body = slot(
            widget.errorState ??
                DmstErrorState(
                  message: widget.errorMessage!,
                  onRetry: widget.onRetry,
                  compact: true,
                ),
          );
        } else if (widget.loading && widget.rows.isEmpty) {
          final Widget skeleton = _skeleton(t, widths, minHeight);
          body = bounded
              ? SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: skeleton,
                )
              : skeleton;
        } else if (widget.rows.isEmpty) {
          body = slot(
            widget.emptyState ??
                DmstEmptyState(
                  title: widget.emptyTitle,
                  message: widget.emptyMessage,
                  compact: true,
                ),
          );
        } else {
          final int n = widget.rows.length;
          body = bounded
              ? ListView.builder(
                  itemCount: n,
                  itemBuilder: (BuildContext context, int i) => _row(
                    context,
                    t,
                    widget.rows[i],
                    widths,
                    minHeight,
                    last: i == n - 1,
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (int i = 0; i < n; i++)
                      _row(
                        context,
                        t,
                        widget.rows[i],
                        widths,
                        minHeight,
                        last: i == n - 1,
                      ),
                  ],
                );
          if (widget.loading) {
            body = IgnorePointer(child: Opacity(opacity: 0.5, child: body));
          }
        }

        final Widget scroller = Scrollbar(
          controller: _horizontal,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  header,
                  if (bounded) Expanded(child: body) else body,
                ],
              ),
            ),
          ),
        );

        return Column(
          mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.toolbar != null) ...<Widget>[
              Padding(
                padding: const EdgeInsets.all(DmstSpacing.md),
                child: widget.toolbar,
              ),
              Divider(height: 1, color: t.border),
            ],
            if (bounded) Expanded(child: scroller) else scroller,
            if (showFooter) ...<Widget>[
              Divider(height: 1, color: t.border),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DmstSpacing.md,
                  vertical: DmstSpacing.xxs,
                ),
                child: DmstPagination(
                  page: widget.page,
                  pageSize: widget.pageSize,
                  total: widget.total!,
                  onPageChanged: widget.onPageChanged,
                  onPageSizeChanged: widget.onPageSizeChanged,
                  pageSizeOptions: widget.pageSizeOptions,
                  leading: widget.selectable && selectedCount > 0
                      ? Text(
                          '$selectedCount selected',
                          style: DmstTypography.label
                              .copyWith(color: t.textPrimary),
                        )
                      : null,
                ),
              ),
            ],
          ],
        );
      },
    );

    if (!widget.bordered) {
      return Material(color: t.surface, child: table);
    }
    return Material(
      color: t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: DmstRadius.brLg,
        side: BorderSide(color: t.border),
      ),
      child: Padding(padding: const EdgeInsets.all(1), child: table),
    );
  }
}

class _HoverRow extends StatefulWidget {
  const _HoverRow({
    super.key,
    required this.child,
    required this.selected,
    required this.divider,
    this.onTap,
  });

  final Widget child;
  final bool selected;
  final bool divider;
  final VoidCallback? onTap;

  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color? fill = widget.selected
        ? t.accentSoft
        : (_hover ? Color.alphaBlend(t.hover, t.surface) : null);
    Widget child = widget.child;
    if (widget.onTap != null) {
      // A per-row Material keeps ink inside the row while the list scrolls.
      child = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: Colors.transparent,
          child: child,
        ),
      );
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: widget.divider
              ? Border(bottom: BorderSide(color: t.border))
              : null,
        ),
        child: child,
      ),
    );
  }
}

import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'report_models.dart';
import 'report_repository.dart';

/// Report — `/reports/:type`. Filters, headline numbers, the chart series
/// and the table exactly as the API returns them, plus the exports.
class ReportViewPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const ReportViewPage({super.key, required this.type});

  /// Route value `type`.
  final String type;

  @override
  ConsumerState<ReportViewPage> createState() => _ReportViewPageState();
}

class _ReportViewPageState extends ConsumerState<ReportViewPage> {
  static const ListQuery _initial = ListQuery(pageSize: 25);

  ListQuery _query = _initial;
  AsyncValue<ReportData> _data = const AsyncValue<ReportData>.loading();
  int _request = 0;
  Timer? _debounce;
  bool _includeContact = false;
  ReportFormat? _exporting;

  bool get _grouped => groupedReportTypes.contains(widget.type);

  @override
  void initState() {
    super.initState();
    _load(notify: false);
  }

  @override
  void didUpdateWidget(ReportViewPage old) {
    super.didUpdateWidget(old);
    if (old.type != widget.type) {
      _query = _initial;
      _data = const AsyncValue<ReportData>.loading();
      _includeContact = false;
      _load(notify: false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool notify = true}) async {
    final int id = ++_request;
    _data = const AsyncValue<ReportData>.loading().copyWithPrevious(_data);
    if (notify) setState(() {});
    try {
      final ReportData d = await ref
          .read(reportRepositoryProvider)
          .run(widget.type, _query);
      if (!mounted || id != _request) return;
      setState(() => _data = AsyncValue<ReportData>.data(d));
    } on Object catch (e, st) {
      if (!mounted || id != _request) return;
      setState(
        () => _data = AsyncValue<ReportData>.error(ApiException.from(e), st),
      );
    }
  }

  void _apply(ListQuery q) {
    if (q == _query) return;
    _query = q;
    _load();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _apply(_query.copyWith(search: text, page: 1));
    });
  }

  void _setFilters(Map<String, Object?> values) {
    ListQuery q = _query;
    values.forEach((String k, Object? v) => q = q.withFilter(k, v));
    _apply(q);
  }

  Future<void> _export(ReportFormat format) async {
    if (_exporting != null) return;
    setState(() => _exporting = format);
    try {
      final DownloadedFile file = await ref
          .read(reportRepositoryProvider)
          .export(
            widget.type,
            _query,
            format: format,
            includeContact: _includeContact,
          );
      saveDownloadedFile(file);
      if (mounted) showAdminMessage(context, 'Report exported');
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReportData? data = _data.valueOrNull;
    final bool failed = _data.hasError && !_data.isLoading;
    final bool canExport = can(ref, Perms.reportsExport);
    final bool canSensitive =
        canExport && can(ref, Perms.reportsExportSensitive);
    final bool exportable = canExport && data != null && !failed;

    return AdminPage(
      title: data?.title ?? 'Report',
      subtitle: reportDescription(widget.type),
      actions: <Widget>[
        if (exportable) ...<Widget>[
          DmstMenuButton<ReportFormat>(
            label: 'Other formats',
            tooltip: 'Export to PDF or CSV',
            enabled: _exporting == null,
            items: <DmstMenuItem<ReportFormat>>[
              DmstMenuItem<ReportFormat>(
                value: ReportFormat.pdf,
                label: ReportFormat.pdf.label,
                icon: LucideIcons.fileText,
              ),
              DmstMenuItem<ReportFormat>(
                value: ReportFormat.csv,
                label: ReportFormat.csv.label,
                icon: LucideIcons.fileSpreadsheet,
              ),
            ],
            onSelected: _export,
          ),
          DmstButton(
            label: ReportFormat.xlsx.label,
            icon: LucideIcons.download,
            size: DmstButtonSize.md,
            loading: _exporting != null,
            onPressed: () => _export(ReportFormat.xlsx),
          ),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: widget.type == 'families'
                ? 'Search by Family ID'
                : 'Search by name or Member ID',
            initialSearch: _query.search,
            onSearch: _grouped ? null : _search,
            onClear: _query.hasCriteria
                ? () {
                    _debounce?.cancel();
                    _apply(_initial.copyWith(pageSize: _query.pageSize));
                  }
                : null,
            filters: <Widget>[
              AdminDateFilter(
                label: '${reportDateMeaning(widget.type)} from',
                value: _query.filter('from') as DateTime?,
                onChanged: (DateTime? d) =>
                    _setFilters(<String, Object?>{'from': d}),
              ),
              AdminDateFilter(
                label: 'To',
                value: _query.filter('to') as DateTime?,
                onChanged: (DateTime? d) =>
                    _setFilters(<String, Object?>{'to': d}),
              ),
              ...adminLocationFilters(ref, _query, _setFilters),
            ],
          ),
          if (failed && data == null)
            AdminErrorView(
              error: _data.error!,
              what: 'this report',
              onRetry: _load,
            )
          else if (data == null)
            const AdminLoadingView(label: 'Loading the report')
          else ...<Widget>[
            if (failed)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DmstBanner(
                  tone: DmstTone.danger,
                  message:
                      '${errorMessage(_data.error!)} The figures below are '
                      'from before the last change.',
                  actionLabel: 'Try again',
                  onAction: _load,
                ),
              ),
            if (data.summary.isNotEmpty) ...<Widget>[
              _Summary(figures: data.summary),
              const SizedBox(height: 16),
            ],
            if (data.chart.isNotEmpty) ...<Widget>[
              _Breakdown(figures: data.chart),
              const SizedBox(height: 16),
            ],
            if (canSensitive && data.hasContact)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DmstCheckbox(
                  value: _includeContact,
                  label: 'Include contact details in the export',
                  subtitle:
                      'Mobile numbers are masked in exports unless this is '
                      'ticked. Every export is recorded in the audit log.',
                  onChanged: (bool v) => setState(() => _includeContact = v),
                ),
              ),
            _table(data),
          ],
        ],
      ),
    );
  }

  Widget _table(ReportData data) {
    final bool paged = !_grouped;
    return DmstDataTable<Map<String, dynamic>>(
      columns: <DmstColumn<Map<String, dynamic>>>[
        for (final ReportColumn c in data.columns)
          DmstColumn<Map<String, dynamic>>(
            label: c.label,
            numeric: c.numeric,
            minWidth: c.isId ? 220 : (c.numeric ? 100 : 130),
            flex: c.key == 'reason' || c.key == 'fullName' ? 2 : 1,
            cell: (BuildContext context, Map<String, dynamic> row) =>
                _cell(context, c, row[c.key]),
          ),
      ],
      rows: data.rows,
      loading: _data.isLoading,
      emptyTitle: _query.hasCriteria
          ? 'No rows match these filters'
          : 'This report has no rows yet',
      emptyMessage: _query.hasCriteria
          ? 'Change the dates, the location or the search.'
          : 'Rows appear here once members are registered and approved.',
      page: data.page,
      pageSize: data.pageSize,
      total: paged ? data.total : null,
      pageSizeOptions: const <int>[25, 50, 100, 250, 500],
      onPageChanged: paged ? (int p) => _apply(_query.copyWith(page: p)) : null,
      onPageSizeChanged: paged
          ? (int n) => _apply(_query.copyWith(pageSize: n, page: 1))
          : null,
    );
  }

  Widget _cell(BuildContext context, ReportColumn c, Object? value) {
    final String text = value == null ? '' : '$value';
    if (text.isEmpty) return const AdminCellText(null);
    // Y/N member fields (agriculture land, own site, own building).
    if (value is bool) return AdminCellText(value ? 'Yes' : 'No');
    if (c.isId) {
      return DmstIdBadge(id: text, label: c.label);
    }
    if (c.isStatus) return DmstStatusChip(text);
    if (c.isDate) return AdminCellText(DmstFormat.date(text));
    if (c.key == 'mobile') return AdminCellText(DmstMask.mobileDisplay(text));
    if (c.numeric && value is num) {
      return AdminCellText(DmstFormat.number(value), numeric: true);
    }
    return AdminCellText(text, numeric: c.numeric);
  }
}

/// Headline numbers of the report, in one quiet strip.
class _Summary extends StatelessWidget {
  const _Summary({required this.figures});

  final List<ReportFigure> figures;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return AdminPanel(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Wrap(
        spacing: 40,
        runSpacing: 16,
        children: <Widget>[
          for (final ReportFigure f in figures)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  f.label,
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  f.text,
                  style: DmstTypography.title1.copyWith(color: t.textPrimary),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The chart series as labelled bars: label, share of the largest, value.
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.figures});

  final List<ReportFigure> figures;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    num max = 0;
    for (final ReportFigure f in figures) {
      if (f.number > max) max = f.number;
    }
    return AdminPanel(
      title: 'Breakdown',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final ReportFigure f in figures)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 170,
                    child: Text(
                      f.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DmstTypography.body.copyWith(color: t.textPrimary),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: DmstRadius.brXs,
                      child: Container(
                        height: 12,
                        color: t.isDark ? t.surfaceRaised : t.background,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: max == 0
                              ? 0
                              : (f.number / max).clamp(0, 1).toDouble(),
                          child: Container(color: t.royal),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      f.text,
                      textAlign: TextAlign.right,
                      style: DmstTypography.monoNum.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

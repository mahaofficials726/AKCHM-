import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'report_models.dart';

/// Report formats the export endpoint produces.
enum ReportFormat {
  /// Excel workbook.
  xlsx('Export to Excel'),

  /// PDF document.
  pdf('Export to PDF'),

  /// Comma-separated values.
  csv('Export to CSV');

  const ReportFormat(this.label);

  /// Menu label.
  final String label;
}

/// Report endpoints.
class ReportRepository {
  /// Creates the repository.
  const ReportRepository(this._api);

  final ApiClient _api;

  /// `GET /admin/reports` — the catalogue.
  Future<List<ReportInfo>> catalogue() => _api.getItems<ReportInfo>(
    '/admin/reports',
    fromJson: ReportInfo.fromJson,
  );

  /// `GET /admin/reports/:type` — filters `from`, `to`, location ids, `q`.
  Future<ReportData> run(String type, ListQuery query) async =>
      ReportData.fromJson(
        await _api.getMap(
          '/admin/reports/${Uri.encodeComponent(type)}',
          query: query.toQueryParameters(),
        ),
      );

  /// `GET /admin/reports/:type/export` — every matching row as a file.
  Future<DownloadedFile> export(
    String type,
    ListQuery query, {
    required ReportFormat format,
    bool includeContact = false,
  }) => _api.download(
    '/admin/reports/${Uri.encodeComponent(type)}/export',
    query: <String, dynamic>{
      ...query.toQueryParameters(paging: false),
      'format': format.name,
      if (includeContact) 'includeContact': 'true',
    },
    fallbackName: '$type-report.${format.name}',
  );
}

/// Report repository.
final Provider<ReportRepository> reportRepositoryProvider =
    Provider<ReportRepository>(
      (Ref ref) => ReportRepository(ref.watch(apiClientProvider)),
    );

/// The report catalogue.
final AutoDisposeFutureProvider<List<ReportInfo>> reportCatalogueProvider =
    FutureProvider.autoDispose<List<ReportInfo>>(
      (Ref ref) => ref.watch(reportRepositoryProvider).catalogue(),
    );

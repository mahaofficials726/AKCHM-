import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'report_models.dart';
import 'report_repository.dart';

/// Reports — `/reports`. The catalogue from `GET /admin/reports`, grouped
/// as the API groups it, each report described in plain language.
class ReportsPage extends ConsumerWidget {
  /// Creates the page.
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ReportInfo>> catalogue = ref.watch(
      reportCatalogueProvider,
    );
    return AdminPage(
      title: 'Reports',
      subtitle: can(ref, Perms.reportsExport)
          ? 'Open a report to filter it and export it to Excel, PDF or CSV.'
          : 'Open a report to filter it by date and location.',
      maxWidth: 1100,
      child: AsyncValueView<List<ReportInfo>>(
        value: catalogue,
        what: 'the reports',
        onRetry: () => ref.invalidate(reportCatalogueProvider),
        data: (List<ReportInfo> items) {
          if (items.isEmpty) {
            return const AdminEmptyView(
              icon: LucideIcons.chartColumn,
              title: 'No reports are available',
              message: 'Reports appear here once the server offers them.',
            );
          }
          final Map<String, List<ReportInfo>> groups =
              <String, List<ReportInfo>>{};
          for (final ReportInfo r in items) {
            groups.putIfAbsent(r.group, () => <ReportInfo>[]).add(r);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final MapEntry<String, List<ReportInfo>> g
                  in groups.entries) ...<Widget>[
                _Group(title: g.key, reports: g.value),
                const SizedBox(height: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.reports});

  final String title;
  final List<ReportInfo> reports;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: DmstTypography.title2.copyWith(color: t.textPrimary),
          ),
        ),
        const SizedBox(height: 10),
        AdminPanel(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < reports.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, thickness: 1, color: t.border),
                DmstListTile(
                  title: reports[i].title,
                  subtitle: reports[i].description,
                  onTap: () => context.go('/reports/${reports[i].type}'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

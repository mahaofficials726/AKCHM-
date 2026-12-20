import 'dart:convert';
import 'dart:typed_data';

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';

/// CSV text of acknowledgement rows (dates in Indian time).
String policyAcknowledgementsCsv(List<PolicyAcknowledgement> rows) {
  String cell(String v) =>
      v.contains(RegExp(r'[",\n]')) ? '"${v.replaceAll('"', '""')}"' : v;
  final StringBuffer out = StringBuffer(
    'Member account,Mobile ending,Version,Accepted on,IP address\r\n',
  );
  for (final PolicyAcknowledgement r in rows) {
    out.write(
      '${<String>[r.accountName, r.mobileLast4, '${r.version}', DmstFormat.dateTime(r.acknowledgedAt), r.ip ?? ''].map(cell).join(',')}\r\n',
    );
  }
  return out.toString();
}

/// Acknowledgements — `/cms/policies/:id/acknowledgements`. Who accepted
/// which version of the policy, and when.
class PolicyAcknowledgementsPage extends ConsumerStatefulWidget {
  /// Creates the page for the policy [id].
  const PolicyAcknowledgementsPage({super.key, required this.id});

  /// Policy id.
  final String id;

  @override
  ConsumerState<PolicyAcknowledgementsPage> createState() =>
      _PolicyAcknowledgementsPageState();
}

class _PolicyAcknowledgementsPageState
    extends ConsumerState<PolicyAcknowledgementsPage> {
  bool _exporting = false;

  /// The API has no export: every page of the current filter is fetched and
  /// written to a CSV file in the browser.
  Future<void> _export(Policy? policy, ListQuery query) async {
    setState(() => _exporting = true);
    try {
      final CmsRepository repo = ref.read(cmsRepositoryProvider);
      final List<PolicyAcknowledgement> all = <PolicyAcknowledgement>[];
      for (int page = 1; ; page++) {
        final Paged<PolicyAcknowledgement> p = await repo.acknowledgements(
          widget.id,
          query.copyWith(page: page, pageSize: 100),
        );
        all.addAll(p.items);
        if (p.items.isEmpty || all.length >= p.total) break;
      }
      saveBytes(
        Uint8List.fromList(<int>[
          0xEF,
          0xBB,
          0xBF,
          ...utf8.encode(policyAcknowledgementsCsv(all)),
        ]),
        '${policy?.slug ?? 'policy'}-acknowledgements.csv',
        mimeType: 'text/csv',
      );
      if (mounted) {
        showAdminMessage(
          context,
          'Exported ${all.length} ${all.length == 1 ? 'acknowledgement' : 'acknowledgements'}',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String id = widget.id;
    final Policy? policy = ref.watch(policyProvider(id)).valueOrNull;
    final PagedListState<PolicyAcknowledgement> state = ref.watch(
      policyAcknowledgementsProvider(id),
    );
    final PagedListController<PolicyAcknowledgement> list = ref.read(
      policyAcknowledgementsProvider(id).notifier,
    );
    final int total = state.page.valueOrNull?.total ?? 0;
    final List<PolicyVersion> versions = <PolicyVersion>[
      for (final PolicyVersion v in policy?.versions ?? const <PolicyVersion>[])
        if (!v.isDraft) v,
    ];

    return AdminPage(
      title: policy == null
          ? 'Acknowledgements'
          : 'Acknowledgements of ${policy.title}',
      subtitle: policy == null
          ? null
          : (policy.requiresAcknowledgement
                ? 'Members who accepted this policy, newest first.'
                : 'Members are not asked to accept this policy at present. Earlier acceptances are listed.'),
      actions: <Widget>[
        DmstButton.text(
          label: 'Back to policy',
          onPressed: () => context.go('/cms/policies/$id'),
        ),
        DmstButton.secondary(
          label: 'Export to CSV',
          icon: LucideIcons.download,
          size: DmstButtonSize.md,
          loading: _exporting,
          onPressed: total == 0 ? null : () => _export(policy, state.query),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All versions',
                value: state.query.filter('versionId') as String?,
                enabled: versions.isNotEmpty,
                options: <AdminFilterOption<String>>[
                  for (final PolicyVersion v in versions)
                    AdminFilterOption<String>(
                      v.id,
                      'Version ${v.version}'
                      '${v.id == policy?.currentVersionId ? ' (current)' : ''}',
                    ),
                ],
                onChanged: (String? v) => list.setFilter('versionId', v),
              ),
            ],
          ),
          AdminPagedTable<PolicyAcknowledgement>(
            state: state,
            controller: list,
            what: 'acknowledgements',
            pageSizes: const <int>[10, 25, 50, 100],
            emptyTitle: 'No one has accepted this policy yet',
            emptyMessage:
                'Each member account that accepts a version appears here with the date and time.',
            filteredEmptyTitle: 'No one has accepted this version',
            columns: <AdminColumn<PolicyAcknowledgement>>[
              AdminColumn<PolicyAcknowledgement>(
                label: 'Member account',
                flex: 3,
                cell: (BuildContext context, PolicyAcknowledgement a) =>
                    AdminCellText(a.accountName, strong: true),
              ),
              AdminColumn<PolicyAcknowledgement>.text(
                label: 'Mobile ending',
                width: 140,
                value: (PolicyAcknowledgement a) => a.mobileLast4,
              ),
              AdminColumn<PolicyAcknowledgement>.text(
                label: 'Version',
                width: 110,
                value: (PolicyAcknowledgement a) => 'Version ${a.version}',
              ),
              AdminColumn<PolicyAcknowledgement>.text(
                label: 'Accepted on',
                width: 190,
                value: (PolicyAcknowledgement a) =>
                    DmstFormat.dateTime(a.acknowledgedAt),
              ),
              AdminColumn<PolicyAcknowledgement>.text(
                label: 'IP address',
                flex: 2,
                value: (PolicyAcknowledgement a) => a.ip,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

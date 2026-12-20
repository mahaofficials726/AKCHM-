import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'pages_list_page.dart' show cmsStatusFilterOptions;

/// Policies — `/cms/policies`. Terms, privacy and other legal texts, each
/// with numbered versions members may have to accept.
class PoliciesListPage extends ConsumerWidget {
  /// Creates the page.
  const PoliciesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<Policy> state = ref.watch(policiesListProvider);
    final PagedListController<Policy> list = ref.read(
      policiesListProvider.notifier,
    );
    final bool canEdit = can(ref, Perms.cmsPolicies);
    return AdminPage(
      title: 'Policies',
      subtitle:
          'Legal texts with numbered versions. A published version is never changed; edits go into a new version.',
      actions: <Widget>[
        if (canEdit)
          DmstButton(
            label: 'New policy',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => context.go('/cms/policies/new'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: 'Search by title',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All statuses',
                value: state.query.filter('status') as String?,
                options: cmsStatusFilterOptions,
                onChanged: (String? v) => list.setFilter('status', v),
              ),
            ],
          ),
          AdminPagedTable<Policy>(
            state: state,
            controller: list,
            what: 'policies',
            showFooter: false,
            minWidth: 940,
            emptyTitle: 'No policies yet',
            emptyMessage:
                'Terms and conditions, the privacy policy and similar texts appear here.',
            emptyAction: canEdit
                ? DmstButton.secondary(
                    label: 'New policy',
                    size: DmstButtonSize.md,
                    onPressed: () => context.go('/cms/policies/new'),
                  )
                : null,
            filteredEmptyTitle: 'No policies match',
            onRowTap: (Policy p) => context.go('/cms/policies/${p.id}'),
            columns: <AdminColumn<Policy>>[
              AdminColumn<Policy>(
                label: 'Policy',
                flex: 3,
                cell: (BuildContext context, Policy p) =>
                    AdminCellText(p.title, strong: true),
              ),
              AdminColumn<Policy>(
                label: 'Status',
                width: 250,
                cell: (BuildContext context, Policy p) => Wrap(
                  spacing: 6,
                  children: <Widget>[
                    DmstStatusChip(p.status),
                    if (p.hasDraft && p.currentVersionId != null)
                      const DmstStatusChip.tone(
                        label: 'New version in draft',
                        tone: DmstTone.warning,
                      ),
                  ],
                ),
              ),
              AdminColumn<Policy>.text(
                label: 'Current version',
                width: 140,
                value: (Policy p) => p.currentVersionNumber == null
                    ? 'Not published'
                    : 'Version ${p.currentVersionNumber}',
              ),
              AdminColumn<Policy>.text(
                label: 'Effective from',
                width: 130,
                value: (Policy p) => p.currentEffectiveDate == null
                    ? null
                    : DmstFormat.date(p.currentEffectiveDate),
              ),
              AdminColumn<Policy>.text(
                label: 'Members must accept',
                width: 170,
                value: (Policy p) => !p.requiresAcknowledgement
                    ? 'No'
                    : (p.reacknowledgeOnNewVersion ? 'Every version' : 'Once'),
              ),
              AdminColumn<Policy>.text(
                label: 'Accepted',
                width: 100,
                numeric: true,
                value: (Policy p) => DmstFormat.number(p.acknowledgements),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

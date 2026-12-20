import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'onboarding_models.dart';
import 'onboarding_repository.dart';

/// Onboardings — `/onboardings`. Approved members and how far each one is
/// through the onboarding checklist.
class OnboardingsListPage extends ConsumerWidget {
  /// Creates the page.
  const OnboardingsListPage({super.key});

  static const List<String> _views = <String>[
    'awaiting',
    'failed',
    'completed',
    'all',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<OnboardingRow> state = ref.watch(
      onboardingListProvider,
    );
    final PagedListController<OnboardingRow> list = ref.read(
      onboardingListProvider.notifier,
    );
    final OnboardingCounts? counts = ref.watch(onboardingCountsProvider);
    final String view = (state.query.filter('view') as String?) ?? 'all';
    final bool narrowed =
        state.query.search.trim().isNotEmpty ||
        state.query.filters.keys.any((String k) => k != 'view');

    return AdminPage(
      title: 'Onboardings',
      subtitle:
          'Approved members and the steps left before they are using the app.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstTabs(
            tabs: <DmstTab>[
              DmstTab('In progress', count: counts?.awaiting),
              DmstTab('Failed', count: counts?.failed),
              DmstTab('Completed', count: counts?.completed),
              DmstTab('All members', count: counts?.all),
            ],
            index: _views.indexOf(view).clamp(0, _views.length - 1),
            onChanged: (int i) =>
                list.setFilter('view', _views[i] == 'all' ? null : _views[i]),
          ),
          const SizedBox(height: DmstSpacing.md),
          AdminListToolbar(
            searchHint: 'Search by name, Member ID or Family ID',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: narrowed
                ? () => list.setQuery(
                    ListQuery(
                      pageSize: state.query.pageSize,
                      filters: <String, Object?>{
                        if (view != 'all') 'view': view,
                      },
                    ),
                  )
                : null,
            filters: adminLocationFilters(ref, state.query, list.setFilters),
          ),
          AdminPagedTable<OnboardingRow>(
            state: state,
            controller: list,
            what: 'onboardings',
            emptyTitle: 'No approved members yet',
            emptyMessage:
                'A member appears here as soon as their registration is approved.',
            filteredEmptyTitle: switch (view) {
              'awaiting' => 'No onboardings in progress match',
              'failed' => 'No failed onboardings match',
              'completed' => 'No completed onboardings match',
              _ => 'No onboardings match',
            },
            minWidth: 980,
            onRowTap: (OnboardingRow r) =>
                context.go('/onboardings/${r.memberId}'),
            columns: <AdminColumn<OnboardingRow>>[
              AdminColumn<OnboardingRow>(
                label: 'Member',
                flex: 3,
                cell: (BuildContext context, OnboardingRow r) =>
                    AdminCellText(r.fullName, strong: true),
              ),
              AdminColumn<OnboardingRow>(
                label: 'Member ID',
                width: 220,
                cell: (BuildContext context, OnboardingRow r) =>
                    DmstIdBadge(id: r.memberCode, label: 'Member ID'),
              ),
              AdminColumn<OnboardingRow>(
                label: 'Family',
                width: 190,
                cell: (BuildContext context, OnboardingRow r) => Tooltip(
                  message: 'Open family onboarding',
                  child: DmstLink(
                    r.familyCode,
                    onTap: () =>
                        context.go('/onboardings/families/${r.familyCode}'),
                  ),
                ),
              ),
              AdminColumn<OnboardingRow>.text(
                label: 'Location',
                flex: 2,
                value: (OnboardingRow r) => r.location,
              ),
              AdminColumn<OnboardingRow>(
                label: 'Status',
                width: 150,
                cell: (BuildContext context, OnboardingRow r) =>
                    DmstStatusChip(r.status),
              ),
              AdminColumn<OnboardingRow>.text(
                label: 'Progress',
                width: 130,
                value: (OnboardingRow r) => r.progressLabel,
              ),
              AdminColumn<OnboardingRow>.text(
                label: 'Approved',
                width: 130,
                value: (OnboardingRow r) => DmstFormat.date(r.approvedAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

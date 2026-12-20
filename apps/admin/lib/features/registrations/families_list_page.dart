import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

/// Families — `/families`. Newest first; the API offers no sorting.
class FamiliesListPage extends ConsumerWidget {
  /// Creates the page.
  const FamiliesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<FamilyRow> state = ref.watch(familiesListProvider);
    final PagedListController<FamilyRow> list = ref.read(
      familiesListProvider.notifier,
    );
    final bool canCreate = can(ref, Perms.registrationsCreate);

    return AdminPage(
      title: 'Families',
      subtitle: 'Registered families, newest first.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: 'Search by Family ID or member name',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              ...adminLocationFilters(ref, state.query, list.setFilters),
              AdminDateFilter(
                label: 'Registered from',
                value: state.query.filter('from') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('from', d),
              ),
              AdminDateFilter(
                label: 'Registered to',
                value: state.query.filter('to') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('to', d),
              ),
            ],
          ),
          AdminPagedTable<FamilyRow>(
            state: state,
            controller: list,
            what: 'families',
            emptyTitle: 'No families yet',
            emptyMessage:
                'A family appears here when its first member is registered.',
            emptyAction: canCreate
                ? DmstButton.secondary(
                    label: 'New registration',
                    size: DmstButtonSize.md,
                    onPressed: () => context.go('/registrations/new'),
                  )
                : null,
            filteredEmptyTitle: 'No families match these filters',
            minWidth: 960,
            rowHeight: 60,
            onRowTap: (FamilyRow f) =>
                context.go('/families/${Uri.encodeComponent(f.familyCode)}'),
            columns: <AdminColumn<FamilyRow>>[
              AdminColumn<FamilyRow>(
                label: 'Family ID',
                width: 220,
                cell: (BuildContext context, FamilyRow f) => Align(
                  alignment: Alignment.centerLeft,
                  child: DmstIdBadge(id: f.familyCode, label: 'Family ID'),
                ),
              ),
              AdminColumn<FamilyRow>(
                label: 'Head of family',
                flex: 3,
                cell: (BuildContext context, FamilyRow f) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AdminCellText(f.headName, strong: true),
                    if (f.headMobile != null)
                      AdminCellText(
                        DmstMask.mobileDisplay(f.headMobile),
                        muted: true,
                      ),
                  ],
                ),
              ),
              AdminColumn<FamilyRow>.text(
                label: 'Location',
                flex: 3,
                value: (FamilyRow f) => f.place,
              ),
              AdminColumn<FamilyRow>.text(
                label: 'Members',
                width: 100,
                numeric: true,
                value: (FamilyRow f) => DmstFormat.number(f.memberCount),
              ),
              AdminColumn<FamilyRow>.text(
                label: 'Approved',
                width: 100,
                numeric: true,
                value: (FamilyRow f) => DmstFormat.number(f.activeCount),
              ),
              AdminColumn<FamilyRow>.text(
                label: 'Registered',
                width: 180,
                value: (FamilyRow f) => DmstFormat.dateTime(f.createdAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

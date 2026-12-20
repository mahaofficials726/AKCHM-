import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'audit_models.dart';
import 'audit_repository.dart';

/// Audit logs — `/audit`. Reference implementation of a list screen: a
/// `pagedListProvider`, a toolbar with search and filters, and the table.
class AuditListPage extends ConsumerWidget {
  /// Creates the page.
  const AuditListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<AuditEntry> state = ref.watch(auditListProvider);
    final PagedListController<AuditEntry> list = ref.read(
      auditListProvider.notifier,
    );

    return AdminPage(
      title: 'Audit logs',
      subtitle: 'Every sign-in, change and decision, newest first.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: 'Search what happened',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'Anyone',
                value: state.query.filter('actorType') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('ADMIN', 'Administrators'),
                  AdminFilterOption<String>('MEMBER', 'Members'),
                  AdminFilterOption<String>('SYSTEM', 'System'),
                ],
                onChanged: (String? v) => list.setFilter('actorType', v),
              ),
              AdminDateFilter(
                label: 'From',
                value: state.query.filter('from') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('from', d),
              ),
              AdminDateFilter(
                label: 'To',
                value: state.query.filter('to') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('to', d),
              ),
            ],
          ),
          AdminPagedTable<AuditEntry>(
            state: state,
            controller: list,
            what: 'audit entries',
            emptyTitle: 'No activity recorded yet',
            emptyMessage:
                'Sign-ins, changes and decisions appear here as they happen.',
            filteredEmptyTitle: 'No audit entries match',
            minWidth: 900,
            onRowTap: (AuditEntry e) => context.go('/audit/${e.id}'),
            columns: <AdminColumn<AuditEntry>>[
              AdminColumn<AuditEntry>.text(
                label: 'When',
                width: 190,
                value: (AuditEntry e) => DmstFormat.dateTime(e.createdAt),
              ),
              AdminColumn<AuditEntry>(
                label: 'Who',
                flex: 2,
                cell: (BuildContext context, AuditEntry e) =>
                    AdminCellText(e.actorName, strong: true),
              ),
              AdminColumn<AuditEntry>.text(
                label: 'Action',
                flex: 2,
                value: (AuditEntry e) => e.actionLabel,
              ),
              AdminColumn<AuditEntry>.text(
                label: 'What happened',
                flex: 5,
                value: (AuditEntry e) => e.summary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

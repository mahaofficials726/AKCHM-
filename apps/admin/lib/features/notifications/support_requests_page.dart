import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'support_request_dialog.dart';

/// Support requests — `/notifications/support`. Requests raised from the
/// member app, newest first; a row opens the request to answer it.
class SupportRequestsPage extends ConsumerWidget {
  /// Creates the page.
  const SupportRequestsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<SupportRequest> state = ref.watch(supportListProvider);
    final PagedListController<SupportRequest> list = ref.read(
      supportListProvider.notifier,
    );

    Future<void> open(SupportRequest r) async {
      final bool changed = await showSupportRequest(context, r);
      if (changed) {
        await list.refresh();
        ref.invalidate(alertsProvider);
      }
    }

    return AdminPage(
      title: 'Support requests',
      subtitle: 'Questions and problems members raised from the app.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All statuses',
                value: state.query.filter('status') as String?,
                options: <AdminFilterOption<String>>[
                  for (final String s in supportStatuses)
                    AdminFilterOption<String>(
                      s,
                      DmstStatusChip.describe(s).label,
                    ),
                ],
                onChanged: (String? v) => list.setFilter('status', v),
              ),
            ],
          ),
          AdminPagedTable<SupportRequest>(
            state: state,
            controller: list,
            what: 'support requests',
            emptyTitle: 'No support requests yet',
            emptyMessage:
                'Requests members send from the Help screen of the app '
                'appear here.',
            filteredEmptyTitle: 'No support requests with this status',
            minWidth: 980,
            onRowTap: open,
            columns: <AdminColumn<SupportRequest>>[
              AdminColumn<SupportRequest>(
                label: 'Request',
                width: 140,
                cell: (BuildContext context, SupportRequest r) =>
                    DmstIdBadge(id: r.ticketNo, label: 'Request number'),
              ),
              AdminColumn<SupportRequest>(
                label: 'Subject',
                flex: 4,
                cell: (BuildContext context, SupportRequest r) =>
                    AdminCellText(r.subject, strong: true),
              ),
              AdminColumn<SupportRequest>.text(
                label: 'About',
                flex: 2,
                value: (SupportRequest r) => enumLabel(r.category),
              ),
              AdminColumn<SupportRequest>.text(
                label: 'From',
                flex: 2,
                value: (SupportRequest r) => r.accountName,
              ),
              AdminColumn<SupportRequest>(
                label: 'Status',
                width: 150,
                cell: (BuildContext context, SupportRequest r) =>
                    DmstStatusChip(r.status),
              ),
              AdminColumn<SupportRequest>.text(
                label: 'Raised',
                width: 180,
                value: (SupportRequest r) => DmstFormat.dateTime(r.createdAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Support request statuses, in workflow order.
const List<String> supportStatuses = <String>[
  'OPEN',
  'IN_PROGRESS',
  'RESOLVED',
  'CLOSED',
];

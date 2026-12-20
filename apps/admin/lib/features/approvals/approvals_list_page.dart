import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'approval_models.dart';
import 'approval_repository.dart';

/// Approvals — `/approvals?queue=`. One tab per queue the API defines, with
/// live counts; each row opens the review page.
class ApprovalsListPage extends ConsumerWidget {
  /// Creates the page.
  const ApprovalsListPage({super.key, this.queue});

  /// Route value `queue` (null when the route has none).
  final String? queue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApprovalQueue current = ApprovalQueue.parse(queue);
    final ApprovalCounts? counts = ref
        .watch(approvalCountsProvider)
        .valueOrNull;
    final PagedListState<ApprovalRow> state = ref.watch(
      approvalsListProvider(current),
    );
    final PagedListController<ApprovalRow> list = ref.read(
      approvalsListProvider(current).notifier,
    );
    final ListQuery q = state.query;

    return AdminPage(
      title: 'Approvals',
      subtitle: 'Open queues list the longest-waiting registration first.',
      actions: <Widget>[
        DmstButton.secondary(
          label: 'Refresh queues',
          icon: LucideIcons.refreshCw,
          size: DmstButtonSize.md,
          onPressed: () {
            ref.invalidate(approvalCountsProvider);
            list.refresh();
          },
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DmstTabs(
              tabs: <DmstTab>[
                for (final ApprovalQueue t in ApprovalQueue.values)
                  DmstTab(t.label, count: counts?.of(t)),
              ],
              index: current.index,
              onChanged: (int i) =>
                  context.go('/approvals?queue=${ApprovalQueue.values[i].key}'),
            ),
          ),
          const SizedBox(height: 16),
          AdminListToolbar(
            searchHint: 'Search by name, ID or mobile',
            initialSearch: q.search,
            onSearch: list.setSearch,
            onClear: q.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              ...adminLocationFilters(ref, q, list.setFilters, levels: 2),
              AdminFilterDropdown<String>(
                allLabel: 'All types',
                width: 180,
                value: q.filter('type') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('NEW_FAMILY', 'New family'),
                  AdminFilterOption<String>(
                    'EXISTING_FAMILY',
                    'Added to family',
                  ),
                ],
                onChanged: (String? v) => list.setFilter('type', v),
              ),
              AdminFilterDropdown<String>(
                allLabel: 'Any source',
                width: 180,
                value: q.filter('channel') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('APP', 'Member app'),
                  AdminFilterOption<String>('ADMIN', 'Entered by an officer'),
                ],
                onChanged: (String? v) => list.setFilter('channel', v),
              ),
              AdminDateFilter(
                label: 'Submitted from',
                value: q.filter('from') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('from', d),
              ),
              AdminDateFilter(
                label: 'Submitted to',
                value: q.filter('to') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('to', d),
              ),
            ],
          ),
          AdminPagedTable<ApprovalRow>(
            state: state,
            controller: list,
            what: 'this queue',
            emptyTitle: current.emptyTitle,
            emptyMessage: current.emptyMessage,
            filteredEmptyTitle: 'No registrations in this queue match',
            minWidth: 980,
            onRowTap: (ApprovalRow r) => context.go('/approvals/${r.id}'),
            columns: <AdminColumn<ApprovalRow>>[
              AdminColumn<ApprovalRow>(
                label: 'Registration ID',
                sortKey: 'regNo',
                width: 170,
                cell: (BuildContext context, ApprovalRow r) =>
                    AdminCellText(r.regNo, strong: true),
              ),
              AdminColumn<ApprovalRow>(
                label: 'Applicant',
                sortKey: 'memberName',
                flex: 3,
                cell: (BuildContext context, ApprovalRow r) => _Applicant(r),
              ),
              AdminColumn<ApprovalRow>.text(
                label: 'Location',
                flex: 2,
                value: (ApprovalRow r) => r.place,
              ),
              AdminColumn<ApprovalRow>.text(
                label: 'Source',
                width: 130,
                value: (ApprovalRow r) =>
                    r.channel == 'ADMIN' ? 'Officer' : 'Member app',
              ),
              AdminColumn<ApprovalRow>.text(
                label: 'Submitted',
                sortKey: 'submittedAt',
                width: 180,
                value: (ApprovalRow r) => DmstFormat.dateTime(r.submittedAt),
              ),
              if (current.isOpen)
                AdminColumn<ApprovalRow>.text(
                  label: 'Waiting',
                  width: 100,
                  value: (ApprovalRow r) => waitingFor(
                    current == ApprovalQueue.correction
                        ? r.updatedAt
                        : r.submittedAt,
                  ),
                )
              else
                AdminColumn<ApprovalRow>.text(
                  label: 'Decided',
                  sortKey: 'updatedAt',
                  width: 130,
                  value: (ApprovalRow r) => DmstFormat.date(r.updatedAt),
                ),
              AdminColumn<ApprovalRow>(
                label: 'Checks',
                width: 190,
                cell: (BuildContext context, ApprovalRow r) => _Checks(r),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Applicant extends StatelessWidget {
  const _Applicant(this.row);

  final ApprovalRow row;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          row.memberName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DmstTypography.bodyStrong.copyWith(color: t.textPrimary),
        ),
        Text(
          row.type == 'NEW_FAMILY'
              ? 'New family, head of family'
              : 'Joining family ${row.familyCode ?? ''}'.trim(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DmstTypography.caption.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }
}

/// The things an officer needs to know before opening the row: warnings and
/// an unverified mobile number. Text plus colour, never colour alone.
class _Checks extends StatelessWidget {
  const _Checks(this.row);

  final ApprovalRow row;

  @override
  Widget build(BuildContext context) {
    if (row.warningCount > 0) {
      return DmstStatusChip.tone(
        label: row.warningCount == 1
            ? '1 warning'
            : '${row.warningCount} warnings',
        tone: DmstTone.warning,
        icon: LucideIcons.triangleAlert,
      );
    }
    if (row.contactVerification != 'VERIFIED') {
      return const DmstStatusChip.tone(
        label: 'Mobile not verified',
        tone: DmstTone.neutral,
      );
    }
    if (row.identityVerification == 'PENDING' ||
        row.identityVerification == 'FAILED') {
      return DmstStatusChip.tone(
        label: row.identityVerification == 'FAILED'
            ? 'Identity check failed'
            : 'Identity not checked',
        tone: row.identityVerification == 'FAILED'
            ? DmstTone.danger
            : DmstTone.neutral,
      );
    }
    return const AdminCellText('No warnings', muted: true);
  }
}

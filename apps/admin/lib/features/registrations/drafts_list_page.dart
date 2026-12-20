import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

/// Drafts — `/drafts`. Registrations started in the member app and not
/// submitted yet. Read-only: the API offers no search, filter or action.
class DraftsListPage extends ConsumerWidget {
  /// Creates the page.
  const DraftsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<DraftRow> state = ref.watch(draftsListProvider);
    final PagedListController<DraftRow> list = ref.read(
      draftsListProvider.notifier,
    );
    final bool canViewFamilies = can(ref, Perms.registrationsView);

    return AdminPage(
      title: 'Drafts',
      subtitle:
          'Registrations started in the member app and not submitted yet, '
          'most recently edited first. Only the member can finish a draft.',
      child: AdminPagedTable<DraftRow>(
        state: state,
        controller: list,
        what: 'drafts',
        emptyTitle: 'No drafts yet',
        emptyMessage: 'Registrations started but not submitted appear here.',
        minWidth: 980,
        rowHeight: 60,
        columns: <AdminColumn<DraftRow>>[
          AdminColumn<DraftRow>(
            label: 'Applicant',
            flex: 3,
            cell: (BuildContext context, DraftRow d) => AdminCellText(
              d.memberName ?? 'Name not entered yet',
              strong: d.memberName != null,
              muted: d.memberName == null,
            ),
          ),
          AdminColumn<DraftRow>(
            label: 'For',
            flex: 3,
            cell: (BuildContext context, DraftRow d) => d.familyCode == null
                ? AdminCellText(
                    d.mode == 'EXISTING_FAMILY'
                        ? 'An existing family'
                        : 'A new family',
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: canViewFamilies
                        ? DmstLink(
                            d.familyCode!,
                            onTap: () => context.go(
                              '/families/${Uri.encodeComponent(d.familyCode!)}',
                            ),
                          )
                        : DmstIdBadge(id: d.familyCode!, label: 'Family ID'),
                  ),
          ),
          AdminColumn<DraftRow>(
            label: 'Member account',
            flex: 3,
            cell: (BuildContext context, DraftRow d) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AdminCellText(d.accountName),
                if (d.accountMobile != null)
                  AdminCellText(
                    DmstMask.mobileDisplay(d.accountMobile),
                    muted: true,
                  ),
              ],
            ),
          ),
          AdminColumn<DraftRow>.text(
            label: 'Step reached',
            width: 120,
            value: (DraftRow d) => d.step == null ? null : 'Step ${d.step}',
          ),
          AdminColumn<DraftRow>.text(
            label: 'Last edited',
            width: 180,
            value: (DraftRow d) => DmstFormat.dateTime(d.updatedAt),
          ),
          AdminColumn<DraftRow>(
            label: 'Activity',
            width: 130,
            cell: (BuildContext context, DraftRow d) => Align(
              alignment: Alignment.centerLeft,
              child: d.stale
                  ? const DmstStatusChip.tone(
                      label: 'Inactive',
                      tone: DmstTone.warning,
                    )
                  : const DmstStatusChip.tone(
                      label: 'In progress',
                      tone: DmstTone.info,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

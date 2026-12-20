import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'document_form.dart' show cmsAllServicesProvider;
import 'pages_list_page.dart' show cmsStatusFilterOptions;

/// Services — `/cms/services`. The list is in the order members see;
/// the arrows change it through `POST /admin/cms/services/reorder`.
class ServicesListPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const ServicesListPage({super.key});

  @override
  ConsumerState<ServicesListPage> createState() => _ServicesListPageState();
}

class _ServicesListPageState extends ConsumerState<ServicesListPage> {
  bool _moving = false;

  Future<void> _move(List<ServiceRow> rows, ServiceRow row, int by) async {
    final List<String> ids = rows.map((ServiceRow s) => s.id).toList();
    final int i = ids.indexOf(row.id);
    if (i < 0 || i + by < 0 || i + by >= ids.length) return;
    ids.insert(i + by, ids.removeAt(i));
    setState(() => _moving = true);
    try {
      await ref.read(cmsRepositoryProvider).reorderServices(ids);
      if (mounted) showAdminMessage(context, 'Service order saved');
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      ref.invalidate(cmsAllServicesProvider);
      await ref.read(servicesListProvider.notifier).refresh();
      if (mounted) setState(() => _moving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final PagedListState<ServiceRow> state = ref.watch(servicesListProvider);
    final PagedListController<ServiceRow> list = ref.read(
      servicesListProvider.notifier,
    );
    final bool canManage = can(ref, Perms.cmsServices);
    final List<ServiceCategory> categories =
        ref.watch(serviceCategoriesProvider).valueOrNull ??
        const <ServiceCategory>[];
    final List<ServiceRow> rows = state.items;
    // Reordering sends the whole list, so it is only offered when the whole
    // list is on screen.
    final bool filtered = state.query.hasCriteria;
    final bool canReorder = canManage && !filtered;

    return AdminPage(
      title: 'Services',
      subtitle: 'Schemes and help members can read about and apply for in the app.',
      actions: <Widget>[
        if (canManage)
          DmstButton(
            label: 'New service',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => context.go('/cms/services/new'),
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
            onClear: filtered ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All statuses',
                value: state.query.filter('status') as String?,
                options: cmsStatusFilterOptions,
                onChanged: (String? v) => list.setFilter('status', v),
              ),
              AdminFilterDropdown<String>(
                allLabel: 'All categories',
                value: state.query.filter('categoryId') as String?,
                enabled: categories.isNotEmpty,
                options: <AdminFilterOption<String>>[
                  for (final ServiceCategory c in categories)
                    AdminFilterOption<String>(c.id, c.name),
                ],
                onChanged: (String? v) => list.setFilter('categoryId', v),
              ),
            ],
          ),
          if (canManage && filtered && rows.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Clear the search and filters to change the order of services.',
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ),
          AdminPagedTable<ServiceRow>(
            state: state,
            controller: list,
            what: 'services',
            showFooter: false,
            minWidth: 900,
            emptyTitle: 'No services yet',
            emptyMessage:
                'Services you publish appear under Services in the app.',
            emptyAction: canManage
                ? DmstButton.secondary(
                    label: 'New service',
                    size: DmstButtonSize.md,
                    onPressed: () => context.go('/cms/services/new'),
                  )
                : null,
            filteredEmptyTitle: 'No services match',
            onRowTap: (ServiceRow s) => context.go('/cms/services/${s.id}'),
            columns: <AdminColumn<ServiceRow>>[
              if (canReorder)
                AdminColumn<ServiceRow>(
                  label: 'Order',
                  width: 124,
                  cell: (BuildContext context, ServiceRow s) {
                    final int i = rows.indexOf(s);
                    return Row(
                      children: <Widget>[
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${i + 1}',
                            style: DmstTypography.monoNum.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                        DmstIconButton(
                          icon: LucideIcons.arrowUp,
                          tooltip: 'Move ${s.title} up',
                          size: 36,
                          onPressed: _moving || state.isLoading || i <= 0
                              ? null
                              : () => _move(rows, s, -1),
                        ),
                        DmstIconButton(
                          icon: LucideIcons.arrowDown,
                          tooltip: 'Move ${s.title} down',
                          size: 36,
                          onPressed:
                              _moving ||
                                  state.isLoading ||
                                  i < 0 ||
                                  i >= rows.length - 1
                              ? null
                              : () => _move(rows, s, 1),
                        ),
                      ],
                    );
                  },
                ),
              AdminColumn<ServiceRow>(
                label: 'Service',
                flex: 4,
                cell: (BuildContext context, ServiceRow s) =>
                    AdminCellText(s.title, strong: true),
              ),
              AdminColumn<ServiceRow>.text(
                label: 'Category',
                flex: 2,
                value: (ServiceRow s) => s.category ?? 'No category',
              ),
              AdminColumn<ServiceRow>(
                label: 'Status',
                width: 210,
                cell: (BuildContext context, ServiceRow s) => Wrap(
                  spacing: 6,
                  children: <Widget>[
                    DmstStatusChip(s.status),
                    if (s.isFeatured)
                      const DmstStatusChip.tone(
                        label: 'Featured',
                        tone: DmstTone.info,
                      ),
                  ],
                ),
              ),
              AdminColumn<ServiceRow>.text(
                label: 'Questions',
                width: 100,
                numeric: true,
                value: (ServiceRow s) => '${s.faqCount}',
              ),
              AdminColumn<ServiceRow>.text(
                label: 'Last changed',
                width: 180,
                value: (ServiceRow s) => DmstFormat.dateTime(s.updatedAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

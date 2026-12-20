import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';

/// Filter choices shared by the CMS lists that use the content status.
const List<AdminFilterOption<String>> cmsStatusFilterOptions =
    <AdminFilterOption<String>>[
      AdminFilterOption<String>('DRAFT', 'Draft'),
      AdminFilterOption<String>('PUBLISHED', 'Published'),
      AdminFilterOption<String>('ARCHIVED', 'Archived'),
    ];

/// Pages — `/cms/pages`. Long-form content such as "About us".
class PagesListPage extends ConsumerWidget {
  /// Creates the page.
  const PagesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<CmsPage> state = ref.watch(cmsPagesListProvider);
    final PagedListController<CmsPage> list = ref.read(
      cmsPagesListProvider.notifier,
    );
    final bool canEdit = can(ref, Perms.cmsEdit);
    return AdminPage(
      title: 'Pages',
      subtitle: 'Long-form content members open from the app, such as About us.',
      actions: <Widget>[
        if (canEdit)
          DmstButton(
            label: 'New page',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => context.go('/cms/pages/new'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: 'Search by title or address',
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
          AdminPagedTable<CmsPage>(
            state: state,
            controller: list,
            what: 'pages',
            showFooter: false,
            emptyTitle: 'No pages yet',
            emptyMessage:
                'Pages hold longer text such as About us or membership rules.',
            emptyAction: canEdit
                ? DmstButton.secondary(
                    label: 'New page',
                    size: DmstButtonSize.md,
                    onPressed: () => context.go('/cms/pages/new'),
                  )
                : null,
            filteredEmptyTitle: 'No pages match',
            onRowTap: (CmsPage p) => context.go('/cms/pages/${p.id}'),
            columns: <AdminColumn<CmsPage>>[
              AdminColumn<CmsPage>(
                label: 'Title',
                flex: 3,
                cell: (BuildContext context, CmsPage p) =>
                    AdminCellText(p.title, strong: true),
              ),
              AdminColumn<CmsPage>.text(
                label: 'Address',
                flex: 2,
                value: (CmsPage p) => p.slug,
              ),
              AdminColumn<CmsPage>(
                label: 'Status',
                width: 290,
                cell: (BuildContext context, CmsPage p) => Wrap(
                  spacing: 6,
                  children: <Widget>[
                    DmstStatusChip(p.status),
                    if (p.hasUnpublishedChanges) const CmsUnpublishedChip(),
                  ],
                ),
              ),
              AdminColumn<CmsPage>.text(
                label: 'Last changed',
                width: 190,
                value: (CmsPage p) => DmstFormat.dateTime(p.updatedAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

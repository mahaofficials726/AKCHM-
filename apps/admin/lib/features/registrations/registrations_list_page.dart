import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

const List<String> _statuses = <String>[
  'SUBMITTED',
  'VERIFIED',
  'CORRECTION_REQUESTED',
  'APPROVED',
  'REJECTED',
];
const Map<String, String> _queues = <String, String>{
  'pending': 'Ready for review',
  'contact': 'Mobile not verified',
  'correction': 'Sent back for correction',
  'verified': 'Verified, awaiting approval',
  'approved': 'Approved',
  'rejected': 'Rejected',
};
const List<(String, String)> _views = <(String, String)>[
  ('all', 'All'),
  ('new', 'New this week'),
  ('incomplete', 'Incomplete'),
  ('families', 'New families'),
  ('members', 'Added to a family'),
];
const List<String> _sorts = <String>[
  'submittedAt',
  'regNo',
  'memberName',
  'status',
  'updatedAt',
];
const List<String> _locationKeys = <String>[
  'districtId',
  'talukId',
  'gramPanchayatId',
  'villageId',
];

/// Turns the list query into URL parameters (defaults are left out), so a
/// filtered view can be linked, reloaded and reached with the back button.
Map<String, String> registrationsQueryToUrl(ListQuery q) {
  final Map<String, String> out = <String, String>{};
  if (q.search.trim().isNotEmpty) out['q'] = q.search.trim();
  q.filters.forEach((String k, Object? v) {
    final String? s = ListQuery.encodeValue(v);
    if (s != null) out[k] = s;
  });
  final bool defaultSort =
      (q.sort == null || q.sort == 'submittedAt') && q.dir == SortDir.desc;
  if (!defaultSort && q.sort != null) {
    out['sort'] = q.sort!;
    out['dir'] = q.dir.name;
  }
  if (q.page > 1) out['page'] = '${q.page}';
  if (q.pageSize != registrationsInitialQuery.pageSize) {
    out['pageSize'] = '${q.pageSize}';
  }
  return out;
}

/// Reads the list query from URL parameters. Unknown values are ignored so
/// a mistyped link shows the unfiltered list instead of an error.
ListQuery registrationsQueryFromUrl(Map<String, String> p) {
  final Map<String, Object?> filters = <String, Object?>{};
  void pick(String key, Iterable<String> allowed) {
    final String? v = p[key];
    if (v != null && allowed.contains(v)) filters[key] = v;
  }

  pick('status', _statuses);
  pick('type', const <String>['NEW_FAMILY', 'EXISTING_FAMILY']);
  pick('channel', const <String>['APP', 'ADMIN']);
  pick('queue', _queues.keys);
  pick(
    'view',
    _views.map(((String, String) v) => v.$1).where((String v) => v != 'all'),
  );
  for (final String k in _locationKeys) {
    final String? v = p[k];
    if (v != null && v.isNotEmpty) filters[k] = v;
  }
  for (final String k in const <String>['from', 'to']) {
    final String? v = p[k];
    final DateTime? d = v != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)
        ? DateTime.tryParse(v)
        : null;
    if (d != null) filters[k] = DateTime(d.year, d.month, d.day);
  }
  final String? sort = _sorts.contains(p['sort']) ? p['sort'] : null;
  final int page = int.tryParse(p['page'] ?? '') ?? 1;
  final int pageSize = int.tryParse(p['pageSize'] ?? '') ?? 20;
  return ListQuery(
    search: p['q'] ?? '',
    filters: filters,
    sort: sort ?? 'submittedAt',
    dir: sort == null
        ? SortDir.desc
        : (p['dir'] == 'asc' ? SortDir.asc : SortDir.desc),
    page: page < 1 ? 1 : page,
    pageSize: const <int>[10, 20, 50, 100].contains(pageSize) ? pageSize : 20,
  );
}

/// All registrations — `/registrations`. Server paging, search, sort and
/// filters; the filters live in the URL (`/registrations?status=APPROVED`).
class RegistrationsListPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const RegistrationsListPage({super.key});

  @override
  ConsumerState<RegistrationsListPage> createState() =>
      _RegistrationsListPageState();
}

class _RegistrationsListPageState extends ConsumerState<RegistrationsListPage> {
  Map<String, String> _urlParams = const <String, String>{};
  bool _seenUrl = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Uri uri = GoRouterState.of(context).uri;
    if (uri.path != '/registrations') return;
    final Map<String, String> params = uri.queryParameters;
    if (_seenUrl && mapEquals(params, _urlParams)) return;
    _seenUrl = true;
    _urlParams = params;
    // The URL changed (deep link, back button): make the list follow it.
    final ListQuery wanted = registrationsQueryFromUrl(params);
    Future<void>.microtask(() {
      if (!mounted) return;
      final ListQuery current = ref.read(registrationsListProvider).query;
      if (!mapEquals(
        registrationsQueryToUrl(current),
        registrationsQueryToUrl(wanted),
      )) {
        ref.read(registrationsListProvider.notifier).setQuery(wanted);
      }
    });
  }

  void _queryChanged(ListQuery q) {
    final Map<String, String> params = registrationsQueryToUrl(q);
    if (mapEquals(
      params,
      registrationsQueryToUrl(registrationsQueryFromUrl(_urlParams)),
    )) {
      return;
    }
    _urlParams = params;
    context.go(
      Uri(
        path: '/registrations',
        queryParameters: params.isEmpty ? null : params,
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ListQuery>(
      registrationsListProvider.select(
        (PagedListState<RegistrationRow> s) => s.query,
      ),
      (ListQuery? _, ListQuery next) => _queryChanged(next),
    );
    final PagedListState<RegistrationRow> state = ref.watch(
      registrationsListProvider,
    );
    final PagedListController<RegistrationRow> list = ref.read(
      registrationsListProvider.notifier,
    );
    final ListQuery query = state.query;
    final bool canCreate = can(ref, Perms.registrationsCreate);

    final Map<String, String> location = <String, String>{
      for (final String k in _locationKeys)
        if (query.filter(k) is String) k: query.filter(k)! as String,
    };
    final RegistrationCounts? counts = ref
        .watch(
          registrationCountsProvider(
            Uri(queryParameters: location.isEmpty ? null : location).query,
          ),
        )
        .valueOrNull;
    final String view = (query.filter('view') as String?) ?? 'all';
    final int viewIndex = _views.indexWhere(
      ((String, String) v) => v.$1 == view,
    );

    void goNew() => context.go('/registrations/new');

    return AdminPage(
      title: 'All registrations',
      actions: <Widget>[
        if (canCreate)
          DmstButton(
            label: 'New registration',
            icon: LucideIcons.userPlus,
            size: DmstButtonSize.md,
            onPressed: goNew,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstTabs(
            tabs: <DmstTab>[
              for (final (String, String) v in _views)
                DmstTab(v.$2, count: counts?.forView(v.$1)),
            ],
            index: viewIndex < 0 ? 0 : viewIndex,
            onChanged: (int i) => list.setFilter(
              'view',
              _views[i].$1 == 'all' ? null : _views[i].$1,
            ),
          ),
          const SizedBox(height: DmstSpacing.md),
          AdminListToolbar(
            searchHint: 'Search by name, ID or mobile number',
            initialSearch: query.search,
            onSearch: list.setSearch,
            onClear: query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All statuses',
                value: query.filter('status') as String?,
                options: <AdminFilterOption<String>>[
                  for (final String s in _statuses)
                    AdminFilterOption<String>(
                      s,
                      DmstStatusChip.describe(s).label,
                    ),
                ],
                onChanged: (String? v) => list.setFilter('status', v),
              ),
              AdminFilterDropdown<String>(
                allLabel: 'All review queues',
                width: 240,
                value: query.filter('queue') as String?,
                options: <AdminFilterOption<String>>[
                  for (final MapEntry<String, String> q in _queues.entries)
                    AdminFilterOption<String>(q.key, q.value),
                ],
                onChanged: (String? v) => list.setFilter('queue', v),
              ),
              AdminFilterDropdown<String>(
                allLabel: 'New and added members',
                width: 220,
                value: query.filter('type') as String?,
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
                allLabel: 'Entered by anyone',
                value: query.filter('channel') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('APP', 'Member app'),
                  AdminFilterOption<String>('ADMIN', 'Administrator'),
                ],
                onChanged: (String? v) => list.setFilter('channel', v),
              ),
              ...adminLocationFilters(ref, query, list.setFilters),
              AdminDateFilter(
                label: 'Submitted from',
                value: query.filter('from') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('from', d),
              ),
              AdminDateFilter(
                label: 'Submitted to',
                value: query.filter('to') as DateTime?,
                onChanged: (DateTime? d) => list.setFilter('to', d),
              ),
            ],
          ),
          AdminPagedTable<RegistrationRow>(
            state: state,
            controller: list,
            what: 'registrations',
            emptyTitle: 'No registrations yet',
            emptyMessage: canCreate
                ? 'Registrations submitted from the member app or entered '
                      'by an officer appear here.'
                : 'Registrations submitted from the member app appear here.',
            emptyAction: canCreate
                ? DmstButton.secondary(
                    label: 'New registration',
                    size: DmstButtonSize.md,
                    onPressed: goNew,
                  )
                : null,
            filteredEmptyTitle: 'No registrations match these filters',
            minWidth: 1040,
            rowHeight: 60,
            onRowTap: (RegistrationRow r) =>
                context.go('/registrations/${r.id}'),
            columns: <AdminColumn<RegistrationRow>>[
              AdminColumn<RegistrationRow>(
                label: 'Registration ID',
                sortKey: 'regNo',
                width: 170,
                cell: (BuildContext context, RegistrationRow r) =>
                    AdminCellText(r.regNo, strong: true),
              ),
              AdminColumn<RegistrationRow>(
                label: 'Applicant',
                sortKey: 'memberName',
                flex: 3,
                cell: (BuildContext context, RegistrationRow r) =>
                    _ApplicantCell(row: r),
              ),
              AdminColumn<RegistrationRow>(
                label: 'Member ID',
                width: 230,
                cell: (BuildContext context, RegistrationRow r) =>
                    r.memberCode == null
                    ? const AdminCellText(null)
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: DmstIdBadge(
                          id: r.memberCode!,
                          label: 'Member ID',
                        ),
                      ),
              ),
              AdminColumn<RegistrationRow>.text(
                label: 'Location',
                flex: 3,
                value: (RegistrationRow r) => r.location.short,
              ),
              AdminColumn<RegistrationRow>.text(
                label: 'Submitted',
                sortKey: 'submittedAt',
                width: 180,
                value: (RegistrationRow r) =>
                    DmstFormat.dateTime(r.submittedAt),
              ),
              AdminColumn<RegistrationRow>(
                label: 'Status',
                sortKey: 'status',
                width: 230,
                cell: (BuildContext context, RegistrationRow r) =>
                    _StatusCell(row: r),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ApplicantCell extends StatelessWidget {
  const _ApplicantCell({required this.row});

  final RegistrationRow row;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String sub = <String>[
      if (row.isHead) 'Head of family',
      if (row.mobile != null) DmstMask.mobileDisplay(row.mobile),
    ].join(', ');
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AdminCellText(row.memberName, strong: true),
        if (sub.isNotEmpty)
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DmstTypography.caption.copyWith(color: t.textSecondary),
          ),
      ],
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.row});

  final RegistrationRow row;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool open = row.status == 'SUBMITTED' || row.status == 'VERIFIED';
    final bool unverified = open && row.contactVerification == 'UNVERIFIED';
    return Row(
      children: <Widget>[
        Flexible(child: DmstStatusChip(row.status)),
        if (unverified)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Tooltip(
              message: 'Mobile number not verified',
              child: Icon(
                LucideIcons.phoneOff,
                size: 16,
                color: t.warning,
                semanticLabel: 'Mobile number not verified',
              ),
            ),
          ),
        if (row.warningCount > 0)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Tooltip(
              message: row.warningCount == 1
                  ? '1 warning for the reviewer'
                  : '${row.warningCount} warnings for the reviewer',
              child: Icon(
                LucideIcons.triangleAlert,
                size: 16,
                color: t.warning,
                semanticLabel: '${row.warningCount} warnings',
              ),
            ),
          ),
      ],
    );
  }
}

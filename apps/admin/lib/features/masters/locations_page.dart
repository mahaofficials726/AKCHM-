import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'location_form_dialog.dart';
import 'location_import_dialog.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// The record a level is narrowed to ("taluks in Mysuru").
class _Scope {
  const _Scope(this.id, this.label);

  final String id;
  final String label;
}

/// Locations — `/masters/locations`. Districts, taluks, gram panchayats and
/// villages on one screen: a tab per level, drill-down from a row to the
/// places inside it, add / edit / archive / restore, and the CSV import.
class LocationsPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const LocationsPage({super.key});

  @override
  ConsumerState<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends ConsumerState<LocationsPage> {
  LocationLevel _level = LocationLevel.district;
  final Map<LocationLevel, _Scope?> _scope = <LocationLevel, _Scope?>{};

  (LocationLevel, String?) get _key => (_level, _scope[_level]?.id);

  void _open(LocationRow row) {
    final LocationLevel? child = row.level.child;
    if (child == null) return;
    setState(() {
      _level = child;
      _scope[child] = _Scope(
        row.id,
        row.within.isEmpty ? row.name : '${row.name}, ${row.within}',
      );
    });
  }

  void _reloadLookups() {
    ref.invalidate(locationChoicesProvider);
    // Shared lookups behind the location filters of other screens.
    ref.invalidate(districtsProvider);
    ref.invalidate(taluksProvider);
    ref.invalidate(gramPanchayatsProvider);
    ref.invalidate(villagesProvider);
  }

  Future<void> _refresh() async {
    _reloadLookups();
    await ref.read(locationListProvider(_key).notifier).refresh();
  }

  Future<void> _edit([LocationRow? row]) async {
    final _Scope? scope = _scope[_level];
    final bool? saved = await showDmstDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => LocationFormDialog(
        level: _level,
        row: row,
        parentId: row == null ? scope?.id : null,
        parentLabel: row == null ? scope?.label : null,
      ),
    );
    if (saved == true) await _refresh();
  }

  Future<void> _setActive(LocationRow row, bool active) async {
    final String what = '${row.name} ${row.level.singular}';
    if (!active) {
      final LocationLevel? child = row.level.child;
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: 'Archive $what?',
        message:
            'It will no longer be offered in new registrations. Records '
            'that already use it keep it'
            '${child == null ? '.' : ', and the ${child.plural} inside it are '
                      'not changed.'}'
            ' You can restore it at any time.',
        confirmLabel: 'Archive ${row.level.singular}',
        destructive: true,
      );
      if (!r.confirmed) return;
    }
    try {
      await ref
          .read(mastersRepositoryProvider)
          .updateLocation(
            row.level,
            row.id,
            name: row.name,
            code: row.code,
            pincode: row.pincode,
            sortOrder: row.sortOrder,
            isActive: active,
          );
      if (!mounted) return;
      showAdminMessage(
        context,
        '${row.level.title} ${active ? 'restored' : 'archived'}',
      );
      await _refresh();
    } on Object catch (e) {
      if (mounted) showApiError(context, e);
    }
  }

  Future<void> _import() async {
    final bool? imported = await showDmstDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => const LocationImportDialog(),
    );
    if (imported == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final bool canManage = can(ref, Perms.mastersManage);
    final PagedListState<LocationRow> state = ref.watch(
      locationListProvider(_key),
    );
    final PagedListController<LocationRow> list = ref.read(
      locationListProvider(_key).notifier,
    );
    final _Scope? scope = _scope[_level];
    final LocationLevel? child = _level.child;

    return AdminPage(
      title: 'Locations',
      subtitle:
          'The places a family address is chosen from. Open a row to see '
          'the places inside it.',
      actions: <Widget>[
        if (canManage)
          DmstButton.secondary(
            label: 'Import from CSV',
            icon: LucideIcons.upload,
            size: DmstButtonSize.md,
            onPressed: _import,
          ),
        if (canManage)
          DmstButton(
            label: 'Add ${_level.singular}',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: _edit,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!canManage) const MastersReadOnlyNotice('locations'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DmstTabs(
              tabs: <DmstTab>[
                for (final LocationLevel l in LocationLevel.values)
                  DmstTab(l.pluralTitle),
              ],
              index: _level.index,
              onChanged: (int i) =>
                  setState(() => _level = LocationLevel.values[i]),
            ),
          ),
          const SizedBox(height: DmstSpacing.md),
          AdminListToolbar(
            key: ValueKey<(LocationLevel, String?)>(_key),
            searchHint: 'Search ${_level.plural} by name',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              if (_level == LocationLevel.taluk ||
                  _level == LocationLevel.gramPanchayat)
                _ParentFilter(
                  level: _level,
                  selectedId: scope?.id,
                  onChanged: (_Scope? s) => setState(() => _scope[_level] = s),
                ),
              AdminFilterDropdown<bool>(
                allLabel: 'Active and archived',
                value: state.query.filter(locationActiveOnlyFilter) as bool?,
                options: const <AdminFilterOption<bool>>[
                  AdminFilterOption<bool>(true, 'Active only'),
                ],
                onChanged: (bool? v) =>
                    list.setFilter(locationActiveOnlyFilter, v),
              ),
            ],
          ),
          if (scope != null)
            Padding(
              padding: const EdgeInsets.only(bottom: DmstSpacing.md),
              child: _ScopeLine(
                text: '${_level.pluralTitle} in ${scope.label}',
                clearLabel: 'Show all ${_level.plural}',
                onClear: () => setState(() => _scope[_level] = null),
              ),
            ),
          AdminPagedTable<LocationRow>(
            state: state,
            controller: list,
            what: _level.plural,
            showFooter: false,
            minWidth: 820,
            emptyTitle: scope == null
                ? 'No ${_level.plural} yet'
                : 'No ${_level.plural} in ${scope.label} yet',
            emptyMessage:
                '${_level.pluralTitle} added here can be chosen in the '
                'registration form.',
            emptyAction: canManage
                ? DmstButton.secondary(
                    label: 'Add ${_level.singular}',
                    size: DmstButtonSize.md,
                    onPressed: _edit,
                  )
                : null,
            filteredEmptyTitle: 'No ${_level.plural} match',
            onRowTap: child != null
                ? _open
                : (canManage ? (LocationRow r) => _edit(r) : null),
            columns: <AdminColumn<LocationRow>>[
              AdminColumn<LocationRow>(
                label: _level.title,
                flex: 3,
                cell: (BuildContext context, LocationRow r) =>
                    AdminCellText(r.name, strong: true),
              ),
              if (_level != LocationLevel.village)
                AdminColumn<LocationRow>.text(
                  label: 'Code',
                  width: 90,
                  value: (LocationRow r) => r.code,
                )
              else
                AdminColumn<LocationRow>.text(
                  label: 'PIN code',
                  width: 100,
                  value: (LocationRow r) => r.pincode,
                ),
              if (_level.parent != null)
                AdminColumn<LocationRow>.text(
                  label: _level.parent!.title,
                  flex: 3,
                  value: (LocationRow r) => r.within,
                ),
              if (child != null)
                AdminColumn<LocationRow>.text(
                  label: child.pluralTitle,
                  width: 140,
                  numeric: true,
                  value: (LocationRow r) => DmstFormat.number(r.children),
                ),
              AdminColumn<LocationRow>.text(
                label: 'Families',
                width: 100,
                numeric: true,
                value: (LocationRow r) => DmstFormat.number(r.families),
              ),
              AdminColumn<LocationRow>(
                label: 'Status',
                width: 120,
                cell: (BuildContext context, LocationRow r) =>
                    ActiveChip(r.isActive, offLabel: 'Archived'),
              ),
              if (canManage)
                AdminColumn<LocationRow>(
                  label: '',
                  width: 56,
                  cell: (BuildContext context, LocationRow r) =>
                      DmstMenuButton<String>(
                        tooltip: 'Actions for ${r.name}',
                        items: <DmstMenuItem<String>>[
                          DmstMenuItem<String>(
                            value: 'edit',
                            label: 'Edit ${r.level.singular}',
                            icon: LucideIcons.pencil,
                          ),
                          if (r.isActive)
                            DmstMenuItem<String>(
                              value: 'archive',
                              label: 'Archive ${r.level.singular}',
                              icon: LucideIcons.archive,
                              destructive: true,
                              dividerBefore: true,
                            )
                          else
                            DmstMenuItem<String>(
                              value: 'restore',
                              label: 'Restore ${r.level.singular}',
                              icon: LucideIcons.archiveRestore,
                              dividerBefore: true,
                            ),
                        ],
                        onSelected: (String action) => switch (action) {
                          'edit' => _edit(r),
                          'archive' => _setActive(r, false),
                          _ => _setActive(r, true),
                        },
                      ),
                ),
            ],
          ),
          if (state.items.length >= 1000 &&
              (_level == LocationLevel.gramPanchayat ||
                  _level == LocationLevel.village))
            Padding(
              padding: const EdgeInsets.only(top: DmstSpacing.sm),
              child: Text(
                'Showing the first 1,000 ${_level.plural}. Search by name or '
                'open a ${_level.parent!.singular} to see the rest.',
                style: DmstTypography.caption.copyWith(
                  color: context.dmst.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Taluks in Mysuru" with a way back to the whole level.
class _ScopeLine extends StatelessWidget {
  const _ScopeLine({
    required this.text,
    required this.clearLabel,
    required this.onClear,
  });

  final String text;
  final String clearLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DmstSpacing.sm,
      runSpacing: DmstSpacing.xxs,
      children: <Widget>[
        Text(text, style: DmstTypography.title3.copyWith(color: t.textPrimary)),
        DmstButton.text(
          label: clearLabel,
          size: DmstButtonSize.sm,
          onPressed: onClear,
        ),
      ],
    );
  }
}

/// Parent picker of the taluk tab (districts) and the gram panchayat tab
/// (taluks). Villages are reached by opening a gram panchayat.
class _ParentFilter extends ConsumerWidget {
  const _ParentFilter({
    required this.level,
    required this.selectedId,
    required this.onChanged,
  });

  final LocationLevel level;
  final String? selectedId;
  final ValueChanged<_Scope?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LocationLevel parent = level.parent!;
    final List<LocationRow> rows =
        ref.watch(locationChoicesProvider((parent, null))).valueOrNull ??
        const <LocationRow>[];
    String label(LocationRow r) =>
        r.within.isEmpty ? r.name : '${r.name}, ${r.within}';
    return AdminFilterDropdown<String>(
      allLabel: 'All ${parent.plural}',
      width: 240,
      value: selectedId,
      options: <AdminFilterOption<String>>[
        for (final LocationRow r in rows)
          AdminFilterOption<String>(r.id, label(r)),
      ],
      onChanged: (String? id) {
        if (id == null) return onChanged(null);
        final LocationRow r = rows.firstWhere((LocationRow r) => r.id == id);
        onChanged(_Scope(r.id, label(r)));
      },
    );
  }
}

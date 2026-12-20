import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

/// The permissions of a role, grouped by module as in the permission
/// catalogue, with a select-all box per group. Controlled: shows [selected]
/// and reports the next set through [onChanged]; a null [onChanged] makes
/// it read-only.
class PermissionMatrix extends StatelessWidget {
  /// Creates the matrix.
  const PermissionMatrix({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  /// Permission codes that are ticked.
  final Set<String> selected;

  /// Called with the new set; null disables every box.
  final ValueChanged<Set<String>>? onChanged;

  void _toggle(String code, bool on) {
    final Set<String> next = Set<String>.of(selected);
    on ? next.add(code) : next.remove(code);
    onChanged?.call(next);
  }

  void _toggleGroup(List<PermInfo> group, bool on) {
    final Set<String> next = Set<String>.of(selected);
    for (final PermInfo p in group) {
      on ? next.add(p.code) : next.remove(p.code);
    }
    onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Map<String, List<PermInfo>> groups = Perms.byGroup;
    final Set<String> known = <String>{
      for (final PermInfo p in Perms.catalogue) p.code,
    };
    // Codes the server holds that this build does not list yet: shown so
    // saving does not silently drop them.
    final List<String> unknown = selected.difference(known).toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final MapEntry<String, List<PermInfo>> g in groups.entries)
          _Group(
            name: g.key,
            permissions: g.value,
            selected: selected,
            enabled: onChanged != null,
            onToggle: _toggle,
            onToggleAll: (bool on) => _toggleGroup(g.value, on),
          ),
        if (unknown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: DmstSpacing.sm),
            child: Text(
              'This role also holds ${unknown.length} '
              '${unknown.length == 1 ? 'permission' : 'permissions'} this '
              'screen does not list (${unknown.join(', ')}). Saving keeps '
              'them.',
              style: DmstTypography.caption.copyWith(color: t.textSecondary),
            ),
          ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.name,
    required this.permissions,
    required this.selected,
    required this.enabled,
    required this.onToggle,
    required this.onToggleAll,
  });

  final String name;
  final List<PermInfo> permissions;
  final Set<String> selected;
  final bool enabled;
  final void Function(String code, bool on) onToggle;
  final ValueChanged<bool> onToggleAll;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final int on = permissions
        .where((PermInfo p) => selected.contains(p.code))
        .length;
    final bool all = on == permissions.length;
    // Every module's screens open with its "view" permission.
    final String prefix = permissions.first.code.split('.').first;
    final String viewCode = '$prefix.view';
    final bool needsView =
        on > 0 &&
        permissions.any((PermInfo p) => p.code == viewCode) &&
        !selected.contains(viewCode);
    final String viewLabel = permissions
        .firstWhere(
          (PermInfo p) => p.code == viewCode,
          orElse: () => permissions.first,
        )
        .label;

    return Container(
      margin: const EdgeInsets.only(bottom: DmstSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: t.border),
        borderRadius: DmstRadius.brMd,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            color: t.background,
            padding: const EdgeInsets.symmetric(
              horizontal: DmstSpacing.sm,
              vertical: DmstSpacing.xxs,
            ),
            child: Row(
              children: <Widget>[
                Semantics(
                  label: 'All $name permissions',
                  child: Checkbox(
                    key: ValueKey<String>('group-$name'),
                    tristate: true,
                    value: all ? true : (on == 0 ? false : null),
                    // From "some" or "none" a click selects all; from
                    // "all" it clears the group.
                    onChanged: enabled ? (_) => onToggleAll(!all) : null,
                  ),
                ),
                const SizedBox(width: DmstSpacing.xxs),
                Expanded(
                  child: Text(
                    name,
                    style: DmstTypography.title3.copyWith(color: t.textPrimary),
                  ),
                ),
                Text(
                  '$on of ${permissions.length}',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DmstSpacing.md,
              DmstSpacing.xs,
              DmstSpacing.md,
              DmstSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (needsView)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DmstSpacing.xs),
                    child: Text(
                      'Without "$viewLabel" the $name screens do not open, '
                      'so the other permissions here have no effect.',
                      style: DmstTypography.caption.copyWith(
                        color: t.onSoft(t.warning),
                      ),
                    ),
                  ),
                Wrap(
                  spacing: DmstSpacing.xl,
                  runSpacing: DmstSpacing.xxs,
                  children: <Widget>[
                    for (final PermInfo p in permissions)
                      SizedBox(
                        width: 320,
                        child: DmstCheckbox(
                          key: ValueKey<String>('perm-${p.code}'),
                          value: selected.contains(p.code),
                          label: p.label,
                          onChanged: enabled
                              ? (bool v) => onToggle(p.code, v)
                              : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

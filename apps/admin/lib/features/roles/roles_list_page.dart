import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'roles_repository.dart';

/// Roles — `/roles`. System and custom roles with how many permissions and
/// administrators each has; a row opens the role.
class RolesListPage extends ConsumerWidget {
  /// Creates the page.
  const RolesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canManage = can(ref, Perms.rolesManage);
    final int total = Perms.catalogue.length;
    return AdminPage(
      title: 'Roles',
      subtitle:
          'A role is a set of permissions. Each administrator holds one '
          'role.',
      maxWidth: 1100,
      actions: <Widget>[
        if (canManage)
          DmstButton(
            label: 'Add role',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => context.go('/roles/new'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!canManage)
            const Padding(
              padding: EdgeInsets.only(bottom: DmstSpacing.md),
              child: DmstBanner(
                icon: LucideIcons.lock,
                message:
                    'Your role can view roles but not change them. Open a '
                    'role to see what it allows.',
              ),
            ),
          AsyncValueView<List<Role>>(
            value: ref.watch(rolesProvider),
            what: 'roles',
            loadingLabel: 'Loading roles',
            onRetry: () => ref.invalidate(rolesProvider),
            data: (List<Role> roles) => DmstDataTable<Role>(
              rows: roles,
              rowId: (Role r) => r.id,
              onRowTap: (Role r) => context.go('/roles/${r.id}'),
              emptyTitle: 'No roles yet',
              emptyMessage: 'Roles decide what each administrator can do.',
              columns: <DmstColumn<Role>>[
                DmstColumn<Role>(
                  label: 'Role',
                  flex: 2,
                  minWidth: 190,
                  cell: (BuildContext context, Role r) =>
                      AdminCellText(r.name, strong: true),
                ),
                DmstColumn<Role>.text(
                  label: 'What it is for',
                  flex: 4,
                  minWidth: 220,
                  text: (Role r) => r.description,
                ),
                DmstColumn<Role>(
                  label: 'Type',
                  width: 120,
                  tooltip:
                      'System roles come with the product and cannot be '
                      'deleted. Custom roles are your own.',
                  cell: (BuildContext context, Role r) => RoleTypeChip(r),
                ),
                DmstColumn<Role>.text(
                  label: 'Permissions',
                  width: 130,
                  numeric: true,
                  text: (Role r) => '${r.permissions.length} of $total',
                ),
                DmstColumn<Role>.text(
                  label: 'Administrators',
                  width: 150,
                  numeric: true,
                  text: (Role r) => DmstFormat.number(r.adminCount),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "System" or "Custom" chip of a role.
class RoleTypeChip extends StatelessWidget {
  /// Creates the chip.
  const RoleTypeChip(this.role, {super.key});

  /// The role.
  final Role role;

  @override
  Widget build(BuildContext context) => role.isSystem
      ? const DmstStatusChip.tone(
          label: 'System',
          tone: DmstTone.info,
          icon: LucideIcons.lock,
        )
      : const DmstStatusChip.tone(label: 'Custom', tone: DmstTone.neutral);
}

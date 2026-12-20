import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'permission_matrix.dart';
import 'roles_list_page.dart';
import 'roles_repository.dart';

/// New role — `/roles/new`, and one role — `/roles/:id`: name, description
/// and the permission matrix. The Super Admin role, and every role for an
/// administrator without `roles.manage`, is shown read-only.
class RoleEditPage extends ConsumerWidget {
  /// Creates the page.
  const RoleEditPage({super.key, this.id});

  /// Route value `id` (null when the route has none).
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canManage = can(ref, Perms.rolesManage);
    if (id == null) {
      return RoleForm(role: null, canManage: canManage);
    }
    final AsyncValue<List<Role>> roles = ref.watch(rolesProvider);
    final Role? role = roles.valueOrNull
        ?.where((Role r) => r.id == id)
        .firstOrNull;
    if (role != null) {
      // Keyed by the last change so a save reloads the form.
      return RoleForm(
        key: ValueKey<String>('${role.id}-${role.updatedAt}'),
        role: role,
        canManage: canManage,
      );
    }
    return AdminPage(
      title: 'Role',
      child: roles.hasValue && !roles.isLoading
          ? AdminEmptyView(
              icon: LucideIcons.fileSearch,
              title: 'This role no longer exists',
              message: 'It may have been deleted. Choose a role from the list.',
              action: DmstButton.secondary(
                label: 'Open roles',
                size: DmstButtonSize.md,
                onPressed: () => context.go('/roles'),
              ),
            )
          : AsyncValueView<List<Role>>(
              value: roles,
              what: 'this role',
              loadingLabel: 'Loading the role',
              onRetry: () => ref.invalidate(rolesProvider),
              data: (_) => const AdminLoadingView(),
            ),
    );
  }
}

/// The role form. Public so tests can pump it directly.
class RoleForm extends ConsumerStatefulWidget {
  /// Creates the form; a null [role] creates a new one.
  const RoleForm({super.key, required this.role, required this.canManage});

  /// The role to edit.
  final Role? role;

  /// Whether the administrator holds `roles.manage`.
  final bool canManage;

  @override
  ConsumerState<RoleForm> createState() => _RoleFormState();
}

class _RoleFormState extends ConsumerState<RoleForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.role?.name,
  );
  late final TextEditingController _key = TextEditingController(
    text: widget.role?.key,
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.role?.description,
  );
  late Set<String> _selected = Set<String>.of(
    widget.role?.permissions ?? const <String>{},
  );
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'name', 'key', 'description'},
  );
  bool _keyEdited = false;
  bool _deleting = false;

  Role? get _role => widget.role;
  bool get _isNew => _role == null;

  /// The API refuses any change to the Super Admin role.
  bool get _editable => widget.canManage && !(_role?.isSuperAdmin ?? false);

  bool get _changed {
    final Role? r = _role;
    if (r == null) return true;
    return _name.text.trim() != r.name ||
        _description.text.trim() != (r.description ?? '') ||
        _selected.length != r.permissions.length ||
        !_selected.containsAll(r.permissions);
  }

  @override
  void dispose() {
    _name.dispose();
    _key.dispose();
    _description.dispose();
    _form.dispose();
    super.dispose();
  }

  static String _suggestKey(String name) => name
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  Future<void> _save() async {
    _form.clearAll();
    final String? nameError = validatePersonName(_name.text, 'a role name');
    if (nameError != null) _form.setFieldError('name', nameError);
    final String key = _key.text.trim().toUpperCase();
    if (_isNew && !RegExp(r'^[A-Z][A-Z0-9_]{2,39}$').hasMatch(key)) {
      _form.setFieldError(
        'key',
        'Use 3 to 40 capital letters, digits or underscores, starting with '
            'a letter.',
      );
    }
    if (_form.hasErrors) return;

    // Guard against locking yourself out of this screen.
    final AdminUser? me = ref.read(currentAdminProvider);
    final Role? r = _role;
    final bool mine =
        r != null && me != null && !me.isSuperAdmin && me.role == r.name;
    if (mine &&
        r.permissions.contains(Perms.rolesManage) &&
        !_selected.contains(Perms.rolesManage)) {
      final DmstConfirmResult c = await confirmDmst(
        context,
        title: 'Remove your own access to roles?',
        message:
            'You hold this role. Without "${Perms.info(Perms.rolesManage)!.label}" '
            'you will not be able to change roles or administrators again, '
            'and only another administrator can give it back.',
        confirmLabel: 'Save role',
        destructive: true,
      );
      if (!c.confirmed || !mounted) return;
    }

    final RolesRepository repo = ref.read(rolesRepositoryProvider);
    final bool ok = await _form.run(
      () => r == null
          ? repo.createRole(
              key: key,
              name: _name.text,
              description: _description.text,
              permissions: _selected,
            )
          : repo.updateRole(
              r.id,
              name: _name.text,
              description: _description.text,
              permissions: _selected,
            ),
    );
    if (!ok || !mounted) return;
    ref.invalidate(rolesProvider);
    // The signed-in administrator may hold this role.
    if (mine) await ref.read(authControllerProvider.notifier).reloadProfile();
    if (!mounted) return;
    showAdminMessage(context, _isNew ? 'Role created' : 'Role saved');
    context.go('/roles');
  }

  Future<void> _delete() async {
    final Role r = _role!;
    if (r.adminCount > 0) {
      // The API refuses to delete a role that is in use; say why up front.
      await showDmstDialog<void>(
        context: context,
        builder: (BuildContext context) => DmstDialog(
          title: 'This role is in use',
          icon: LucideIcons.users,
          tone: DmstTone.warning,
          message:
              '${r.name} is held by ${r.adminCount} '
              '${r.adminCount == 1 ? 'administrator' : 'administrators'}, '
              'so it cannot be deleted. Give them another role first, then '
              'delete this one.',
          actions: <Widget>[
            DmstButton.text(
              label: 'Close',
              onPressed: () => Navigator.of(context).pop(),
            ),
            DmstButton(
              label: 'Open administrators',
              size: DmstButtonSize.md,
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/administrators');
              },
            ),
          ],
        ),
      );
      return;
    }
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Delete the role ${r.name}?',
      message:
          'No administrator holds this role. Deleting it cannot be undone.',
      confirmLabel: 'Delete role',
      destructive: true,
    );
    if (!c.confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await ref.read(rolesRepositoryProvider).deleteRole(r.id);
      if (!mounted) return;
      ref.invalidate(rolesProvider);
      showAdminMessage(context, 'Role deleted');
      context.go('/roles');
    } on Object catch (e) {
      if (!mounted) return;
      final ApiException x = ApiException.from(e);
      // 409: an administrator was given the role in the meantime.
      _form.setError(
        x.isConflict
            ? ApiException(
                kind: x.kind,
                code: x.code,
                statusCode: x.statusCode,
                message:
                    'This role cannot be deleted because an administrator '
                    'holds it. Give them another role first.',
              )
            : x,
      );
      ref.invalidate(rolesProvider);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Role? r = _role;
    final int total = Perms.catalogue.length;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_form, _name, _description]),
      builder: (BuildContext context, _) {
        final bool busy = _form.submitting || _deleting;
        return AdminPage(
          title: _isNew ? 'New role' : r!.name,
          titleTrailing: r == null ? null : RoleTypeChip(r),
          maxWidth: 1100,
          actions: <Widget>[
            if (_editable && r != null && !r.isSystem)
              DmstButton(
                label: 'Delete role',
                variant: DmstButtonVariant.dangerOutline,
                size: DmstButtonSize.md,
                loading: _deleting,
                onPressed: busy ? null : _delete,
              ),
            if (_editable)
              DmstButton(
                label: _isNew ? 'Create role' : 'Save role',
                size: DmstButtonSize.md,
                loading: _form.submitting,
                onPressed: !busy && _changed ? _save : null,
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (r != null && r.isSuperAdmin)
                const _Notice(
                  'The Super Admin role always holds every permission and '
                  'cannot be edited.',
                )
              else if (!widget.canManage)
                const _Notice('Your role can view roles but not change them.')
              else if (r != null && r.isSystem)
                const _Notice(
                  'This is a system role. Its permissions can be changed, '
                  'but it cannot be deleted.',
                ),
              if (_form.message != null) ...<Widget>[
                AdminInlineError(_form.message),
                const SizedBox(height: DmstSpacing.md),
              ],
              AdminPanel(
                child: DmstFormGrid(
                  children: <Widget>[
                    DmstTextField(
                      controller: _name,
                      label: 'Role name',
                      required: _editable,
                      readOnly: !_editable,
                      autofocus: _isNew,
                      maxLength: 120,
                      helperText: _editable
                          ? 'Letters, spaces, dots and hyphens.'
                          : null,
                      enabled: !busy,
                      errorText: _form['name'],
                      onChanged: (String v) {
                        _form.clear('name');
                        if (_isNew && !_keyEdited) {
                          _key.text = _suggestKey(v);
                        }
                      },
                    ),
                    if (_isNew)
                      DmstTextField(
                        controller: _key,
                        label: 'Code',
                        required: true,
                        helperText:
                            'Identifies the role in the audit log. It '
                            'cannot be changed later.',
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: <TextInputFormatter>[
                          LengthLimitingTextInputFormatter(40),
                        ],
                        enabled: !busy,
                        errorText: _form['key'],
                        onChanged: (_) {
                          _keyEdited = true;
                          _form.clear('key');
                        },
                      ),
                    DmstFormSpan.full(
                      child: DmstTextArea(
                        controller: _description,
                        label: 'What it is for',
                        optional: _editable,
                        readOnly: !_editable,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 500,
                        enabled: !busy,
                        errorText: _form['description'],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DmstSpacing.lg),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: DmstSpacing.md,
                runSpacing: DmstSpacing.xxs,
                children: <Widget>[
                  Text(
                    'Permissions',
                    style: DmstTypography.title2.copyWith(color: t.textPrimary),
                  ),
                  Text(
                    '${_selected.length} of $total selected',
                    style: DmstTypography.body.copyWith(color: t.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: DmstSpacing.sm),
              PermissionMatrix(
                selected: _selected,
                onChanged: _editable && !busy
                    ? (Set<String> next) => setState(() => _selected = next)
                    : null,
              ),
              if (r != null && r.adminCount > 0)
                Text(
                  'Changes apply to the ${r.adminCount} '
                  '${r.adminCount == 1 ? 'administrator' : 'administrators'} '
                  'holding this role the next time they load a screen.',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: DmstSpacing.md),
    child: DmstBanner(icon: LucideIcons.lock, message: message),
  );
}

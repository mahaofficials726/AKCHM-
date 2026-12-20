import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'roles_repository.dart';

/// Administrators — `/administrators`. Everyone who can sign in to the
/// portal: add, edit, change role, reset password, disable and enable.
/// Changes need `roles.manage`.
class AdministratorsPage extends ConsumerWidget {
  /// Creates the page.
  const AdministratorsPage({super.key});

  Future<void> _reload(WidgetRef ref) async {
    ref.invalidate(rolesProvider); // administrator counts per role
    await ref.read(administratorsListProvider.notifier).refresh();
  }

  Future<void> _form(
    BuildContext context,
    WidgetRef ref, [
    Administrator? admin,
  ]) async {
    final bool? saved = await showDmstDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => _AdministratorFormDialog(admin: admin),
    );
    if (saved == true) await _reload(ref);
  }

  Future<void> _resetPassword(
    BuildContext context,
    WidgetRef ref,
    Administrator admin,
  ) => showDmstDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) => _ResetPasswordDialog(admin: admin),
  );

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    Administrator admin,
    bool active,
  ) async {
    if (!active) {
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: 'Disable ${admin.name}?',
        message:
            'They are signed out at once and cannot sign in until the '
            'account is enabled again. Their past work stays in the '
            'records and the audit log.',
        confirmLabel: 'Disable administrator',
        destructive: true,
      );
      if (!r.confirmed) return;
    }
    try {
      await ref.read(rolesRepositoryProvider).updateAdministrator(
        admin.id,
        <String, dynamic>{'status': active ? 'ACTIVE' : 'DISABLED'},
      );
      if (context.mounted) {
        showAdminMessage(
          context,
          active ? 'Administrator enabled' : 'Administrator disabled',
        );
      }
      await _reload(ref);
    } on Object catch (e) {
      if (context.mounted) showApiError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canManage = can(ref, Perms.rolesManage);
    final String? myId = ref.watch(currentAdminProvider)?.id;
    final PagedListState<Administrator> state = ref.watch(
      administratorsListProvider,
    );
    final PagedListController<Administrator> list = ref.read(
      administratorsListProvider.notifier,
    );

    return AdminPage(
      title: 'Administrators',
      subtitle: 'The people who can sign in to this portal.',
      actions: <Widget>[
        if (canManage)
          DmstButton(
            label: 'Add administrator',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => _form(context, ref),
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
                    'Your role can view administrators but not add or '
                    'change them.',
              ),
            ),
          AdminPagedTable<Administrator>(
            state: state,
            controller: list,
            what: 'administrators',
            minWidth: 900,
            emptyTitle: 'No administrators yet',
            emptyMessage: 'People added here can sign in to the portal.',
            columns: <AdminColumn<Administrator>>[
              AdminColumn<Administrator>(
                label: 'Name',
                flex: 3,
                cell: (BuildContext context, Administrator a) => Row(
                  children: <Widget>[
                    Flexible(child: AdminCellText(a.name, strong: true)),
                    if (a.id == myId) ...<Widget>[
                      const SizedBox(width: DmstSpacing.xs),
                      const DmstStatusChip.tone(
                        label: 'You',
                        tone: DmstTone.info,
                      ),
                    ],
                  ],
                ),
              ),
              AdminColumn<Administrator>.text(
                label: 'Email',
                flex: 3,
                value: (Administrator a) => a.email,
              ),
              AdminColumn<Administrator>.text(
                label: 'Role',
                flex: 3,
                value: (Administrator a) => a.roleName ?? 'No role',
              ),
              AdminColumn<Administrator>(
                label: 'Status',
                width: 120,
                cell: (BuildContext context, Administrator a) =>
                    DmstStatusChip(a.status),
              ),
              AdminColumn<Administrator>.text(
                label: 'Last sign-in',
                width: 180,
                value: (Administrator a) => a.lastLoginAt == null
                    ? 'Never'
                    : DmstFormat.dateTime(a.lastLoginAt),
              ),
              if (canManage)
                AdminColumn<Administrator>(
                  label: '',
                  width: 56,
                  cell: (BuildContext context, Administrator a) {
                    final bool self = a.id == myId;
                    return DmstMenuButton<String>(
                      tooltip: 'Actions for ${a.name}',
                      items: <DmstMenuItem<String>>[
                        const DmstMenuItem<String>(
                          value: 'edit',
                          label: 'Edit administrator',
                          icon: LucideIcons.pencil,
                        ),
                        // Your own password is changed from the profile
                        // menu, where the current one is asked for.
                        if (!self)
                          const DmstMenuItem<String>(
                            value: 'password',
                            label: 'Reset password',
                            icon: LucideIcons.keyRound,
                          ),
                        // Nobody disables themselves, and the API refuses
                        // to disable the super admin account.
                        if (!self && !a.isSuperAdmin && a.isActive)
                          const DmstMenuItem<String>(
                            value: 'disable',
                            label: 'Disable administrator',
                            icon: LucideIcons.userX,
                            destructive: true,
                            dividerBefore: true,
                          ),
                        if (!a.isActive)
                          const DmstMenuItem<String>(
                            value: 'enable',
                            label: 'Enable administrator',
                            icon: LucideIcons.userCheck,
                            dividerBefore: true,
                          ),
                      ],
                      onSelected: (String action) => switch (action) {
                        'edit' => _form(context, ref, a),
                        'password' => _resetPassword(context, ref, a),
                        'disable' => _setStatus(context, ref, a, false),
                        _ => _setStatus(context, ref, a, true),
                      },
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdministratorFormDialog extends ConsumerStatefulWidget {
  const _AdministratorFormDialog({this.admin});

  final Administrator? admin;

  @override
  ConsumerState<_AdministratorFormDialog> createState() =>
      _AdministratorFormDialogState();
}

class _AdministratorFormDialogState
    extends ConsumerState<_AdministratorFormDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.admin?.name,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.admin?.email,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.admin?.phone,
  );
  final TextEditingController _password = TextEditingController();
  late String? _roleId = widget.admin?.roleId;
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'name', 'email', 'phone', 'password', 'roleId'},
  );

  Administrator? get _admin => widget.admin;
  bool get _isNew => _admin == null;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save(bool roleLocked) async {
    _form.clearAll();
    final String? nameError = validatePersonName(_name.text, 'a name');
    if (nameError != null) _form.setFieldError('name', nameError);
    if (_isNew) {
      final String email = _email.text.trim();
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        _form.setFieldError('email', 'Enter a valid email address.');
      }
      final String? passwordError = validateNewPassword(_password.text);
      if (passwordError != null) {
        _form.setFieldError('password', passwordError);
      }
    }
    if (_roleId == null) _form.setFieldError('roleId', 'Select a role.');
    if (_form.hasErrors) return;

    final RolesRepository repo = ref.read(rolesRepositoryProvider);
    final Administrator? a = _admin;
    final String phone = _phone.text.trim();
    final bool ok = await _form.run(
      () => a == null
          ? repo.createAdministrator(
              name: _name.text,
              email: _email.text,
              phone: phone,
              password: _password.text,
              roleId: _roleId!,
            )
          : repo.updateAdministrator(a.id, <String, dynamic>{
              'name': _name.text.trim(),
              'phone': phone.isEmpty ? null : phone,
              if (!roleLocked && _roleId != a.roleId) 'roleId': _roleId,
            }),
    );
    if (!ok || !mounted) return;
    // Your own name shows in the top bar.
    if (a != null && a.id == ref.read(currentAdminProvider)?.id) {
      await ref.read(authControllerProvider.notifier).reloadProfile();
      if (!mounted) return;
    }
    showAdminMessage(
      context,
      _isNew ? 'Administrator added' : 'Administrator saved',
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Role>> roles = ref.watch(rolesProvider);
    final Administrator? a = _admin;
    final bool self = a != null && a.id == ref.watch(currentAdminProvider)?.id;
    // You cannot change your own role, and the super admin account keeps
    // full access whatever role it shows.
    final bool roleLocked = self || (a?.isSuperAdmin ?? false);

    return ListenableBuilder(
      listenable: _form,
      builder: (BuildContext context, _) => DmstDialog(
        title: _isNew ? 'Add administrator' : 'Edit administrator',
        maxWidth: 520,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_form.message != null) ...<Widget>[
              AdminInlineError(_form.message),
              const SizedBox(height: DmstSpacing.md),
            ],
            DmstTextField(
              controller: _name,
              label: 'Full name',
              required: true,
              autofocus: true,
              maxLength: 120,
              enabled: !_form.submitting,
              errorText: _form['name'],
              onChanged: (_) => _form.clear('name'),
            ),
            const SizedBox(height: DmstSpacing.md),
            DmstTextField(
              controller: _email,
              label: 'Email',
              required: _isNew,
              readOnly: !_isNew,
              hint: 'name@example.org',
              helperText: _isNew
                  ? 'They sign in with this email. It cannot be changed '
                        'later.'
                  : 'The sign-in email cannot be changed.',
              keyboardType: TextInputType.emailAddress,
              enabled: !_form.submitting,
              errorText: _form['email'],
              onChanged: (_) => _form.clear('email'),
            ),
            const SizedBox(height: DmstSpacing.md),
            DmstTextField(
              controller: _phone,
              label: 'Phone',
              optional: true,
              maxLength: 30,
              keyboardType: TextInputType.phone,
              enabled: !_form.submitting,
              errorText: _form['phone'],
              onChanged: (_) => _form.clear('phone'),
            ),
            const SizedBox(height: DmstSpacing.md),
            DmstDropdown<String>(
              label: 'Role',
              required: !roleLocked,
              hint: roles.isLoading
                  ? 'Loading roles'
                  : roles.hasError
                  ? 'Could not load roles'
                  : 'Select role',
              helperText: self
                  ? 'You cannot change your own role. Ask another '
                        'administrator.'
                  : (a?.isSuperAdmin ?? false)
                  ? 'The super admin account always has full access.'
                  : 'Decides what they can see and do.',
              enabled: !roleLocked && !_form.submitting,
              errorText: _form['roleId'],
              items: <DmstOption<String>>[
                for (final Role r in roles.valueOrNull ?? const <Role>[])
                  DmstOption<String>(
                    value: r.id,
                    label: r.name,
                    subtitle: r.description,
                  ),
              ],
              value: _roleId,
              onChanged: (String? v) {
                if (v == null) return;
                setState(() => _roleId = v);
                _form.clear('roleId');
              },
            ),
            if (_isNew) ...<Widget>[
              const SizedBox(height: DmstSpacing.md),
              DmstTextField(
                controller: _password,
                label: 'First password',
                required: true,
                password: true,
                helperText:
                    'At least 8 characters with a letter and a number. '
                    'Give it to them privately; they can change it after '
                    'signing in.',
                enabled: !_form.submitting,
                errorText: _form['password'],
                onChanged: (_) => _form.clear('password'),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          DmstButton.text(
            label: 'Cancel',
            onPressed: _form.submitting
                ? null
                : () => Navigator.of(context).pop(false),
          ),
          DmstButton(
            label: _isNew ? 'Add administrator' : 'Save administrator',
            size: DmstButtonSize.md,
            loading: _form.submitting,
            onPressed: () => _save(roleLocked),
          ),
        ],
      ),
    );
  }
}

class _ResetPasswordDialog extends ConsumerStatefulWidget {
  const _ResetPasswordDialog({required this.admin});

  final Administrator admin;

  @override
  ConsumerState<_ResetPasswordDialog> createState() =>
      _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends ConsumerState<_ResetPasswordDialog> {
  final TextEditingController _password = TextEditingController();
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'password'},
  );

  @override
  void dispose() {
    _password.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _form.clearAll();
    final String? error = validateNewPassword(_password.text);
    if (error != null) {
      _form.setFieldError('password', error);
      return;
    }
    final bool ok = await _form.run(
      () => ref.read(rolesRepositoryProvider).updateAdministrator(
        widget.admin.id,
        <String, dynamic>{'password': _password.text},
      ),
    );
    if (!ok || !mounted) return;
    showAdminMessage(context, 'Password reset for ${widget.admin.name}');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (BuildContext context, _) => DmstDialog(
      title: 'Reset password for ${widget.admin.name}?',
      message:
          'The new password works straight away and the old one stops '
          'working. Give it to them privately; they can change it after '
          'signing in.',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_form.message != null) ...<Widget>[
            AdminInlineError(_form.message),
            const SizedBox(height: DmstSpacing.md),
          ],
          DmstTextField(
            controller: _password,
            label: 'New password',
            required: true,
            password: true,
            autofocus: true,
            helperText: 'At least 8 characters with a letter and a number.',
            enabled: !_form.submitting,
            errorText: _form['password'],
            onChanged: (_) => _form.clear('password'),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: <Widget>[
        DmstButton.text(
          label: 'Cancel',
          onPressed: _form.submitting
              ? null
              : () => Navigator.of(context).pop(false),
        ),
        DmstButton(
          label: 'Reset password',
          size: DmstButtonSize.md,
          loading: _form.submitting,
          onPressed: _save,
        ),
      ],
    ),
  );
}

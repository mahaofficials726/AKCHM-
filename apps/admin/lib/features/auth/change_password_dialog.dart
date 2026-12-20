import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';

/// Opens the "Change password" dialog. Shows a confirmation when done.
Future<void> showChangePasswordDialog(BuildContext context) async {
  final bool? changed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => const _ChangePasswordDialog(),
  );
  if (changed == true && context.mounted) {
    showAdminMessage(
      context,
      'Password changed. Your other sessions were signed out.',
    );
  }
}

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'currentPassword', 'newPassword', 'confirm'},
  );

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    _form.clearAll();
    final String next = _next.text;
    if (_current.text.isEmpty) {
      _form.setFieldError('currentPassword', 'Enter your current password.');
    }
    // Same rule as the server: 8+ characters with letters and a number.
    if (next.length < 8) {
      _form.setFieldError('newPassword', 'Use at least 8 characters.');
    } else if (!RegExp('[A-Za-z]').hasMatch(next) ||
        !RegExp(r'\d').hasMatch(next)) {
      _form.setFieldError(
        'newPassword',
        'Use letters and at least one number.',
      );
    } else if (next == _current.text) {
      _form.setFieldError(
        'newPassword',
        'Choose a password different from the current one.',
      );
    }
    if (_confirm.text != next) {
      _form.setFieldError('confirm', 'This does not match the new password.');
    }
    if (_form.hasErrors) return;

    final bool ok = await _form.run(
      () => ref
          .read(authRepositoryProvider)
          .changePassword(currentPassword: _current.text, newPassword: next),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ListenableBuilder(
            listenable: _form,
            builder: (BuildContext context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Change password',
                  style: DmstTypography.title1.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'After the change you stay signed in here and are signed out everywhere else.',
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 20),
                if (_form.message != null) ...<Widget>[
                  AdminInlineError(_form.message),
                  const SizedBox(height: 16),
                ],
                DmstTextField(
                  controller: _current,
                  label: 'Current password',
                  password: true,
                  autofocus: true,
                  autofillHints: const <String>[AutofillHints.password],
                  textInputAction: TextInputAction.next,
                  enabled: !_form.submitting,
                  errorText: _form['currentPassword'],
                  onChanged: (_) => _form.clear('currentPassword'),
                ),
                const SizedBox(height: 16),
                DmstTextField(
                  controller: _next,
                  label: 'New password',
                  password: true,
                  helperText:
                      'At least 8 characters, with letters and a number.',
                  autofillHints: const <String>[AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  enabled: !_form.submitting,
                  errorText: _form['newPassword'],
                  onChanged: (_) => _form.clear('newPassword'),
                ),
                const SizedBox(height: 16),
                DmstTextField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  password: true,
                  autofillHints: const <String>[AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  enabled: !_form.submitting,
                  errorText: _form['confirm'],
                  onChanged: (_) => _form.clear('confirm'),
                  onSubmitted: (_) => _change(),
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    DmstButton.text(
                      label: 'Cancel',
                      onPressed: _form.submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                    DmstButton(
                      label: 'Change password',
                      size: DmstButtonSize.md,
                      loading: _form.submitting,
                      onPressed: _change,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

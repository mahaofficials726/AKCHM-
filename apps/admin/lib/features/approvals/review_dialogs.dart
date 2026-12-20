import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/shared.dart';
import 'approval_models.dart';
import 'approval_repository.dart';

/// Outcome chosen in [showIdentityDialog].
class IdentityOutcome {
  /// Creates the outcome.
  const IdentityOutcome(this.status, this.note);

  /// `VERIFIED`, `FAILED` or `PENDING`.
  final String status;

  /// How identity was checked (5+ characters).
  final String note;
}

/// Asks for the identity verification outcome and how it was checked.
Future<IdentityOutcome?> showIdentityDialog(
  BuildContext context,
  ReviewRecord record,
) => showDmstDialog<IdentityOutcome>(
  context: context,
  builder: (BuildContext context) => _IdentityDialog(record: record),
);

class _IdentityDialog extends StatefulWidget {
  const _IdentityDialog({required this.record});

  final ReviewRecord record;

  @override
  State<_IdentityDialog> createState() => _IdentityDialogState();
}

class _IdentityDialogState extends State<_IdentityDialog> {
  final TextEditingController _note = TextEditingController();
  late String? _status = switch (widget.record.member.identityVerification) {
    'VERIFIED' => 'VERIFIED',
    'FAILED' => 'FAILED',
    _ => null,
  };
  String? _statusError;
  String? _noteError;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final String note = _note.text.trim();
    setState(() {
      _statusError = _status == null ? 'Choose the outcome.' : null;
      _noteError = note.length < 5
          ? 'Say how identity was checked (5 or more characters).'
          : null;
    });
    if (_statusError != null || _noteError != null) return;
    Navigator.of(context).pop(IdentityOutcome(_status!, note));
  }

  @override
  Widget build(BuildContext context) => DmstDialog(
    title: 'Record identity verification for ${widget.record.member.fullName}',
    message:
        'Registration ${widget.record.regNo}. The outcome and the note are '
        'kept in the history.',
    showClose: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DmstRadioGroup<String>(
          label: 'Outcome',
          required: true,
          errorText: _statusError,
          options: const <DmstOption<String>>[
            DmstOption<String>(
              value: 'VERIFIED',
              label: 'Identity verified',
              subtitle: 'The identity document matches the applicant.',
            ),
            DmstOption<String>(
              value: 'FAILED',
              label: 'Identity check failed',
              subtitle: 'The document is missing or does not match.',
            ),
            DmstOption<String>(
              value: 'PENDING',
              label: 'Not checked yet',
              subtitle: 'Put the check back to waiting.',
            ),
          ],
          value: _status,
          onChanged: (String v) => setState(() {
            _status = v;
            _statusError = null;
          }),
        ),
        const SizedBox(height: 16),
        DmstTextArea(
          label: 'How identity was checked',
          hint: 'For example: Aadhaar card seen at the counter',
          required: true,
          controller: _note,
          minLines: 3,
          maxLines: 5,
          maxLength: 1000,
          errorText: _noteError,
          onChanged: (_) {
            if (_noteError != null) setState(() => _noteError = null);
          },
        ),
      ],
    ),
    actions: <Widget>[
      DmstButton.secondary(
        label: 'Cancel',
        size: DmstButtonSize.md,
        onPressed: () => Navigator.of(context).pop(),
      ),
      DmstButton(
        label: 'Record identity verification',
        size: DmstButtonSize.md,
        onPressed: _save,
      ),
    ],
  );
}

/// Officer-assisted mobile verification: sends a code to the member's
/// mobile, then confirms what the member reads back. Completes with the
/// updated registration, or null when cancelled.
Future<ReviewRecord?> showVerifyMobileDialog(
  BuildContext context, {
  required ApprovalRepository repository,
  required ReviewRecord record,
}) => showDmstDialog<ReviewRecord>(
  context: context,
  barrierDismissible: false,
  builder: (BuildContext context) =>
      _VerifyMobileDialog(repository: repository, record: record),
);

class _VerifyMobileDialog extends StatefulWidget {
  const _VerifyMobileDialog({required this.repository, required this.record});

  final ApprovalRepository repository;
  final ReviewRecord record;

  @override
  State<_VerifyMobileDialog> createState() => _VerifyMobileDialogState();
}

class _VerifyMobileDialogState extends State<_VerifyMobileDialog> {
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'code'},
  );
  final TextEditingController _code = TextEditingController();
  ContactChallenge? _challenge;

  @override
  void dispose() {
    _form.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    await _form.run(() async {
      final ContactChallenge c = await widget.repository.requestContactCode(
        widget.record.id,
      );
      if (mounted) setState(() => _challenge = c);
    });
  }

  Future<void> _confirm() async {
    final String code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _form.setFieldError('code', 'Enter the 6-digit code.');
      return;
    }
    ReviewRecord? updated;
    final bool ok = await _form.run(() async {
      updated = await widget.repository.confirmContactCode(
        widget.record.id,
        code,
      );
    });
    if (ok && mounted) Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final String mobile = DmstMask.mobileDisplay(widget.record.member.mobile);
    final ContactChallenge? c = _challenge;
    return ListenableBuilder(
      listenable: _form,
      builder: (BuildContext context, _) => DmstDialog(
        title: 'Verify mobile number of ${widget.record.member.fullName}',
        message: c == null
            ? 'A 6-digit code is sent by SMS to $mobile. Ask the member to '
                  'read it back to you.'
            : 'A code was sent to $mobile. It is valid for '
                  '${(c.expiresInSeconds / 60).round()} minutes.',
        showClose: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AdminInlineError(_form.message),
            if (c != null) ...<Widget>[
              if (_form.message != null) const SizedBox(height: 12),
              DmstTextField(
                label: 'Code the member read back',
                hint: '6 digits',
                required: true,
                controller: _code,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                errorText: _form['code'],
                // The server echoes the code only in development.
                helperText: kDebugMode && c.devCode != null
                    ? 'Development code: ${c.devCode}'
                    : null,
                onChanged: (_) => _form.clear('code'),
                onSubmitted: (_) => _confirm(),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          if (c == null)
            DmstButton(
              label: 'Send code',
              size: DmstButtonSize.md,
              loading: _form.submitting,
              onPressed: _send,
            )
          else ...<Widget>[
            DmstButton.text(
              label: 'Send a new code',
              size: DmstButtonSize.md,
              onPressed: _form.submitting ? null : _send,
            ),
            DmstButton(
              label: 'Verify mobile number',
              size: DmstButtonSize.md,
              loading: _form.submitting,
              onPressed: _confirm,
            ),
          ],
        ],
      ),
    );
  }
}

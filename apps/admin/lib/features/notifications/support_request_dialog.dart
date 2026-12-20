import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

/// Opens a support request. Completes with true when it was changed, so the
/// list can reload.
Future<bool> showSupportRequest(
  BuildContext context,
  SupportRequest request,
) async {
  final bool? changed = await showDmstDialog<bool>(
    context: context,
    builder: (BuildContext context) => SupportRequestDialog(request: request),
  );
  return changed ?? false;
}

/// One support request: what the member wrote, the reply, and — with
/// `notifications.support` — the controls to answer and change its status.
class SupportRequestDialog extends ConsumerStatefulWidget {
  /// Creates the dialog for [request].
  const SupportRequestDialog({super.key, required this.request});

  /// The request as the list loaded it.
  final SupportRequest request;

  @override
  ConsumerState<SupportRequestDialog> createState() =>
      _SupportRequestDialogState();
}

class _SupportRequestDialogState extends ConsumerState<SupportRequestDialog> {
  late SupportRequest _request = widget.request;
  late final TextEditingController _reply = TextEditingController(
    text: widget.request.adminReply ?? '',
  );
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'adminReply'},
  );
  String? _busy;
  bool _changed = false;

  @override
  void dispose() {
    _reply.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save(
    String status,
    String done, {
    bool needsReply = false,
  }) async {
    final String text = _reply.text.trim();
    if (needsReply && text.isEmpty) {
      _form.setFieldError(
        'adminReply',
        'Write the reply the member should read.',
      );
      return;
    }
    setState(() => _busy = done);
    SupportRequest? saved;
    final bool ok = await _form.run(() async {
      saved = await ref
          .read(notificationRepositoryProvider)
          .updateSupport(
            _request.id,
            status: status,
            adminReply: text.isEmpty ? null : text,
          );
    });
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (ok && saved != null) {
        _request = _request.merged(saved!);
        _changed = true;
      }
    });
    if (ok) showAdminMessage(context, done);
  }

  List<Widget> _actions() {
    final bool busy = _busy != null;
    Widget button(
      String label,
      String status,
      String done, {
      DmstButtonVariant variant = DmstButtonVariant.secondary,
      bool needsReply = false,
    }) => DmstButton(
      label: label,
      variant: variant,
      size: DmstButtonSize.md,
      loading: _busy == done,
      onPressed: busy
          ? null
          : () => _save(status, done, needsReply: needsReply),
    );

    final Widget resolve = button(
      'Save reply and mark resolved',
      'RESOLVED',
      'Request resolved',
      variant: DmstButtonVariant.primary,
      needsReply: true,
    );
    final Widget close = button(
      'Close request',
      'CLOSED',
      'Request closed',
      variant: DmstButtonVariant.text,
    );
    return switch (_request.status) {
      'OPEN' => <Widget>[
        close,
        button('Mark in progress', 'IN_PROGRESS', 'Request marked in progress'),
        resolve,
      ],
      'IN_PROGRESS' => <Widget>[
        close,
        button('Save reply', 'IN_PROGRESS', 'Reply saved', needsReply: true),
        resolve,
      ],
      'RESOLVED' => <Widget>[
        close,
        button('Reopen request', 'OPEN', 'Request reopened'),
        button(
          'Save reply',
          'RESOLVED',
          'Reply saved',
          variant: DmstButtonVariant.primary,
          needsReply: true,
        ),
      ],
      _ => <Widget>[
        button(
          'Reopen request',
          'OPEN',
          'Request reopened',
          variant: DmstButtonVariant.primary,
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool canRespond = can(ref, Perms.notificationsSupport);
    final SupportRequest r = _request;
    final bool closed = r.status == 'CLOSED';

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, bool? result) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: DmstDialog(
        title: r.subject,
        maxWidth: 680,
        showClose: true,
        actions: canRespond ? _actions() : const <Widget>[],
        content: ListenableBuilder(
          listenable: _form,
          builder: (BuildContext context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  DmstIdBadge(id: r.ticketNo, label: 'Request number'),
                  DmstStatusChip(r.status),
                ],
              ),
              const SizedBox(height: 12),
              AdminDetailRow('About', enumLabel(r.category)),
              AdminDetailRow('Raised', DmstFormat.dateTime(r.createdAt)),
              AdminDetailRow('Last updated', DmstFormat.dateTime(r.updatedAt)),
              AdminDetailRow('From', r.accountName),
              AdminDetailRow(
                'Mobile number',
                r.accountMobile == null
                    ? null
                    : DmstMask.mobileDisplay(r.accountMobile),
              ),
              AdminDetailRow('Email', r.accountEmail),
              const SizedBox(height: 12),
              Text(
                'What the member wrote',
                style: DmstTypography.label.copyWith(color: t.textPrimary),
              ),
              const SizedBox(height: 8),
              _Quote(r.message),
              const SizedBox(height: 20),
              if (canRespond && !closed) ...<Widget>[
                AdminInlineError(_form.message),
                if (_form.message != null) const SizedBox(height: 12),
                DmstTextArea(
                  label: 'Reply to the member',
                  hint: 'Write the answer the member should read',
                  helperText:
                      'A request holds one reply, not a conversation. '
                      'Saving replaces the earlier reply.',
                  controller: _reply,
                  maxLength: 5000,
                  minLines: 4,
                  maxLines: 10,
                  enabled: _busy == null,
                  errorText: _form['adminReply'],
                  onChanged: (_) => _form.clear('adminReply'),
                ),
              ] else ...<Widget>[
                Text(
                  'Reply to the member',
                  style: DmstTypography.label.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 8),
                if (r.adminReply == null)
                  Text(
                    closed
                        ? 'This request was closed without a reply.'
                        : 'No reply has been written yet.',
                    style: DmstTypography.body.copyWith(color: t.textSecondary),
                  )
                else
                  _Quote(r.adminReply!),
                if (canRespond && closed) ...<Widget>[
                  const SizedBox(height: 12),
                  AdminInlineError(_form.message),
                  if (_form.message == null)
                    Text(
                      'Reopen the request to change the reply.',
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                ],
                if (!canRespond) ...<Widget>[
                  const SizedBox(height: 16),
                  const AdminInlineError(
                    'Your role can read support requests but not answer '
                    'them. Ask an administrator who manages roles for the '
                    '"Respond to support requests" permission.',
                    info: true,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.isDark ? t.surfaceRaised : t.background,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: t.border),
      ),
      child: SelectableText(
        text,
        style: DmstTypography.body.copyWith(color: t.textPrimary),
      ),
    );
  }
}

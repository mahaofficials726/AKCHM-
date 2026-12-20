import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/breakpoints.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';
import 'text_field.dart';
import 'tone.dart';

/// Dialog shell: optional icon chip, title, message and/or custom content,
/// and a row of actions. Show it with [showDmstDialog].
class DmstDialog extends StatelessWidget {
  /// Creates a dialog.
  const DmstDialog({
    super.key,
    required this.title,
    this.message,
    this.content,
    this.actions = const <Widget>[],
    this.icon,
    this.tone = DmstTone.info,
    this.maxWidth = 480,
    this.showClose = false,
  });

  /// Dialog title; phrase confirmations as a question naming the record.
  final String title;

  /// Supporting text under the title.
  final String? message;

  /// Custom content under the message (scrolls when too tall).
  final Widget? content;

  /// Action buttons, laid out at the end; put the main action last.
  final List<Widget> actions;

  /// Icon shown in a tinted chip next to the title.
  final IconData? icon;

  /// Tone of the icon chip.
  final DmstTone tone;

  /// Maximum dialog width.
  final double maxWidth;

  /// Shows a close button in the top corner.
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Dialog(
      insetPadding: EdgeInsets.all(
        context.isMobile ? DmstSpacing.md : DmstSpacing.xxxl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.all(DmstSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tone.soft(t),
                        borderRadius: DmstRadius.brSm,
                      ),
                      child: Icon(icon, size: 20, color: tone.onSoft(t)),
                    ),
                    const SizedBox(width: DmstSpacing.sm),
                  ],
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: icon == null ? 0 : 6),
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: DmstTypography.title1
                              .copyWith(color: t.textPrimary),
                        ),
                      ),
                    ),
                  ),
                  if (showClose)
                    DmstIconButton(
                      icon: LucideIcons.x,
                      tooltip: 'Close',
                      size: 32,
                      iconSize: 18,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                ],
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.only(top: DmstSpacing.xs),
                  child: Text(
                    message!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: t.textSecondary),
                  ),
                ),
              if (content != null)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(top: DmstSpacing.md),
                    child: SingleChildScrollView(child: content),
                  ),
                ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: DmstSpacing.xl),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: DmstSpacing.xs,
                    runSpacing: DmstSpacing.xs,
                    children: actions,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a dialog built by [builder] (normally a [DmstDialog]) and
/// completes with the value passed to `Navigator.pop`.
Future<T?> showDmstDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) =>
    showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: builder,
    );

/// Outcome of [confirmDmst].
@immutable
class DmstConfirmResult {
  /// Creates a result.
  const DmstConfirmResult({required this.confirmed, this.reason});

  /// True when the user pressed the confirm button; false when the dialog
  /// was cancelled or dismissed.
  final bool confirmed;

  /// The trimmed reason the user typed; null when no reason was asked for
  /// or it was left empty.
  final String? reason;
}

/// Asks the user to confirm an action and completes with the outcome.
///
/// [title] should name the record ("Reject registration R-00412 for
/// Lakshmi Devi?") and [confirmLabel] the action ("Reject registration").
/// With [destructive] the confirm button is danger-coloured. With
/// [requireReason] a reason field is shown and the confirm button stays
/// disabled until at least [reasonMinLength] characters are typed; with
/// [allowReason] the field is shown but optional. The typed reason is
/// returned in [DmstConfirmResult.reason].
Future<DmstConfirmResult> confirmDmst(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? message,
  String cancelLabel = 'Cancel',
  bool destructive = false,
  bool requireReason = false,
  bool allowReason = false,
  String reasonLabel = 'Reason',
  String? reasonHint,
  int reasonMinLength = 1,
  int reasonMaxLength = 500,
  IconData? icon,
}) async {
  final DmstConfirmResult? result = await showDialog<DmstConfirmResult>(
    context: context,
    builder: (BuildContext context) => _ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      requireReason: requireReason,
      showReason: requireReason || allowReason,
      reasonLabel: reasonLabel,
      reasonHint: reasonHint,
      reasonMinLength: reasonMinLength,
      reasonMaxLength: reasonMaxLength,
      icon: icon,
    ),
  );
  return result ?? const DmstConfirmResult(confirmed: false);
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    required this.requireReason,
    required this.showReason,
    required this.reasonLabel,
    required this.reasonHint,
    required this.reasonMinLength,
    required this.reasonMaxLength,
    required this.icon,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final bool requireReason;
  final bool showReason;
  final String reasonLabel;
  final String? reasonHint;
  final int reasonMinLength;
  final int reasonMaxLength;
  final IconData? icon;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String reason = _reason.text.trim();
    final bool valid =
        !widget.requireReason || reason.length >= widget.reasonMinLength;
    void confirm() => Navigator.of(context).pop(
          DmstConfirmResult(
            confirmed: true,
            reason: widget.showReason && reason.isNotEmpty ? reason : null,
          ),
        );
    return DmstDialog(
      title: widget.title,
      message: widget.message,
      icon: widget.icon ??
          (widget.destructive ? LucideIcons.triangleAlert : null),
      tone: widget.destructive ? DmstTone.danger : DmstTone.info,
      content: widget.showReason
          ? DmstTextField(
              controller: _reason,
              label: widget.reasonLabel,
              hint: widget.reasonHint,
              required: widget.requireReason,
              optional: !widget.requireReason,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              maxLength: widget.reasonMaxLength,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              helperText: widget.requireReason && widget.reasonMinLength > 1
                  ? 'Enter at least ${widget.reasonMinLength} characters.'
                  : null,
              onChanged: (String _) => setState(() {}),
            )
          : null,
      actions: <Widget>[
        DmstButton.secondary(
          label: widget.cancelLabel,
          size: DmstButtonSize.md,
          onPressed: () => Navigator.of(context)
              .pop(const DmstConfirmResult(confirmed: false)),
        ),
        DmstButton(
          label: widget.confirmLabel,
          size: DmstButtonSize.md,
          variant: widget.destructive
              ? DmstButtonVariant.danger
              : DmstButtonVariant.primary,
          onPressed: valid ? confirm : null,
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';
import 'tone.dart';

/// Inline message: info, success, warning or danger, with an optional
/// action and dismiss button.
class DmstBanner extends StatelessWidget {
  /// Creates a banner.
  const DmstBanner({
    super.key,
    required this.message,
    this.title,
    this.tone = DmstTone.info,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  }) : assert(
          (actionLabel == null) == (onAction == null),
          'Give actionLabel and onAction together.',
        );

  /// Message text.
  final String message;

  /// Optional bold title above the message.
  final String? title;

  /// Semantic tone.
  final DmstTone tone;

  /// Icon override; defaults to the tone icon.
  final IconData? icon;

  /// Label of the inline action; say what it does.
  final String? actionLabel;

  /// Action handler.
  final VoidCallback? onAction;

  /// Shows a dismiss button when non-null.
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color fg = tone.onSoft(t);
    final TextStyle body =
        Theme.of(context).textTheme.bodyMedium!.copyWith(color: t.textPrimary);
    return Semantics(
      container: true,
      liveRegion: tone == DmstTone.danger || tone == DmstTone.warning,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          DmstSpacing.md,
          DmstSpacing.sm,
          DmstSpacing.xs,
          DmstSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: tone.soft(t),
          borderRadius: DmstRadius.brMd,
          border: Border.all(color: tone.color(t).withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon ?? tone.icon, size: 20, color: fg),
            ),
            const SizedBox(width: DmstSpacing.sm),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: DmstSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (title != null)
                      Text(
                        title!,
                        style: DmstTypography.title3
                            .copyWith(color: t.textPrimary),
                      ),
                    Text(message, style: body),
                    if (actionLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Transform.translate(
                          offset: const Offset(-4, 0),
                          child: DmstLink(actionLabel!, onTap: onAction),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (onDismiss != null)
              DmstIconButton(
                icon: LucideIcons.x,
                tooltip: 'Dismiss',
                size: 32,
                iconSize: 16,
                onPressed: onDismiss,
              ),
          ],
        ),
      ),
    );
  }
}

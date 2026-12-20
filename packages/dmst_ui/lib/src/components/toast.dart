import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/breakpoints.dart';
import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import 'tone.dart';

/// Kind of a toast; an alias of [DmstTone] (`DmstToastKind.success`).
typedef DmstToastKind = DmstTone;

/// Shows a floating snackbar with a tone icon and [message].
///
/// Replaces any toast already showing. Needs a `Scaffold` (via
/// `ScaffoldMessenger`) above [context]; does nothing when there is none.
/// The message should name the finished action ("Page published").
void showDmstToast(
  BuildContext context,
  String message, {
  DmstToastKind kind = DmstToastKind.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  assert((actionLabel == null) == (onAction == null));
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final DmstTokens t = context.dmst;
  // The snackbar is navy in light mode and a raised surface in dark mode, so
  // the icon always uses the brighter dark-theme semantic colours.
  final Color iconColor = switch (kind) {
    DmstTone.success => DmstColors.darkSuccess,
    DmstTone.warning => DmstColors.darkWarning,
    DmstTone.danger => DmstColors.darkDanger,
    DmstTone.info => DmstColors.darkInfo,
    DmstTone.neutral => DmstColors.darkNeutral,
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        width: context.isWide ? 420 : null,
        padding: const EdgeInsets.symmetric(
          horizontal: DmstSpacing.md,
          vertical: DmstSpacing.sm,
        ),
        content: Row(
          children: <Widget>[
            Icon(kind.icon, size: 20, color: iconColor),
            const SizedBox(width: DmstSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                onPressed: onAction!,
                textColor: t.isDark ? t.royal : null,
              ),
      ),
    );
}

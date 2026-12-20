import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import 'button.dart';
import 'empty_state.dart';

/// Error state for lists and pages. [message] must say what went wrong and
/// what to do; give [onRetry] to show the retry button.
class DmstErrorState extends StatelessWidget {
  /// Creates an error state.
  const DmstErrorState({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.icon = LucideIcons.circleAlert,
    this.compact = false,
  });

  /// What went wrong and what to do ("The registrations could not be
  /// loaded. Check your connection.").
  final String message;

  /// Optional short title above the message.
  final String? title;

  /// Retry handler; null hides the button.
  final VoidCallback? onRetry;

  /// Label of the retry button.
  final String retryLabel;

  /// Icon.
  final IconData icon;

  /// Smaller icon and padding, for use inside cards and tables.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Semantics(
      liveRegion: true,
      child: DmstStateLayout(
        icon: icon,
        iconColor: t.onSoft(t.danger),
        iconFill: t.dangerSoft,
        title: title,
        message: message,
        compact: compact,
        action: onRetry == null
            ? null
            : DmstButton.secondary(
                label: retryLabel,
                icon: LucideIcons.refreshCw,
                size: DmstButtonSize.md,
                onPressed: onRetry,
              ),
      ),
    );
  }
}

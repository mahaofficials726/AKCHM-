import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';

/// Empty state for lists and pages: icon, a clear title, a message that
/// says what will appear here, and an optional named action.
class DmstEmptyState extends StatelessWidget {
  /// Creates an empty state.
  const DmstEmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = LucideIcons.inbox,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.compact = false,
  }) : assert(
          (actionLabel == null) == (onAction == null),
          'Give actionLabel and onAction together.',
        );

  /// What is empty ("No drafts yet").
  final String title;

  /// What appears here and how to get it.
  final String? message;

  /// Illustration icon.
  final IconData icon;

  /// Label of the action button; say what it does ("Start registration").
  final String? actionLabel;

  /// Action handler.
  final VoidCallback? onAction;

  /// Leading icon of the action button.
  final IconData? actionIcon;

  /// Smaller icon and padding, for use inside cards and tables.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return DmstStateLayout(
      icon: icon,
      iconColor: t.textSecondary,
      iconFill: t.disabledFill,
      title: title,
      message: message,
      compact: compact,
      action: actionLabel == null
          ? null
          : DmstButton.secondary(
              label: actionLabel!,
              icon: actionIcon,
              size: DmstButtonSize.md,
              onPressed: onAction,
            ),
    );
  }
}

/// Shared centred layout of [DmstEmptyState] and `DmstErrorState`.
class DmstStateLayout extends StatelessWidget {
  /// Creates the layout.
  const DmstStateLayout({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconFill,
    this.title,
    this.message,
    this.action,
    this.compact = false,
  });

  /// Icon inside the round chip.
  final IconData icon;

  /// Icon colour.
  final Color iconColor;

  /// Chip fill.
  final Color iconFill;

  /// Title.
  final String? title;

  /// Message.
  final String? message;

  /// Action button.
  final Widget? action;

  /// Smaller icon and padding.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final double chip = compact ? 44 : 56;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: EdgeInsets.all(compact ? DmstSpacing.md : DmstSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: chip,
                height: chip,
                decoration:
                    BoxDecoration(color: iconFill, shape: BoxShape.circle),
                child: Icon(icon, size: compact ? 20 : 24, color: iconColor),
              ),
              SizedBox(height: compact ? DmstSpacing.sm : DmstSpacing.md),
              if (title != null)
                Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: (compact
                          ? DmstTypography.title3
                          : DmstTypography.title2)
                      .copyWith(color: t.textPrimary),
                ),
              if (message != null)
                Padding(
                  padding: EdgeInsets.only(top: title == null ? 0 : 4),
                  child: Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: t.textSecondary),
                  ),
                ),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: DmstSpacing.md),
                  child: action,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

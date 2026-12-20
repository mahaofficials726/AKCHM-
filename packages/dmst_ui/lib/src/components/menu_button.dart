import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// One entry of a [DmstMenuButton].
@immutable
class DmstMenuItem<T> {
  /// Creates a menu item.
  const DmstMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
    this.enabled = true,
    this.dividerBefore = false,
  });

  /// Value reported to `onSelected`.
  final T value;

  /// Item text; say what happens ("Request correction").
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Danger-coloured item.
  final bool destructive;

  /// Whether the item can be chosen.
  final bool enabled;

  /// Draws a divider above the item.
  final bool dividerBefore;
}

/// Popup menu button: icon-only (row actions) or, with a [label], an
/// outlined button with a chevron.
class DmstMenuButton<T> extends StatelessWidget {
  /// Creates a menu button.
  const DmstMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.tooltip = 'More actions',
    this.icon = LucideIcons.ellipsisVertical,
    this.label,
    this.enabled = true,
  });

  /// Menu entries.
  final List<DmstMenuItem<T>> items;

  /// Called with the chosen item's value.
  final ValueChanged<T> onSelected;

  /// Tooltip and semantic label of the button.
  final String tooltip;

  /// Icon of the icon-only button.
  final IconData icon;

  /// Shows an outlined button with this text instead of the icon.
  final String? label;

  /// Enabled state.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!;
    final Color fg = enabled ? t.textPrimary : t.disabledText;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      enabled: enabled,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      icon: label == null ? Icon(icon, size: 20) : null,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<T>>[
        for (final DmstMenuItem<T> item in items) ...<PopupMenuEntry<T>>[
          if (item.dividerBefore) const PopupMenuDivider(height: 9),
          PopupMenuItem<T>(
            value: item.value,
            enabled: item.enabled,
            height: 40,
            child: Row(
              children: <Widget>[
                if (item.icon != null) ...<Widget>[
                  Icon(
                    item.icon,
                    size: 18,
                    color: !item.enabled
                        ? t.disabledText
                        : (item.destructive ? t.danger : t.textSecondary),
                  ),
                  const SizedBox(width: DmstSpacing.sm),
                ],
                Flexible(
                  child: Text(
                    item.label,
                    style: body.copyWith(
                      color: !item.enabled
                          ? t.disabledText
                          : (item.destructive ? t.danger : t.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
      child: label == null
          ? null
          : Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: DmstSpacing.md),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: DmstRadius.brMd,
                border: Border.all(
                  color: !enabled
                      ? t.border
                      : (t.isDark ? t.textSecondary : t.navy),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label!,
                    style: DmstTypography.buttonMedium.copyWith(color: fg),
                  ),
                  const SizedBox(width: DmstSpacing.xs),
                  Icon(LucideIcons.chevronDown, size: 16, color: fg),
                ],
              ),
            ),
    );
  }
}

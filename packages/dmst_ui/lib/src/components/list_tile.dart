import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Row for profile and settings lists: leading icon or widget, title,
/// subtitle, and a trailing value, widget or chevron.
class DmstListTile extends StatelessWidget {
  /// Creates a list tile.
  const DmstListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.value,
    this.trailing,
    this.onTap,
    this.showChevron,
    this.destructive = false,
    this.enabled = true,
  }) : assert(icon == null || leading == null);

  /// Title.
  final String title;

  /// Supporting text under the title.
  final String? subtitle;

  /// Leading icon.
  final IconData? icon;

  /// Leading widget (e.g. a `DmstAvatar`); use instead of [icon].
  final Widget? leading;

  /// Trailing value text ("English").
  final String? value;

  /// Trailing widget (e.g. a `DmstSwitch` or `DmstStatusChip`).
  final Widget? trailing;

  /// Tap handler.
  final VoidCallback? onTap;

  /// Shows the trailing chevron; defaults to true when [onTap] is set and
  /// there is no [trailing] widget.
  final bool? showChevron;

  /// Danger-coloured title and icon ("Sign out").
  final bool destructive;

  /// Dims the tile and blocks taps when false.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color titleColor = !enabled
        ? t.disabledText
        : (destructive ? t.danger : t.textPrimary);
    final bool chevron = showChevron ?? (onTap != null && trailing == null);
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DmstSpacing.md,
          vertical: DmstSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(
                icon,
                size: 20,
                color: !enabled
                    ? t.disabledText
                    : (destructive ? t.danger : t.textSecondary),
              ),
              const SizedBox(width: DmstSpacing.sm),
            ],
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: DmstSpacing.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: DmstTypography.title3.copyWith(color: titleColor),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: DmstTypography.caption
                            .copyWith(color: t.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
            if (value != null) ...<Widget>[
              const SizedBox(width: DmstSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: t.textSecondary),
                ),
              ),
            ],
            if (trailing != null) ...<Widget>[
              const SizedBox(width: DmstSpacing.sm),
              trailing!,
            ],
            if (chevron) ...<Widget>[
              const SizedBox(width: DmstSpacing.xs),
              Icon(LucideIcons.chevronRight, size: 18, color: t.textSecondary),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(onTap: enabled ? onTap : null, child: row),
    );
  }
}

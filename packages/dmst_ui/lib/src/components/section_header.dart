import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';

/// Section header: optional overline eyebrow, title and an optional
/// trailing action ("See all").
class DmstSectionHeader extends StatelessWidget {
  /// Creates a section header.
  const DmstSectionHeader({
    super.key,
    required this.title,
    this.overline,
    this.subtitle,
    this.actionLabel = 'See all',
    this.onAction,
    this.trailing,
  });

  /// Section title.
  final String title;

  /// Eyebrow above the title, rendered in caps. Use only in long forms.
  final String? overline;

  /// Supporting text under the title.
  final String? subtitle;

  /// Label of the trailing text action.
  final String actionLabel;

  /// Shows the trailing action when non-null.
  final VoidCallback? onAction;

  /// Trailing widget; replaces the text action.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (overline != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: DmstSpacing.xxs),
                  child: Text(
                    overline!.toUpperCase(),
                    style: DmstTypography.overline
                        .copyWith(color: t.textSecondary),
                  ),
                ),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: DmstTypography.title1.copyWith(color: t.textPrimary),
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: t.textSecondary),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: DmstSpacing.sm),
          trailing!,
        ] else if (onAction != null) ...<Widget>[
          const SizedBox(width: DmstSpacing.sm),
          DmstButton.text(
            label: actionLabel,
            size: DmstButtonSize.sm,
            onPressed: onAction,
          ),
        ],
      ],
    );
  }
}

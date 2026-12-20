import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/breakpoints.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Bordered card (radius 16, no shadow) with an optional header.
///
/// Padding is 16 on mobile widths and 20 otherwise unless [padding] is
/// given. A non-null [onTap] makes the whole card a tap target; cards do not
/// animate on hover.
class DmstCard extends StatelessWidget {
  /// Creates a card.
  const DmstCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.action,
    this.padding,
    this.onTap,
    this.color,
    this.semanticLabel,
  });

  /// Card body.
  final Widget child;

  /// Header title.
  final String? title;

  /// Header supporting text.
  final String? subtitle;

  /// Header trailing widget (e.g. a small text button).
  final Widget? action;

  /// Inner padding override.
  final EdgeInsetsGeometry? padding;

  /// Makes the card tappable.
  final VoidCallback? onTap;

  /// Fill override; defaults to the surface colour.
  final Color? color;

  /// Semantic label of a tappable card.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool hasHeader = title != null || subtitle != null || action != null;
    Widget content = Padding(
      padding: padding ??
          EdgeInsets.all(context.isMobile ? DmstSpacing.md : DmstSpacing.lg),
      child: hasHeader
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (title != null)
                            Text(
                              title!,
                              style: DmstTypography.title2
                                  .copyWith(color: t.textPrimary),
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
                    if (action != null) ...<Widget>[
                      const SizedBox(width: DmstSpacing.sm),
                      action!,
                    ],
                  ],
                ),
                const SizedBox(height: DmstSpacing.md),
                child,
              ],
            )
          : child,
    );
    if (onTap != null) {
      content = Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.transparent,
          child: content,
        ),
      );
    }
    return Material(
      color: color ?? t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: DmstRadius.brLg,
        side: BorderSide(color: t.border),
      ),
      child: content,
    );
  }
}

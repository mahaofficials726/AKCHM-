import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Makes a child of a [DmstFormGrid] or [DmstFormSection] span more than
/// one column.
class DmstFormSpan extends StatelessWidget {
  /// Spans [span] columns (capped at the columns available).
  const DmstFormSpan({super.key, this.span = 2, required this.child});

  /// Spans the full row.
  const DmstFormSpan.full({super.key, required this.child}) : span = 99;

  /// Number of columns to span.
  final int span;

  /// The field.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Responsive grid for fields and label-value pairs: one column under
/// 560 px of available width, at most two under 880 px, otherwise
/// [columns]. Wrap a child in [DmstFormSpan] to span columns.
class DmstFormGrid extends StatelessWidget {
  /// Creates a grid.
  const DmstFormGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = DmstSpacing.md,
    this.runSpacing = DmstSpacing.md,
  }) : assert(columns >= 1 && columns <= 4);

  /// Grid cells.
  final List<Widget> children;

  /// Maximum number of columns (1 to 4).
  final int columns;

  /// Horizontal gap.
  final double spacing;

  /// Vertical gap.
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = c.maxWidth;
        final int cols = !w.isFinite || w < 560
            ? 1
            : (w < 880 ? math.min(columns, 2) : columns);
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) SizedBox(height: runSpacing),
                children[i],
              ],
            ],
          );
        }
        final double col = (w - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(
                width: () {
                  final int span = child is DmstFormSpan
                      ? child.span.clamp(1, cols)
                      : 1;
                  return (col * span + spacing * (span - 1)).floorToDouble();
                }(),
                child: child,
              ),
          ],
        );
      },
    );
  }
}

/// Titled group of form fields laid out in a responsive 1/2/3-column grid.
class DmstFormSection extends StatelessWidget {
  /// Creates a form section.
  const DmstFormSection({
    super.key,
    required this.children,
    this.title,
    this.description,
    this.columns = 2,
    this.trailing,
  });

  /// Fields; wrap one in [DmstFormSpan] to span columns.
  final List<Widget> children;

  /// Section title.
  final String? title;

  /// Supporting text under the title.
  final String? description;

  /// Maximum number of columns.
  final int columns;

  /// Widget at the end of the title row.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool hasHeader =
        title != null || description != null || trailing != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (hasHeader)
          Padding(
            padding: const EdgeInsets.only(bottom: DmstSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (title != null)
                        Semantics(
                          header: true,
                          child: Text(
                            title!,
                            style: DmstTypography.title2
                                .copyWith(color: t.textPrimary),
                          ),
                        ),
                      if (description != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            description!,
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
                ],
              ],
            ),
          ),
        DmstFormGrid(columns: columns, children: children),
      ],
    );
  }
}

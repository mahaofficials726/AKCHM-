import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Titled group of rows (normally `DmstListTile`s) in one bordered
/// container with hairline dividers between rows.
class DmstSettingsGroup extends StatelessWidget {
  /// Creates a settings group.
  const DmstSettingsGroup({
    super.key,
    required this.children,
    this.title,
    this.footer,
  });

  /// Rows of the group.
  final List<Widget> children;

  /// Group title above the container.
  final String? title;

  /// Explanatory text under the container.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(
              left: DmstSpacing.xxs,
              bottom: DmstSpacing.xs,
            ),
            child: Semantics(
              header: true,
              child: Text(
                title!,
                style: DmstTypography.label.copyWith(color: t.textSecondary),
              ),
            ),
          ),
        Material(
          color: t.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: DmstRadius.brLg,
            side: BorderSide(color: t.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: DmstSpacing.md,
                    color: t.border,
                  ),
                children[i],
              ],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.only(
              left: DmstSpacing.xxs,
              top: DmstSpacing.xs,
            ),
            child: Text(
              footer!,
              style: DmstTypography.caption.copyWith(color: t.textSecondary),
            ),
          ),
      ],
    );
  }
}

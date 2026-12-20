import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'tone.dart';

/// Count pill ("12", "99+") or a small dot.
class DmstBadge extends StatelessWidget {
  /// Creates a count pill. Counts above [max] render as "max+".
  const DmstBadge(
    int this.count, {
    super.key,
    this.tone = DmstTone.danger,
    this.soft = false,
    this.max = 99,
    this.showZero = false,
    this.semanticLabel,
  });

  /// Creates an 8 px dot.
  const DmstBadge.dot({
    super.key,
    this.tone = DmstTone.danger,
    this.semanticLabel,
  })  : count = null,
        soft = false,
        max = 99,
        showZero = false;

  /// The count; null for a dot.
  final int? count;

  /// Colour tone.
  final DmstTone tone;

  /// Soft tinted fill with dark text instead of a solid fill.
  final bool soft;

  /// Largest number shown before switching to "max+".
  final int max;

  /// Renders the pill for a zero count (hidden by default).
  final bool showZero;

  /// Screen-reader text ("12 pending approvals").
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color fill = tone.color(t);
    if (count == null) {
      return Semantics(
        label: semanticLabel,
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        ),
      );
    }
    if (count! <= 0 && !showZero) return const SizedBox.shrink();
    final String text = count! > max ? '$max+' : '$count';
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Container(
        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: soft ? tone.soft(t) : fill,
          borderRadius: DmstRadius.brPill,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: DmstTypography.caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: soft ? tone.onSoft(t) : DmstColors.onColor(fill),
            fontFeatures: DmstTypography.monoNum.fontFeatures,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'card.dart';
import 'loading.dart';
import 'tone.dart';

/// KPI tile: label, big number, optional delta or sub-text, and an icon
/// chip. Flat, no gradient. Give [onTap] so the tile opens the filtered
/// list behind the number.
class DmstStatCard extends StatelessWidget {
  /// Creates a stat card.
  const DmstStatCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.tone = DmstTone.info,
    this.delta,
    this.deltaTone = DmstTone.neutral,
    this.subText,
    this.onTap,
    this.loading = false,
  });

  /// What the number counts ("Awaiting approval").
  final String label;

  /// The number, already formatted.
  final String value;

  /// Icon shown in the chip.
  final IconData? icon;

  /// Tone of the icon chip.
  final DmstTone tone;

  /// Change text ("+12 this week").
  final String? delta;

  /// Tone of [delta].
  final DmstTone deltaTone;

  /// Supporting text under the number.
  final String? subText;

  /// Opens the list behind the number.
  final VoidCallback? onTap;

  /// Shows a skeleton in place of the number.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return DmstCard(
      onTap: onTap,
      semanticLabel: '$label, $value',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style:
                      DmstTypography.label.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: DmstSpacing.xs),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: DmstShimmer(
                      child: DmstSkeleton(width: 96, height: 24),
                    ),
                  )
                else
                  Text(
                    value,
                    style: DmstTypography.headline.copyWith(
                      color: t.textPrimary,
                      fontFeatures: DmstTypography.monoNum.fontFeatures,
                    ),
                  ),
                if (delta != null || subText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: DmstSpacing.xxs),
                    child: Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          if (delta != null)
                            TextSpan(
                              text: delta,
                              style: TextStyle(
                                color: deltaTone.onSoft(t),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (delta != null && subText != null)
                            const TextSpan(text: '  '),
                          if (subText != null) TextSpan(text: subText),
                        ],
                      ),
                      style: DmstTypography.caption
                          .copyWith(color: t.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
          if (icon != null) ...<Widget>[
            const SizedBox(width: DmstSpacing.sm),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tone.soft(t),
                borderRadius: DmstRadius.brSm,
              ),
              child: Icon(icon, size: 20, color: tone.onSoft(t)),
            ),
          ],
        ],
      ),
    );
  }
}

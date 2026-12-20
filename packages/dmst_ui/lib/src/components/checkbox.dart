import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/typography.dart';
import 'internal/platform.dart';
import 'rich_text.dart';

/// Navy checkbox with a plain or rich-text label.
///
/// Tapping the label toggles the box; links inside [richLabel] stay
/// tappable. A null [onChanged] disables the control.
class DmstCheckbox extends StatelessWidget {
  /// Creates a checkbox.
  const DmstCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.richLabel,
    this.subtitle,
    this.errorText,
    this.semanticLabel,
  }) : assert(label == null || richLabel == null);

  /// Checked state.
  final bool value;

  /// Change callback; null disables the checkbox.
  final ValueChanged<bool>? onChanged;

  /// Plain label.
  final String? label;

  /// Label with inline links ("I agree to the Terms").
  final List<DmstTextSpan>? richLabel;

  /// Supporting text under the label.
  final String? subtitle;

  /// Error text under the label; also draws the box in danger colour.
  final String? errorText;

  /// Semantic label when there is no visible label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool enabled = onChanged != null;
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!.copyWith(
          color: enabled ? t.textPrimary : t.textSecondary,
        );
    final Widget box = SizedBox.square(
      dimension: 24,
      child: Checkbox(
        value: value,
        isError: errorText != null,
        semanticLabel: semanticLabel,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onChanged: enabled ? (bool? v) => onChanged!(v ?? false) : null,
      ),
    );
    final bool hasText =
        label != null || richLabel != null || subtitle != null;
    if (!hasText && errorText == null) {
      return dmstTouchPlatform
          ? SizedBox.square(dimension: 48, child: Center(child: box))
          : box;
    }
    return MergeSemantics(
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onChanged!(!value) : null,
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: dmstTouchPlatform ? 12 : 6,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                box,
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (label != null) Text(label!, style: body),
                        if (richLabel != null)
                          DmstRichText(richLabel!, style: body),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              style: DmstTypography.caption
                                  .copyWith(color: t.textSecondary),
                            ),
                          ),
                        if (errorText != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              errorText!,
                              style: DmstTypography.caption
                                  .copyWith(color: t.danger),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

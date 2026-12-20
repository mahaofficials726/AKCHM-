import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'rich_text.dart';

/// Blue toggle switch with an optional label and supporting text on the
/// left. Tapping the row toggles the switch; a null [onChanged] disables it.
class DmstSwitch extends StatelessWidget {
  /// Creates a switch.
  const DmstSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.richLabel,
    this.subtitle,
    this.semanticLabel,
  }) : assert(label == null || richLabel == null);

  /// On/off state.
  final bool value;

  /// Change callback; null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Plain label.
  final String? label;

  /// Label with inline links.
  final List<DmstTextSpan>? richLabel;

  /// Supporting text under the label.
  final String? subtitle;

  /// Semantic label when there is no visible label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool enabled = onChanged != null;
    final Widget toggle = Semantics(
      label: semanticLabel,
      child: Switch(value: value, onChanged: onChanged),
    );
    if (label == null && richLabel == null && subtitle == null) return toggle;
    final TextStyle title = DmstTypography.title3.copyWith(
      color: enabled ? t.textPrimary : t.textSecondary,
    );
    return MergeSemantics(
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onChanged!(!value) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (label != null) Text(label!, style: title),
                      if (richLabel != null)
                        DmstRichText(richLabel!, style: title),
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
                const SizedBox(width: DmstSpacing.md),
                toggle,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

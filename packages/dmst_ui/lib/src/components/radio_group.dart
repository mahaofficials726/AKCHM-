import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'field_label.dart';
import 'internal/platform.dart';
import 'option.dart';

/// Single-choice radio group with the label above.
///
/// Controlled: pass [value] and update it in [onChanged]. A null
/// [onChanged] disables the whole group.
class DmstRadioGroup<T> extends StatelessWidget {
  /// Creates a radio group.
  const DmstRadioGroup({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.label,
    this.direction = Axis.vertical,
    this.helperText,
    this.errorText,
    this.required = false,
    this.optional = false,
  });

  /// Choices.
  final List<DmstOption<T>> options;

  /// Selected value.
  final T? value;

  /// Change callback; null disables the group.
  final ValueChanged<T>? onChanged;

  /// Label above the group.
  final String? label;

  /// Vertical list (default) or a wrapping horizontal row.
  final Axis direction;

  /// Helper text under the group.
  final String? helperText;

  /// Error text under the group.
  final String? errorText;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool enabled = onChanged != null;
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!;

    Widget item(DmstOption<T> o) {
      final bool on = enabled && o.enabled;
      return MergeSemantics(
        child: MouseRegion(
          cursor: on ? SystemMouseCursors.click : MouseCursor.defer,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: on ? () => onChanged!(o.value) : null,
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(minHeight: dmstTouchPlatform ? 48 : 36),
              child: Row(
                mainAxisSize: direction == Axis.horizontal
                    ? MainAxisSize.min
                    : MainAxisSize.max,
                children: <Widget>[
                  SizedBox.square(
                    dimension: 24,
                    child: Radio<T>(
                      value: o.value,
                      enabled: on,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          o.label,
                          style: body.copyWith(
                            color: on ? t.textPrimary : t.textSecondary,
                          ),
                        ),
                        if (o.subtitle != null)
                          Text(
                            o.subtitle!,
                            style: DmstTypography.caption
                                .copyWith(color: t.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final List<Widget> items = options.map(item).toList();
    final String? footer = errorText ?? helperText;
    return DmstLabeled(
      label: label,
      required: required,
      optional: optional,
      enabled: enabled,
      child: Semantics(
        container: true,
        label: label,
        child: RadioGroup<T>(
          groupValue: value,
          onChanged: (T? v) {
            if (v != null) onChanged?.call(v);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (direction == Axis.vertical)
                ...items
              else
                Wrap(
                  spacing: DmstSpacing.xl,
                  runSpacing: DmstSpacing.xxs,
                  children: items,
                ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    footer,
                    style: DmstTypography.caption.copyWith(
                      color: errorText != null ? t.danger : t.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

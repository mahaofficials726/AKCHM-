import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/typography.dart';

/// Label rendered above a form field (13 px SemiBold).
class DmstFieldLabel extends StatelessWidget {
  /// Creates a field label.
  const DmstFieldLabel(
    this.label, {
    super.key,
    this.required = false,
    this.optional = false,
    this.enabled = true,
  });

  /// Label text.
  final String label;

  /// Appends a danger-coloured asterisk.
  final bool required;

  /// Appends "(optional)" in secondary colour.
  final bool optional;

  /// Dims the label when false.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          text: label,
          children: <InlineSpan>[
            if (required)
              TextSpan(text: ' *', style: TextStyle(color: t.danger)),
            if (optional)
              TextSpan(
                text: '  (optional)',
                style: TextStyle(
                  color: t.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        style: DmstTypography.label.copyWith(
          color: enabled ? t.textPrimary : t.textSecondary,
        ),
      ),
    );
  }
}

/// Wraps a field with its label above. Used by every DMST form control.
class DmstLabeled extends StatelessWidget {
  /// Creates a labelled field wrapper.
  const DmstLabeled({
    super.key,
    required this.label,
    required this.child,
    this.required = false,
    this.optional = false,
    this.enabled = true,
  });

  /// Label text; null renders only [child].
  final String? label;

  /// The field.
  final Widget child;

  /// Shows a required marker.
  final bool required;

  /// Shows an "(optional)" marker.
  final bool optional;

  /// Dims the label when false.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (label == null) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: DmstFieldLabel(
            label!,
            required: required,
            optional: optional,
            enabled: enabled,
          ),
        ),
        child,
      ],
    );
  }
}

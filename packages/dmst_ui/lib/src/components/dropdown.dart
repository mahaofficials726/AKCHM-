import 'package:flutter/material.dart';

import 'internal/select_field.dart';
import 'option.dart';

/// Single-choice dropdown with the label above the field.
///
/// Controlled: pass the current [value] and update it in [onChanged]. Opens
/// an overlay under the field on wide layouts and a bottom sheet on narrow
/// ones. Use `DmstSearchSelect` for long or server-backed lists.
class DmstDropdown<T> extends StatelessWidget {
  /// Creates a dropdown.
  const DmstDropdown({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint = 'Select',
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.required = false,
    this.optional = false,
    this.clearable = false,
    this.dense = false,
    this.prefixIcon,
    this.validator,
    this.autovalidateMode,
  });

  /// Options.
  final List<DmstOption<T>> items;

  /// Selected value; null shows the [hint].
  final T? value;

  /// Change callback (null when cleared); a null callback disables the field.
  final ValueChanged<T?>? onChanged;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Helper text under the field.
  final String? helperText;

  /// Error text under the field.
  final String? errorText;

  /// Enabled state.
  final bool enabled;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  /// Shows a clear button when a value is selected.
  final bool clearable;

  /// 44 px height for filter bars (default 52).
  final bool dense;

  /// Leading icon inside the field.
  final IconData? prefixIcon;

  /// Form validator; receives the current [value].
  final FormFieldValidator<T>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  @override
  Widget build(BuildContext context) => DmstSelectField<T>(
        options: items,
        value: value,
        onChanged: onChanged,
        label: label,
        hint: hint,
        helperText: helperText,
        errorText: errorText,
        enabled: enabled,
        required: required,
        optional: optional,
        clearable: clearable,
        dense: dense,
        prefixIcon: prefixIcon,
        validator: validator,
        autovalidateMode: autovalidateMode,
      );
}

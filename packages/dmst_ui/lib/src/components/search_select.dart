import 'package:flutter/material.dart';

import 'internal/select_field.dart';
import 'option.dart';

/// Searchable single-choice select with the label above the field.
///
/// Give either fixed [options] (filtered locally) or an async [loader]
/// (called with the query, debounced; an empty query loads the initial
/// list). The picker is an overlay on wide layouts and a bottom sheet on
/// narrow ones, with loading, error and empty states.
///
/// Controlled: pass [value] and update it in [onChanged]. With a [loader],
/// pass [valueLabel] so a value loaded from the server shows its label.
class DmstSearchSelect<T> extends StatelessWidget {
  /// Creates a search select.
  const DmstSearchSelect({
    super.key,
    required this.value,
    required this.onChanged,
    this.options,
    this.loader,
    this.valueLabel,
    this.onOptionSelected,
    this.label,
    this.hint = 'Select',
    this.searchHint = 'Search',
    this.emptyText = 'No matches found',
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
  }) : assert(
          (options == null) != (loader == null),
          'Give either options or loader.',
        );

  /// Selected value; null shows the [hint].
  final T? value;

  /// Change callback (null when cleared); a null callback disables the field.
  final ValueChanged<T?>? onChanged;

  /// Fixed options, filtered locally by label and subtitle.
  final List<DmstOption<T>>? options;

  /// Async option loader for server-side search.
  final DmstOptionLoader<T>? loader;

  /// Label to show for [value] when it is not in [options] (async lists).
  final String? valueLabel;

  /// Reports the full chosen option, including its label (null when
  /// cleared).
  final ValueChanged<DmstOption<T>?>? onOptionSelected;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Placeholder of the search box.
  final String searchHint;

  /// Text shown when the search matches nothing.
  final String emptyText;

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
        options: options,
        loader: loader,
        value: value,
        valueLabel: valueLabel,
        onChanged: onChanged,
        onOptionSelected: onOptionSelected,
        searchable: true,
        label: label,
        hint: hint,
        searchHint: searchHint,
        emptyText: emptyText,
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

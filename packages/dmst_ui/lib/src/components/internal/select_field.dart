import 'package:flutter/material.dart';

import '../field_label.dart';
import '../option.dart';
import 'field_shell.dart';
import 'select_panel.dart';

/// Controlled select form field behind `DmstDropdown` and
/// `DmstSearchSelect`.
class DmstSelectField<T> extends StatefulWidget {
  /// Creates the field.
  const DmstSelectField({
    super.key,
    required this.value,
    required this.onChanged,
    this.options,
    this.loader,
    this.valueLabel,
    this.searchable = false,
    this.label,
    this.hint,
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
    this.onOptionSelected,
  });

  /// Selected value.
  final T? value;

  /// Change callback; null disables the field.
  final ValueChanged<T?>? onChanged;

  /// Fixed options.
  final List<DmstOption<T>>? options;

  /// Async loader.
  final DmstOptionLoader<T>? loader;

  /// Label of [value] when it is not in [options].
  final String? valueLabel;

  /// Shows a search box in the picker.
  final bool searchable;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Search placeholder.
  final String searchHint;

  /// Text shown when nothing matches.
  final String emptyText;

  /// Helper text.
  final String? helperText;

  /// Error text.
  final String? errorText;

  /// Enabled state.
  final bool enabled;

  /// Required marker.
  final bool required;

  /// Optional marker.
  final bool optional;

  /// Shows a clear button.
  final bool clearable;

  /// 44 px height.
  final bool dense;

  /// Leading icon.
  final IconData? prefixIcon;

  /// Form validator.
  final FormFieldValidator<T>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  /// Reports the full chosen option (null when cleared).
  final ValueChanged<DmstOption<T>?>? onOptionSelected;

  @override
  State<DmstSelectField<T>> createState() => _DmstSelectFieldState<T>();
}

class _DmstSelectFieldState<T> extends State<DmstSelectField<T>> {
  final GlobalKey<FormFieldState<T>> _field = GlobalKey<FormFieldState<T>>();
  DmstOption<T>? _picked;
  bool _open = false;

  bool get _enabled => widget.enabled && widget.onChanged != null;

  String? get _text {
    final T? v = widget.value;
    if (v == null) return null;
    for (final DmstOption<T> o in widget.options ?? <DmstOption<T>>[]) {
      if (o.value == v) return o.label;
    }
    if (_picked != null && _picked!.value == v) return _picked!.label;
    return widget.valueLabel ?? v.toString();
  }

  Future<void> _openPanel(BuildContext fieldContext) async {
    setState(() => _open = true);
    final DmstOption<T>? picked = await showDmstSelectPanel<T>(
      context: fieldContext,
      title: widget.label,
      options: widget.options,
      loader: widget.loader,
      selected: widget.value,
      searchable: widget.searchable,
      searchHint: widget.searchHint,
      emptyText: widget.emptyText,
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (picked != null) _commit(picked);
  }

  void _commit(DmstOption<T>? option) {
    _picked = option;
    widget.onChanged?.call(option?.value);
    widget.onOptionSelected?.call(option);
    _field.currentState?.didChange(option?.value);
  }

  @override
  Widget build(BuildContext context) {
    return DmstLabeled(
      label: widget.label,
      required: widget.required,
      optional: widget.optional,
      enabled: _enabled,
      child: FormField<T>(
        key: _field,
        initialValue: widget.value,
        enabled: _enabled,
        autovalidateMode: widget.autovalidateMode,
        validator: widget.validator == null
            ? null
            : (T? _) => widget.validator!(widget.value),
        builder: (FormFieldState<T> field) => Builder(
          builder: (BuildContext fieldContext) => DmstFieldShell(
            text: _text,
            hint: widget.hint,
            helperText: widget.helperText,
            errorText: widget.errorText ?? field.errorText,
            enabled: _enabled,
            dense: widget.dense,
            active: _open,
            prefixIcon: widget.prefixIcon,
            semanticLabel: widget.label,
            onTap: () => _openPanel(fieldContext),
            onClear: widget.clearable ? () => _commit(null) : null,
            clearTooltip: 'Clear selection',
          ),
        ),
      ),
    );
  }
}

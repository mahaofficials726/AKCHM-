import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'field_label.dart';
import 'internal/field_shell.dart';

/// Date input that opens the Material date picker themed to the system.
///
/// Controlled: pass [value] and update it in [onChanged]. Dates read
/// "12 Dec 2026".
class DmstDateField extends StatefulWidget {
  /// Creates a date field.
  const DmstDateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint = 'Select date',
    this.helperText,
    this.errorText,
    this.firstDate,
    this.lastDate,
    this.enabled = true,
    this.required = false,
    this.optional = false,
    this.clearable = false,
    this.dense = false,
    this.formatter,
    this.validator,
    this.autovalidateMode,
  });

  /// Selected date; null shows the [hint].
  final DateTime? value;

  /// Change callback (null when cleared); a null callback disables the field.
  final ValueChanged<DateTime?>? onChanged;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Helper text under the field.
  final String? helperText;

  /// Error text under the field.
  final String? errorText;

  /// Earliest selectable date; defaults to 1 Jan 1900.
  final DateTime? firstDate;

  /// Latest selectable date; defaults to 31 Dec 2100.
  final DateTime? lastDate;

  /// Enabled state.
  final bool enabled;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  /// Shows a clear button when a date is selected.
  final bool clearable;

  /// 44 px height for filter bars (default 52).
  final bool dense;

  /// Display format override; defaults to [DmstDateField.format].
  final String Function(DateTime date)? formatter;

  /// Form validator; receives the current [value].
  final FormFieldValidator<DateTime>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Formats [date] as "12 Dec 2026".
  static String format(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  @override
  State<DmstDateField> createState() => _DmstDateFieldState();
}

class _DmstDateFieldState extends State<DmstDateField> {
  final GlobalKey<FormFieldState<DateTime>> _field =
      GlobalKey<FormFieldState<DateTime>>();
  bool _open = false;

  bool get _enabled => widget.enabled && widget.onChanged != null;

  Future<void> _pick() async {
    final DateTime first = widget.firstDate ?? DateTime(1900);
    final DateTime last = widget.lastDate ?? DateTime(2100, 12, 31);
    DateTime initial = widget.value ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    setState(() => _open = true);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: widget.label,
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (picked != null) _commit(picked);
  }

  void _commit(DateTime? date) {
    widget.onChanged?.call(date);
    _field.currentState?.didChange(date);
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? v = widget.value;
    return DmstLabeled(
      label: widget.label,
      required: widget.required,
      optional: widget.optional,
      enabled: _enabled,
      child: FormField<DateTime>(
        key: _field,
        initialValue: v,
        enabled: _enabled,
        autovalidateMode: widget.autovalidateMode,
        validator: widget.validator == null
            ? null
            : (DateTime? _) => widget.validator!(widget.value),
        builder: (FormFieldState<DateTime> field) => DmstFieldShell(
          text: v == null
              ? null
              : (widget.formatter ?? DmstDateField.format)(v),
          hint: widget.hint,
          helperText: widget.helperText,
          errorText: widget.errorText ?? field.errorText,
          enabled: _enabled,
          dense: widget.dense,
          active: _open,
          trailingIcon: LucideIcons.calendar,
          semanticLabel: widget.label,
          onTap: _pick,
          onClear: widget.clearable ? () => _commit(null) : null,
          clearTooltip: 'Clear date',
        ),
      ),
    );
  }
}

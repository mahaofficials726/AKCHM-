import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand_field.dart';
import 'form_widgets.dart';

/// A [BrandTextField] that owns its controller and reports every edit, for
/// forms whose values live in a model object rather than in controllers.
class BoundTextField extends StatefulWidget {
  /// Creates the field.
  const BoundTextField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    required this.hint,
    this.required = false,
    this.icon,
    this.prefixText,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.serverError,
    this.maxLines = 1,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.readOnly = false,
  });

  /// Caption.
  final String label;

  /// Value when first shown.
  final String initial;

  /// Called on every edit.
  final ValueChanged<String> onChanged;

  /// Placeholder.
  final String hint;

  /// Shows an asterisk; the [validator] does the checking.
  final bool required;

  /// Leading icon.
  final IconData? icon;

  /// Fixed leading text (dialling code).
  final String? prefixText;

  /// Keyboard.
  final TextInputType? keyboardType;

  /// Input restrictions.
  final List<TextInputFormatter>? inputFormatters;

  /// Check.
  final FormFieldValidator<String>? validator;

  /// Error from the server.
  final String? serverError;

  /// Lines.
  final int maxLines;

  /// Character limit.
  final int? maxLength;

  /// Capitalisation.
  final TextCapitalization textCapitalization;

  /// Autofill.
  final Iterable<String>? autofillHints;

  /// Not editable.
  final bool readOnly;

  @override
  State<BoundTextField> createState() => _BoundTextFieldState();
}

class _BoundTextFieldState extends State<BoundTextField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial,
  );

  @override
  void didUpdateWidget(BoundTextField old) {
    super.didUpdateWidget(old);
    // The model was changed from outside (e.g. prefilled): show it.
    if (widget.initial != old.initial && widget.initial != _c.text)
      _c.text = widget.initial;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RequiredLabel(widget.label, required: widget.required),
        BrandTextField(
          controller: _c,
          hint: widget.hint,
          icon: widget.icon,
          prefixText: widget.prefixText,
          keyboardType: widget.keyboardType,
          inputFormatters: widget.inputFormatters,
          validator: widget.validator,
          serverError: widget.serverError,
          maxLines: widget.maxLines,
          maxLength: widget.maxLength,
          textCapitalization: widget.textCapitalization,
          autofillHints: widget.autofillHints,
          readOnly: widget.readOnly,
          textInputAction: widget.maxLines > 1
              ? TextInputAction.newline
              : TextInputAction.next,
          onChanged: widget.onChanged,
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'text_field.dart';

/// Multi-line text input: a [DmstTextField] preset that grows from
/// [minLines] to [maxLines] and shows a counter when [maxLength] is set.
class DmstTextArea extends StatelessWidget {
  /// Creates a text area.
  const DmstTextArea({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.minLines = 4,
    this.maxLines = 8,
    this.maxLength,
    this.readOnly = false,
    this.enabled = true,
    this.required = false,
    this.optional = false,
    this.validator,
    this.autovalidateMode,
    this.onChanged,
    this.onSaved,
    this.focusNode,
    this.autofocus = false,
  });

  /// Text controller.
  final TextEditingController? controller;

  /// Initial text when no [controller] is given.
  final String? initialValue;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Helper text under the field.
  final String? helperText;

  /// Error text under the field.
  final String? errorText;

  /// Lines shown when empty.
  final int minLines;

  /// Lines after which the field scrolls.
  final int maxLines;

  /// Maximum length; also shows the "n/max" counter.
  final int? maxLength;

  /// Read-only state.
  final bool readOnly;

  /// Enabled state.
  final bool enabled;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  /// Form validator.
  final FormFieldValidator<String>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  /// Change callback.
  final ValueChanged<String>? onChanged;

  /// Form save callback.
  final FormFieldSetter<String>? onSaved;

  /// Focus node.
  final FocusNode? focusNode;

  /// Autofocus.
  final bool autofocus;

  @override
  Widget build(BuildContext context) => DmstTextField(
        controller: controller,
        initialValue: initialValue,
        label: label,
        hint: hint,
        helperText: helperText,
        errorText: errorText,
        minLines: minLines,
        maxLines: maxLines,
        maxLength: maxLength,
        showCounter: maxLength != null,
        readOnly: readOnly,
        enabled: enabled,
        required: required,
        optional: optional,
        validator: validator,
        autovalidateMode: autovalidateMode,
        onChanged: onChanged,
        onSaved: onSaved,
        focusNode: focusNode,
        autofocus: autofocus,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        textCapitalization: TextCapitalization.sentences,
      );
}

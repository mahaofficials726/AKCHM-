import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'field_label.dart';

/// Text input with the label above the field.
///
/// Supports hint, helper and error text, a separate prefix box (e.g. "+91"),
/// leading icon, trailing action, password visibility toggle, character
/// counter, read-only and disabled states, and `Form` validation.
class DmstTextField extends StatefulWidget {
  /// Creates a text field.
  const DmstTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixBox,
    this.prefixIcon,
    this.suffix,
    this.password = false,
    this.maxLength,
    this.showCounter = false,
    this.readOnly = false,
    this.enabled = true,
    this.required = false,
    this.optional = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.validator,
    this.autovalidateMode,
    this.onChanged,
    this.onSubmitted,
    this.onSaved,
    this.onTap,
    this.focusNode,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.style,
  }) : assert(controller == null || initialValue == null);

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

  /// Error text under the field; also switches the border to danger.
  final String? errorText;

  /// Text of a separate 64 px box before the field (e.g. "+91").
  final String? prefixBox;

  /// Leading icon inside the field.
  final IconData? prefixIcon;

  /// Trailing widget inside the field (e.g. a [IconButton]).
  final Widget? suffix;

  /// Obscures text and adds a visibility toggle.
  final bool password;

  /// Maximum length.
  final int? maxLength;

  /// Shows the "n/max" counter (requires [maxLength]).
  final bool showCounter;

  /// Read-only (focusable, not editable).
  final bool readOnly;

  /// Enabled state.
  final bool enabled;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  /// Keyboard type.
  final TextInputType? keyboardType;

  /// Keyboard action.
  final TextInputAction? textInputAction;

  /// Capitalisation.
  final TextCapitalization textCapitalization;

  /// Input formatters.
  final List<TextInputFormatter>? inputFormatters;

  /// Autofill hints.
  final Iterable<String>? autofillHints;

  /// Form validator.
  final FormFieldValidator<String>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  /// Change callback.
  final ValueChanged<String>? onChanged;

  /// Submit callback.
  final ValueChanged<String>? onSubmitted;

  /// Form save callback.
  final FormFieldSetter<String>? onSaved;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Focus node.
  final FocusNode? focusNode;

  /// Autofocus.
  final bool autofocus;

  /// Maximum lines (1 for single-line).
  final int? maxLines;

  /// Minimum lines.
  final int? minLines;

  /// Text style override (e.g. tabular figures).
  final TextStyle? style;

  @override
  State<DmstTextField> createState() => _DmstTextFieldState();
}

class _DmstTextFieldState extends State<DmstTextField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool obscure = widget.password && _obscured;

    Widget? suffix = widget.suffix;
    if (widget.password) {
      suffix = IconButton(
        tooltip: _obscured ? 'Show password' : 'Hide password',
        onPressed: widget.enabled
            ? () => setState(() => _obscured = !_obscured)
            : null,
        icon: Icon(_obscured ? LucideIcons.eye : LucideIcons.eyeOff, size: 20),
        color: t.textSecondary,
      );
    }

    final Widget field = Semantics(
      label: widget.label,
      child: TextFormField(
        controller: widget.controller,
        initialValue: widget.initialValue,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        obscureText: obscure,
        enableSuggestions: !widget.password,
        autocorrect: !widget.password,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        inputFormatters: widget.inputFormatters,
        autofillHints: widget.autofillHints,
        validator: widget.validator,
        autovalidateMode: widget.autovalidateMode,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        onSaved: widget.onSaved,
        onTap: widget.onTap,
        maxLength: widget.maxLength,
        maxLines: widget.password ? 1 : widget.maxLines,
        minLines: widget.minLines,
        style: (widget.style ?? Theme.of(context).textTheme.bodyMedium!)
            .copyWith(
          color: widget.enabled ? t.textPrimary : t.textSecondary,
        ),
        decoration: InputDecoration(
          hintText: widget.hint,
          helperText: widget.helperText,
          errorText: widget.errorText,
          counterText: widget.showCounter ? null : '',
          fillColor: widget.readOnly && widget.enabled ? t.disabledFill : null,
          prefixIcon: widget.prefixIcon == null
              ? null
              : Icon(widget.prefixIcon, size: 20),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 48, minHeight: 48),
          suffixIcon: suffix == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: suffix,
                ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
      ),
    );

    final Widget body = widget.prefixBox == null
        ? field
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _PrefixBox(text: widget.prefixBox!, enabled: widget.enabled),
              const SizedBox(width: 8),
              Expanded(child: field),
            ],
          );

    return DmstLabeled(
      label: widget.label,
      required: widget.required,
      optional: widget.optional,
      enabled: widget.enabled,
      child: body,
    );
  }
}

class _PrefixBox extends StatelessWidget {
  const _PrefixBox({required this.text, required this.enabled});

  final String text;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Container(
      constraints: const BoxConstraints(minWidth: 64, minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: enabled ? t.surface : t.disabledFill,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: t.border),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: enabled ? t.textPrimary : t.textSecondary,
              fontWeight: FontWeight.w500,
              fontFeatures: DmstTypography.monoNum.fontFeatures,
            ),
      ),
    );
  }
}

/// Mobile-number field: a "+91" prefix box followed by a digits-only field.
class DmstPhoneField extends StatelessWidget {
  /// Creates a phone field.
  const DmstPhoneField({
    super.key,
    this.controller,
    this.initialValue,
    this.label = 'Mobile number',
    this.hint = 'Enter mobile number',
    this.countryCode = '+91',
    this.maxDigits = 10,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.readOnly = false,
    this.required = false,
    this.validator,
    this.autovalidateMode,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.focusNode,
    this.autofocus = false,
  });

  /// Text controller (holds the national number, digits only).
  final TextEditingController? controller;

  /// Initial digits when no [controller] is given.
  final String? initialValue;

  /// Label above the field.
  final String? label;

  /// Placeholder.
  final String? hint;

  /// Dial code shown in the prefix box.
  final String countryCode;

  /// Number of digits accepted.
  final int maxDigits;

  /// Helper text.
  final String? helperText;

  /// Error text.
  final String? errorText;

  /// Enabled state.
  final bool enabled;

  /// Read-only state.
  final bool readOnly;

  /// Shows a required marker.
  final bool required;

  /// Custom validator; replaces [defaultValidator].
  final FormFieldValidator<String>? validator;

  /// Auto-validate mode.
  final AutovalidateMode? autovalidateMode;

  /// Change callback (digits only).
  final ValueChanged<String>? onChanged;

  /// Submit callback.
  final ValueChanged<String>? onSubmitted;

  /// Keyboard action.
  final TextInputAction? textInputAction;

  /// Focus node.
  final FocusNode? focusNode;

  /// Autofocus.
  final bool autofocus;

  /// Validates that the value has exactly [maxDigits] digits.
  String? defaultValidator(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return required ? 'Enter your mobile number.' : null;
    if (v.length != maxDigits) return 'Enter a $maxDigits-digit mobile number.';
    return null;
  }

  @override
  Widget build(BuildContext context) => DmstTextField(
        controller: controller,
        initialValue: initialValue,
        label: label,
        hint: hint,
        helperText: helperText,
        errorText: errorText,
        prefixBox: countryCode,
        enabled: enabled,
        readOnly: readOnly,
        required: required,
        keyboardType: TextInputType.phone,
        textInputAction: textInputAction,
        autofillHints: const <String>[AutofillHints.telephoneNumberNational],
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(maxDigits),
        ],
        validator: validator ?? defaultValidator,
        autovalidateMode: autovalidateMode,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        focusNode: focusNode,
        autofocus: autofocus,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontFeatures: DmstTypography.monoNum.fontFeatures,
              letterSpacing: 0.3,
            ),
      );
}

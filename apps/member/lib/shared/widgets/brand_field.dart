import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../i18n.dart';

/// Text input in the brand style: white, rounded, thin maroon border.
class BrandTextField extends StatefulWidget {
  /// Creates the field.
  const BrandTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.icon,
    this.prefixText,
    this.password = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.inputFormatters,
    this.autofillHints,
    this.validator,
    this.onChanged,
    this.serverError,
    this.maxLines = 1,
    this.maxLength,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
    this.textCapitalization = TextCapitalization.none,
  });

  /// Error from the server for this field; shown until the value changes.
  final String? serverError;

  /// Lines of a multi-line field.
  final int maxLines;

  /// Maximum characters.
  final int? maxLength;

  /// Not editable by typing (e.g. a date opened with [onTap]).
  final bool readOnly;

  /// Called on tap (used with [readOnly]).
  final VoidCallback? onTap;

  /// Trailing widget (replaces the password eye).
  final Widget? suffixIcon;

  /// Automatic capitalisation.
  final TextCapitalization textCapitalization;

  /// Holds the text.
  final TextEditingController controller;

  /// Placeholder; also the accessible name when there is no [label].
  final String hint;

  /// Caption shown above the field.
  final String? label;

  /// Leading icon.
  final IconData? icon;

  /// Fixed leading text such as a dialling code; replaces [icon].
  final String? prefixText;

  /// Hides the text and adds a show/hide toggle.
  final bool password;

  /// Keyboard to show.
  final TextInputType? keyboardType;

  /// Keyboard action key.
  final TextInputAction textInputAction;

  /// Input restrictions.
  final List<TextInputFormatter>? inputFormatters;

  /// Autofill category.
  final Iterable<String>? autofillHints;

  /// Returns an error message, or null when the value is valid.
  final FormFieldValidator<String>? validator;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  @override
  State<BrandTextField> createState() => _BrandTextFieldState();
}

class _BrandTextFieldState extends State<BrandTextField> {
  bool _hidden = true;

  static OutlineInputBorder _border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  Widget? _prefix() {
    if (widget.prefixText != null) {
      return Padding(
        padding: const EdgeInsets.only(left: 14, right: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              widget.prefixText!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Brand.ink,
              ),
            ),
            Container(
              width: 1,
              height: 24,
              margin: const EdgeInsets.only(left: 10),
              color: Brand.fieldBorder,
            ),
          ],
        ),
      );
    }
    if (widget.icon != null) {
      return Icon(widget.icon, size: 22, color: Brand.maroon);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Widget field = TextFormField(
      controller: widget.controller,
      obscureText: widget.password && _hidden,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onChanged: widget.onChanged,
      forceErrorText: widget.serverError == null
          ? null
          : t(context, widget.serverError!),
      maxLines: widget.password ? 1 : widget.maxLines,
      minLines: widget.maxLines > 1 ? 2 : null,
      maxLength: widget.maxLength,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      textCapitalization: widget.textCapitalization,
      autocorrect: false,
      enableSuggestions: !widget.password,
      cursorColor: Brand.maroon,
      style: const TextStyle(fontSize: 16, color: Brand.ink),
      decoration: InputDecoration(
        hintText: t(context, widget.hint),
        hintStyle: const TextStyle(fontSize: 16, color: Brand.inkMuted),
        errorStyle: const TextStyle(fontSize: 13, color: Brand.error),
        errorMaxLines: 2,
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        prefixIcon: _prefix(),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 46,
          minHeight: 48,
        ),
        counterText: '',
        suffixIcon:
            widget.suffixIcon ??
            (widget.password
                ? IconButton(
                    onPressed: () => setState(() => _hidden = !_hidden),
                    tooltip: t(
                      context,
                      _hidden ? 'Show password' : 'Hide password',
                    ),
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 22,
                      color: Brand.ink,
                    ),
                  )
                : null),
        border: _border(Brand.fieldBorder),
        enabledBorder: _border(Brand.fieldBorder),
        focusedBorder: _border(Brand.maroon, 1.6),
        errorBorder: _border(Brand.error),
        focusedErrorBorder: _border(Brand.error, 1.6),
      ),
    );
    if (widget.label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[FieldLabel(widget.label!), field],
    );
  }
}

/// Caption above an input.
class FieldLabel extends StatelessWidget {
  /// Creates the caption.
  const FieldLabel(this.text, {super.key});

  /// Caption text.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t(context, text),
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: Brand.ink,
        ),
      ),
    );
  }
}

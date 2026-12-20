import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';

/// Six-box one-time-password input.
///
/// One invisible text field sits over the boxes, so typing, deleting, pasting
/// and SMS autofill all behave like an ordinary field.
class OtpField extends StatefulWidget {
  /// Creates the field.
  const OtpField({super.key, required this.controller, this.validator});

  /// Number of digits.
  static const int length = 6;

  /// Holds the digits typed so far.
  final TextEditingController controller;

  /// Returns an error message, or null when the value is valid.
  final FormFieldValidator<String>? validator;

  @override
  State<OtpField> createState() => _OtpFieldState();
}

class _OtpFieldState extends State<OtpField> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    _focus.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (FormFieldState<String> state) {
        final String text = widget.controller.text;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Stack(
              children: <Widget>[
                ExcludeSemantics(
                  child: Row(
                    children: <Widget>[
                      for (int i = 0; i < OtpField.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _Box(
                            digit: i < text.length ? text[i] : '',
                            active:
                                _focus.hasFocus &&
                                i ==
                                    text.length.clamp(0, OtpField.length - 1),
                            error: state.hasError,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned.fill(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    autofillHints: const <String>[AutofillHints.oneTimeCode],
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(OtpField.length),
                    ],
                    showCursor: false,
                    enableInteractiveSelection: false,
                    style: const TextStyle(color: Colors.transparent),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      counterText: '',
                      semanticCounterText: '',
                    ),
                    onChanged: (_) {
                      if (state.hasError) state.validate();
                    },
                  ),
                ),
              ],
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 14, top: 6),
                child: Text(
                  state.errorText!,
                  style: const TextStyle(fontSize: 13, color: Brand.error),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.digit, required this.active, required this.error});

  final String digit;
  final bool active;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final Color border = error
        ? Brand.error
        : active
        ? Brand.maroon
        : Brand.fieldBorder;
    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        border: Border.all(color: border, width: active ? 1.6 : 1),
      ),
      child: Text(
        digit.isEmpty ? '–' : digit,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: digit.isEmpty ? Brand.fieldBorder : Brand.ink,
        ),
      ),
    );
  }
}

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A run of text in a [DmstRichText]; a non-null [onTap] makes it a link.
@immutable
class DmstTextSpan {
  /// Creates a text run.
  const DmstTextSpan(this.text, {this.onTap, this.bold = false});

  /// Creates a tappable link run.
  const DmstTextSpan.link(this.text, {required VoidCallback this.onTap})
      : bold = true;

  /// The text.
  final String text;

  /// Makes the run an underlined, SemiBold link.
  final VoidCallback? onTap;

  /// Renders non-link text in SemiBold.
  final bool bold;
}

/// Rich text with inline tappable links, styled per the reference screen
/// (underlined, SemiBold, primary text colour).
class DmstRichText extends StatefulWidget {
  /// Creates rich text from [spans].
  const DmstRichText(
    this.spans, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.linkColor,
  });

  /// Text runs.
  final List<DmstTextSpan> spans;

  /// Base style; defaults to the theme body style.
  final TextStyle? style;

  /// Alignment.
  final TextAlign textAlign;

  /// Link colour override.
  final Color? linkColor;

  @override
  State<DmstRichText> createState() => _DmstRichTextState();
}

class _DmstRichTextState extends State<DmstRichText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final TapGestureRecognizer r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final DmstTokens t = context.dmst;
    final Color link = widget.linkColor ?? t.link;
    final TextStyle base =
        widget.style ?? Theme.of(context).textTheme.bodyMedium!;
    return Text.rich(
      TextSpan(
        style: base,
        children: <InlineSpan>[
          for (final DmstTextSpan s in widget.spans)
            if (s.onTap != null)
              TextSpan(
                text: s.text,
                style: TextStyle(
                  color: link,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: link,
                ),
                recognizer: () {
                  final TapGestureRecognizer r = TapGestureRecognizer()
                    ..onTap = s.onTap;
                  _recognizers.add(r);
                  return r;
                }(),
              )
            else
              TextSpan(
                text: s.text,
                style: s.bold
                    ? const TextStyle(fontWeight: FontWeight.w600)
                    : null,
              ),
        ],
      ),
      textAlign: widget.textAlign,
    );
  }
}

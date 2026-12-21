import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import 'motion.dart';

/// Filled primary button with an accent edge and a trailing chevron.
class BrandButton extends StatelessWidget {
  /// Creates the button.
  const BrandButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.showChevron = true,
  });

  /// Button text.
  final String label;

  /// Called on tap; ignored while [busy].
  final VoidCallback onPressed;

  /// Shows a spinner and ignores taps while work is in progress.
  final bool busy;

  /// Whether to show the trailing chevron.
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final String text = t(context, label);
    const BorderRadius radius = BorderRadius.all(Radius.circular(18));
    return Semantics(
      button: true,
      enabled: !busy,
      label: busy
          ? tf(context, '{label}, please wait', <String, Object?>{
              'label': text,
            })
          : text,
      excludeSemantics: true,
      child: PressScale(
        enabled: !busy,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Brand.primaryBright, Brand.primary],
            ),
            border: Border.all(color: Brand.accent, width: 1.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Brand.deep.withValues(alpha: 0.33),
                offset: Offset(0, 3),
                blurRadius: 6,
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: busy ? null : onPressed,
              child: SizedBox(
                height: 52,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (busy) ...<Widget>[
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (showChevron && !busy) ...const <Widget>[
                      SizedBox(width: 10),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 26,
                        color: Colors.white,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined primary button for the secondary action.
class BrandOutlineButton extends StatelessWidget {
  /// Creates the button.
  const BrandOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  /// Button text.
  final String label;

  /// Called on tap.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.primary,
          backgroundColor: Colors.white,
          side: BorderSide(color: Brand.primary, width: 1.5),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        child: Text(t(context, label)),
      ),
    );
  }
}

/// Underlined maroon text link.
class BrandLink extends StatelessWidget {
  /// Creates the link.
  const BrandLink({super.key, required this.label, required this.onPressed});

  /// Link text.
  final String label;

  /// Called on tap.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Brand.primary,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
        ),
      ),
      child: Text(t(context, label)),
    );
  }
}

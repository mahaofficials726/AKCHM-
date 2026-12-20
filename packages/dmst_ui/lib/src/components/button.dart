import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Visual style of a [DmstButton].
enum DmstButtonVariant {
  /// Navy fill (Electric Blue in dark mode).
  primary,

  /// Surface fill with a 1 px navy outline.
  secondary,

  /// Soft blue fill.
  tonal,

  /// No fill or outline.
  text,

  /// Danger fill, for destructive confirmation.
  danger,

  /// Danger outline.
  dangerOutline,
}

/// Height preset of a [DmstButton].
enum DmstButtonSize {
  /// 52 px.
  lg,

  /// 44 px.
  md,

  /// 36 px.
  sm,
}

/// The design-system button.
///
/// A null [onPressed] disables the button. While [loading] is true the label
/// is replaced by a spinner and taps are blocked.
class DmstButton extends StatelessWidget {
  /// Creates a button; defaults to the primary, large variant.
  const DmstButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = DmstButtonVariant.primary,
    this.size = DmstButtonSize.lg,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.fullWidth = false,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  });

  /// Outline button (e.g. "Continue with Google").
  const DmstButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = DmstButtonSize.lg,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.fullWidth = false,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  }) : variant = DmstButtonVariant.secondary;

  /// Soft blue button.
  const DmstButton.tonal({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = DmstButtonSize.lg,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.fullWidth = false,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  }) : variant = DmstButtonVariant.tonal;

  /// Text-only button.
  const DmstButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = DmstButtonSize.md,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.fullWidth = false,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  }) : variant = DmstButtonVariant.text;

  /// Destructive button.
  const DmstButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = DmstButtonSize.lg,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.fullWidth = false,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
  }) : variant = DmstButtonVariant.danger;

  /// Button text.
  final String label;

  /// Tap handler; null disables the button.
  final VoidCallback? onPressed;

  /// Visual style.
  final DmstButtonVariant variant;

  /// Height preset.
  final DmstButtonSize size;

  /// Optional leading icon.
  final IconData? icon;

  /// Optional trailing icon.
  final IconData? trailingIcon;

  /// Shows a spinner instead of the label and blocks taps.
  final bool loading;

  /// Stretches the button to the available width.
  final bool fullWidth;

  /// Optional tooltip.
  final String? tooltip;

  /// Optional focus node.
  final FocusNode? focusNode;

  /// Whether to focus on first build.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool enabled = onPressed != null;

    final (double height, double hPad, TextStyle textStyle, double iconSize) =
        switch (size) {
      DmstButtonSize.lg => (52.0, 20.0, DmstTypography.button, 20.0),
      DmstButtonSize.md => (44.0, 16.0, DmstTypography.buttonMedium, 18.0),
      DmstButtonSize.sm => (36.0, 12.0, DmstTypography.label, 16.0),
    };

    final Color outlineFg = t.isDark ? t.textPrimary : t.link;
    final (Color bg, Color fg, Color? side) = switch (variant) {
      DmstButtonVariant.primary => (t.primaryFill, t.onPrimaryFill, null),
      DmstButtonVariant.secondary => (
          t.surface,
          outlineFg,
          t.isDark ? t.textSecondary : t.navy,
        ),
      DmstButtonVariant.tonal => (
          t.accentSoft,
          t.isDark ? t.textPrimary : t.onSoft(t.royal),
          null,
        ),
      DmstButtonVariant.text => (Colors.transparent, outlineFg, null),
      DmstButtonVariant.danger => (
          t.danger,
          t.isDark ? const Color(0xFF101B3A) : Colors.white,
          null,
        ),
      DmstButtonVariant.dangerOutline => (t.surface, t.danger, t.danger),
    };
    final bool flat = variant == DmstButtonVariant.text;

    final ButtonStyle style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll<Size>(Size(height, height)),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: hPad),
      ),
      tapTargetSize: _touchPlatform
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      elevation: const WidgetStatePropertyAll<double>(0),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: DmstRadius.brMd),
      ),
      textStyle: WidgetStatePropertyAll<TextStyle>(textStyle),
      backgroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
        if (s.contains(WidgetState.disabled)) {
          return flat ? Colors.transparent : t.disabledFill;
        }
        return bg;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.disabled) ? t.disabledText : fg,
      ),
      iconColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.disabled) ? t.disabledText : fg,
      ),
      side: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
        if (side == null) return BorderSide.none;
        return BorderSide(
          color: s.contains(WidgetState.disabled) ? t.border : side,
        );
      }),
      overlayColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
        if (s.contains(WidgetState.pressed)) return fg.withValues(alpha: 0.16);
        if (s.contains(WidgetState.hovered)) return fg.withValues(alpha: 0.08);
        if (s.contains(WidgetState.focused)) return fg.withValues(alpha: 0.14);
        return null;
      }),
      animationDuration: DmstMotion.of(context, DmstMotion.fast),
    );

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: iconSize),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1),
        ),
        if (trailingIcon != null) ...<Widget>[
          const SizedBox(width: 8),
          Icon(trailingIcon, size: iconSize),
        ],
      ],
    );

    Widget button = TextButton(
      // A no-op keeps the enabled look while loading; taps do nothing.
      onPressed: !enabled ? null : (loading ? () {} : onPressed),
      style: style,
      focusNode: focusNode,
      autofocus: autofocus,
      child: loading
          ? Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: content,
                ),
                SizedBox.square(
                  dimension: iconSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: enabled ? fg : t.disabledText,
                  ),
                ),
              ],
            )
          : content,
    );

    button = Semantics(
      button: true,
      enabled: enabled && !loading,
      label: loading ? '$label, loading' : null,
      child: button,
    );
    if (fullWidth) button = SizedBox(width: double.infinity, child: button);
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    return button;
  }

  static bool get _touchPlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// Underlined, SemiBold text link ("Forgot Password?").
class DmstLink extends StatelessWidget {
  /// Creates a text link.
  const DmstLink(this.text, {super.key, required this.onTap, this.style});

  /// Link text.
  final String text;

  /// Tap handler; null renders the link disabled.
  final VoidCallback? onTap;

  /// Optional style override (colour and decoration are still applied).
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color color = onTap == null ? t.disabledText : t.link;
    return Semantics(
      link: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: DmstRadius.brXs,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Text(
            text,
            style: (style ?? DmstTypography.label.copyWith(fontSize: 14))
                .copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Square icon-only button with a mandatory tooltip (accessibility label).
class DmstIconButton extends StatelessWidget {
  /// Creates an icon button.
  const DmstIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 40,
    this.iconSize = 20,
    this.color,
    this.bordered = false,
  });

  /// Icon to show.
  final IconData icon;

  /// Tooltip and semantic label.
  final String tooltip;

  /// Tap handler; null disables the button.
  final VoidCallback? onPressed;

  /// Outer square size.
  final double size;

  /// Icon size.
  final double iconSize;

  /// Icon colour override.
  final Color? color;

  /// Draws a 1 px border around the button.
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: iconSize),
      color: color,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      padding: EdgeInsets.zero,
      style: bordered
          ? IconButton.styleFrom(
              side: BorderSide(color: t.border),
              backgroundColor: t.surface,
              shape: const RoundedRectangleBorder(
                borderRadius: DmstRadius.brSm,
              ),
            )
          : null,
    );
  }
}

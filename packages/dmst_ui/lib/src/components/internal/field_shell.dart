import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/tokens.dart';
import '../../tokens/spacing.dart';

/// Tappable, focusable field body that looks like a text input. Shared by
/// the dropdown, search select and date field.
class DmstFieldShell extends StatefulWidget {
  /// Creates a field shell.
  const DmstFieldShell({
    super.key,
    required this.text,
    required this.onTap,
    this.hint,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.dense = false,
    this.active = false,
    this.prefixIcon,
    this.trailingIcon = LucideIcons.chevronDown,
    this.onClear,
    this.clearTooltip = 'Clear',
    this.semanticLabel,
    this.textStyle,
  });

  /// Current value text; null shows the [hint].
  final String? text;

  /// Opens the picker.
  final VoidCallback onTap;

  /// Placeholder.
  final String? hint;

  /// Helper text under the field.
  final String? helperText;

  /// Error text under the field.
  final String? errorText;

  /// Enabled state.
  final bool enabled;

  /// 44 px height for filter bars instead of 52.
  final bool dense;

  /// Draws the focused border while the picker is open.
  final bool active;

  /// Leading icon.
  final IconData? prefixIcon;

  /// Trailing icon.
  final IconData trailingIcon;

  /// Shows a clear button when non-null and a value is present.
  final VoidCallback? onClear;

  /// Tooltip of the clear button.
  final String clearTooltip;

  /// Semantic label (the field label).
  final String? semanticLabel;

  /// Value text style override.
  final TextStyle? textStyle;

  @override
  State<DmstFieldShell> createState() => _DmstFieldShellState();
}

class _DmstFieldShellState extends State<DmstFieldShell> {
  final FocusNode _node = FocusNode(debugLabel: 'DmstFieldShell');

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _node
      ..removeListener(_onFocus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool hasValue = widget.text != null;
    final bool showClear =
        widget.onClear != null && hasValue && widget.enabled;
    final double box = widget.dense ? 40 : 48;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      value: widget.text,
      child: InkWell(
        focusNode: _node,
        canRequestFocus: widget.enabled,
        onTap: widget.enabled ? widget.onTap : null,
        borderRadius: DmstRadius.brMd,
        overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        child: InputDecorator(
          isFocused: _node.hasFocus || widget.active,
          isEmpty: !hasValue,
          decoration: InputDecoration(
            enabled: widget.enabled,
            hintText: widget.hint,
            helperText: widget.helperText,
            errorText: widget.errorText,
            constraints:
                widget.dense ? const BoxConstraints(minHeight: 44) : null,
            contentPadding: widget.dense
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 11)
                : null,
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon, size: 20),
            prefixIconConstraints:
                BoxConstraints(minWidth: box, minHeight: box),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showClear)
                  IconButton(
                    tooltip: widget.clearTooltip,
                    onPressed: widget.onClear,
                    icon: const Icon(LucideIcons.x, size: 16),
                    color: t.textSecondary,
                    constraints:
                        const BoxConstraints.tightFor(width: 32, height: 32),
                    padding: EdgeInsets.zero,
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 14),
                  child: Icon(
                    widget.trailingIcon,
                    size: 18,
                    color: widget.enabled ? t.textSecondary : t.disabledText,
                  ),
                ),
              ],
            ),
            suffixIconConstraints: BoxConstraints(minHeight: box),
          ),
          child: hasValue
              ? Text(
                  widget.text!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (widget.textStyle ??
                          Theme.of(context).textTheme.bodyMedium!)
                      .copyWith(
                    color: widget.enabled ? t.textPrimary : t.textSecondary,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

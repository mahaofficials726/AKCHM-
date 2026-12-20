import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'field_label.dart';
import 'internal/platform.dart';
import 'option.dart';

/// Segmented control for two to five mutually exclusive choices.
///
/// Controlled: pass [value] and update it in [onChanged]. A null
/// [onChanged] disables the control.
class DmstSegmented<T> extends StatelessWidget {
  /// Creates a segmented control.
  const DmstSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.label,
    this.expanded = false,
  });

  /// Choices.
  final List<DmstOption<T>> segments;

  /// Selected value.
  final T? value;

  /// Change callback; null disables the control.
  final ValueChanged<T>? onChanged;

  /// Label above the control.
  final String? label;

  /// Stretches the segments to share the available width equally.
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool enabled = onChanged != null;
    final double height = dmstTouchPlatform ? 48 : 40;

    Widget segment(DmstOption<T> o) {
      final bool selected = o.value == value;
      final bool on = enabled && o.enabled;
      final Color fg = !on
          ? t.disabledText
          : (selected ? t.textPrimary : t.textSecondary);
      final Widget child = Semantics(
        button: true,
        selected: selected,
        enabled: on,
        child: Material(
          color: selected ? t.surface : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: DmstRadius.brSm,
            side: selected ? BorderSide(color: t.border) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: on ? () => onChanged!(o.value) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: DmstSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (o.icon != null) ...<Widget>[
                    Icon(o.icon, size: 16, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      o.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DmstTypography.label.copyWith(
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return expanded ? Expanded(child: child) : child;
    }

    final Widget control = Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.disabledFill,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: t.border),
      ),
      // Natural-width segments scroll sideways when they do not fit.
      child: expanded
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: segments.map(segment).toList(),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: segments.map(segment).toList(),
              ),
            ),
    );
    return DmstLabeled(
      label: label,
      enabled: enabled,
      child: Semantics(
        container: true,
        label: label,
        // Hug the segments instead of stretching in a full-width parent.
        child: expanded
            ? control
            : Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1,
                heightFactor: 1,
                child: control,
              ),
      ),
    );
  }
}

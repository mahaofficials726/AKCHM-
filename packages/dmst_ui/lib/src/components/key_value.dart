import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'form_section.dart';
import 'internal/platform.dart';
import 'toast.dart';
import 'tone.dart';

/// Label-value pair for detail pages.
///
/// Stacked by default (label above value); [inline] puts the label in a
/// fixed-width column to the left. A missing value renders an en dash.
class DmstKeyValue extends StatelessWidget {
  /// Creates a label-value pair.
  const DmstKeyValue({
    super.key,
    required this.label,
    this.value,
    this.child,
    this.copyable = false,
    this.inline = false,
    this.labelWidth = 180,
  }) : assert(value == null || child == null);

  /// Field name.
  final String label;

  /// Text value; null or empty renders an en dash.
  final String? value;

  /// Widget value (e.g. a `DmstStatusChip` or `DmstIdBadge`); use instead
  /// of [value].
  final Widget? child;

  /// Adds a copy button after a text [value].
  final bool copyable;

  /// Label on the left instead of above.
  final bool inline;

  /// Label column width when [inline].
  final double labelWidth;

  /// Builds the pair with an explicit layout; used by
  /// [DmstDescriptionList].
  Widget buildWith(BuildContext context, {required bool inline}) {
    final DmstTokens t = context.dmst;
    final bool empty = value == null || value!.trim().isEmpty;
    final Widget labelText = Text(
      label,
      style: DmstTypography.caption.copyWith(
        color: t.textSecondary,
        fontSize: inline ? 13 : 12,
        height: inline ? 21 / 13 : 16 / 12,
      ),
    );
    Widget content = child ??
        Text(
          empty ? '–' : value!,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: empty ? t.textSecondary : t.textPrimary,
              ),
        );
    if (child == null && copyable && !empty) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(child: content),
          const SizedBox(width: DmstSpacing.xxs),
          IconButton(
            icon: const Icon(LucideIcons.copy, size: 14),
            tooltip: 'Copy ${label.toLowerCase()}',
            color: t.textSecondary,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(
              width: dmstTouchPlatform ? 48 : 24,
              height: dmstTouchPlatform ? 48 : 24,
            ),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value!));
              if (!context.mounted) return;
              showDmstToast(context, '$label copied', kind: DmstTone.success);
            },
          ),
        ],
      );
    }
    final Widget pair = inline
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(width: labelWidth, child: labelText),
              const SizedBox(width: DmstSpacing.sm),
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: content),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              labelText,
              const SizedBox(height: DmstSpacing.xxs),
              content,
            ],
          );
    return MergeSemantics(child: pair);
  }

  @override
  Widget build(BuildContext context) => buildWith(context, inline: inline);
}

/// List of [DmstKeyValue] pairs for detail pages.
///
/// By default a responsive grid of stacked pairs (up to [columns]); with
/// [inline] a single column of label-left rows.
class DmstDescriptionList extends StatelessWidget {
  /// Creates a description list.
  const DmstDescriptionList({
    super.key,
    required this.items,
    this.columns = 2,
    this.inline = false,
  });

  /// The pairs.
  final List<DmstKeyValue> items;

  /// Maximum number of grid columns (ignored when [inline]).
  final int columns;

  /// Label-left rows in one column.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    return DmstFormGrid(
      columns: inline ? 1 : columns,
      runSpacing: inline ? DmstSpacing.sm : DmstSpacing.md,
      spacing: DmstSpacing.xl,
      children: <Widget>[
        for (final DmstKeyValue item in items)
          Builder(
            builder: (BuildContext context) =>
                item.buildWith(context, inline: inline),
          ),
      ],
    );
  }
}

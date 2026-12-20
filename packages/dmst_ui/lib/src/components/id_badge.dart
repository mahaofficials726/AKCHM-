import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'toast.dart';
import 'tone.dart';

/// Member ID / Family ID badge with a copy action.
///
/// The ID renders in tabular figures with 0.3 tracking. Tapping the badge
/// copies the ID to the clipboard and shows a toast.
class DmstIdBadge extends StatelessWidget {
  /// Creates an ID badge.
  const DmstIdBadge({
    super.key,
    required this.id,
    this.label,
    this.copyable = true,
    this.onCopied,
  });

  /// The ID to show and copy.
  final String id;

  /// Kind of ID ("Member ID"); shown before the ID and used in the tooltip
  /// and toast.
  final String? label;

  /// Whether tapping copies the ID.
  final bool copyable;

  /// Called after the ID was copied.
  final VoidCallback? onCopied;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: id));
    if (!context.mounted) return;
    showDmstToast(context, '${label ?? 'ID'} copied', kind: DmstTone.success);
    onCopied?.call();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (label != null) ...<Widget>[
            Flexible(
              child: Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            flex: 3,
            child: Text(
              id,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DmstTypography.id
                  .copyWith(fontSize: 13, height: 18 / 13, color: t.textPrimary),
            ),
          ),
          if (copyable) ...<Widget>[
            const SizedBox(width: 6),
            Icon(LucideIcons.copy, size: 14, color: t.textSecondary),
          ],
        ],
      ),
    );
    final ShapeBorder shape = RoundedRectangleBorder(
      borderRadius: DmstRadius.brXs,
      side: BorderSide(color: t.border),
    );
    if (!copyable) {
      return Material(color: t.disabledFill, shape: shape, child: content);
    }
    return Tooltip(
      message: 'Copy ${label ?? 'ID'}',
      child: Material(
        color: t.disabledFill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: () => _copy(context), child: content),
      ),
    );
  }
}

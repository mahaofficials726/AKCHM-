import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';
import 'internal/platform.dart';

/// Pagination footer: range ("21–40 of 134"), rows-per-page menu, "Page 2
/// of 7" and previous/next buttons.
///
/// Server-driven and controlled: [page] is 1-based, the widget never slices
/// data. Callbacks left null hide or disable their control.
class DmstPagination extends StatelessWidget {
  /// Creates a pagination footer.
  const DmstPagination({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.onPageChanged,
    this.onPageSizeChanged,
    this.pageSizeOptions = const <int>[10, 20, 50, 100],
    this.leading,
  });

  /// Current page, 1-based.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// Total number of rows on the server.
  final int total;

  /// Called with the new 1-based page; null disables previous/next.
  final ValueChanged<int>? onPageChanged;

  /// Called with the new page size; null hides the rows-per-page menu.
  final ValueChanged<int>? onPageSizeChanged;

  /// Choices of the rows-per-page menu.
  final List<int> pageSizeOptions;

  /// Widget shown before the range text (e.g. a selection count).
  final Widget? leading;

  /// Number of pages for [total] rows at [pageSize] (at least 1).
  static int pageCount(int total, int pageSize) =>
      total <= 0 || pageSize <= 0 ? 1 : ((total - 1) ~/ pageSize) + 1;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final int pages = pageCount(total, pageSize);
    final int from = total == 0 ? 0 : (page - 1) * pageSize + 1;
    final int to = (page * pageSize).clamp(0, total);
    final TextStyle text = DmstTypography.caption.copyWith(
      color: t.textSecondary,
      fontSize: 13,
      height: 18 / 13,
      fontFeatures: DmstTypography.monoNum.fontFeatures,
    );
    final double btn = dmstTouchPlatform ? 48 : 36;
    final bool canPrev = onPageChanged != null && page > 1;
    final bool canNext = onPageChanged != null && page < pages;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool roomy = !c.maxWidth.isFinite || c.maxWidth >= 520;
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: DmstSpacing.md,
          runSpacing: DmstSpacing.xs,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (leading != null) ...<Widget>[
                  leading!,
                  const SizedBox(width: DmstSpacing.md),
                ],
                Text(
                  total == 0 ? 'No records' : '$from–$to of $total',
                  style: text,
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DmstSpacing.md,
              runSpacing: DmstSpacing.xs,
              children: <Widget>[
                if (onPageSizeChanged != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (roomy) ...<Widget>[
                        Text('Rows per page', style: text),
                        const SizedBox(width: DmstSpacing.xs),
                      ],
                      PopupMenuButton<int>(
                        tooltip: 'Rows per page',
                        initialValue: pageSize,
                        onSelected: onPageSizeChanged,
                        position: PopupMenuPosition.under,
                        itemBuilder: (BuildContext context) =>
                            <PopupMenuEntry<int>>[
                              for (final int n in pageSizeOptions)
                                PopupMenuItem<int>(
                                  value: n,
                                  height: 40,
                                  child: Text('$n'),
                                ),
                            ],
                        child: Container(
                          height: btn,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            borderRadius: DmstRadius.brSm,
                            border: Border.all(color: t.border),
                            color: t.surface,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '$pageSize',
                                style: text.copyWith(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                LucideIcons.chevronDown,
                                size: 14,
                                color: t.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Page $page of $pages',
                        style: text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: DmstSpacing.xs),
                    DmstIconButton(
                      icon: LucideIcons.chevronLeft,
                      tooltip: 'Previous page',
                      size: btn,
                      iconSize: 18,
                      bordered: true,
                      onPressed: canPrev
                          ? () => onPageChanged!(page - 1)
                          : null,
                    ),
                    const SizedBox(width: 6),
                    DmstIconButton(
                      icon: LucideIcons.chevronRight,
                      tooltip: 'Next page',
                      size: btn,
                      iconSize: 18,
                      bordered: true,
                      onPressed: canNext
                          ? () => onPageChanged!(page + 1)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

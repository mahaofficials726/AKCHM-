import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'badge.dart';
import 'internal/platform.dart';
import 'tone.dart';

/// One tab of a [DmstTabs] bar.
@immutable
class DmstTab {
  /// Creates a tab.
  const DmstTab(this.label, {this.icon, this.count});

  /// Tab text.
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Optional count shown as a soft pill after the label.
  final int? count;
}

/// Underline tab bar. Controlled: pass the selected [index] and update it
/// in [onChanged]; show the matching content yourself. Scrolls
/// horizontally when the tabs do not fit.
class DmstTabs extends StatelessWidget {
  /// Creates a tab bar.
  const DmstTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  /// The tabs.
  final List<DmstTab> tabs;

  /// Selected tab index.
  final int index;

  /// Called with the tapped tab index.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color active = t.isDark ? t.textPrimary : t.navy;

    Widget tab(int i) {
      final DmstTab tab = tabs[i];
      final bool selected = i == index;
      final Color fg = selected ? active : t.textSecondary;
      return Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => onChanged(i),
          child: Container(
            height: dmstTouchPlatform ? 48 : 44,
            padding: const EdgeInsets.symmetric(horizontal: DmstSpacing.md),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? t.royal : Colors.transparent,
                  width: 2.5,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (tab.icon != null) ...<Widget>[
                  Icon(tab.icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(
                  tab.label,
                  style: DmstTypography.label.copyWith(
                    fontSize: 14,
                    color: fg,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (tab.count != null) ...<Widget>[
                  const SizedBox(width: 6),
                  DmstBadge(
                    tab.count!,
                    tone: selected ? DmstTone.info : DmstTone.neutral,
                    soft: true,
                    showZero: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[for (int i = 0; i < tabs.length; i++) tab(i)],
          ),
        ),
      ),
    );
  }
}

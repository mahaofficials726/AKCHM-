import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';

/// One breadcrumb of a [DmstPageHeader].
@immutable
class DmstBreadcrumb {
  /// Creates a breadcrumb; a null [onTap] renders plain text (the current
  /// page).
  const DmstBreadcrumb(this.label, {this.onTap});

  /// Crumb text.
  final String label;

  /// Navigates to the crumb.
  final VoidCallback? onTap;
}

/// Admin page header: breadcrumbs, title, subtitle and trailing actions.
///
/// Actions sit to the right of the title on wide layouts and wrap under it
/// when there is no room. Keep one primary button per page.
class DmstPageHeader extends StatelessWidget {
  /// Creates a page header.
  const DmstPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.breadcrumbs = const <DmstBreadcrumb>[],
    this.actions = const <Widget>[],
    this.titleTrailing,
    this.onBack,
  });

  /// Page title.
  final String title;

  /// Supporting text under the title.
  final String? subtitle;

  /// Breadcrumb trail above the title; the last crumb is the current page.
  final List<DmstBreadcrumb> breadcrumbs;

  /// Action buttons.
  final List<Widget> actions;

  /// Widget shown right after the title (e.g. a `DmstStatusChip`).
  final Widget? titleTrailing;

  /// Shows a back button before the title.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (onBack != null) ...<Widget>[
          DmstIconButton(
            icon: LucideIcons.arrowLeft,
            tooltip: 'Back',
            size: 36,
            bordered: true,
            onPressed: onBack,
          ),
          const SizedBox(width: DmstSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: DmstSpacing.sm,
                runSpacing: DmstSpacing.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style:
                          DmstTypography.title1.copyWith(color: t.textPrimary),
                    ),
                  ),
                  ?titleTrailing,
                ],
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: t.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (breadcrumbs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: DmstSpacing.xs),
            child: Semantics(
              container: true,
              label: 'Breadcrumbs',
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < breadcrumbs.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Icon(
                          LucideIcons.chevronRight,
                          size: 14,
                          color: t.textSecondary,
                        ),
                      ),
                    _Crumb(
                      crumb: breadcrumbs[i],
                      current: i == breadcrumbs.length - 1,
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (actions.isEmpty)
          titleBlock
        else
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final Widget actionRow = Wrap(
                spacing: DmstSpacing.xs,
                runSpacing: DmstSpacing.xs,
                children: actions,
              );
              if (c.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    titleBlock,
                    const SizedBox(height: DmstSpacing.sm),
                    actionRow,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: titleBlock),
                  const SizedBox(width: DmstSpacing.md),
                  Flexible(child: actionRow),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _Crumb extends StatelessWidget {
  const _Crumb({required this.crumb, required this.current});

  final DmstBreadcrumb crumb;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget text = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Text(
        crumb.label,
        style: DmstTypography.caption.copyWith(
          fontSize: 13,
          height: 18 / 13,
          color: current ? t.textPrimary : t.textSecondary,
          fontWeight: current ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
    if (crumb.onTap == null) return text;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: crumb.onTap,
        borderRadius: DmstRadius.brXs,
        child: text,
      ),
    );
  }
}

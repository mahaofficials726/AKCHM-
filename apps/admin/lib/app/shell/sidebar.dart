import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/alerts.dart';
import '../../shared/auth/auth_controller.dart';
import '../../shared/branding.dart';
import '../../shared/preferences.dart';
import '../navigation.dart';
import 'breadcrumbs.dart';

/// The navy sidebar. Shows the entries of `navigation.dart` that the
/// administrator's permissions allow.
class AdminSidebar extends ConsumerWidget {
  /// Creates the sidebar.
  const AdminSidebar({
    super.key,
    required this.location,
    required this.collapsed,
    this.inDrawer = false,
  });

  /// Current path.
  final String location;

  /// Icon rail (76 px) instead of the full sidebar (264 px).
  final bool collapsed;

  /// True inside the drawer on narrow screens (no collapse button).
  final bool inDrawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final AdminUser? admin = ref.watch(currentAdminProvider);
    final List<NavSection> sections = admin == null
        ? const <NavSection>[]
        : visibleNavFor(admin);
    final AdminAlerts alerts =
        ref.watch(alertsProvider).valueOrNull ?? const AdminAlerts();
    final String? active = activeNavPathFor(location);
    final String appName =
        ref.watch(brandingProvider).valueOrNull?.appName ?? 'DMST';

    return Material(
      color: t.sidebar,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 64,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 20 : 16),
                child: Row(
                  children: <Widget>[
                    const BrandLogoTile(size: 36, onSidebar: true),
                    if (!collapsed) ...<Widget>[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              appName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DmstTypography.title2.copyWith(
                                color: t.sidebarText,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Admin portal',
                              style: DmstTypography.caption.copyWith(
                                color: t.sidebarTextMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                container: true,
                label: 'Main navigation',
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: collapsed ? 16 : 12,
                    vertical: 8,
                  ),
                  children: <Widget>[
                    for (int s = 0; s < sections.length; s++) ...<Widget>[
                      if (s > 0)
                        if (collapsed || sections[s].label == null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Divider(
                              color: t.sidebarText.withValues(alpha: 0.10),
                              height: 1,
                            ),
                          )
                        else
                          const SizedBox(height: 16),
                      if (!collapsed && sections[s].label != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          child: Text(
                            sections[s].label!.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DmstTypography.overline.copyWith(
                              color: t.sidebarTextMuted,
                            ),
                          ),
                        ),
                      for (final NavItem item in sections[s].items)
                        _NavTile(
                          item: item,
                          selected: item.path == active,
                          collapsed: collapsed,
                          badge: item.badge == null
                              ? 0
                              : alerts.badge(item.badge!),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            if (!inDrawer)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: collapsed ? 16 : 12,
                  vertical: 12,
                ),
                child: _SidebarButton(
                  icon: collapsed
                      ? LucideIcons.panelLeftOpen
                      : LucideIcons.panelLeftClose,
                  label: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                  collapsed: collapsed,
                  onTap: ref.read(sidebarCollapsedProvider.notifier).toggle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.badge,
  });

  final NavItem item;
  final bool selected;
  final bool collapsed;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color fg = selected ? t.sidebarText : t.sidebarTextMuted;
    final String badgeText = badge > 99 ? '99+' : '$badge';

    final Widget icon = Icon(item.icon, size: 20, color: fg);
    final Widget content = collapsed
        ? Center(
            child: badge > 0
                ? Badge(
                    label: Text(badgeText),
                    backgroundColor: t.cyan,
                    textColor: DmstColors.navy,
                    child: icon,
                  )
                : icon,
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                icon,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DmstTypography.label.copyWith(
                      fontSize: 14,
                      color: fg,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: t.sidebarText.withValues(alpha: 0.14),
                      borderRadius: DmstRadius.brPill,
                    ),
                    child: Text(
                      badgeText,
                      style: DmstTypography.caption.copyWith(
                        color: t.sidebarText,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );

    final Widget tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: badge > 0 ? '${item.label}, $badge waiting' : item.label,
        excludeSemantics: true,
        child: Material(
          color: selected ? t.sidebarActive : Colors.transparent,
          borderRadius: DmstRadius.brSm,
          child: InkWell(
            borderRadius: DmstRadius.brSm,
            hoverColor: t.sidebarText.withValues(alpha: 0.06),
            focusColor: t.sidebarText.withValues(alpha: 0.16),
            onTap: () => context.go(item.path),
            child: SizedBox(height: 40, child: content),
          ),
        ),
      ),
    );
    return collapsed ? Tooltip(message: item.label, child: tile) : tile;
  }
}

class _SidebarButton extends StatelessWidget {
  const _SidebarButton({
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget button = Material(
      color: Colors.transparent,
      borderRadius: DmstRadius.brSm,
      child: InkWell(
        borderRadius: DmstRadius.brSm,
        hoverColor: t.sidebarText.withValues(alpha: 0.06),
        focusColor: t.sidebarText.withValues(alpha: 0.16),
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: collapsed
              ? Center(child: Icon(icon, size: 20, color: t.sidebarTextMuted))
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: <Widget>[
                      Icon(icon, size: 20, color: t.sidebarTextMuted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DmstTypography.label.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: t.sidebarTextMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: collapsed ? Tooltip(message: label, child: button) : button,
    );
  }
}

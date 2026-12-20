import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/change_password_dialog.dart';
import '../../shared/alerts.dart';
import '../../shared/auth/auth_controller.dart';
import '../../shared/auth/permissions.dart';
import '../../shared/preferences.dart';
import '../../shared/widgets/list_toolbar.dart';
import '../router.dart';

/// The 64 px top bar: menu button (narrow screens), global search, theme
/// toggle, the pending-work bell and the profile menu.
class AdminTopBar extends ConsumerWidget {
  /// Creates the bar. [onMenu] opens the drawer; null hides the button.
  const AdminTopBar({super.key, this.onMenu, this.searchQuery = ''});

  /// Text to show in the search box.
  final String searchQuery;

  /// Opens the navigation drawer.
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final bool dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final bool canSearch = can(ref, Perms.registrationsView);
    final String currentQuery = searchQuery;

    return Container(
      height: 64,
      padding: EdgeInsets.only(
        left: onMenu == null ? DmstSpacing.adminContent : 8,
        right: 12,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          if (onMenu != null) ...<Widget>[
            IconButton(
              tooltip: 'Open navigation',
              icon: const Icon(LucideIcons.menu, size: 22),
              onPressed: onMenu,
            ),
            const SizedBox(width: 4),
          ],
          if (canSearch)
            Flexible(
              child: AdminSearchBox(
                key: ValueKey<String>('global-search-$currentQuery'),
                hint: 'Search members, families or registration numbers',
                initialValue: currentQuery,
                width: 440,
                onSubmitted: (String q) {
                  final String text = q.trim();
                  if (text.isEmpty) return;
                  context.go(
                    Uri(
                      path: '/search',
                      queryParameters: <String, String>{'q': text},
                    ).toString(),
                  );
                },
              ),
            ),
          const Spacer(),
          IconButton(
            tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
            icon: Icon(dark ? LucideIcons.sun : LucideIcons.moon, size: 20),
            onPressed: ref.read(themeModeProvider.notifier).toggle,
          ),
          const SizedBox(width: 4),
          const _AlertsBell(),
          const SizedBox(width: 8),
          const _ProfileMenu(),
        ],
      ),
    );
  }
}

class _AlertLine {
  const _AlertLine(
    this.count,
    this.one,
    this.many,
    this.path,
    this.permission, {
    this.actionable = true,
  });

  final int count;
  final String one;
  final String many;
  final String path;
  final String permission;

  /// Counts towards the bell badge (work waiting on officers, not members).
  final bool actionable;

  String get text =>
      count == 1 ? '1 $one' : '${DmstFormat.number(count)} $many';
}

class _AlertsBell extends ConsumerWidget {
  const _AlertsBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final AdminUser? admin = ref.watch(currentAdminProvider);
    final AsyncValue<AdminAlerts> value = ref.watch(alertsProvider);
    final AdminAlerts a = value.valueOrNull ?? const AdminAlerts();

    final List<_AlertLine> lines =
        <_AlertLine>[
              _AlertLine(
                a.review,
                'registration ready for review',
                'registrations ready for review',
                '/approvals?queue=pending',
                Perms.approvalsView,
              ),
              _AlertLine(
                a.verified,
                'verified registration awaiting approval',
                'verified registrations awaiting approval',
                '/approvals?queue=verified',
                Perms.approvalsView,
              ),
              _AlertLine(
                a.contact,
                'registration waiting for contact verification',
                'registrations waiting for contact verification',
                '/approvals?queue=contact',
                Perms.approvalsView,
                actionable: false,
              ),
              _AlertLine(
                a.correction,
                'registration sent back for correction',
                'registrations sent back for correction',
                '/approvals?queue=correction',
                Perms.approvalsView,
                actionable: false,
              ),
              _AlertLine(
                a.onboardingPending,
                'member to onboard',
                'members to onboard',
                '/onboardings',
                Perms.onboardingView,
              ),
              _AlertLine(
                a.openTickets,
                'open support request',
                'open support requests',
                '/notifications/support',
                Perms.notificationsView,
              ),
            ]
            .where(
              (_AlertLine l) =>
                  l.count > 0 && (admin?.can(l.permission) ?? false),
            )
            .toList();

    final int total = lines
        .where((_AlertLine l) => l.actionable)
        .fold<int>(0, (int sum, _AlertLine l) => sum + l.count);
    final bool failed = value.hasError && !value.hasValue;

    return MenuAnchor(
      alignmentOffset: const Offset(-220, 8),
      menuChildren: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Text(
            'Waiting for action',
            style: DmstTypography.title3.copyWith(color: t.textPrimary),
          ),
        ),
        const Divider(),
        if (failed)
          _MenuNote(
            text: 'Could not load pending work.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(alertsProvider),
          )
        else if (lines.isEmpty)
          const _MenuNote(text: 'Nothing is waiting right now.')
        else
          for (final _AlertLine l in lines)
            MenuItemButton(
              onPressed: () => context.go(l.path),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
                child: Text(
                  l.text,
                  style: DmstTypography.body.copyWith(color: t.textPrimary),
                ),
              ),
            ),
      ],
      builder: (BuildContext context, MenuController menu, Widget? child) =>
          IconButton(
            tooltip: total == 0
                ? 'Pending work'
                : 'Pending work, $total waiting',
            onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            icon: Badge(
              isLabelVisible: total > 0,
              label: Text(total > 99 ? '99+' : '$total'),
              child: const Icon(LucideIcons.bell, size: 20),
            ),
          ),
    );
  }
}

class _MenuNote extends StatelessWidget {
  const _MenuNote({required this.text, this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              text,
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: 8),
              DmstButton.text(
                label: actionLabel!,
                size: DmstButtonSize.sm,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileMenu extends ConsumerWidget {
  const _ProfileMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final AdminUser? admin = ref.watch(currentAdminProvider);
    if (admin == null) return const SizedBox.shrink();
    final bool showName = context.screenWidth >= 720;

    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      menuChildren: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  admin.name,
                  style: DmstTypography.title3.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  admin.email,
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  admin.role ?? 'No role assigned',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(),
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.keyRound, size: 18),
          onPressed: () => showChangePasswordDialog(context),
          child: const Text('Change password'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(LucideIcons.logOut, size: 18),
          onPressed: () async {
            final GoRouter router = GoRouter.of(context);
            await ref.read(authControllerProvider.notifier).signOut();
            // Drop the "return to" location: this was a deliberate sign-out.
            router.go(loginPath);
          },
          child: const Text('Sign out'),
        ),
      ],
      builder: (BuildContext context, MenuController menu, Widget? child) =>
          Semantics(
            button: true,
            label: 'Account menu for ${admin.name}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: DmstRadius.brMd,
              onTap: () => menu.isOpen ? menu.close() : menu.open(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        admin.initials,
                        style: DmstTypography.label.copyWith(
                          color: t.isDark ? t.textPrimary : t.navy,
                        ),
                      ),
                    ),
                    if (showName) ...<Widget>[
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              admin.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DmstTypography.label.copyWith(
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              admin.role ?? 'No role assigned',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DmstTypography.caption.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: t.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

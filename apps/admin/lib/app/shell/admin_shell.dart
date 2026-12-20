import 'dart:async';

import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/alerts.dart';
import '../../shared/preferences.dart';
import 'breadcrumbs.dart';
import 'sidebar.dart';
import 'top_bar.dart';

/// The frame around every signed-in screen: navy sidebar (264 px, or a
/// 76 px icon rail; a drawer below 1024 px), the 64 px top bar, breadcrumbs
/// and the content area.
class AdminShell extends ConsumerStatefulWidget {
  /// Creates the shell around [child] for the current [location] (path).
  const AdminShell({
    super.key,
    required this.location,
    required this.child,
    this.searchQuery = '',
  });

  /// Current path, used for the active sidebar entry and the breadcrumbs.
  final String location;

  /// The routed page.
  final Widget child;

  /// Text shown in the global search box (the `q` of `/search`).
  final String searchQuery;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();
  Timer? _alertsTimer;

  @override
  void initState() {
    super.initState();
    _alertsTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.invalidate(alertsProvider),
    );
  }

  @override
  void didUpdateWidget(AdminShell old) {
    super.didUpdateWidget(old);
    // Navigating closes the drawer on narrow screens.
    if (old.location != widget.location &&
        (_scaffold.currentState?.isDrawerOpen ?? false)) {
      _scaffold.currentState?.closeDrawer();
    }
  }

  @override
  void dispose() {
    _alertsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool desktop = context.isDesktop;
    final bool collapsed = ref.watch(sidebarCollapsedProvider);

    return Scaffold(
      key: _scaffold,
      backgroundColor: t.background,
      drawer: desktop
          ? null
          : Drawer(
              width: DmstBreakpoints.sidebar,
              child: AdminSidebar(
                location: widget.location,
                collapsed: false,
                inDrawer: true,
              ),
            ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (desktop)
            SizedBox(
              width: collapsed
                  ? DmstBreakpoints.sidebarRail
                  : DmstBreakpoints.sidebar,
              child: AdminSidebar(
                location: widget.location,
                collapsed: collapsed,
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AdminTopBar(
                  searchQuery: widget.searchQuery,
                  onMenu: desktop
                      ? null
                      : () => _scaffold.currentState?.openDrawer(),
                ),
                AdminBreadcrumbs(location: widget.location),
                Expanded(child: FocusTraversalGroup(child: widget.child)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

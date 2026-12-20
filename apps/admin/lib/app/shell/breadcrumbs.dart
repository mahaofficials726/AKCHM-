import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../navigation.dart';
import '../router.dart';
import '../routes/app_route.dart';

/// One step of the breadcrumb trail.
class Crumb {
  /// Creates a crumb; [path] null means it is not a link.
  const Crumb(this.label, [this.path]);

  /// Text.
  final String label;

  /// Where it leads, or null.
  final String? path;
}

/// Builds the trail for [location] from the route table: the sidebar
/// section (when it has a heading), each parent screen, then the current
/// screen. Unknown locations give an empty trail.
List<Crumb> breadcrumbsFor(String location) {
  final ({AppRoute route, Map<String, String> params})? m = matchAppRoute(
    location,
  );
  if (m == null) return const <Crumb>[];
  final List<Crumb> trail = <Crumb>[Crumb(m.route.title)];
  AppRoute root = m.route;
  final Set<String> seen = <String>{root.path};
  while (root.parent != null) {
    final AppRoute? parent = appRouteByPath(root.parent!);
    if (parent == null || !seen.add(parent.path)) break;
    trail.insert(0, Crumb(parent.title, parent.locationFor(m.params)));
    root = parent;
  }
  final String? section = navSectionOf(root.path)?.label;
  if (section != null) trail.insert(0, Crumb(section));
  return trail;
}

/// The sidebar entry to highlight for [location]: the entry of the screen
/// itself or of its nearest ancestor.
String? activeNavPathFor(String location) {
  AppRoute? r = matchAppRoute(location)?.route;
  final Set<String> seen = <String>{};
  while (r != null && seen.add(r.path)) {
    final String path = r.path;
    if (allNavItems.any((NavItem i) => i.path == path)) return path;
    r = r.parent == null ? null : appRouteByPath(r.parent!);
  }
  return null;
}

/// Breadcrumb strip under the top bar. Hidden when the trail would only
/// repeat the page title.
class AdminBreadcrumbs extends StatelessWidget {
  /// Creates the strip for [location].
  const AdminBreadcrumbs({super.key, required this.location});

  /// Current path.
  final String location;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<Crumb> trail = breadcrumbsFor(location);
    final double pad = context.isDesktop
        ? DmstSpacing.adminContent
        : DmstSpacing.adminContentNarrow;
    if (trail.length < 2) return const SizedBox(height: 20);

    final TextStyle base = DmstTypography.caption.copyWith(
      color: t.textSecondary,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: DmstBreakpoints.adminContentMax,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad, 14, pad, 10),
          child: Semantics(
            container: true,
            label: 'Breadcrumb',
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: <Widget>[
                  for (int i = 0; i < trail.length; i++) ...<Widget>[
                    if (i > 0)
                      Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: t.textSecondary,
                      ),
                    if (i == trail.length - 1)
                      Text(
                        trail[i].label,
                        style: base.copyWith(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (trail[i].path == null)
                      Text(trail[i].label, style: base)
                    else
                      InkWell(
                        borderRadius: DmstRadius.brXs,
                        onTap: () => context.go(trail[i].path!),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 2,
                          ),
                          child: Text(trail[i].label, style: base),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

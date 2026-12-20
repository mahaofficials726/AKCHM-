import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// One screen of the portal: its URL pattern, title, the permission needed
/// to open it and how to build it. Every module lists its routes in
/// `lib/app/routes/<module>_routes.dart`; `router.dart` turns them into
/// `GoRoute`s inside the shell, wrapped in the permission guard.
class AppRoute {
  /// Creates a route.
  const AppRoute({
    required this.path,
    required this.title,
    required this.builder,
    this.permission,
    this.parent,
  });

  /// Full path pattern, e.g. `/registrations/:id`.
  final String path;

  /// Title for the breadcrumb and the browser tab (sentence case).
  final String title;

  /// `Perms.*` code needed to open the screen; null for any administrator.
  final String? permission;

  /// Path pattern of the screen one level up (for breadcrumbs and for
  /// highlighting the sidebar entry). Null for top-level screens.
  final String? parent;

  /// Builds the page from the matched route state.
  final Widget Function(GoRouterState state) builder;

  /// Parameter names in [path], in order.
  List<String> get parameterNames => RegExp(
    r':(\w+)',
  ).allMatches(path).map((RegExpMatch m) => m.group(1)!).toList();

  /// Matches a concrete location (`/registrations/abc`) against [path] and
  /// returns its parameters, or null when it does not match.
  Map<String, String>? match(String location) {
    final String pattern = path.replaceAllMapped(
      RegExp(r':(\w+)'),
      (Match m) => r'([^/]+)',
    );
    final RegExpMatch? m = RegExp('^$pattern/?\$').firstMatch(location);
    if (m == null) return null;
    final List<String> names = parameterNames;
    return <String, String>{
      for (int i = 0; i < names.length; i++)
        names[i]: Uri.decodeComponent(m.group(i + 1)!),
    };
  }

  /// [path] with [params] filled in, or null when one is missing.
  String? locationFor(Map<String, String> params) {
    String? missing;
    final String out = path.replaceAllMapped(RegExp(r':(\w+)'), (Match m) {
      final String? v = params[m.group(1)!];
      if (v == null) missing = m.group(1);
      return Uri.encodeComponent(v ?? '');
    });
    return missing == null ? out : null;
  }
}

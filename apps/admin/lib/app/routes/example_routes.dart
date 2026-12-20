import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/_example/district_form_example.dart';
import 'app_route.dart';

/// Worked example of a form screen; reachable only in debug builds at
/// `/_example/districts` and not listed in the sidebar.
final List<AppRoute> exampleRoutes = <AppRoute>[
  if (kDebugMode)
    AppRoute(
      path: '/_example/districts',
      title: 'Example: districts',
      permission: Perms.mastersView,
      builder: (GoRouterState s) => const DistrictsExamplePage(),
    ),
];

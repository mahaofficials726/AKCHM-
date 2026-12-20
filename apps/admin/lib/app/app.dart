import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/auth/auth_controller.dart';
import '../shared/branding.dart';
import '../shared/preferences.dart';
import 'pages/splash_page.dart';
import 'router.dart';

/// Root widget: theme, router and the session-restore splash.
class DmstAdminApp extends ConsumerWidget {
  /// Creates the app.
  const DmstAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Branding? branding = ref.watch(brandingProvider).valueOrNull;
    final DmstBrand? brand = branding?.brand;
    return MaterialApp.router(
      title: branding == null ? 'DMST Admin' : '${branding.appName} Admin',
      debugShowCheckedModeBanner: false,
      theme: DmstTheme.light(brand: brand),
      darkTheme: DmstTheme.dark(brand: brand),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (BuildContext context, Widget? child) {
        // The splash sits on top of the router so the URL the user opened
        // is kept while the session is restored.
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, _) {
            final AuthState auth = ref.watch(authControllerProvider);
            final AuthController controller = ref.read(
              authControllerProvider.notifier,
            );
            return switch (auth) {
              AuthRestoring() => const SplashPage(),
              AuthRestoreFailed(:final error) => SplashPage(
                error: error,
                onRetry: controller.restore,
                onSignOut: controller.signOut,
              ),
              _ => child ?? const SizedBox.shrink(),
            };
          },
        );
      },
    );
  }
}

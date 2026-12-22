import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_repository.dart';
import '../features/auth/sign_in_page.dart';
import '../features/home/home_shell.dart';
import '../features/home/home_tab.dart';
import '../features/language/language_page.dart';
import '../features/profile/profile_repository.dart';
import '../features/profile/profile_tab.dart';
import '../features/splash/splash_page.dart';
import '../shared/api.dart';
import '../shared/app_theme.dart';
import '../shared/brand.dart';
import '../shared/language.dart';
import 'navigation.dart';

/// Root widget of the member app.
class DmstMemberApp extends ConsumerStatefulWidget {
  /// Creates the app.
  const DmstMemberApp({super.key});

  @override
  ConsumerState<DmstMemberApp> createState() => _DmstMemberAppState();
}

class _DmstMemberAppState extends ConsumerState<DmstMemberApp>
    with WidgetsBindingObserver {
  final AppThemeController _theme = AppThemeController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _theme.addListener(_onTheme);
    _refreshTheme();
    // A session that can no longer be refreshed returns to sign-in.
    ref.read(apiClientProvider).onSessionExpired = () {
      ref.invalidate(profileProvider);
      goSignIn();
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _theme.removeListener(_onTheme);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refreshTheme();
    // Content the office changed while the app was in the background
    // (slides, announcements, profile pages) shows on return.
    ref
      ..invalidate(homeContentProvider)
      ..invalidate(appPagesProvider);
  }

  /// Fetches the published theme. Offline or invalid responses keep the
  /// cached (or default Classic Maroon) palette.
  Future<void> _refreshTheme() async {
    try {
      final Map<String, dynamic> data = await ref
          .read(apiClientProvider)
          .getMap('/public/bootstrap', auth: false);
      _theme.applyServer(data['theme']);
    } on Object {
      // Keep the current palette.
    }
  }

  /// Themed [Brand] colours are read while building, so every element is
  /// rebuilt once when an administrator publishes new colours.
  void _onTheme() {
    if (!mounted) return;
    setState(() {});
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  /// Where a launch lands after the splash (and language choice): the
  /// signed-in area when a valid session is stored, otherwise sign-in.
  Future<Widget> _landing() async {
    if (!await ref.read(authRepositoryProvider).hasSession())
      return const SignInPage();
    try {
      await ref.read(profileProvider.future);
      return const HomeShell();
    } on ApiException catch (e) {
      // Offline: keep the session and let the tabs offer "Retry".
      if (e.isConnectivity) return const HomeShell();
      await ref.read(authRepositoryProvider).logout();
      return const SignInPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Community Service Portal',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme:
          DmstTheme.light(
            brand: DmstBrand(
              primary: Brand.primary,
              secondary: Brand.primary,
              accent: Brand.deep,
            ),
          ).copyWith(
            // Pushed screens: fade-forwards on Android, the native swipe on iOS.
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              },
            ),
          ),
      // Material colours cross-fade when a new theme arrives.
      themeAnimationDuration: const Duration(milliseconds: 300),
      themeAnimationCurve: Curves.easeOutCubic,
      locale: ref.watch(languageProvider)?.locale,
      supportedLocales: <Locale>[
        for (final AppLanguage language in AppLanguage.values) language.locale,
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: SplashPage(
        onFinished: (BuildContext context) async {
          final Future<Widget> landing = _landing();
          // The language is asked once; later launches skip the question.
          if (ref.read(languageProvider) == null) {
            resetTo(
              LanguagePage(onContinue: (_) async => resetTo(await landing)),
            );
          } else {
            resetTo(await landing);
          }
        },
      ),
    );
  }
}

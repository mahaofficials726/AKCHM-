import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_repository.dart';
import '../features/auth/sign_in_page.dart';
import '../features/home/home_shell.dart';
import '../features/language/language_page.dart';
import '../features/profile/profile_repository.dart';
import '../features/splash/splash_page.dart';
import '../shared/api.dart';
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

class _DmstMemberAppState extends ConsumerState<DmstMemberApp> {
  @override
  void initState() {
    super.initState();
    // A session that can no longer be refreshed returns to sign-in.
    ref.read(apiClientProvider).onSessionExpired = () {
      ref.invalidate(profileProvider);
      goSignIn();
    };
  }

  /// Where a launch lands after the splash (and language choice): the
  /// signed-in area when a valid session is stored, otherwise sign-in.
  Future<Widget> _landing() async {
    if (!await ref.read(authRepositoryProvider).hasSession()) return const SignInPage();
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
      theme: DmstTheme.light(
        brand: const DmstBrand(primary: Brand.maroon, secondary: Brand.maroonBright, accent: Brand.gold),
      ),
      locale: ref.watch(languageProvider)?.locale,
      supportedLocales: <Locale>[for (final AppLanguage language in AppLanguage.values) language.locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: SplashPage(
        onFinished: (BuildContext context) async {
          final Future<Widget> landing = _landing();
          // The language is asked once; later launches skip the question.
          if (ref.read(languageProvider) == null) {
            resetTo(LanguagePage(onContinue: (_) async => resetTo(await landing)));
          } else {
            resetTo(await landing);
          }
        },
      ),
    );
  }
}

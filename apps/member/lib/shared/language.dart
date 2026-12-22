import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Languages the member app is offered in.
enum AppLanguage {
  /// Kannada.
  kannada('kn'),

  /// English.
  english('en');

  const AppLanguage(this.code);

  /// ISO 639-1 code; also the value saved on the device.
  final String code;

  /// Locale handed to [WidgetsApp.locale].
  Locale get locale => Locale(code);

  /// The language for a saved [code], or null when nothing valid is saved.
  static AppLanguage? fromCode(String? code) {
    for (final AppLanguage language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

/// Device preferences; overridden in `main` with the loaded instance.
final Provider<SharedPreferences> sharedPreferencesProvider =
    Provider<SharedPreferences>(
      (Ref ref) => throw UnimplementedError('Overridden in main()'),
    );

/// The language the member chose, or null until they have chosen one.
final NotifierProvider<LanguageController, AppLanguage?> languageProvider =
    NotifierProvider<LanguageController, AppLanguage?>(LanguageController.new);

/// Reads and saves the chosen language.
class LanguageController extends Notifier<AppLanguage?> {
  static const String _key = 'language';

  @override
  AppLanguage? build() {
    return AppLanguage.fromCode(
      ref.watch(sharedPreferencesProvider).getString(_key),
    );
  }

  /// Saves [language] and switches the app to it.
  Future<void> choose(AppLanguage language) async {
    state = language;
    await ref.read(sharedPreferencesProvider).setString(_key, language.code);
  }
}

/// `lang=kn` when the app is in Kannada, so the server returns the office's
/// Kannada text (English where none is saved); empty in English. Watching
/// the language makes the content reload when it changes.
String contentLang(Ref ref, {String join = '?'}) =>
    ref.watch(languageProvider) == AppLanguage.kannada ? '${join}lang=kn' : '';

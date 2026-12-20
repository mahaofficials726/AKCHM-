import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/language.dart';
import '../../shared/widgets/brand_button.dart';

/// Second screen: the member picks Kannada or English.
///
/// Labels are shown in both languages because the reader's language is not
/// known yet.
class LanguagePage extends ConsumerStatefulWidget {
  /// Creates the language screen.
  const LanguagePage({super.key, required this.onContinue});

  /// Called after the choice has been saved.
  final void Function(BuildContext context) onContinue;

  @override
  ConsumerState<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends ConsumerState<LanguagePage> {
  late AppLanguage _selected =
      ref.read(languageProvider) ?? AppLanguage.kannada;
  bool _saving = false;

  Future<void> _continue() async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(languageProvider.notifier).choose(_selected);
    if (mounted) widget.onContinue(context);
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Brand.maroonDeep,
      ),
      child: Scaffold(
        backgroundColor: Brand.cream,
        body: CustomScrollView(
          slivers: <Widget>[
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: <Widget>[
                  Container(height: topInset, color: Brand.maroonTop),
                  const AspectRatio(
                    aspectRatio: Brand.headerAspectRatio,
                    child: Image(
                      image: Brand.header,
                      fit: BoxFit.cover,
                      semanticLabel:
                          'Akhila Karnataka Chennadasara Mahasabha, '
                          'Community Service Portal',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const _Heading(),
                          const SizedBox(height: 20),
                          _LanguageOption(
                            badge: 'ಕ',
                            nativeName: 'ಕನ್ನಡ',
                            englishName: 'Kannada',
                            selected: _selected == AppLanguage.kannada,
                            onTap: () => setState(
                              () => _selected = AppLanguage.kannada,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _LanguageOption(
                            badge: 'En',
                            nativeName: 'ಇಂಗ್ಲಿಷ್',
                            englishName: 'English',
                            selected: _selected == AppLanguage.english,
                            onTap: () => setState(
                              () => _selected = AppLanguage.english,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: BrandButton(
                              label: 'Continue',
                              onPressed: _continue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  const AspectRatio(
                    aspectRatio: Brand.footerAspectRatio,
                    child: ExcludeSemantics(
                      child: Image(image: Brand.footer, fit: BoxFit.cover),
                    ),
                  ),
                  // Carries the footer's maroon under the gesture bar.
                  Container(
                    height: MediaQuery.paddingOf(context).bottom,
                    color: Brand.maroonDeep,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: <Widget>[
        Text(
          'Select Language',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamilyFallback: Brand.serifFallback,
            fontSize: 30,
            height: 1.2,
            fontWeight: FontWeight.w800,
            color: Brand.maroon,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'ಭಾಷೆಯನ್ನು ಆಯ್ಕೆಮಾಡಿ',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: Brand.maroon,
          ),
        ),
      ],
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.badge,
    required this.nativeName,
    required this.englishName,
    required this.selected,
    required this.onTap,
  });

  final String badge;
  final String nativeName;
  final String englishName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const BorderRadius radius = BorderRadius.all(Radius.circular(14));
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$nativeName, $englishName',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: selected ? Brand.creamSelected : Brand.cream,
          borderRadius: radius,
          border: Border.all(
            color: Brand.maroon,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x337E030D),
                    offset: Offset(0, 2),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  _Badge(text: badge),
                  Container(
                    width: 1.5,
                    height: 40,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    color: Brand.maroon,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          nativeName,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: Brand.maroon,
                          ),
                        ),
                        Text(
                          englishName,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: Brand.maroon,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _SelectionMark(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.maroonBright, Brand.maroon],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x407E030D),
            offset: Offset(0, 2),
            blurRadius: 3,
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 19,
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SelectionMark extends StatelessWidget {
  const _SelectionMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? Brand.maroonBright : Colors.white,
        border: Border.all(color: Brand.maroon, width: 1.5),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
          : null,
    );
  }
}

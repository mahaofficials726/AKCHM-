import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/brand_logo.dart';
import '../profile/profile_tab.dart';
import '../registration/my_registrations_tab.dart';
import '../services/services_tab.dart';
import 'home_tab.dart';

/// Admin-uploaded header logo URL from `/public/bootstrap` (`bannerLogoUrl`,
/// falling back to `logoUrl`), or null when none is uploaded or offline.
final FutureProvider<String?> brandLogoUrlProvider = FutureProvider<String?>((
  Ref ref,
) async {
  try {
    final Map<String, dynamic> data = await ref
        .read(apiClientProvider)
        .getMap('/public/bootstrap', auth: false);
    final Map<String, dynamic>? branding = Json.map(data, 'branding');
    if (branding == null) return null;
    final String? raw =
        Json.stringOrNull(branding, 'bannerLogoUrl') ??
        Json.stringOrNull(branding, 'logoUrl');
    return reachableFileUrl(raw);
  } on Object {
    return null;
  }
});

/// The signed-in area: four tabs with a maroon bottom bar.
class HomeShell extends StatefulWidget {
  /// Creates the shell.
  const HomeShell({super.key, this.initialTab = 0});

  /// Tab shown first.
  final int initialTab;

  @override
  State<HomeShell> createState() => HomeShellState();
}

/// State of [HomeShell]; tabs call [select] to switch.
class HomeShellState extends State<HomeShell> {
  late int _index = widget.initialTab;

  /// Switches to tab [i].
  void select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.cream,
      // The brand banner (logos and organisation name) stays at the top of
      // every tab; tabs below it no longer need the status-bar inset.
      body: Column(
        children: <Widget>[
          // Profile has its own header, so the banner is left out there.
          if (_index != 3)
            const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: BrandBanner(),
              ),
            ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: _index != 3,
              child: IndexedStack(
                index: _index,
                children: const <Widget>[
                  HomeTab(),
                  ServicesTab(),
                  MyRegistrationsTab(),
                  ProfileTab(),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        // Compact bar: 64 dp (Material default is 80) with the icon and its
        // English or Kannada label centred as one unit. NavigationBar adds the
        // Android gesture/navigation-bar inset below this height itself.
        data: NavigationBarThemeData(
          height: 64,
          backgroundColor: Brand.maroon,
          indicatorColor: Brand.gold,
          indicatorShape: const StadiumBorder(),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          labelPadding: const EdgeInsets.only(top: 2),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) => TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: Colors.white,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) => IconThemeData(
              size: 22,
              color: s.contains(WidgetState.selected)
                  ? Brand.maroonDeep
                  : Colors.white,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: select,
          destinations: <NavigationDestination>[
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: t(context, 'Home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.handshake_outlined),
              selectedIcon: const Icon(Icons.handshake_rounded),
              label: t(context, 'Services'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.assignment_outlined),
              selectedIcon: const Icon(Icons.assignment),
              label: t(context, 'Registrations'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: t(context, 'Profile'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The header banner: preserves the exact Kannada organisation name, subtitle,
/// maroon/gold artwork, and Dr. B. R. Ambedkar portrait, while cleanly masking
/// the old baked-in left emblem and rendering the admin-uploaded logo.
class BrandBanner extends ConsumerWidget {
  /// Creates the banner.
  const BrandBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? logoUrl = ref.watch(brandLogoUrlProvider).valueOrNull;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2E4C0301),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AspectRatio(
          aspectRatio: Brand.bannerAspectRatio,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              // Exact pixel bounds on the 460×132 banner artwork:
              // - old emblem + gold outline ends at x = 89 (0.1935) and y = 113 (0.856)
              // - Kannada text begins at x = 101 (0.2196)
              // Mask x = 0..97, y = 0..121 with a feathered right edge so zero
              // background logo, outline, or seam remains.
              final double maskWidth = box.maxWidth * (99 / 460);
              final double maskHeight = box.maxHeight * (122 / 132);
              Widget fittedLine(String text, TextStyle style) => FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: style,
                ),
              );
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  const Image(
                    image: Brand.banner,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    semanticLabel:
                        'ಅಖಿಲ ಕರ್ನಾಟಕ ಚೆನ್ನದಾಸರ (ಪ್ರ.ಜಾ.) ಮಹಾಸಭಾ (ರಿ.) ರಾಜ್ಯ ಘಟಕ ಬೆಂಗಳೂರು',
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: maskWidth,
                    height: maskHeight,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFF8C020E),
                            Color(0xFF84010B),
                            Color(0xFF7C0007),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Subtle vertical feather at the right edge of the mask.
                  Positioned(
                    left: maskWidth - (box.maxWidth * 0.012),
                    top: 0,
                    width: box.maxWidth * 0.018,
                    height: maskHeight,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: <Color>[Color(0xFF82010A), Color(0x0082010A)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: box.maxWidth * 0.205,
                    top: 0,
                    width: box.maxWidth * 0.595,
                    height: box.maxHeight,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFF8C020E),
                            Color(0xFF84010B),
                            Color(0xFF7C0007),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 3,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            fittedLine(
                              'ಅಖಿಲ ಕರ್ನಾಟಕ ಚೆನ್ನದಾಸರ',
                              TextStyle(
                                color: Brand.gold,
                                fontWeight: FontWeight.w900,
                                height: 1.08,
                                fontSize: box.maxWidth * 0.032,
                              ),
                            ),
                            fittedLine(
                              '(ಪ್ರ.ಜಾ.) ಮಹಾಸಭಾ (ರಿ.) ರಾಜ್ಯ ಘಟಕ ಬೆಂಗಳೂರು',
                              TextStyle(
                                color: Brand.gold,
                                fontWeight: FontWeight.w900,
                                height: 1.08,
                                fontSize: box.maxWidth * 0.032,
                              ),
                            ),
                            SizedBox(height: box.maxHeight * 0.025),
                            fittedLine(
                              '(ಚೆನ್ನದಾಸರ್, ಹೊಲೆಯದಾಸರ್, ಮಾಲಾದಾಸರಿ,',
                              TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                height: 1.08,
                                fontSize: box.maxWidth * 0.025,
                              ),
                            ),
                            fittedLine(
                              'ಹೊಲೆಯದಾಸರಿ ಸಮುದಾಯಗಳ ಸಂಘಟನೆ)',
                              TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                height: 1.08,
                                fontSize: box.maxWidth * 0.025,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // The complete logo inside a circle: scaled to fit, never
                  // cropped. The circle is centred in the masked emblem slot.
                  Positioned(
                    left: box.maxWidth * 0.012,
                    top: 0,
                    width: box.maxWidth * 0.186,
                    height: box.maxHeight,
                    child: Center(
                      child: BrandLogo(
                        size: box.maxWidth * 0.186 < box.maxHeight * 0.86
                            ? box.maxWidth * 0.186
                            : box.maxHeight * 0.86,
                        imageUrl: logoUrl,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

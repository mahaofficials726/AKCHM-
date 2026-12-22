import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/exit_guard.dart';
import '../../shared/widgets/motion.dart';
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
    // Back on another tab returns to Home; on Home it asks before exiting.
    return ExitGuard(
      onBack: () {
        if (_index == 0) return false;
        select(0);
        return true;
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.background,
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
              child: FadeIndexedStack(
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
          backgroundColor: Brand.primary,
          indicatorColor: Brand.accent,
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
                  ? Brand.deep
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

/// The header banner, laid out as three separate slots so nothing overlaps:
/// the admin-uploaded logo (whole, rectangular), the organisation name, and
/// the Dr. B. R. Ambedkar portrait cut whole from the banner artwork.
class BrandBanner extends ConsumerWidget {
  /// Creates the banner.
  const BrandBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? logoUrl = ref.watch(brandLogoUrlProvider).valueOrNull;
    return Semantics(
      container: true,
      label: 'ಅಖಿಲ ಕರ್ನಾಟಕ ಚೆನ್ನದಾಸರ (ಪ್ರ.ಜಾ.) ಮಹಾಸಭಾ (ರಿ.) ರಾಜ್ಯ ಘಟಕ ಬೆಂಗಳೂರು',
      child: Container(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          // The artwork's own maroon, so the portrait slot blends in.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF8C020E),
              Color(0xFF84010B),
              Color(0xFF7C0007),
            ],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x2E4C0301),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: AspectRatio(
          aspectRatio: Brand.bannerAspectRatio,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final double h = box.maxHeight;
              final double w = box.maxWidth;
              final double pad = h * 0.07;
              final double gap = w * 0.025;
              Widget line(String text, TextStyle style) => FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: style,
                ),
              );
              final TextStyle title = TextStyle(
                color: Brand.gold,
                fontWeight: FontWeight.w900,
                height: 1.12,
                fontSize: w * 0.034,
              );
              final TextStyle sub = TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                height: 1.12,
                fontSize: w * 0.027,
              );
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad),
                child: Row(
                  children: <Widget>[
                    // 1. Logo: whole, rectangular, no ring or backing.
                    BrandLogo(size: h - 2 * pad, imageUrl: logoUrl),
                    SizedBox(width: gap),
                    // 2. Organisation name: each line fitted to this column only.
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            line('ಅಖಿಲ ಕರ್ನಾಟಕ ಚೆನ್ನದಾಸರ', title),
                            line(
                              '(ಪ್ರ.ಜಾ.) ಮಹಾಸಭಾ (ರಿ.) ರಾಜ್ಯ ಘಟಕ ಬೆಂಗಳೂರು',
                              title,
                            ),
                            SizedBox(height: h * 0.03),
                            line('(ಚೆನ್ನದಾಸರ್, ಹೊಲೆಯದಾಸರ್, ಮಾಲಾದಾಸರಿ,', sub),
                            line('ಹೊಲೆಯದಾಸರಿ ಸಮುದಾಯಗಳ ಸಂಘಟನೆ)', sub),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: gap),
                    // 3. Portrait: the artwork's round medallion, shown whole.
                    _Portrait(size: h - 2 * pad),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The Dr. B. R. Ambedkar medallion cut from the banner artwork: its gold ring
/// spans x = 365..451, y = 22..108 of the 460 x 132 bitmap, so a 90-px square
/// at (363, 20) holds the whole portrait and ring.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.size});

  final double size;

  static const double _left = 363;
  static const double _top = 20;
  static const double _side = 90;

  @override
  Widget build(BuildContext context) {
    final double k = size / _side;
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: -_left * k,
              top: -_top * k,
              width: 460 * k,
              height: 132 * k,
              child: const Image(
                image: Brand.banner,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

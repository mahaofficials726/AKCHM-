import 'package:flutter/material.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../profile/profile_tab.dart';
import '../registration/my_registrations_tab.dart';
import '../services/services_tab.dart';
import 'home_tab.dart';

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
        data: NavigationBarThemeData(
          backgroundColor: Brand.maroon,
          indicatorColor: Brand.gold,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) => TextStyle(
              fontSize: 12.5,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: Colors.white,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) => IconThemeData(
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
              icon: Icon(Icons.volunteer_activism_outlined),
              selectedIcon: Icon(Icons.volunteer_activism),
              label: t(context, 'Services'),
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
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

/// The header banner: organisation name and portrait from the artwork,
/// with the left emblem replaced by the fixed AKCHM logo.
class BrandBanner extends StatelessWidget {
  /// Creates the banner.
  const BrandBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: Brand.bannerAspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const Image(
              image: Brand.banner,
              fit: BoxFit.cover,
              semanticLabel: 'Akhila Karnataka Chennadasara Mahasabha',
            ),
            // Use only the fixed AKCHM logo in the top corner.
            Align(
              alignment: const Alignment(-0.90, 0),
              child: FractionallySizedBox(
                widthFactor: 0.20,
                heightFactor: 0.78,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Brand.bannerTop,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Image(image: Brand.logo, fit: BoxFit.contain),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

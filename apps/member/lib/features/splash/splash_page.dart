import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// First screen: the Mahasabha artwork, shown while the app starts.
///
/// The artwork is a finished 9:16 poster. It is fitted to the screen width so
/// none of the text is cropped; on taller phones the space above and below is
/// filled with the poster's own edge colours.
class SplashPage extends StatefulWidget {
  /// Creates the splash screen.
  const SplashPage({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 2500),
  });

  /// Called once, after [duration], to move on to the next screen.
  final void Function(BuildContext context) onFinished;

  /// How long the artwork stays on screen.
  final Duration duration;

  /// The poster artwork.
  static const AssetImage artwork = AssetImage('assets/images/splash.png');

  /// Width / height of the artwork.
  static const double artworkAspectRatio = 941 / 1671;

  /// Colour of the artwork's top edge.
  static const Color topColor = Color(0xFF80020F);

  /// Colour of the artwork's bottom edge.
  static const Color bottomColor = Color(0xFF4C0301);

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) widget.onFinished(context);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: SplashPage.bottomColor,
      ),
      child: Scaffold(
        backgroundColor: SplashPage.topColor,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[SplashPage.topColor, SplashPage.bottomColor],
            ),
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double screenRatio =
                  constraints.maxWidth / constraints.maxHeight;
              // Taller than the poster: fit the width and keep all the text.
              // Wider (tablets, landscape): fit the height instead.
              final bool taller = screenRatio <= SplashPage.artworkAspectRatio;
              return SizedBox.expand(
                child: Image(
                  image: SplashPage.artwork,
                  fit: taller ? BoxFit.fitWidth : BoxFit.fitHeight,
                  semanticLabel:
                      'Akhila Karnataka Chennadasara Mahasabha, '
                      'Community Service Portal',
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

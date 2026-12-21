import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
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
  static const AssetImage artwork = AssetImage('assets/images/splash.jpg');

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

  /// Whether the first frame is being held back until the artwork is ready.
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    // Keep the system launch screen up until the poster is decoded, so the
    // app never shows an empty maroon screen first. (Not in widget tests.)
    if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
      WidgetsBinding.instance.deferFirstFrame();
      _holding = true;
      // Never hold longer than this, even if decoding stalls.
      Timer(const Duration(milliseconds: 1500), _release);
    }
    _timer = Timer(widget.duration, () {
      if (mounted) widget.onFinished(context);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(SplashPage.artwork, context).whenComplete(_release);
  }

  void _release() {
    if (!_holding) return;
    _holding = false;
    WidgetsBinding.instance.allowFirstFrame();
  }

  @override
  void dispose() {
    _release();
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

import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'brand.dart';
import 'i18n.dart';

/// How long a message stays on screen.
const Duration toastDuration = Duration(milliseconds: 2000);

/// Background of ordinary messages (dark navy) and of errors.
const Color _toastNavy = Color(0xFF16213E);

/// Shows a short message at the top of the screen, below the status bar.
///
/// Only one message is shown at a time: a new one replaces the current one
/// and restarts the 2-second timer.
void showMessage(BuildContext context, String message, {bool error = false}) {
  showToastOn(
    Overlay.of(context, rootOverlay: true),
    t(context, message),
    error: error,
  );
}

/// Shows an already-translated [text] on [overlay]. Use this when the
/// calling screen is about to close (get the overlay first).
void showToastOn(OverlayState overlay, String text, {bool error = false}) {
  _Toast.current?.remove();
  final GlobalKey<_ToastViewState> key = GlobalKey<_ToastViewState>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ToastView(
      key: key,
      text: text,
      error: error,
      onDone: () {
        if (_Toast.current?.entry == entry) _Toast.current = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _Toast.current = _Toast(entry);
  overlay.insert(entry);
}

/// Hides the message on screen, if any.
void hideMessage() => _Toast.current?.remove();

class _Toast {
  _Toast(this.entry);

  static _Toast? current;

  final OverlayEntry entry;

  void remove() {
    if (entry.mounted) entry.remove();
    if (current == this) current = null;
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    super.key,
    required this.text,
    required this.error,
    required this.onDone,
  });

  final String text;
  final bool error;
  final VoidCallback onDone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 220),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.forward();
    // One timer per message; it dies with the message, so a newer message
    // never inherits an older one's countdown.
    _timer = Timer(toastDuration, () async {
      if (!mounted) return;
      await _c.reverse();
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final Animation<double> curve = CurvedAnimation(
      parent: _c,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    );
    return Positioned(
      left: 12 + safe.left,
      right: 12 + safe.right,
      top: safe.top + 8,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: FadeTransition(
              opacity: curve,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.6),
                  end: Offset.zero,
                ).animate(curve),
                child: Semantics(
                  liveRegion: true,
                  child: Material(
                    color: widget.error ? Brand.error : _toastNavy,
                    elevation: 6,
                    shadowColor: const Color(0x66000000),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        _timer?.cancel();
                        await _c.reverse();
                        if (mounted) widget.onDone();
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              widget.error
                                  ? Icons.error_outline_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 20,
                              color: widget.error
                                  ? Colors.white
                                  : const Color(0xFF7FE0A8),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.text,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows why a request failed, in words the member can act on.
void showError(BuildContext context, Object error) {
  showMessage(context, errorText(error), error: true);
}

/// Member-facing text for [error].
String errorText(Object error) {
  if (error is ApiException) return error.message;
  return 'Something went wrong. Please try again.';
}

/// In debug builds, shows the one-time code a development server echoed, so
/// the flow can be tested without SMS. Does nothing in release builds.
void showDevOtp(BuildContext context, String? code) {
  if (!kDebugMode || code == null) return;
  showMessage(context, 'Development OTP: $code');
}

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

import '../../shared/branding.dart';

/// Shown while the session is restored on launch. When the server cannot be
/// reached it explains why and offers a retry instead of signing out.
class SplashPage extends StatelessWidget {
  /// Creates the splash; pass [error] and [onRetry] after a failed restore.
  const SplashPage({super.key, this.error, this.onRetry, this.onSignOut});

  /// Why the session could not be restored.
  final ApiException? error;

  /// Tries again.
  final VoidCallback? onRetry;

  /// Drops the stored session and goes to the sign-in screen.
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Scaffold(
      backgroundColor: t.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: DmstMotion.of(
                    context,
                    const Duration(milliseconds: 600),
                  ),
                  curve: DmstMotion.curve,
                  builder: (BuildContext context, double v, Widget? child) =>
                      Opacity(
                        opacity: v,
                        child: Transform.scale(
                          scale: 0.92 + 0.08 * v,
                          child: child,
                        ),
                      ),
                  child: const BrandLogoTile(),
                ),
                const SizedBox(height: 28),
                if (error == null)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'Restoring your session',
                    ),
                  )
                else ...<Widget>[
                  Text(
                    'Could not restore your session',
                    textAlign: TextAlign.center,
                    style: DmstTypography.title2.copyWith(color: t.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error!.message,
                    textAlign: TextAlign.center,
                    style: DmstTypography.body.copyWith(color: t.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  DmstButton(
                    label: 'Try again',
                    icon: LucideIcons.refreshCw,
                    size: DmstButtonSize.md,
                    onPressed: onRetry,
                  ),
                  const SizedBox(height: 8),
                  DmstButton.text(
                    label: 'Sign in with a different account',
                    onPressed: onSignOut,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

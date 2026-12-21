import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import 'app_ui.dart';

/// Pulsing placeholder block shown while content loads.
class Skeleton extends StatefulWidget {
  /// Creates the block.
  const Skeleton({
    super.key,
    this.width,
    this.height,
    this.radius = const BorderRadius.all(Radius.circular(10)),
  });

  /// Width; fills the parent when null.
  final double? width;

  /// Height; fills the parent when null.
  final double? height;

  /// Corner radius.
  final BorderRadius radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.55, end: 1).animate(_c),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: const Color(0xFFF3E3C8),
            borderRadius: widget.radius,
          ),
        ),
      ),
    );
  }
}

/// A network image that shows a placeholder while loading, fades in, and
/// falls back to [fallback] when it is missing or cannot be loaded.
class NetImage extends StatelessWidget {
  /// Creates the image.
  const NetImage({
    super.key,
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  /// Image address; [fallback] is shown when null.
  final String? url;

  /// Shown instead of a missing or broken image.
  final Widget fallback;

  /// How the image fills its box.
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) return fallback;
    return Image.network(
      url!,
      fit: fit,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (_, Widget child, int? frame, bool sync) {
        if (sync) return child;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: frame == null
              ? const Skeleton(
                  key: ValueKey<String>('loading'),
                  radius: BorderRadius.zero,
                )
              : SizedBox.expand(
                  key: const ValueKey<String>('image'),
                  child: child,
                ),
        );
      },
    );
  }
}

/// Centered icon, title and message for a list with nothing in it.
class EmptyState extends StatelessWidget {
  /// Creates the view.
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Illustration icon.
  final IconData icon;

  /// Headline (translated here).
  final String title;

  /// Explanation (translated here).
  final String? message;

  /// Button text.
  final String? actionLabel;

  /// Called by the button.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Ui.tint,
              shape: BoxShape.circle,
              border: Border.all(color: Ui.hairline),
            ),
            child: Icon(icon, size: 36, color: Brand.primary),
          ),
          const SizedBox(height: 16),
          Text(
            t(context, title),
            textAlign: TextAlign.center,
            style: Ui.title.copyWith(fontSize: 17, color: Brand.primary),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              t(context, message!),
              textAlign: TextAlign.center,
              style: Ui.body.copyWith(color: Brand.inkMuted),
            ),
          ],
          if (actionLabel != null) ...<Widget>[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(140, 46),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: Text(t(context, actionLabel!)),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Could not load" with a Retry button.
class ErrorState extends StatelessWidget {
  /// Creates the view.
  const ErrorState({super.key, required this.onRetry, this.message});

  /// Reloads.
  final VoidCallback onRetry;

  /// Why it failed; a connection hint by default.
  final String? message;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_rounded,
    title: 'Could not load',
    message: message ?? 'Check your connection and try again.',
    actionLabel: 'Retry',
    onAction: onRetry,
  );
}

/// Slim inline notice, e.g. "Showing saved content" with a Retry action.
class NoticeBar extends StatelessWidget {
  /// Creates the notice.
  const NoticeBar({
    super.key,
    required this.message,
    this.icon = Icons.wifi_off_rounded,
    this.actionLabel,
    this.onAction,
  });

  /// Text (translated here).
  final String message;

  /// Leading icon.
  final IconData icon;

  /// Action text.
  final String? actionLabel;

  /// Called by the action.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DC),
        borderRadius: Ui.radiusSmall,
        border: Border.all(color: const Color(0xFFEDCB85)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: const Color(0xFF8A5A00)),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                t(context, message),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF5E3D00),
                ),
              ),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: Brand.primary,
                minimumSize: const Size(48, 40),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(t(context, actionLabel!)),
            ),
        ],
      ),
    );
  }
}

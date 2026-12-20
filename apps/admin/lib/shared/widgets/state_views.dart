import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Centred spinner for a page or panel that is loading.
class AdminLoadingView extends StatelessWidget {
  /// Creates the view. [label] names what is loading ("Loading registrations").
  const AdminLoadingView({
    super.key,
    this.label,
    this.padding = const EdgeInsets.all(48),
  });

  /// Optional text under the spinner; also the semantic label.
  final String? label;

  /// Space around the spinner.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                semanticsLabel: label ?? 'Loading',
              ),
            ),
            if (label != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                label!,
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Icon, title, explanation and an optional action. The base of the empty,
/// error, no-permission and not-found views.
class AdminMessageView extends StatelessWidget {
  /// Creates the view.
  const AdminMessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.tone,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
  });

  /// Icon above the title.
  final IconData icon;

  /// What this state is, in a few words.
  final String title;

  /// What it means and what to do next.
  final String? message;

  /// Optional button (use a secondary or tonal `DmstButton`).
  final Widget? action;

  /// Icon colour; secondary text colour by default.
  final Color? tone;

  /// Space around the content.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Center(
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 32, color: tone ?? t.textSecondary),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: DmstTypography.title2.copyWith(color: t.textPrimary),
              ),
              if (message != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
              ],
              if (action != null) ...<Widget>[
                const SizedBox(height: 20),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty list or section. Say what would appear here and offer the next
/// action when the administrator may take it.
class AdminEmptyView extends StatelessWidget {
  /// Creates the view.
  const AdminEmptyView({
    super.key,
    required this.title,
    this.message,
    this.action,
    this.icon = LucideIcons.inbox,
  });

  /// "No drafts yet".
  final String title;

  /// "Registrations started but not submitted appear here."
  final String? message;

  /// Optional button for the next step.
  final Widget? action;

  /// Icon above the title.
  final IconData icon;

  @override
  Widget build(BuildContext context) => AdminMessageView(
    icon: icon,
    title: title,
    message: message,
    action: action,
  );
}

/// A failed load with the reason and a way to retry.
class AdminErrorView extends StatelessWidget {
  /// Creates the view from anything thrown by an API call.
  const AdminErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.what,
  });

  /// The thrown error.
  final Object error;

  /// Reloads; hides the button when null.
  final VoidCallback? onRetry;

  /// What failed to load, lower case ("registrations"), for the title.
  final String? what;

  @override
  Widget build(BuildContext context) {
    final ApiException e = ApiException.from(error);
    final DmstTokens t = context.dmst;
    final String subject = what ?? 'this page';
    final (IconData icon, String title) = switch (e) {
      ApiException(isConnectivity: true) => (
        LucideIcons.wifiOff,
        'Could not load $subject',
      ),
      ApiException(isForbidden: true) => (
        LucideIcons.lock,
        'You do not have access to $subject',
      ),
      ApiException(isNotFound: true) => (
        LucideIcons.fileSearch,
        'This record no longer exists',
      ),
      _ => (LucideIcons.circleAlert, 'Could not load $subject'),
    };
    final bool retryable = onRetry != null && !e.isForbidden && !e.isNotFound;
    return AdminMessageView(
      icon: icon,
      tone: e.isForbidden || e.isNotFound ? null : t.danger,
      title: title,
      message: e.isForbidden
          ? 'Ask an administrator who manages roles to give you access.'
          : e.message,
      action: retryable
          ? DmstButton.secondary(
              label: 'Try again',
              icon: LucideIcons.refreshCw,
              size: DmstButtonSize.md,
              onPressed: onRetry,
            )
          : null,
    );
  }
}

/// Renders an [AsyncValue]: spinner while loading, [AdminErrorView] with
/// retry on failure, [data] when loaded. While a refresh is in flight the
/// previous data stays on screen.
///
/// ```dart
/// AsyncValueView<Role>(
///   value: ref.watch(roleProvider(id)),
///   onRetry: () => ref.invalidate(roleProvider(id)),
///   what: 'this role',
///   data: (role) => RoleForm(role: role),
/// )
/// ```
class AsyncValueView<T> extends StatelessWidget {
  /// Creates the view.
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.what,
    this.loadingLabel,
  });

  /// The value to render.
  final AsyncValue<T> value;

  /// Builds the loaded state.
  final Widget Function(T data) data;

  /// Reloads after a failure (usually `ref.invalidate(provider)`).
  final VoidCallback? onRetry;

  /// What is being loaded, lower case, for the error title.
  final String? what;

  /// Text under the spinner.
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue && !value.hasError) return data(value.requireValue);
    if (value.hasError && !value.isLoading) {
      return AdminErrorView(error: value.error!, onRetry: onRetry, what: what);
    }
    return AdminLoadingView(label: loadingLabel);
  }
}

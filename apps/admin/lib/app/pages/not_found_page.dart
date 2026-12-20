import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/state_views.dart';

/// "Page not found" (HTTP 404 equivalent).
class NotFoundPage extends StatelessWidget {
  /// Creates the page.
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => AdminMessageView(
    icon: LucideIcons.compass,
    title: 'Page not found',
    message:
        'This address does not match any page. '
        'Check the link, or go back to the home page.',
    action: DmstButton.secondary(
      label: 'Go to home page',
      size: DmstButtonSize.md,
      onPressed: () => context.go('/'),
    ),
  );
}

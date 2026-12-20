import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

import 'admin_page.dart';
import 'state_views.dart';

/// Stand-in for a screen that is not built yet. Each route has its own page
/// file that returns this; building the screen means replacing that file's
/// body, nothing else.
class AdminPlaceholder extends StatelessWidget {
  /// Creates a placeholder titled [title].
  const AdminPlaceholder({super.key, required this.title, this.note});

  /// The screen's title.
  final String title;

  /// Optional detail, e.g. the record the route points at.
  final String? note;

  @override
  Widget build(BuildContext context) => AdminPage(
    title: title,
    child: AdminPanel(
      padding: EdgeInsets.zero,
      child: AdminMessageView(
        icon: LucideIcons.construction,
        title: 'Coming soon',
        message: note == null
            ? 'This screen is not available yet.'
            : 'This screen is not available yet. $note',
      ),
    ),
  );
}

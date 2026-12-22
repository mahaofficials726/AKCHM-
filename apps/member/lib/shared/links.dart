import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notices.dart';

/// Opens [url] in the phone's browser; says so when it cannot.
Future<void> openExternalLink(BuildContext context, String url) async {
  final Uri? uri = Uri.tryParse(url.trim());
  final bool ok =
      uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showMessage(context, 'Could not open the link.', error: true);
  }
}

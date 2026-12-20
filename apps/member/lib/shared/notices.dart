import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'brand.dart';
import 'i18n.dart';

/// Shows a short message at the bottom of the screen.
void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(t(context, message)),
        backgroundColor: error ? Brand.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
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

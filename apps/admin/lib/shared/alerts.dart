import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_controller.dart';
import 'providers.dart';

/// Work waiting for officers, from `GET /admin/alerts`:
/// `{review, contact, correction, verified, onboardingPending, openTickets}`.
class AdminAlerts {
  /// Creates the counts.
  const AdminAlerts({
    this.review = 0,
    this.contact = 0,
    this.correction = 0,
    this.verified = 0,
    this.onboardingPending = 0,
    this.openTickets = 0,
  });

  /// Parses the API response.
  factory AdminAlerts.fromJson(Map<String, dynamic> j) => AdminAlerts(
    review: Json.integer(j, 'review'),
    contact: Json.integer(j, 'contact'),
    correction: Json.integer(j, 'correction'),
    verified: Json.integer(j, 'verified'),
    onboardingPending: Json.integer(j, 'onboardingPending'),
    openTickets: Json.integer(j, 'openTickets'),
  );

  /// Submitted registrations ready for review.
  final int review;

  /// Registrations whose contact number is not verified yet.
  final int contact;

  /// Registrations sent back for correction.
  final int correction;

  /// Verified registrations awaiting approval.
  final int verified;

  /// Approved members whose onboarding is not complete.
  final int onboardingPending;

  /// Support requests that are open or in progress.
  final int openTickets;

  /// Count for a navigation badge key (see `NavBadge`).
  int badge(String key) => switch (key) {
    'approvals' => review + verified,
    'onboardings' => onboardingPending,
    'support' => openTickets,
    _ => 0,
  };
}

/// Pending-work counts for the bell and the sidebar badges.
///
/// The shell refreshes this every minute. After an action that changes a
/// queue (approve, reject, complete onboarding, resolve a ticket) call
/// `ref.invalidate(alertsProvider)`.
final FutureProvider<AdminAlerts> alertsProvider = FutureProvider<AdminAlerts>((
  Ref ref,
) async {
  if (ref.watch(currentAdminProvider) == null) return const AdminAlerts();
  return AdminAlerts.fromJson(
    await ref.watch(apiClientProvider).getMap('/admin/alerts'),
  );
});

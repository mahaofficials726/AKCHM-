import 'package:dmst_core/dmst_core.dart';

import 'approval_models.dart';

/// Whether one review action is offered, and why not when it is not.
class ActionGate {
  const ActionGate._(this.visible, this.blockedReason);

  /// Not offered at all (no permission, or the status does not allow it).
  static const ActionGate hidden = ActionGate._(false, null);

  /// Offered and usable.
  static const ActionGate open = ActionGate._(true, null);

  /// Offered but unavailable for [reason], which the screen shows.
  const ActionGate.blocked(String reason) : this._(true, reason);

  /// True when the action appears on the screen.
  final bool visible;

  /// Why the action cannot be used right now; null when it can.
  final String? blockedReason;

  /// True when the officer can use the action now.
  bool get enabled => visible && blockedReason == null;
}

/// What the signed-in officer may do with a registration: each action is
/// gated by its own permission and by what the status and the workflow
/// settings allow.
class ReviewActions {
  /// Works out the gates for [record]; [can] answers a permission code.
  ReviewActions(this.record, bool Function(String permission) can) : _can = can;

  /// The registration under review.
  final ReviewRecord record;
  final bool Function(String permission) _can;

  static const String _fourEyes =
      'You entered this registration, so another officer must decide it.';
  static const String _needsMobile =
      'Verify the mobile number first. The workflow requires a verified '
      'mobile number.';

  bool get _contactBlocks =>
      record.requireContactVerification && !record.member.contactVerified;

  bool _status(List<String> allowed) => allowed.contains(record.status);

  /// Mark as verified: SUBMITTED only.
  ActionGate get verify {
    if (!_can(Perms.approvalsVerify)) return ActionGate.hidden;
    if (!_status(const <String>['SUBMITTED'])) return ActionGate.hidden;
    if (!record.canDecide) return const ActionGate.blocked(_fourEyes);
    if (_contactBlocks) return const ActionGate.blocked(_needsMobile);
    return ActionGate.open;
  }

  /// Approve: SUBMITTED or VERIFIED.
  ActionGate get approve {
    if (!_can(Perms.approvalsApprove)) return ActionGate.hidden;
    if (!_status(const <String>['SUBMITTED', 'VERIFIED'])) {
      return ActionGate.hidden;
    }
    if (!record.canDecide) return const ActionGate.blocked(_fourEyes);
    if (_contactBlocks) return const ActionGate.blocked(_needsMobile);
    if (record.identityVerificationEnabled && !record.member.identityVerified) {
      return const ActionGate.blocked(
        'Record the identity as verified first. The workflow requires '
        'identity verification before approval.',
      );
    }
    return ActionGate.open;
  }

  /// Reject: SUBMITTED, VERIFIED or CORRECTION_REQUESTED.
  ActionGate get reject {
    if (!_can(Perms.approvalsReject)) return ActionGate.hidden;
    if (!_status(const <String>[
      'SUBMITTED',
      'VERIFIED',
      'CORRECTION_REQUESTED',
    ])) {
      return ActionGate.hidden;
    }
    if (!record.canDecide) return const ActionGate.blocked(_fourEyes);
    return ActionGate.open;
  }

  /// Request correction: SUBMITTED or VERIFIED, app submissions only.
  ActionGate get requestCorrection {
    if (!_can(Perms.approvalsRequestCorrection)) return ActionGate.hidden;
    if (!_status(const <String>['SUBMITTED', 'VERIFIED'])) {
      return ActionGate.hidden;
    }
    if (!record.fromApp) {
      return const ActionGate.blocked(
        'An officer entered this registration, so it cannot be sent back '
        'to the family. Edit the registration instead.',
      );
    }
    return ActionGate.open;
  }

  /// Add an internal note: any status.
  ActionGate get note =>
      _can(Perms.approvalsNote) ? ActionGate.open : ActionGate.hidden;

  /// Record the identity verification outcome: only while the workflow
  /// has identity verification switched on.
  ActionGate get identity {
    if (!_can(Perms.approvalsIdentity)) return ActionGate.hidden;
    if (!record.identityVerificationEnabled) return ActionGate.hidden;
    return ActionGate.open;
  }

  /// Verify the mobile number with a code: while it is unverified and the
  /// registration is still open.
  ActionGate get verifyMobile {
    if (!_can(Perms.approvalsVerify)) return ActionGate.hidden;
    if (record.isFinal || record.member.contactVerified) {
      return ActionGate.hidden;
    }
    if (record.member.mobile == null) {
      return const ActionGate.blocked(
        'This member has no mobile number. Edit the registration to add one.',
      );
    }
    return ActionGate.open;
  }

  /// True when no decision or note is offered to this officer.
  bool get nothingOffered =>
      !verify.visible &&
      !approve.visible &&
      !reject.visible &&
      !requestCorrection.visible &&
      !note.visible &&
      !identity.visible &&
      !verifyMobile.visible;
}

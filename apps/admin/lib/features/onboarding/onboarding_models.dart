import 'package:dmst_core/dmst_core.dart';

/// The fixed onboarding checklist, in order, with the wording officers see.
const List<(String key, String label, String hint)> onboardingSteps =
    <(String, String, String)>[
      (
        'ACCOUNT_ACCESS',
        'Account access',
        'The member or the family has a sign-in for the app.',
      ),
      (
        'WELCOME_SENT',
        'Welcome communication',
        'The welcome message with the Member ID has been sent.',
      ),
      (
        'FIRST_LOGIN',
        'First sign-in',
        'Someone in the family has signed in to the app.',
      ),
      (
        'PROFILE_COMPLETED',
        'Profile completed',
        'Every required detail of the member is filled in.',
      ),
      (
        'POLICIES_ACKNOWLEDGED',
        'Terms & privacy acknowledged',
        'The current terms and privacy policy have been accepted.',
      ),
    ];

/// Label of a checklist key; falls back to a readable form of the key.
String onboardingStepLabel(String key) {
  for (final (String k, String label, String _) in onboardingSteps) {
    if (k == key) return label;
  }
  return enumLabel(key);
}

/// One row of `GET /admin/onboardings`.
class OnboardingRow {
  /// Creates a row.
  const OnboardingRow({
    required this.memberId,
    required this.memberCode,
    required this.familyCode,
    required this.fullName,
    required this.status,
    required this.done,
    required this.totalSteps,
    this.location,
    this.approvedAt,
    this.updatedAt,
  });

  /// Parses the API row.
  factory OnboardingRow.fromJson(Map<String, dynamic> j) => OnboardingRow(
    memberId: Json.string(j, 'memberId'),
    memberCode: Json.string(j, 'memberCode'),
    familyCode: Json.string(j, 'familyCode'),
    fullName: Json.string(j, 'fullName'),
    location: Json.stringOrNull(j, 'location'),
    status: Json.string(j, 'status', 'NOT_STARTED'),
    done: Json.integer(j, 'done'),
    totalSteps: Json.integer(j, 'totalSteps', onboardingSteps.length),
    approvedAt: Json.date(j, 'approvedAt'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Member record id (the route value).
  final String memberId;

  /// Member ID code.
  final String memberCode;

  /// Family ID code.
  final String familyCode;

  /// Member name.
  final String fullName;

  /// "Taluk, District".
  final String? location;

  /// `NOT_STARTED`, `IN_PROGRESS`, `COMPLETED` or `FAILED`.
  final String status;

  /// Steps done or skipped.
  final int done;

  /// Steps in the checklist.
  final int totalSteps;

  /// When the registration was approved.
  final DateTime? approvedAt;

  /// Last change of the member record.
  final DateTime? updatedAt;

  /// "4 of 5 steps".
  String get progressLabel => '$done of $totalSteps steps';
}

/// Members per onboarding status, from the list response. A status with no
/// members is absent from the API object and reads as zero here.
class OnboardingCounts {
  /// Creates the counts.
  const OnboardingCounts([this._byStatus = const <String, int>{}]);

  /// Parses the `counts` object.
  factory OnboardingCounts.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const OnboardingCounts();
    return OnboardingCounts(<String, int>{
      for (final String k in j.keys) k: Json.integer(j, k),
    });
  }

  final Map<String, int> _byStatus;

  /// Members with [status].
  int of(String status) => _byStatus[status] ?? 0;

  /// Not started or in progress.
  int get awaiting => of('NOT_STARTED') + of('IN_PROGRESS');

  /// Completed.
  int get completed => of('COMPLETED');

  /// Failed.
  int get failed => of('FAILED');

  /// Every approved member.
  int get all =>
      _byStatus.values.fold<int>(0, (int sum, int value) => sum + value);
}

/// One checklist step of a member.
class OnboardingItem {
  /// Creates an item.
  const OnboardingItem({
    required this.key,
    required this.label,
    required this.status,
    this.note,
    this.completedAt,
    this.updatedAt,
  });

  /// Parses the API item. The family view sends only `key` and `status`.
  factory OnboardingItem.fromJson(Map<String, dynamic> j) {
    final String key = Json.string(j, 'key');
    return OnboardingItem(
      key: key,
      label: Json.stringOrNull(j, 'label') ?? onboardingStepLabel(key),
      status: Json.string(j, 'status', 'PENDING'),
      note: Json.stringOrNull(j, 'note'),
      completedAt: Json.date(j, 'completedAt'),
      updatedAt: Json.date(j, 'updatedAt'),
    );
  }

  /// Checklist key, e.g. `WELCOME_SENT`.
  final String key;

  /// Step name.
  final String label;

  /// `PENDING`, `DONE`, `FAILED` or `SKIPPED`.
  final String status;

  /// Officer's note (required for failed and skipped steps).
  final String? note;

  /// When the step was completed.
  final DateTime? completedAt;

  /// Last change of the step.
  final DateTime? updatedAt;

  /// Done or skipped.
  bool get isSettled => status == 'DONE' || status == 'SKIPPED';
}

/// The five steps in the fixed order; a step missing from [items] is pending.
List<OnboardingItem> orderedOnboardingItems(List<OnboardingItem> items) =>
    <OnboardingItem>[
      for (final (String key, String label, String _) in onboardingSteps)
        items.firstWhere(
          (OnboardingItem i) => i.key == key,
          orElse: () =>
              OnboardingItem(key: key, label: label, status: 'PENDING'),
        ),
    ];

/// A sign-in that can see the member in the app.
class OnboardingAccount {
  /// Creates an account.
  const OnboardingAccount({
    required this.name,
    required this.access,
    this.mobile,
    this.lastLoginAt,
  });

  /// Parses the API object.
  factory OnboardingAccount.fromJson(Map<String, dynamic> j) =>
      OnboardingAccount(
        name: Json.string(j, 'name'),
        mobile: Json.stringOrNull(j, 'mobile'),
        access: Json.string(j, 'access'),
        lastLoginAt: Json.date(j, 'lastLoginAt'),
      );

  /// Account holder's name.
  final String name;

  /// Mobile number (masked without the contact permission).
  final String? mobile;

  /// `SELF`, `OWNER` or `MANAGER`.
  final String access;

  /// Last sign-in, null when never.
  final DateTime? lastLoginAt;

  /// The member's own sign-in.
  bool get isSelf => access == 'SELF';

  /// Access in words.
  String get accessLabel => switch (access) {
    'SELF' => "Member's own sign-in",
    'OWNER' => 'Family sign-in (owner)',
    'MANAGER' => 'Family sign-in (manager)',
    _ => enumLabel(access),
  };
}

/// An approved member of the same family, for the progress list.
class OnboardingFamilyMember {
  /// Creates a member.
  const OnboardingFamilyMember({
    required this.memberId,
    required this.memberCode,
    required this.fullName,
    required this.status,
    this.isHead = false,
    this.items = const <OnboardingItem>[],
  });

  /// Parses either shape: the detail's `familyProgress` (`id`,
  /// `onboardingStatus`) or the family view's `members` (`memberId`,
  /// `status`, `items`).
  factory OnboardingFamilyMember.fromJson(Map<String, dynamic> j) =>
      OnboardingFamilyMember(
        memberId: Json.stringOrNull(j, 'memberId') ?? Json.string(j, 'id'),
        memberCode: Json.string(j, 'memberCode'),
        fullName: Json.string(j, 'fullName'),
        status:
            Json.stringOrNull(j, 'status') ??
            Json.string(j, 'onboardingStatus', 'NOT_STARTED'),
        isHead: Json.boolean(j, 'isHead'),
        items: orderedOnboardingItems(
          Json.list(j, 'items', OnboardingItem.fromJson),
        ),
      );

  /// Member record id.
  final String memberId;

  /// Member ID code.
  final String memberCode;

  /// Member name.
  final String fullName;

  /// Onboarding status.
  final String status;

  /// Head of the family.
  final bool isHead;

  /// The five steps in order (family view only; all pending otherwise).
  final List<OnboardingItem> items;
}

/// `GET /admin/onboardings/families/:code`.
class OnboardingFamily {
  /// Creates the family view.
  const OnboardingFamily({required this.familyCode, required this.members});

  /// Parses the API object.
  factory OnboardingFamily.fromJson(Map<String, dynamic> j) => OnboardingFamily(
    familyCode: Json.string(j, 'familyCode'),
    members: Json.list(j, 'members', OnboardingFamilyMember.fromJson),
  );

  /// Family ID code.
  final String familyCode;

  /// Approved members in member-number order.
  final List<OnboardingFamilyMember> members;

  /// Members whose onboarding is complete.
  int get completed => members
      .where((OnboardingFamilyMember m) => m.status == 'COMPLETED')
      .length;
}

/// `GET /admin/onboardings/:memberId` (and what every onboarding action
/// returns).
class OnboardingDetail {
  /// Creates the detail.
  const OnboardingDetail({
    required this.memberId,
    required this.memberCode,
    required this.familyCode,
    required this.fullName,
    required this.status,
    required this.items,
    required this.accounts,
    required this.familyProgress,
    this.isHead = false,
    this.mobile,
    this.email,
    this.location,
    this.registrationId,
    this.approvedAt,
    this.message,
  });

  /// Parses the API object.
  factory OnboardingDetail.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> m =
        Json.map(j, 'member') ?? const <String, dynamic>{};
    final Map<String, dynamic>? loc = Json.map(m, 'location');
    final String? place = loc == null
        ? null
        : <String?>[
            Json.stringOrNull(loc, 'village'),
            Json.stringOrNull(loc, 'taluk'),
            Json.stringOrNull(loc, 'district'),
          ].whereType<String>().join(', ');
    return OnboardingDetail(
      memberId: Json.string(m, 'id'),
      memberCode: Json.string(m, 'memberCode'),
      familyCode: Json.string(m, 'familyCode'),
      fullName: Json.string(m, 'fullName'),
      isHead: Json.boolean(m, 'isHead'),
      mobile: Json.stringOrNull(m, 'mobile'),
      email: Json.stringOrNull(m, 'email'),
      location: (place == null || place.isEmpty) ? null : place,
      status: Json.string(m, 'onboardingStatus', 'NOT_STARTED'),
      registrationId: Json.stringOrNull(j, 'registrationId'),
      approvedAt: Json.date(j, 'approvedAt'),
      items: orderedOnboardingItems(
        Json.list(j, 'items', OnboardingItem.fromJson),
      ),
      accounts: Json.list(j, 'accounts', OnboardingAccount.fromJson),
      familyProgress: Json.list(
        j,
        'familyProgress',
        OnboardingFamilyMember.fromJson,
      ),
      message: Json.stringOrNull(j, 'message'),
    );
  }

  /// Member record id.
  final String memberId;

  /// Member ID code.
  final String memberCode;

  /// Family ID code.
  final String familyCode;

  /// Member name.
  final String fullName;

  /// Head of the family.
  final bool isHead;

  /// Mobile number (masked without the contact permission).
  final String? mobile;

  /// Email (masked without the contact permission).
  final String? email;

  /// "Village, Taluk, District".
  final String? location;

  /// Overall onboarding status.
  final String status;

  /// The member's registration, for the link to it.
  final String? registrationId;

  /// When the registration was approved.
  final DateTime? approvedAt;

  /// The five steps in order.
  final List<OnboardingItem> items;

  /// Sign-ins that can see the member.
  final List<OnboardingAccount> accounts;

  /// Approved members of the same family.
  final List<OnboardingFamilyMember> familyProgress;

  /// Result text of "Create app access".
  final String? message;

  /// Steps done or skipped.
  int get settled => items.where((OnboardingItem i) => i.isSettled).length;

  /// True when the member has their own sign-in.
  bool get hasOwnAccount => accounts.any((OnboardingAccount a) => a.isSelf);

  /// True once the welcome message step is done.
  bool get welcomeSent => items.any(
    (OnboardingItem i) => i.key == 'WELCOME_SENT' && i.status == 'DONE',
  );
}

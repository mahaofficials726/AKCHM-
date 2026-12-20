import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../auth/auth_repository.dart';

/// What `/me` says about the signed-in member.
class Profile {
  /// Creates a profile.
  const Profile({required this.account, this.memberCode, this.memberName, this.avatarUrl, this.familyCodes = const <String>[]});

  /// Parses `/me`.
  factory Profile.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? self = Json.map(j, 'self');
    return Profile(
      account: Account.fromJson(Json.map(j, 'account') ?? <String, dynamic>{}),
      memberCode: self == null ? null : Json.stringOrNull(self, 'memberCode'),
      memberName: self == null ? null : Json.stringOrNull(self, 'fullName'),
      avatarUrl: reachableFileUrl(Json.stringOrNull(j, 'profileImageUrl')),
      familyCodes: Json.list(j, 'families', (Map<String, dynamic> f) => Json.string(f, 'familyCode')),
    );
  }

  /// Login account.
  final Account account;

  /// The member's own Member ID, once they registered themselves.
  final String? memberCode;

  /// The member's own registered name.
  final String? memberName;

  /// Profile photo URL, if the member has uploaded one.
  final String? avatarUrl;

  /// Families this account belongs to.
  final List<String> familyCodes;

  /// Whether the account holder registered themselves already.
  bool get hasSelfMember => memberCode != null;

  /// Name to greet the member with.
  String get name => memberName ?? account.displayName;
}

/// A published policy (terms, privacy, ...).
class PolicyDoc {
  /// Creates a policy.
  const PolicyDoc({required this.title, required this.content});

  /// Title.
  final String title;

  /// Markdown body.
  final String content;
}

/// Account, settings, policies and support calls.
class ProfileRepository {
  /// Creates the repository.
  ProfileRepository(this._api);

  final ApiClient _api;

  /// The signed-in member.
  Future<Profile> me() async => Profile.fromJson(await _api.getMap('/me'));

  /// Updates name and email.
  Future<void> update({required String displayName, required String email}) async {
    await _api.patch('/me', body: <String, dynamic>{'displayName': displayName.trim(), 'email': email.trim()});
  }

  /// Uploads a profile photo selected from the gallery or camera.
  Future<void> uploadAvatar({required List<int> bytes, required String filename, String? mimeType}) async {
    await _api.upload('/me/avatar', bytes: bytes, filename: filename, mimeType: mimeType);
  }

  /// Notification switches.
  Future<Map<String, bool>> notificationPreferences() async {
    final Map<String, dynamic> j = await _api.getMap('/me/notification-preferences');
    return <String, bool>{
      for (final String k in const <String>['push', 'email', 'sms', 'announcements']) k: Json.boolean(j, k, true),
    };
  }

  /// Saves notification switches.
  Future<void> saveNotificationPreferences(Map<String, bool> prefs) async {
    await _api.put('/me/notification-preferences', body: prefs);
  }

  /// Raises a support request.
  Future<String> raiseSupport({required String category, required String subject, required String message}) async {
    final dynamic r = await _api.post(
      '/me/support',
      body: <String, dynamic>{'category': category, 'subject': subject.trim(), 'message': message.trim()},
    );
    return '${(r as Map)['ticketNo'] ?? ''}';
  }

  /// The first published policy whose title or slug contains [keyword].
  Future<PolicyDoc?> policy(String keyword) async {
    final List<Map<String, dynamic>> all = await _api.getItems(
      '/public/policies',
      fromJson: (Map<String, dynamic> j) => j,
    );
    final String k = keyword.toLowerCase();
    final Map<String, dynamic>? match = all.cast<Map<String, dynamic>?>().firstWhere(
      (Map<String, dynamic>? p) =>
          '${p!['slug']} ${p['title']}'.toLowerCase().contains(k),
      orElse: () => null,
    );
    if (match == null) return null;
    final Map<String, dynamic> doc = await _api.getMap('/public/policies/${match['slug']}', auth: false);
    return PolicyDoc(title: Json.string(doc, 'title'), content: Json.string(doc, 'content'));
  }
}

/// The profile repository.
final Provider<ProfileRepository> profileRepositoryProvider = Provider<ProfileRepository>(
  (Ref ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

/// The signed-in member; refresh with `ref.invalidate`.
final FutureProvider<Profile> profileProvider = FutureProvider<Profile>(
  (Ref ref) => ref.watch(profileRepositoryProvider).me(),
);

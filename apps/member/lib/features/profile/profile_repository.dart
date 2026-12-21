import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/language.dart';
import '../auth/auth_repository.dart';

/// What `/me` says about the signed-in member.
class Profile {
  /// Creates a profile.
  const Profile({
    required this.account,
    this.memberCode,
    this.memberName,
    this.memberAddress,
    this.avatarUrl,
    this.registrationStatus = 'NOT_REGISTERED',
    this.familyCodes = const <String>[],
  });

  /// Parses `/me`.
  factory Profile.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? self = Json.map(j, 'self');
    return Profile(
      account: Account.fromJson(Json.map(j, 'account') ?? j),
      memberCode: self == null ? null : Json.stringOrNull(self, 'memberCode'),
      memberName: self == null ? null : Json.stringOrNull(self, 'fullName'),
      memberAddress: self == null
          ? null
          : Json.stringOrNull(self, 'postalAddress'),
      avatarUrl: reachableFileUrl(Json.stringOrNull(j, 'profileImageUrl')),
      registrationStatus:
          Json.stringOrNull(j, 'registrationStatus') ??
          (self == null ? 'NOT_REGISTERED' : 'REGISTERED'),
      familyCodes: Json.list(
        j,
        'families',
        (Map<String, dynamic> f) => Json.string(f, 'familyCode'),
      ),
    );
  }

  /// Login account.
  final Account account;

  /// The member's own Member ID, once they registered themselves.
  final String? memberCode;

  /// The member's own registered name.
  final String? memberName;

  /// Address from the member registration, when no profile address is set.
  final String? memberAddress;

  /// Registration state derived from the member's existing registration flow.
  final String registrationStatus;

  /// Profile photo URL, if the member has uploaded one.
  final String? avatarUrl;

  /// Families this account belongs to.
  final List<String> familyCodes;

  /// Whether the account holder registered themselves already.
  bool get hasSelfMember => memberCode != null;

  /// Name to greet the member with.
  String get name =>
      account.displayName.isNotEmpty ? account.displayName : memberName ?? '';

  /// Address shown during profile completion.
  String? get address => account.profileAddress ?? memberAddress;

  /// Whether the server already knows this person beyond the bare account:
  /// a registration exists, or a profile address was saved.
  bool get hasProfileDetails =>
      registrationStatus != 'NOT_REGISTERED' ||
      (account.profileAddress ?? '').isNotEmpty;

  /// Whether profile editing is shown as profile completion.
  bool get registrationIncomplete => registrationStatus != 'REGISTERED';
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

  /// Updates the account's display name, address and email without changing mobile.
  Future<Profile> update({
    required String displayName,
    required String address,
    required String email,
  }) async {
    return Profile.fromJson(
      await _api.patch(
        '/me',
        body: <String, dynamic>{
          'displayName': displayName.trim(),
          'address': address.trim(),
          'email': email.trim(),
        },
      ),
    );
  }

  /// Uploads a profile photo selected from the gallery or camera.
  Future<void> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    await _api.upload(
      '/me/avatar',
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
  }

  /// Notification switches.
  Future<Map<String, bool>> notificationPreferences() async {
    final Map<String, dynamic> j = await _api.getMap(
      '/me/notification-preferences',
    );
    return <String, bool>{
      for (final String k in const <String>[
        'push',
        'email',
        'sms',
        'announcements',
      ])
        k: Json.boolean(j, k, true),
    };
  }

  /// Saves notification switches.
  Future<void> saveNotificationPreferences(Map<String, bool> prefs) async {
    await _api.patch('/me/notification-preferences', body: prefs);
  }

  /// Raises a support request.
  Future<String> raiseSupport({
    required String category,
    required String subject,
    required String message,
  }) async {
    final dynamic r = await _api.post(
      '/me/support',
      body: <String, dynamic>{
        'category': category,
        'subject': subject.trim(),
        'message': message.trim(),
      },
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
    final Map<String, dynamic>? match = all
        .cast<Map<String, dynamic>?>()
        .firstWhere(
          (Map<String, dynamic>? p) =>
              '${p!['slug']} ${p['title']}'.toLowerCase().contains(k),
          orElse: () => null,
        );
    if (match == null) return null;
    final Map<String, dynamic> doc = await _api.getMap(
      '/public/policies/${match['slug']}',
      auth: false,
    );
    return PolicyDoc(
      title: Json.string(doc, 'title'),
      content: Json.string(doc, 'content'),
    );
  }
}

/// The profile repository.
final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>(
      (Ref ref) => ProfileRepository(ref.watch(apiClientProvider)),
    );

/// Whether the account with this id has saved its profile on this device.
///
/// The server has no "profile completed" flag, so the app remembers the save
/// itself; the Profile header then shows the name instead of "Not Registered".
final ProviderFamily<bool, String> profileUpdatedProvider =
    Provider.family<bool, String>(
      (Ref ref, String accountId) =>
          ref
              .watch(sharedPreferencesProvider)
              .getBool('profileUpdated.$accountId') ??
          false,
    );

/// Remembers that the account with [accountId] saved its profile.
Future<void> markProfileUpdated(WidgetRef ref, String accountId) async {
  await ref
      .read(sharedPreferencesProvider)
      .setBool('profileUpdated.$accountId', true);
  ref.invalidate(profileUpdatedProvider(accountId));
}

/// The signed-in member; refresh with `ref.invalidate`.
final AsyncNotifierProvider<ProfileController, Profile> profileProvider =
    AsyncNotifierProvider<ProfileController, Profile>(ProfileController.new);

/// Loads the profile and accepts the API's saved profile after an edit.
class ProfileController extends AsyncNotifier<Profile> {
  @override
  Future<Profile> build() => ref.watch(profileRepositoryProvider).me();

  /// Publishes an updated profile without an extra request.
  void setProfile(Profile profile) {
    state = AsyncData<Profile>(profile);
  }
}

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
  const PolicyDoc({required this.title, required this.content, this.linkUrl});

  /// Title.
  final String title;

  /// Markdown body.
  final String content;

  /// Web address, when the office added this page as a link.
  final String? linkUrl;
}

/// A page the office lists under Profile: shown as text, or opened as a link.
class AppPageLink {
  /// Creates an entry.
  const AppPageLink({
    required this.slug,
    required this.title,
    this.titleEn = '',
    this.linkUrl,
  });

  /// Parses an item of `/public/policies`.
  factory AppPageLink.fromJson(Map<String, dynamic> j) => AppPageLink(
    slug: Json.string(j, 'slug'),
    title: Json.string(j, 'title'),
    titleEn: Json.string(j, 'titleEn'),
    linkUrl: Json.stringOrNull(j, 'linkUrl'),
  );

  /// Address of the page on the server.
  final String slug;

  /// English title, also when [title] is the Kannada one; used to find
  /// Terms and Privacy by name in either language.
  final String titleEn;

  /// Menu label.
  final String title;

  /// Web address to open instead of showing text, when set.
  final String? linkUrl;
}

/// A Help & Support request and the office's answer.
class SupportRequest {
  /// Creates a request.
  const SupportRequest({
    required this.ticketNo,
    required this.subject,
    required this.message,
    required this.status,
    this.adminReply,
    this.createdAt,
  });

  /// Parses an item of `/me/support`.
  factory SupportRequest.fromJson(Map<String, dynamic> j) => SupportRequest(
    ticketNo: Json.string(j, 'ticketNo'),
    subject: Json.string(j, 'subject'),
    message: Json.string(j, 'message'),
    status: Json.stringOrNull(j, 'status') ?? 'OPEN',
    adminReply: Json.stringOrNull(j, 'adminReply'),
    createdAt: DateTime.tryParse(
      Json.stringOrNull(j, 'createdAt') ?? '',
    )?.toLocal(),
  );

  /// e.g. SUP-000012.
  final String ticketNo;

  /// Subject.
  final String subject;

  /// What the person wrote.
  final String message;

  /// OPEN, IN_PROGRESS, RESOLVED or CLOSED.
  final String status;

  /// The office's reply, once written.
  final String? adminReply;

  /// When it was sent.
  final DateTime? createdAt;
}

/// Account, settings, policies and support calls.
class ProfileRepository {
  /// Creates the repository.
  ProfileRepository(this._api, {this.kannada = false});

  final ApiClient _api;

  /// Whether published pages are read in Kannada.
  final bool kannada;

  String get _lang => kannada ? '?lang=kn' : '';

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

  /// The person's own support requests, newest first.
  Future<List<SupportRequest>> mySupport() =>
      _api.getItems('/me/support', fromJson: SupportRequest.fromJson);

  /// Published pages listed under Profile, in the office's order.
  Future<List<AppPageLink>> pages() =>
      _api.getItems('/public/policies$_lang', fromJson: AppPageLink.fromJson);

  /// The published page at [slug], or null when it is not published.
  Future<PolicyDoc?> page(String slug) async {
    try {
      final Map<String, dynamic> doc = await _api.getMap(
        '/public/policies/${Uri.encodeComponent(slug)}$_lang',
        auth: false,
      );
      return PolicyDoc(
        title: Json.string(doc, 'title'),
        content: Json.string(doc, 'content'),
        linkUrl: Json.stringOrNull(doc, 'linkUrl'),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// The first published page whose title or slug contains [keyword].
  Future<PolicyDoc?> policy(String keyword) async {
    final String k = keyword.toLowerCase();
    for (final AppPageLink p in await pages()) {
      if ('${p.slug} ${p.title} ${p.titleEn}'.toLowerCase().contains(k)) {
        return page(p.slug);
      }
    }
    return null;
  }
}

/// The profile repository.
final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>(
      (Ref ref) => ProfileRepository(
        ref.watch(apiClientProvider),
        kannada: ref.watch(languageProvider) == AppLanguage.kannada,
      ),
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

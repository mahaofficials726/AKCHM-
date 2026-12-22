import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/navigation.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/language.dart';
import '../../shared/links.dart';
import '../../shared/notices.dart';
import '../auth/auth_repository.dart';
import 'account_pages.dart';
import 'policy_page.dart';
import 'profile_repository.dart';
import 'support_page.dart';

/// Pages the office publishes under Profile (Terms & Conditions, Privacy
/// Policy, links). Empty when offline, so the menu still opens.
final FutureProvider<List<AppPageLink>> appPagesProvider =
    FutureProvider<List<AppPageLink>>((Ref ref) async {
      try {
        return await ref.watch(profileRepositoryProvider).pages();
      } on Object {
        return const <AppPageLink>[];
      }
    });

/// Profile: who is signed in, account settings and sign-out.
class ProfileTab extends ConsumerWidget {
  /// Creates the tab.
  const ProfileTab({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(t(context, 'Sign out?')),
        content: Text(
          t(context, 'You will need your password to sign in again.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t(context, 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.primary),
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(context, 'Sign Out')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(authRepositoryProvider).logout();
    ref.invalidate(profileProvider);
    goSignIn();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Profile> profile = ref.watch(profileProvider);
    final Profile? me = profile.valueOrNull;
    // The name is shown once the profile has been saved (here or through a
    // registration); until then only the mobile number is.
    final bool profileSaved =
        me != null &&
        (me.hasProfileDetails ||
            ref.watch(profileUpdatedProvider(me.account.id)));
    void open(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    return RefreshIndicator(
      color: Brand.primary,
      onRefresh: () async {
        ref
          ..invalidate(appPagesProvider)
          ..invalidate(profileProvider);
        await ref.read(profileProvider.future);
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _Header(
            profile: profile,
            profileSaved: profileSaved,
            onPhotoChanged: () => _pickPhoto(context, ref),
            onRetry: () => ref.invalidate(profileProvider),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
                side: BorderSide(color: Brand.hairline),
              ),
              child: Column(
                children: <Widget>[
                  _Item(
                    icon: Icons.edit_outlined,
                    label: t(
                      context,
                      me != null && !profileSaved
                          ? 'Complete Profile'
                          : 'Edit Profile',
                    ),
                    onTap: profile.valueOrNull == null
                        ? null
                        : () => open(EditProfilePage(profile: profile.value!)),
                  ),
                  _Item(
                    icon: Icons.lock_outline_rounded,
                    label: t(context, 'Change Password'),
                    onTap: () => open(const ChangePasswordPage()),
                  ),
                  _Item(
                    icon: Icons.notifications_none_rounded,
                    label: t(context, 'Notification Settings'),
                    onTap: () => open(const NotificationSettingsPage()),
                  ),
                  _Item(
                    icon: Icons.translate_rounded,
                    label: t(context, 'Language'),
                    value: ref.watch(languageProvider) == AppLanguage.english
                        ? t(context, 'English')
                        : t(context, 'Kannada'),
                    onTap: () => _chooseLanguage(context, ref),
                  ),
                  _Item(
                    icon: Icons.help_outline_rounded,
                    label: t(context, 'Help & Support'),
                    onTap: () => open(const SupportPage()),
                  ),
                  // Added, ordered and removed by the office in the admin panel.
                  for (final AppPageLink p
                      in ref.watch(appPagesProvider).valueOrNull ??
                          const <AppPageLink>[])
                    _Item(
                      icon: p.linkUrl != null
                          ? Icons.open_in_new_rounded
                          : _pageIcon(p),
                      label: t(context, p.title),
                      onTap: () => p.linkUrl != null
                          ? openExternalLink(context, p.linkUrl!)
                          : open(PolicyPage(slug: p.slug, title: p.title)),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                key: const ValueKey<String>('signOut'),
                onPressed: () => _signOut(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Brand.primary,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: Brand.primary, width: 1.5),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: Text(t(context, 'Sign Out')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Switches the language right here on the Profile screen, without leaving
  /// it: a small sheet with the two languages; tapping one saves it.
  Future<void> _chooseLanguage(BuildContext context, WidgetRef ref) async {
    final AppLanguage current =
        ref.read(languageProvider) ?? AppLanguage.kannada;
    final AppLanguage? picked = await showModalBottomSheet<AppLanguage>(
      context: context,
      showDragHandle: true,
      backgroundColor: Brand.background,
      builder: (BuildContext sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                t(sheet, 'Select Language'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Brand.primary,
                ),
              ),
            ),
            for (final (AppLanguage lang, String native, String english)
                in const <(AppLanguage, String, String)>[
                  (AppLanguage.kannada, 'ಕನ್ನಡ', 'Kannada'),
                  (AppLanguage.english, 'English', 'ಇಂಗ್ಲಿಷ್'),
                ])
              ListTile(
                leading: Icon(
                  lang == current
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: Brand.primary,
                ),
                title: Text(
                  t(sheet, native),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Brand.primary,
                  ),
                ),
                subtitle: Text(
                  t(sheet, english),
                  style: TextStyle(color: Brand.inkMuted),
                ),
                onTap: () => Navigator.pop(sheet, lang),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || picked == current) return;
    await ref.read(languageProvider.notifier).choose(picked);
    if (context.mounted) showMessage(context, 'Language saved.');
  }

  Future<void> _pickPhoto(BuildContext context, WidgetRef ref) async {
    final ImagePicker picker = ImagePicker();
    // Desktop and some browsers have no camera support in image_picker.
    final bool canUseCamera = picker.supportsImageSource(ImageSource.camera);
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t(sheet, 'Choose from Gallery')),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
            if (canUseCamera)
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(t(sheet, 'Take a Photo')),
                onTap: () => Navigator.pop(sheet, ImageSource.camera),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;
    try {
      final XFile? file = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (file == null || !context.mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      // The server checks the declared type against the file's bytes, and
      // the picker often reports no type (or the wrong one), so read it from
      // the bytes themselves.
      final (String mime, String ext)? type = _imageType(bytes);
      if (type == null) {
        if (context.mounted) {
          showMessage(context, 'Please choose a JPG, PNG or WebP photo.');
        }
        return;
      }
      await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(
            bytes: bytes,
            filename: 'profile.${type.$2}',
            mimeType: type.$1,
          );
      ref.invalidate(profileProvider);
      if (context.mounted) showMessage(context, 'Profile photo updated.');
    } on Object catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  /// MIME type and extension of a JPG, PNG or WebP image, from its first bytes.
  static (String, String)? _imageType(Uint8List b) {
    if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
      return ('image/jpeg', 'jpg');
    }
    if (b.length >= 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4E &&
        b[3] == 0x47) {
      return ('image/png', 'png');
    }
    if (b.length >= 12 &&
        String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') {
      return ('image/webp', 'webp');
    }
    return null;
  }
}

/// Maroon header: photo, then only what identifies the person.
///
/// Before the profile is saved: the mobile number and "Not Registered".
/// After it is saved: the name and the mobile number, nothing else.
class _Header extends StatelessWidget {
  const _Header({
    required this.profile,
    required this.profileSaved,
    required this.onPhotoChanged,
    required this.onRetry,
  });

  final AsyncValue<Profile> profile;

  /// Whether the person has saved their profile (name shown instead of the
  /// "Not Registered" state).
  final bool profileSaved;
  final VoidCallback onPhotoChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Profile? p = profile.valueOrNull;
    final String name = profileSaved ? (p?.name ?? '').trim() : '';
    final String mobile = p == null
        ? ''
        : (p.account.formattedMobile.isEmpty
              ? t(context, 'Mobile number unavailable')
              : p.account.formattedMobile);
    final Widget placeholder = name.isEmpty
        ? Icon(Icons.person_rounded, size: 44, color: Brand.primary)
        : _Initials(
            name
                .split(RegExp(r'\s+'))
                .take(2)
                .map((String w) => w.characters.first.toUpperCase())
                .join(),
          );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 24,
        20,
        26,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.primaryBright, Brand.primary],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        border: Border(bottom: BorderSide(color: Brand.accent, width: 2)),
      ),
      child: Column(
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Brand.selected,
                  border: Border.all(color: Brand.accent, width: 3),
                ),
                child: p?.avatarUrl == null
                    ? placeholder
                    : Image.network(
                        p!.avatarUrl!,
                        key: ValueKey<String>(p.avatarUrl!),
                        width: 92,
                        height: 92,
                        fit: BoxFit.cover,
                        // A photo that cannot be loaded shows the placeholder
                        // instead of an empty circle.
                        errorBuilder: (_, _, _) => placeholder,
                      ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: IconButton(
                  onPressed: onPhotoChanged,
                  tooltip: t(context, 'Change profile photo'),
                  style: IconButton.styleFrom(
                    backgroundColor: Brand.accent,
                    foregroundColor: Brand.deep,
                  ),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (p == null && profile.hasError) ...<Widget>[
            Text(
              t(context, errorText(profile.error!)),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14.5, color: Colors.white),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Brand.accent),
                minimumSize: const Size(120, 44),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(t(context, 'Retry')),
            ),
          ] else if (p == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.6,
                ),
              ),
            )
          else if (name.isNotEmpty) ...<Widget>[
            Text(
              name,
              key: const ValueKey<String>('profileName'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 22,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            _MobileLine(mobile),
          ] else ...<Widget>[
            _MobileLine(mobile, large: true),
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('notRegistered'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0x26FFFFFF),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Brand.accent.withValues(alpha: 0.40)),
              ),
              child: Text(
                t(context, 'Not Registered'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Brand.onDeepHighlight,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MobileLine extends StatelessWidget {
  const _MobileLine(this.text, {this.large = false});

  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.phone_iphone_rounded,
          size: large ? 20 : 16,
          color: Brand.onDeepHighlight,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            key: const ValueKey<String>('profileMobile'),
            style: TextStyle(
              fontSize: large ? 21 : 15,
              fontWeight: large ? FontWeight.w800 : FontWeight.w600,
              letterSpacing: 0.3,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: Brand.primary,
      ),
    );
  }
}

IconData _pageIcon(AppPageLink p) {
  final String k = '${p.slug} ${p.title}'.toLowerCase();
  if (k.contains('privacy')) return Icons.privacy_tip_outlined;
  return Icons.description_outlined;
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Current setting shown before the arrow (e.g. the chosen language).
  final String? value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Brand.primary),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Brand.ink,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (value != null)
            Text(
              t(context, value!),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Brand.inkMuted,
              ),
            ),
          Icon(Icons.chevron_right_rounded, color: Brand.primary),
        ],
      ),
      onTap: onTap,
    );
  }
}

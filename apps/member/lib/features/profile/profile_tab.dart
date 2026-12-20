import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/navigation.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/language.dart';
import '../../shared/notices.dart';
import '../auth/auth_repository.dart';
import 'account_pages.dart';
import 'policy_page.dart';
import 'profile_repository.dart';
import 'support_page.dart';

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
            style: FilledButton.styleFrom(backgroundColor: Brand.maroon),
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
    void open(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    return RefreshIndicator(
      color: Brand.maroon,
      onRefresh: () => ref.refresh(profileProvider.future),
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _Header(
            profile: profile,
            onPhotoChanged: () => _pickPhoto(context, ref),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
                side: BorderSide(color: Color(0xFFEBD9D3)),
              ),
              child: Column(
                children: <Widget>[
                  _Item(
                    icon: Icons.edit_outlined,
                    label: t(
                      context,
                      profile.valueOrNull?.registrationIncomplete == true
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
                  _Item(
                    icon: Icons.description_outlined,
                    label: t(context, 'Terms & Conditions'),
                    onTap: () => open(
                      const PolicyPage(
                        keyword: 'terms',
                        title: 'Terms & Conditions',
                      ),
                    ),
                  ),
                  _Item(
                    icon: Icons.privacy_tip_outlined,
                    label: t(context, 'Privacy Policy'),
                    onTap: () => open(
                      const PolicyPage(
                        keyword: 'privacy',
                        title: 'Privacy Policy',
                      ),
                    ),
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
                  foregroundColor: Brand.maroon,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Brand.maroon, width: 1.5),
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
      backgroundColor: Brand.cream,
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
                  color: Brand.maroon,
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
                  color: Brand.maroon,
                ),
                title: Text(
                  t(sheet, native),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Brand.maroon,
                  ),
                ),
                subtitle: Text(
                  t(sheet, english),
                  style: const TextStyle(color: Brand.inkMuted),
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

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.onPhotoChanged});

  final AsyncValue<Profile> profile;
  final VoidCallback onPhotoChanged;

  @override
  Widget build(BuildContext context) {
    final Profile? p = profile.valueOrNull;
    final String name = p?.name ?? '';
    final String initials = name.trim().isEmpty
        ? '?'
        : name
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String w) => w.characters.first.toUpperCase())
              .join();
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 20,
        20,
        22,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.maroonBright, Brand.maroon],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
        border: Border(bottom: BorderSide(color: Brand.gold, width: 2)),
      ),
      child: Column(
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: 88,
                height: 88,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Brand.creamSelected,
                  border: Border.all(color: Brand.gold, width: 3),
                ),
                child: p?.avatarUrl == null
                    ? _Initials(initials)
                    : Image.network(
                        p!.avatarUrl!,
                        key: ValueKey<String>(p.avatarUrl!),
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                        // A photo that cannot be loaded shows the initials
                        // instead of an empty circle.
                        errorBuilder: (_, _, _) => _Initials(initials),
                      ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: IconButton(
                  onPressed: onPhotoChanged,
                  tooltip: t(context, 'Change profile photo'),
                  style: IconButton.styleFrom(
                    backgroundColor: Brand.gold,
                    foregroundColor: Brand.maroonDeep,
                  ),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (profile.isLoading && p == null)
            const CircularProgressIndicator(color: Colors.white)
          else if (profile.hasError && p == null)
            Text(
              t(context, errorText(profile.error!)),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            )
          else ...<Widget>[
            Text(
              name,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              tf(context, 'Registration Status: {status}', <String, Object?>{
                'status': t(context, switch (p?.registrationStatus) {
                  'REGISTERED' => 'Registered',
                  'REGISTRATION_INCOMPLETE' => 'Registration Incomplete',
                  _ => 'Not Registered',
                }),
              }),
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFFFFE3A6),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (p?.memberCode != null)
              Text(
                '${t(context, 'Personal ID:')} ${p!.memberCode}',
                style: const TextStyle(fontSize: 14, color: Color(0xFFFFE3A6)),
              ),
            if (p != null)
              Text(
                p.account.formattedMobile.isEmpty
                    ? t(context, 'Mobile number unavailable')
                    : p.account.formattedMobile,
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            if (p?.registrationIncomplete == true) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                tf(context, 'Display Name: {name}', <String, Object?>{
                  'name': p!.account.displayName,
                }),
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
              Text(
                tf(context, 'Address: {address}', <String, Object?>{
                  'address': p.address?.isNotEmpty == true
                      ? p.address!
                      : t(context, 'Not provided'),
                }),
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            ],
          ],
        ],
      ),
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
      style: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: Brand.maroon,
      ),
    );
  }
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
      leading: Icon(icon, color: Brand.maroon),
      title: Text(
        label,
        style: const TextStyle(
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
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Brand.inkMuted,
              ),
            ),
          const Icon(Icons.chevron_right_rounded, color: Brand.maroon),
        ],
      ),
      onTap: onTap,
    );
  }
}

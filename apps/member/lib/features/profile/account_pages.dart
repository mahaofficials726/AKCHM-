import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../../shared/widgets/password_rules.dart';
import '../../shared/widgets/tab_header.dart';
import '../auth/auth_repository.dart';
import 'profile_repository.dart';

/// Edit the account's display name, address and email.
class EditProfilePage extends ConsumerStatefulWidget {
  /// Creates the page.
  const EditProfilePage({super.key, required this.profile});

  /// Current values.
  final Profile profile;

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.profile.account.displayName,
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.profile.address ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.profile.account.email ?? '',
  );
  Map<String, String> _errors = const <String, String>{};
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _errors = const <String, String>{});
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final Profile updated = await ref
          .read(profileRepositoryProvider)
          .update(
            displayName: _name.text,
            address: _address.text,
            email: _email.text,
          );
      ref.read(profileProvider.notifier).setProfile(updated);
      await markProfileUpdated(ref, updated.account.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      showMessage(context, 'Profile updated.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: widget.profile.registrationIncomplete
          ? 'Complete Profile'
          : 'Edit Profile',
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            BrandTextField(
              key: const ValueKey<String>('profileDisplayName'),
              controller: _name,
              label: 'Display Name',
              hint: 'Enter your display name',
              icon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
              validator: tValidator(context, Validators.name),
              serverError: _errors['displayName'],
            ),
            const SizedBox(height: 14),
            BrandTextField(
              key: const ValueKey<String>('profileAddress'),
              controller: _address,
              label: 'Address',
              hint: 'Enter your address',
              icon: Icons.location_on_outlined,
              maxLines: 3,
              maxLength: 500,
              validator: (String? value) => (value ?? '').length > 500
                  ? t(context, 'Use at most 500 characters')
                  : null,
              serverError: _errors['address'],
            ),
            const SizedBox(height: 14),
            BrandTextField(
              key: const ValueKey<String>('profileEmail'),
              controller: _email,
              label: 'Email Address',
              hint: 'Email (optional)',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              validator: tValidator(context, Validators.optionalEmail),
              serverError: _errors['email'],
            ),
            const SizedBox(height: 8),
            InputDecorator(
              decoration: InputDecoration(
                labelText: t(context, 'Mobile Number'),
                filled: true,
                fillColor: Colors.white,
              ),
              child: Text(
                widget.profile.account.formattedMobile.isEmpty
                    ? t(context, 'Mobile number unavailable')
                    : widget.profile.account.formattedMobile,
                style: const TextStyle(fontSize: 15, color: Brand.ink),
              ),
            ),
            const SizedBox(height: 20),
            BrandButton(label: 'Save Changes', busy: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

/// Change the password of the signed-in member.
class ChangePasswordPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  Map<String, String> _errors = const <String, String>{};
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _errors = const <String, String>{});
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(_current.text, _next.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      showMessage(context, 'Password changed.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fieldErrors);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Change Password',
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            BrandTextField(
              controller: _current,
              label: 'Current Password',
              hint: 'Enter current password',
              icon: Icons.lock_outline_rounded,
              password: true,
              autofillHints: const <String>[AutofillHints.password],
              validator: tValidator(
                context,
                Validators.required('Enter your current password'),
              ),
              serverError: _errors['currentPassword'],
            ),
            const SizedBox(height: 14),
            BrandTextField(
              controller: _next,
              label: 'New Password',
              hint: 'Enter new password',
              icon: Icons.lock_outline_rounded,
              password: true,
              autofillHints: const <String>[AutofillHints.newPassword],
              validator: tValidator(context, Validators.newPassword),
              serverError: _errors['newPassword'],
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            BrandTextField(
              controller: _confirm,
              label: 'Confirm Password',
              hint: 'Re-enter new password',
              icon: Icons.lock_outline_rounded,
              password: true,
              textInputAction: TextInputAction.done,
              validator: tValidator(
                context,
                Validators.confirmPassword(() => _next.text),
              ),
            ),
            const SizedBox(height: 12),
            PasswordRules(password: _next.text),
            const SizedBox(height: 20),
            BrandButton(
              label: 'Change Password',
              busy: _busy,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Switches for push, SMS, email and announcement messages.
class NotificationSettingsPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const NotificationSettingsPage({super.key});

  @override
  ConsumerState<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState
    extends ConsumerState<NotificationSettingsPage> {
  late Future<Map<String, bool>> _load = ref
      .read(profileRepositoryProvider)
      .notificationPreferences();
  Map<String, bool>? _prefs;
  bool _saving = false;

  static const Map<String, (String, String)> _labels =
      <String, (String, String)>{
        'push': ('App notifications', 'Status updates on this phone'),
        'sms': ('SMS', 'Text messages to your mobile number'),
        'email': ('Email', 'Messages to your email address'),
        'announcements': (
          'Announcements',
          'News and events from the Mahasabha',
        ),
      };

  Future<void> _set(String key, bool value) async {
    final Map<String, bool> before = Map<String, bool>.of(_prefs!);
    setState(() {
      _prefs![key] = value;
      _saving = true;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .saveNotificationPreferences(_prefs!);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _prefs = before);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Notification Settings',
      child: FutureBuilder<Map<String, bool>>(
        future: _load,
        builder: (BuildContext context, AsyncSnapshot<Map<String, bool>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: Brand.maroon),
            );
          }
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _load = ref
                      .read(profileRepositoryProvider)
                      .notificationPreferences(),
                ),
                child: Text(
                  '${t(context, errorText(snap.error!))}\n${t(context, 'Tap to retry.')}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          _prefs ??= Map<String, bool>.of(snap.data!);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              for (final MapEntry<String, (String, String)> e
                  in _labels.entries)
                SwitchListTile(
                  activeThumbColor: Brand.maroon,
                  title: Text(
                    t(context, e.value.$1),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(t(context, e.value.$2)),
                  value: _prefs![e.key] ?? true,
                  onChanged: _saving ? null : (bool v) => _set(e.key, v),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  t(
                    context,
                    'One-time passwords (OTP) are always sent, whatever you choose here.',
                  ),
                  style: const TextStyle(fontSize: 13, color: Brand.inkMuted),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

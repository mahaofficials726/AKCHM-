import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/notices.dart';
import '../../shared/i18n.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../../shared/widgets/otp_field.dart';
import '../../shared/widgets/password_rules.dart';
import 'auth_repository.dart';

/// Screen 06: enter the OTP and choose a new password.
class ResetPasswordPage extends ConsumerStatefulWidget {
  /// Creates the reset-password screen.
  const ResetPasswordPage({super.key, required this.email, this.devCode});

  /// The email address the OTP was requested for.
  final String email;

  /// Development OTP, shown in debug builds.
  final String? devCode;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _otp = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => showDevOtp(context, widget.devCode),
    );
  }

  @override
  void dispose() {
    _otp.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: widget.email,
            code: _otp.text,
            newPassword: _password.text,
          );
      if (!mounted) return;
      // Same top notification as the rest of the app; the overlay outlives
      // this screen, which closes right after.
      final OverlayState overlay = Overlay.of(context, rootOverlay: true);
      final String text = t(
        context,
        'Password updated. Sign in with your new password.',
      );
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      showToastOn(overlay, text);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final String? code = await ref
          .read(authRepositoryProvider)
          .forgotPassword(widget.email);
      if (!mounted) return;
      showMessage(context, 'A new OTP has been sent.');
      showDevOtp(context, code);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AuthScaffold(
        title: t(context, 'Reset Password'),
        subtitle: 'Enter the OTP sent to your email and set a new password.',
        children: <Widget>[
          const FieldLabel('OTP'),
          OtpField(
            key: const ValueKey<String>('otp'),
            controller: _otp,
            validator: Validators.otp,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: BrandLink(
              label: t(context, 'Resend OTP'),
              onPressed: _resend,
            ),
          ),
          BrandTextField(
            key: const ValueKey<String>('password'),
            controller: _password,
            label: t(context, 'New Password'),
            hint: t(context, 'Enter new password'),
            icon: Icons.lock_outline_rounded,
            password: true,
            autofillHints: const <String>[AutofillHints.newPassword],
            validator: Validators.newPassword,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('confirm'),
            controller: _confirm,
            label: t(context, 'Confirm Password'),
            hint: t(context, 'Re-enter new password'),
            icon: Icons.lock_outline_rounded,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.newPassword],
            validator: Validators.confirmPassword(() => _password.text),
          ),
          const SizedBox(height: 12),
          PasswordRules(password: _password.text),
          const SizedBox(height: 16),
          BrandButton(
            key: const ValueKey<String>('submit'),
            label: t(context, 'Update Password'),
            busy: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

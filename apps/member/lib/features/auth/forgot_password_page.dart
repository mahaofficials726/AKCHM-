import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/notices.dart';
import '../../shared/i18n.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import 'auth_repository.dart';
import 'reset_password_page.dart';

/// Screen 05: ask for an OTP to reset the password.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  /// Creates the forgot-password screen.
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final String? code = await ref
          .read(authRepositoryProvider)
          .forgotPassword(_email.text);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResetPasswordPage(email: _email.text, devCode: code),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AuthScaffold(
        title: t(context, 'Forgot Password?'),
        subtitle:
            "Enter your registered email. We'll send an OTP to reset your password.",
        children: <Widget>[
          BrandTextField(
            key: const ValueKey<String>('email'),
            controller: _email,
            label: t(context, 'Email ID'),
            hint: t(context, 'Enter your registered email'),
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.email],
            validator: Validators.email,
          ),
          const SizedBox(height: 20),
          BrandButton(
            key: const ValueKey<String>('submit'),
            label: t(context, 'Send OTP'),
            busy: _busy,
            onPressed: _submit,
          ),
          const SizedBox(height: 8),
          Center(
            child: BrandLink(
              label: t(context, 'Back to Sign In'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

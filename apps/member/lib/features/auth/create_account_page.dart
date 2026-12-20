import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/navigation.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../../shared/widgets/password_rules.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';
import 'verify_mobile_page.dart';

/// Screen 04: register with a name, mobile number, email and password.
class CreateAccountPage extends ConsumerStatefulWidget {
  /// Creates the registration screen.
  const CreateAccountPage({super.key});

  @override
  ConsumerState<CreateAccountPage> createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends ConsumerState<CreateAccountPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _mobile = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  Map<String, String> _serverErrors = const <String, String>{};
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const <String, String>{});
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final RegisterResult result = await ref
          .read(authRepositoryProvider)
          .register(
            displayName: _name.text,
            mobile: _mobile.text,
            email: _email.text,
            password: _password.text,
          );
      if (!mounted) return;
      switch (result) {
        case Registered():
          ref.invalidate(profileProvider);
          goHome();
        case NeedsVerification(:final String mobile, :final String? devCode):
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  VerifyMobilePage(mobile: mobile, devCode: devCode),
            ),
          );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverErrors = e.fieldErrors);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clear(String key) {
    if (_serverErrors.containsKey(key)) {
      setState(
        () =>
            _serverErrors = Map<String, String>.of(_serverErrors)..remove(key),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AuthScaffold(
        title: t(context, 'Create an Account'),
        subtitle: t(context, 'Register to get started'),
        children: <Widget>[
          BrandTextField(
            key: const ValueKey<String>('name'),
            controller: _name,
            label: t(context, 'Full Name'),
            hint: t(context, 'Enter your full name'),
            icon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            autofillHints: const <String>[AutofillHints.name],
            validator: Validators.name,
            serverError: _serverErrors['displayName'],
            onChanged: (_) => _clear('displayName'),
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('mobile'),
            controller: _mobile,
            label: t(context, 'Mobile Number'),
            hint: t(context, 'Enter mobile number'),
            prefixText: '+91',
            keyboardType: TextInputType.phone,
            autofillHints: const <String>[
              AutofillHints.telephoneNumberNational,
            ],
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: Validators.mobile,
            serverError: _serverErrors['mobile'],
            onChanged: (_) => _clear('mobile'),
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('email'),
            controller: _email,
            label: t(context, 'Email Address'),
            hint: t(context, 'Enter email address'),
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            validator: Validators.email,
            serverError: _serverErrors['email'],
            onChanged: (_) => _clear('email'),
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('password'),
            controller: _password,
            label: t(context, 'Password'),
            hint: t(context, 'Enter password'),
            icon: Icons.lock_outline_rounded,
            password: true,
            autofillHints: const <String>[AutofillHints.newPassword],
            validator: Validators.newPassword,
            serverError: _serverErrors['password'],
            onChanged: (_) {
              _clear('password');
              setState(() {});
            },
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('confirm'),
            controller: _confirm,
            label: t(context, 'Confirm Password'),
            hint: t(context, 'Re-enter password'),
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
            label: t(context, 'Create Account'),
            busy: _busy,
            onPressed: _submit,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  t(context, 'Already have an account?'),
                  style: const TextStyle(fontSize: 14, color: Brand.ink),
                ),
              ),
              BrandLink(
                label: t(context, 'Sign In'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

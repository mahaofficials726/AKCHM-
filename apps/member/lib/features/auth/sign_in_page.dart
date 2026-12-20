import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/navigation.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../profile/policy_page.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';
import 'create_account_page.dart';
import 'forgot_password_page.dart';
import 'verify_mobile_page.dart';

/// Screen 03: sign in with a mobile number, Member ID or email and password.
class SignInPage extends ConsumerStatefulWidget {
  /// Creates the sign-in screen.
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _userId = TextEditingController();
  final TextEditingController _password = TextEditingController();
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () =>
        _open(const PolicyPage(keyword: 'terms', title: 'Terms & Conditions'));
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () =>
        _open(const PolicyPage(keyword: 'privacy', title: 'Privacy Policy'));
  bool _agreed = false;
  bool _agreeError = false;
  bool _busy = false;

  @override
  void dispose() {
    _userId.dispose();
    _password.dispose();
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final bool valid = _form.currentState!.validate();
    setState(() => _agreeError = !_agreed);
    if (!valid || !_agreed) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .login(_userId.text, _password.text);
      ref.invalidate(profileProvider);
      goHome();
    } on AccountNotVerified catch (e) {
      if (!mounted) return;
      showMessage(context, e.message);
      _open(VerifyMobilePage(mobile: e.mobile, devCode: e.devCode));
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    const TextStyle link = TextStyle(
      fontWeight: FontWeight.w700,
      color: Brand.maroon,
      decoration: TextDecoration.underline,
    );
    return Form(
      key: _form,
      child: AuthScaffold(
        title: t(context, 'Sign In'),
        subtitle: t(context, 'Access your ID account'),
        children: <Widget>[
          BrandTextField(
            key: const ValueKey<String>('userId'),
            controller: _userId,
            hint: t(context, 'Mobile number / Personal ID'),
            icon: Icons.person_outline_rounded,
            autofillHints: const <String>[AutofillHints.username],
            validator: Validators.required(
              t(context, 'Enter your mobile number or Personal ID'),
            ),
          ),
          const SizedBox(height: 12),
          BrandTextField(
            key: const ValueKey<String>('password'),
            controller: _password,
            hint: t(context, 'Password'),
            icon: Icons.lock_outline_rounded,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.password],
            validator: Validators.required(t(context, 'Enter your password')),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 44,
                height: 44,
                child: Checkbox(
                  key: const ValueKey<String>('agree'),
                  value: _agreed,
                  activeColor: Brand.maroon,
                  side: BorderSide(
                    color: _agreeError ? Brand.error : Brand.maroon,
                    width: 1.5,
                  ),
                  onChanged: (bool? value) => setState(() {
                    _agreed = value ?? false;
                    if (_agreed) _agreeError = false;
                  }),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text.rich(
                    TextSpan(
                      text: t(context, 'I agree to the '),
                      children: <InlineSpan>[
                        TextSpan(
                          text: t(context, 'Terms & Conditions'),
                          style: link,
                          recognizer: _terms,
                        ),
                        TextSpan(text: t(context, ' and ')),
                        TextSpan(
                          text: t(context, 'Privacy Policy'),
                          style: link,
                          recognizer: _privacy,
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_agreeError)
            Padding(
              padding: EdgeInsets.only(left: 14, top: 2),
              child: Text(
                t(
                  context,
                  'Accept the Terms & Conditions and Privacy Policy to sign in',
                ),
                style: TextStyle(fontSize: 13, color: Brand.error),
              ),
            ),
          const SizedBox(height: 14),
          BrandButton(
            key: const ValueKey<String>('submit'),
            label: t(context, 'Sign In'),
            busy: _busy,
            onPressed: _submit,
          ),
          const SizedBox(height: 4),
          Center(
            child: BrandLink(
              label: t(context, 'Forgot Password?'),
              onPressed: () => _open(const ForgotPasswordPage()),
            ),
          ),
          Text(
            t(context, 'OR'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Brand.ink,
            ),
          ),
          const SizedBox(height: 10),
          BrandOutlineButton(
            label: t(context, 'Continue with Google'),
            onPressed: () => showMessage(
              context,
              'Google sign-in will be available after the Google OAuth client is configured.',
            ),
          ),
          const SizedBox(height: 8),
          BrandLink(
            label: t(context, 'Use Demo Account'),
            onPressed: () => setState(() {
              _userId.text = '9845012301';
              _password.text = 'Member@2026';
              _agreed = true;
              _agreeError = false;
            }),
          ),
          Text(
            t(context, 'Demo: 9845012301  /  Member@2026'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Brand.inkMuted),
          ),
          const SizedBox(height: 8),
          BrandOutlineButton(
            label: t(context, 'Create an Account'),
            onPressed: () => _open(const CreateAccountPage()),
          ),
        ],
      ),
    );
  }
}

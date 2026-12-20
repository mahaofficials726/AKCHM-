import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';

/// Administrator sign-in (email and password), following the approved
/// reference screen: logo tile, "Welcome Back", labelled fields, one primary
/// button. The router sends the administrator on to the page they asked for.
class LoginPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'email', 'password'},
  );

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final String email = _email.text.trim();
    _form.clearAll();
    if (email.isEmpty) {
      _form.setFieldError('email', 'Enter your email address.');
    }
    if (_password.text.isEmpty) {
      _form.setFieldError('password', 'Enter your password.');
    }
    if (_form.hasErrors) return;
    final bool ok = await _form.run(
      () => ref
          .read(authControllerProvider.notifier)
          .signIn(email: email, password: _password.text),
    );
    if (ok) TextInput.finishAutofillContext();
    // On success the router redirects away from this page.
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final AuthState auth = ref.watch(authControllerProvider);
    final String? notice = auth is AuthSignedOut ? auth.notice : null;

    return Scaffold(
      backgroundColor: t.surface,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DmstSpacing.screen),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: AutofillGroup(
              child: ListenableBuilder(
                listenable: _form,
                builder: (BuildContext context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Center(child: BrandLogoTile()),
                    const SizedBox(height: 24),
                    Text(
                      'Welcome Back',
                      textAlign: TextAlign.center,
                      style: DmstTypography.headline.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sign in to continue.',
                      textAlign: TextAlign.center,
                      style: DmstTypography.body.copyWith(
                        fontSize: 14,
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (_form.message != null) ...<Widget>[
                      AdminInlineError(_form.message),
                      const SizedBox(height: 16),
                    ] else if (notice != null) ...<Widget>[
                      AdminInlineError(notice, info: true),
                      const SizedBox(height: 16),
                    ],
                    DmstTextField(
                      controller: _email,
                      label: 'Email',
                      hint: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const <String>[
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      autofocus: true,
                      enabled: !_form.submitting,
                      errorText: _form['email'],
                      onChanged: (_) => _form.clear('email'),
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    const SizedBox(height: 16),
                    DmstTextField(
                      controller: _password,
                      focusNode: _passwordFocus,
                      label: 'Password',
                      hint: 'Enter your password',
                      password: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const <String>[AutofillHints.password],
                      enabled: !_form.submitting,
                      errorText: _form['password'],
                      onChanged: (_) => _form.clear('password'),
                      onSubmitted: (_) => _signIn(),
                    ),
                    const SizedBox(height: 24),
                    DmstButton(
                      label: 'Sign in',
                      fullWidth: true,
                      loading: _form.submitting,
                      onPressed: _signIn,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Forgot your password? Ask an administrator who manages roles to reset it.',
                      textAlign: TextAlign.center,
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

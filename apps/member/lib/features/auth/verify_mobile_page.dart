import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/navigation.dart';
import '../../shared/notices.dart';
import '../../shared/i18n.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../../shared/widgets/otp_field.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';

/// Confirms a new account's mobile number with the OTP sent to it.
class VerifyMobilePage extends ConsumerStatefulWidget {
  /// Creates the screen.
  const VerifyMobilePage({super.key, required this.mobile, this.devCode});

  /// Number the OTP was sent to.
  final String mobile;

  /// Development OTP, shown in debug builds.
  final String? devCode;

  @override
  ConsumerState<VerifyMobilePage> createState() => _VerifyMobilePageState();
}

class _VerifyMobilePageState extends ConsumerState<VerifyMobilePage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _otp = TextEditingController();
  bool _busy = false;
  int _wait = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => showDevOtp(context, widget.devCode),
    );
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .verifyAccount(widget.mobile, _otp.text);
      ref.invalidate(profileProvider);
      goHome();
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
          .resendOtp(widget.mobile, passwordReset: false);
      if (!mounted) return;
      _startTimer();
      showMessage(context, 'A new OTP has been sent.');
      showDevOtp(context, code);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String last4 = widget.mobile.length >= 4
        ? widget.mobile.substring(widget.mobile.length - 4)
        : widget.mobile;
    return Form(
      key: _form,
      child: AuthScaffold(
        title: t(context, 'Verify Mobile'),
        subtitle: tf(
          context,
          'Enter the 6-digit OTP sent to {mobile}.',
          <String, Object?>{'mobile': '+91 ******$last4'},
        ),
        children: <Widget>[
          const FieldLabel('OTP'),
          OtpField(
            key: const ValueKey<String>('otp'),
            controller: _otp,
            validator: Validators.otp,
          ),
          const SizedBox(height: 20),
          BrandButton(
            key: const ValueKey<String>('submit'),
            label: t(context, 'Verify'),
            busy: _busy,
            onPressed: _verify,
          ),
          const SizedBox(height: 8),
          Center(
            child: _wait > 0
                ? Text(
                    'Resend OTP in $_wait s',
                    style: const TextStyle(fontSize: 14),
                  )
                : BrandLink(
                    label: t(context, 'Resend OTP'),
                    onPressed: _resend,
                  ),
          ),
        ],
      ),
    );
  }
}

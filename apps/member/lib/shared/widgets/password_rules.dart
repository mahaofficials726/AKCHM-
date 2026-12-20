import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import '../validators.dart';

/// The three password rules, each ticked green once [password] meets it.
class PasswordRules extends StatelessWidget {
  /// Creates the rules box.
  const PasswordRules({super.key, required this.password});

  /// The password typed so far.
  final String password;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: Brand.successSurface,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: Column(
        children: <Widget>[
          _Rule(
            text: tf(context, 'Minimum {count} characters', <String, Object?>{
              'count': Validators.passwordMinLength,
            }),
            met: Validators.hasMinLength(password),
          ),
          _Rule(
            text: t(context, 'At least one number'),
            met: Validators.hasNumber(password),
          ),
          _Rule(
            text: t(context, 'At least one uppercase letter'),
            met: Validators.hasUppercase(password),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.text, required this.met});

  final String text;
  final bool met;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${t(context, text)}, ${t(context, met ? 'met' : 'not met')}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            Icon(
              met ? Icons.check_rounded : Icons.circle_outlined,
              size: 18,
              color: met ? Brand.success : Brand.inkMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t(context, text),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: met ? Brand.ink : Brand.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

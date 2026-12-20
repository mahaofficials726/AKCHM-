import 'package:flutter/material.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/brand_button.dart';
import 'registration_models.dart';

/// Shown after a registration is submitted.
class RegistrationSuccessPage extends StatelessWidget {
  /// Creates the page.
  const RegistrationSuccessPage({
    super.key,
    required this.result,
    required this.name,
  });

  /// What the server issued.
  final SubmitResult result;

  /// Person registered.
  final String name;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              t(context, k),
              style: const TextStyle(fontSize: 15, color: Brand.inkMuted),
            ),
          ),
          Expanded(
            flex: 3,
            child: SelectableText(
              v,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Brand.ink,
              ),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: Brand.cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 84,
                    color: Brand.success,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t(context, 'Registration Submitted'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamilyFallback: Brand.serifFallback,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Brand.maroon,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tf(
                      context,
                      'Thank you. The registration of {name} has been sent to the office for review. You can follow its status under Registrations.',
                      <String, Object?>{'name': name},
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: Brand.ink,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                      border: Border.all(color: const Color(0xFFEBD9D3)),
                    ),
                    child: Column(
                      children: <Widget>[
                        row('Application No.', result.regNo),
                        const Divider(height: 1),
                        row('Personal ID', result.memberCode),
                        const Divider(height: 1),
                        row('Family ID', result.familyCode),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      context,
                      'Keep your Personal ID. You can also use it to sign in.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Brand.inkMuted),
                  ),
                  const SizedBox(height: 24),
                  BrandButton(
                    label: 'Done',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

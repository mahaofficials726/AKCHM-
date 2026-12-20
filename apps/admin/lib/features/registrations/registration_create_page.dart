import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_form.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

/// New registration — `/registrations/new`. Officer-assisted registration of
/// one person: the head of a new family, or a member added to an existing
/// family (`/registrations/new?family=<Family ID>` starts in that mode).
///
/// The API registers one person per request, so a whole family is entered
/// one member after another: after each submission the officer can add the
/// next member to the same family.
class RegistrationCreatePage extends ConsumerStatefulWidget {
  /// Creates the page.
  const RegistrationCreatePage({super.key});

  @override
  ConsumerState<RegistrationCreatePage> createState() =>
      _RegistrationCreatePageState();
}

class _RegistrationCreatePageState
    extends ConsumerState<RegistrationCreatePage> {
  CreatedRegistration? _created;
  String? _familyCode;
  bool _readUrl = false;
  int _formNo = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readUrl) return;
    _readUrl = true;
    final String? family = GoRouterState.of(
      context,
    ).uri.queryParameters['family'];
    if (family != null && family.trim().isNotEmpty) {
      _familyCode = family.trim().toUpperCase();
    }
  }

  void _startNext({String? familyCode}) => setState(() {
    _created = null;
    _familyCode = familyCode;
    _formNo++;
  });

  @override
  Widget build(BuildContext context) {
    final AsyncValue<RegistrationConfig> config = ref.watch(
      registrationConfigProvider,
    );
    final CreatedRegistration? created = _created;
    return AdminPage(
      title: 'New registration',
      subtitle: created != null
          ? null
          : 'Register a person on their behalf. Fields follow the '
                'organisation\'s registration field settings.',
      maxWidth: 960,
      child: created != null
          ? _CreatedView(
              created: created,
              onAddMember: created.familyCode == null
                  ? null
                  : () => _startNext(familyCode: created.familyCode),
              onNewFamily: () => _startNext(),
            )
          : AsyncValueView<RegistrationConfig>(
              value: config,
              what: 'the registration form',
              loadingLabel: 'Loading the registration form',
              onRetry: () => ref.invalidate(registrationConfigProvider),
              data: (RegistrationConfig c) => RegistrationForm(
                key: ValueKey<int>(_formNo),
                config: c,
                initialFamilyCode: _familyCode,
                onCancel: () => context.go(
                  _familyCode == null
                      ? '/registrations'
                      : '/families/${Uri.encodeComponent(_familyCode!)}',
                ),
                onCreated: (CreatedRegistration r) =>
                    setState(() => _created = r),
              ),
            ),
    );
  }
}

class _CreatedView extends StatelessWidget {
  const _CreatedView({
    required this.created,
    required this.onAddMember,
    required this.onNewFamily,
  });

  final CreatedRegistration created;
  final VoidCallback? onAddMember;
  final VoidCallback onNewFamily;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AdminPanel(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.circleCheck, color: t.success, size: 22),
                  const SizedBox(width: DmstSpacing.xs),
                  Expanded(
                    child: Text(
                      'Registration submitted',
                      style: DmstTypography.title2.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DmstSpacing.xs),
              Text(
                'It now waits for review. The mobile number must be '
                'verified before another officer can verify and approve it.',
                style: DmstTypography.body.copyWith(color: t.textSecondary),
              ),
              const SizedBox(height: DmstSpacing.lg),
              DmstDescriptionList(
                columns: 3,
                items: <DmstKeyValue>[
                  DmstKeyValue(
                    label: 'Registration ID',
                    child: DmstIdBadge(
                      id: created.regNo,
                      label: 'Registration ID',
                    ),
                  ),
                  if (created.memberCode != null)
                    DmstKeyValue(
                      label: 'Member ID',
                      child: DmstIdBadge(
                        id: created.memberCode!,
                        label: 'Member ID',
                      ),
                    ),
                  if (created.familyCode != null)
                    DmstKeyValue(
                      label: 'Family ID',
                      child: DmstIdBadge(
                        id: created.familyCode!,
                        label: 'Family ID',
                      ),
                    ),
                ],
              ),
              for (final RegWarning w in created.warnings) ...<Widget>[
                const SizedBox(height: DmstSpacing.md),
                DmstBanner(
                  tone: DmstTone.warning,
                  title: enumLabel(w.code),
                  message: w.refs.isEmpty
                      ? w.message
                      : '${w.message} See ${w.refs.join(', ')}.',
                ),
              ],
              const SizedBox(height: DmstSpacing.xl),
              Wrap(
                spacing: DmstSpacing.xs,
                runSpacing: DmstSpacing.xs,
                children: <Widget>[
                  DmstButton(
                    label: 'Open registration',
                    size: DmstButtonSize.md,
                    onPressed: () =>
                        context.go('/registrations/${created.registrationId}'),
                  ),
                  if (onAddMember != null)
                    DmstButton.secondary(
                      label: 'Add another member to this family',
                      icon: LucideIcons.userPlus,
                      size: DmstButtonSize.md,
                      onPressed: onAddMember,
                    ),
                  DmstButton.text(
                    label: 'Register a new family',
                    onPressed: onNewFamily,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

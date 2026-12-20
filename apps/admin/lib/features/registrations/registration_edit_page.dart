import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_form.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_widgets.dart';

/// Edit registration — `/registrations/:id/edit`. Changes the member's
/// details with a recorded reason; the family address cannot be changed
/// through the API.
class RegistrationEditPage extends ConsumerStatefulWidget {
  /// Creates the page for the registration [id].
  const RegistrationEditPage({super.key, required this.id});

  /// Registration record id.
  final String id;

  @override
  ConsumerState<RegistrationEditPage> createState() =>
      _RegistrationEditPageState();
}

class _RegistrationEditPageState extends ConsumerState<RegistrationEditPage> {
  /// The record as first loaded: a background refresh must not reset what
  /// the officer is typing.
  RegistrationDetail? _loaded;

  void _back() => context.go('/registrations/${widget.id}');

  @override
  Widget build(BuildContext context) {
    final AsyncValue<RegistrationDetail> value = ref.watch(
      registrationDetailProvider(widget.id),
    );
    final AsyncValue<RegistrationConfig> config = ref.watch(
      registrationConfigProvider,
    );
    _loaded ??= value.valueOrNull;
    final RegistrationDetail? r = _loaded;

    return AdminPage(
      title: r == null ? 'Edit registration' : 'Edit registration ${r.regNo}',
      subtitle: r == null
          ? null
          : '${r.member.fullName}, Member ID ${r.member.memberCode}',
      titleTrailing: r == null ? null : DmstStatusChip(r.status),
      maxWidth: 960,
      child: r == null
          ? RegRecordView<RegistrationDetail>(
              value: value,
              what: 'this registration',
              onRetry: () =>
                  ref.invalidate(registrationDetailProvider(widget.id)),
              missingTitle: 'This registration does not exist',
              backLabel: 'Go to all registrations',
              backPath: '/registrations',
              data: (RegistrationDetail _) => const SizedBox.shrink(),
            )
          : _content(r, config),
    );
  }

  Widget _content(RegistrationDetail r, AsyncValue<RegistrationConfig> config) {
    final Widget back = DmstButton.secondary(
      label: 'Back to the registration',
      size: DmstButtonSize.md,
      onPressed: _back,
    );
    if (r.status == 'REJECTED') {
      return AdminEmptyView(
        icon: LucideIcons.lock,
        title: 'A rejected registration cannot be edited',
        message: 'Register the person again if the rejection was a mistake.',
        action: back,
      );
    }
    // Saving sends the whole member, and the server stores what it gets:
    // a masked mobile or email would overwrite the real one.
    final MemberDto m = r.member;
    final bool masked =
        DmstMask.isMasked(m.mobile) ||
        (m.email != null && m.email!.contains('•'));
    if (masked) {
      return AdminEmptyView(
        icon: LucideIcons.lock,
        title: 'You cannot edit this registration',
        message:
            'Editing needs access to the member\'s mobile number and email '
            'address, which your role hides. Ask an administrator who '
            'manages roles to give you access to contact details.',
        action: back,
      );
    }
    return AsyncValueView<RegistrationConfig>(
      value: config,
      what: 'the registration form',
      loadingLabel: 'Loading the registration form',
      onRetry: () => ref.invalidate(registrationConfigProvider),
      data: (RegistrationConfig c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (r.status == 'APPROVED') ...<Widget>[
            const DmstBanner(
              tone: DmstTone.warning,
              message:
                  'This registration is already approved. Changes apply to '
                  'the active member record and are kept in its history.',
            ),
            const SizedBox(height: DmstSpacing.md),
          ],
          AdminInlineError(
            'Family ${r.familyCode ?? ''} at '
            '${addressText(m.location) ?? 'an unrecorded address'}. '
            'The family and its address cannot be changed here.',
            info: true,
          ),
          const SizedBox(height: DmstSpacing.md),
          RegistrationForm(
            config: c,
            existing: r,
            onCancel: _back,
            onSaved: _back,
          ),
        ],
      ),
    );
  }
}

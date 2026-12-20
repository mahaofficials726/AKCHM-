import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/form_widgets.dart';
import '../../shared/widgets/tab_header.dart';
import 'registration_detail_page.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_wizard_page.dart';

enum _Filter { all, draft, submitted, approved, rejected }

/// "My Registrations": drafts and submitted registrations with their status.
class MyRegistrationsTab extends ConsumerStatefulWidget {
  /// Creates the tab.
  const MyRegistrationsTab({super.key});

  @override
  ConsumerState<MyRegistrationsTab> createState() => _MyRegistrationsTabState();
}

class _MyRegistrationsTabState extends ConsumerState<MyRegistrationsTab> {
  _Filter _filter = _Filter.all;

  static bool _matches(_Filter f, RegistrationSummary r) => switch (f) {
    _Filter.all => true,
    _Filter.draft => r.status == RegStatus.draft,
    _Filter.submitted =>
      r.status == RegStatus.submitted ||
          r.status == RegStatus.verified ||
          r.status == RegStatus.correction,
    _Filter.approved => r.status == RegStatus.approved,
    _Filter.rejected => r.status == RegStatus.rejected,
  };

  Future<void> _open(RegistrationSummary r) async {
    final NavigatorState nav = Navigator.of(context);
    if (r.draft != null) {
      await nav.push(
        MaterialPageRoute<void>(
          builder: (_) => RegistrationWizardPage(draft: r.draft),
        ),
      );
    } else {
      await nav.push(
        MaterialPageRoute<void>(
          builder: (_) => RegistrationDetailPage(id: r.id),
        ),
      );
    }
    ref.invalidate(myRegistrationsProvider);
  }

  Future<void> _deleteDraft(RegistrationSummary r) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(t(context, 'Delete draft?')),
        content: Text(
          tf(
            context,
            'The draft for {name} will be removed.',
            <String, Object?>{'name': t(context, r.memberName)},
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t(context, 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.maroon),
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(context, 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(registrationRepositoryProvider).deleteDraft(r.id);
      ref.invalidate(myRegistrationsProvider);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _new() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RegistrationWizardPage()),
    );
    ref.invalidate(myRegistrationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<RegistrationSummary>> list = ref.watch(
      myRegistrationsProvider,
    );
    return Scaffold(
      backgroundColor: Brand.cream,
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('newRegistration'),
        backgroundColor: Brand.maroon,
        foregroundColor: Colors.white,
        onPressed: _new,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(t(context, 'New Registration')),
      ),
      body: Column(
        children: <Widget>[
          const TabHeader(
            title: 'My Registrations',
            subtitle: 'Track your applications',
          ),
          Expanded(
            child: RefreshIndicator(
              color: Brand.maroon,
              onRefresh: () => ref.refresh(myRegistrationsProvider.future),
              child: list.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Brand.maroon),
                ),
                error: (Object e, _) => _Message(
                  icon: Icons.cloud_off_rounded,
                  text: t(context, errorText(e)),
                  action: t(context, 'Retry'),
                  onAction: () => ref.invalidate(myRegistrationsProvider),
                ),
                data: (List<RegistrationSummary> all) {
                  if (all.isEmpty) {
                    return _Message(
                      icon: Icons.assignment_outlined,
                      text: t(
                        context,
                        'No registrations yet. Register yourself and other people in your family to receive your Personal ID.',
                      ),
                      action: t(context, 'Start Registration'),
                      onAction: _new,
                    );
                  }
                  int count(_Filter f) => all
                      .where((RegistrationSummary r) => _matches(f, r))
                      .length;
                  final List<RegistrationSummary> shown = all
                      .where((RegistrationSummary r) => _matches(_filter, r))
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: <Widget>[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (final (_Filter f, String label)
                                in <(_Filter, String)>[
                                  (_Filter.all, 'All'),
                                  (_Filter.draft, 'Draft'),
                                  (_Filter.submitted, 'Submitted'),
                                  (_Filter.approved, 'Approved'),
                                  (_Filter.rejected, 'Rejected'),
                                ])
                              if (f == _Filter.all || count(f) > 0)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(
                                      '${t(context, label)} (${count(f)})',
                                    ),
                                    selected: _filter == f,
                                    selectedColor: Brand.maroon,
                                    backgroundColor: Colors.white,
                                    showCheckmark: false,
                                    labelStyle: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _filter == f
                                          ? Colors.white
                                          : Brand.maroon,
                                    ),
                                    side: const BorderSide(color: Brand.maroon),
                                    onSelected: (_) =>
                                        setState(() => _filter = f),
                                  ),
                                ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final RegistrationSummary r in shown) ...<Widget>[
                        _RegistrationCard(
                          r: r,
                          onTap: () => _open(r),
                          onDelete: r.draft == null
                              ? null
                              : () => _deleteDraft(r),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Colours of a status chip.
(Color, Color) statusColors(RegStatus s) => switch (s) {
  RegStatus.approved => (const Color(0xFFE3F1E1), Brand.success),
  RegStatus.rejected => (const Color(0xFFFBE3E1), Brand.error),
  RegStatus.correction => (const Color(0xFFFFF0D6), const Color(0xFF9A5B00)),
  RegStatus.draft => (const Color(0xFFFFF0D6), const Color(0xFF9A5B00)),
  _ => (const Color(0xFFE2EAF8), const Color(0xFF2453A6)),
};

/// Small rounded status label.
class StatusChip extends StatelessWidget {
  /// Creates the chip.
  const StatusChip(this.status, {super.key});

  /// Status shown.
  final RegStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = statusColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
      ),
      child: Text(
        t(context, status.label),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.r,
    required this.onTap,
    this.onDelete,
  });

  final RegistrationSummary r;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final String when = r.date == null
        ? ''
        : DateField.format(r.date!.toLocal());
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            border: Border.all(color: const Color(0xFFEBD9D3)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            r.regNo ?? t(context, 'Draft'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Brand.maroon,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(r.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${t(context, r.title)} · ${t(context, r.memberName)}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: Brand.ink,
                      ),
                    ),
                    if (r.memberCode != null)
                      Text(
                        '${t(context, 'Personal ID')} ${r.memberCode}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Brand.ink,
                        ),
                      ),
                    if (when.isNotEmpty)
                      Text(
                        tf(
                          context,
                          r.status == RegStatus.draft
                              ? 'Last saved on {date}'
                              : 'Submitted on {date}',
                          <String, Object?>{'date': when},
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Brand.inkMuted,
                        ),
                      ),
                    if (r.reason != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          r.reason!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Brand.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: t(context, 'Delete draft'),
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Brand.inkMuted,
                  ),
                ),
              const Icon(Icons.chevron_right_rounded, color: Brand.maroon),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: <Widget>[
        const SizedBox(height: 40),
        Icon(icon, size: 56, color: Brand.maroon),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, height: 1.45, color: Brand.ink),
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.maroon),
            onPressed: onAction,
            child: Text(action),
          ),
        ),
      ],
    );
  }
}

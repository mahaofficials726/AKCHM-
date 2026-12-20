import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'approval_models.dart';

/// Warnings the reviewer must look at before deciding (possible duplicates,
/// a mobile number used elsewhere), with the member IDs to compare against.
class ReviewWarningsPanel extends StatelessWidget {
  /// Creates the panel.
  const ReviewWarningsPanel({
    super.key,
    required this.warnings,
    required this.canOpenMembers,
  });

  /// Warnings of the registration.
  final List<ReviewWarning> warnings;

  /// True when the officer may open member records.
  final bool canOpenMembers;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.warningSoft,
        borderRadius: DmstRadius.brLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.triangleAlert, size: 20, color: t.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  warnings.length == 1
                      ? 'Check this before deciding'
                      : 'Check these ${warnings.length} things before deciding',
                  style: DmstTypography.title3.copyWith(color: t.textPrimary),
                ),
              ),
            ],
          ),
          for (final ReviewWarning w in warnings) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              w.title,
              style: DmstTypography.bodyStrong.copyWith(color: t.textPrimary),
            ),
            const SizedBox(height: 2),
            Text(
              w.message,
              style: DmstTypography.body.copyWith(color: t.textPrimary),
            ),
            if (w.refs.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Compare with',
                    style: DmstTypography.caption.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                  for (final String code in w.refs) ...<Widget>[
                    DmstIdBadge(id: code, label: 'Member ID'),
                    if (canOpenMembers)
                      DmstLink(
                        'Open member',
                        onTap: () => context.go('/members/$code'),
                      ),
                  ],
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Applicant details as submitted.
class ApplicantPanel extends StatelessWidget {
  /// Creates the panel.
  const ApplicantPanel({super.key, required this.record});

  /// The registration.
  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final ReviewMember m = record.member;
    List<Widget> group(String title, List<DmstKeyValue> items) => <Widget>[
      const SizedBox(height: 20),
      Text(
        title,
        style: DmstTypography.title3.copyWith(color: context.dmst.textPrimary),
      ),
      const SizedBox(height: 12),
      DmstDescriptionList(columns: 3, items: items),
    ];

    return AdminPanel(
      title: 'Applicant',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Identity',
            style: DmstTypography.title3.copyWith(
              color: context.dmst.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          DmstDescriptionList(
            columns: 3,
            items: <DmstKeyValue>[
              DmstKeyValue(label: 'Sl No', value: m.serialNo?.toString()),
              DmstKeyValue(
                label: 'Member ID',
                child: m.memberCode == null
                    ? null
                    : DmstIdBadge(id: m.memberCode!, label: 'Member ID'),
              ),
              DmstKeyValue(label: 'Full name', value: m.fullName),
              DmstKeyValue(
                label: 'Father / husband name',
                value: m.fatherOrGuardianName,
              ),
              DmstKeyValue(label: 'Gender', value: m.gender),
              DmstKeyValue(
                label: 'Date of birth / Age',
                value: m.dateOfBirthLabel,
              ),
              DmstKeyValue(label: 'Caste', value: m.casteCategory),
              DmstKeyValue(label: 'Gotra / Bedagu', value: m.gotraText),
              DmstKeyValue(label: 'Aadhaar', value: m.aadhaar ?? 'Not given'),
            ],
          ),
          ...group('Contact', <DmstKeyValue>[
            DmstKeyValue(
              label: 'Mobile number',
              value: m.mobile == null
                  ? 'Not given'
                  : DmstMask.mobileDisplay(m.mobile),
              copyable: m.mobile != null && !DmstMask.isMasked(m.mobile),
            ),
            DmstKeyValue(
              label: 'Mobile verification',
              child: DmstStatusChip(
                m.contactVerification,
                label: m.contactVerified ? 'Verified by code' : 'Not verified',
              ),
            ),
            DmstKeyValue(label: 'Email', value: m.email ?? 'Not given'),
            DmstKeyValue(label: 'Postal address', value: m.postalAddress),
            DmstKeyValue(
              label: 'Identity verification',
              child: DmstStatusChip(
                m.identityVerification,
                label: switch (m.identityVerification) {
                  'VERIFIED' => 'Verified',
                  'FAILED' => 'Check failed',
                  'PENDING' => 'Not checked yet',
                  _ => 'Not required',
                },
              ),
            ),
          ]),
          ...group('Native place', <DmstKeyValue>[
            DmstKeyValue(label: 'District', value: m.nativeDistrict),
            DmstKeyValue(label: 'Taluk', value: m.nativeTaluk),
            DmstKeyValue(label: 'Gram panchayat', value: m.nativeGramPanchayat),
            DmstKeyValue(label: 'Village', value: m.nativeVillage),
          ]),
          ...group('Present place', <DmstKeyValue>[
            DmstKeyValue(label: 'District', value: m.district),
            DmstKeyValue(label: 'Taluk', value: m.taluk),
            DmstKeyValue(label: 'Gram panchayat', value: m.gramPanchayat),
            DmstKeyValue(label: 'Village', value: m.village),
            DmstKeyValue(label: 'Address', value: m.addressLine),
            DmstKeyValue(label: 'PIN code', value: m.pincode),
          ]),
          ...group('Education and work', <DmstKeyValue>[
            DmstKeyValue(label: 'Qualification', value: m.education),
            DmstKeyValue(label: 'Job', value: m.occupation),
          ]),
          ...group('Family and marriage', <DmstKeyValue>[
            DmstKeyValue(
              label: 'Relationship to head',
              value: m.isHead ? 'Head of family' : m.relationship,
            ),
            DmstKeyValue(label: 'Marital status', value: m.maritalStatus),
            DmstKeyValue(
              label: 'Date of marriage',
              value: m.dateOfMarriage == null
                  ? null
                  : DmstFormat.date(m.dateOfMarriage),
            ),
          ]),
          ...group('Property', <DmstKeyValue>[
            DmstKeyValue(
              label: 'Agriculture land',
              value: m.agricultureLandText,
            ),
            DmstKeyValue(label: 'Own site', value: m.ownSiteText),
            DmstKeyValue(label: 'Own building', value: m.ownBuildingText),
            if (m.oldPropertyOwnership != null)
              DmstKeyValue(
                label: 'Property ownership (earlier form)',
                value: m.oldPropertyOwnership,
              ),
          ]),
          ...group('Other', <DmstKeyValue>[
            DmstKeyValue(label: 'RD No.', value: m.rdNumber),
            DmstKeyValue(label: 'Remarks', value: m.remarks),
          ]),
        ],
      ),
    );
  }
}

/// The applicant's family: who is in it and where each registration stands.
class FamilyPanel extends StatelessWidget {
  /// Creates the panel.
  const FamilyPanel({super.key, required this.record});

  /// The registration.
  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<FamilyMemberRef> members = record.familyMembers;
    return AdminPanel(
      title: 'Family',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (record.familyCode != null)
                DmstIdBadge(id: record.familyCode!, label: 'Family ID'),
              Text(
                record.type == 'NEW_FAMILY'
                    ? 'This registration creates the family.'
                    : 'This registration adds a member to the family.',
                style: DmstTypography.body.copyWith(color: t.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (members.isEmpty)
            Text(
              'No other members are recorded in this family.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          else
            for (final FamilyMemberRef m in members)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: <Widget>[
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          m.fullName,
                          style: DmstTypography.bodyStrong.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        Text(
                          <String>[
                            m.isHead
                                ? 'Head of family'
                                : (m.relationship ?? 'Member'),
                            if (m.memberCode != null) m.memberCode!,
                          ].join(', '),
                          style: DmstTypography.caption.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        if (m.registrationStatus != null)
                          DmstStatusChip(m.registrationStatus!),
                        if (m.registrationId == record.id)
                          Text(
                            'This registration',
                            style: DmstTypography.caption.copyWith(
                              color: t.textSecondary,
                            ),
                          )
                        else if (m.registrationId != null)
                          DmstLink(
                            'Review this member',
                            onTap: () =>
                                context.go('/approvals/${m.registrationId}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Internal notes between officers. Never shown to members.
class NotesPanel extends StatelessWidget {
  /// Creates the panel.
  const NotesPanel({super.key, required this.notes, this.onAdd});

  /// Notes, newest first.
  final List<HistoryEntry> notes;

  /// Opens the add-note dialog; null hides the button.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstSectionHeader(
            title: 'Internal notes',
            subtitle: 'Seen by officers only, never by the family.',
            trailing: onAdd == null
                ? null
                : DmstButton.text(
                    label: 'Add note',
                    icon: LucideIcons.plus,
                    size: DmstButtonSize.sm,
                    onPressed: onAdd,
                  ),
          ),
          const SizedBox(height: 12),
          if (notes.isEmpty)
            Text(
              onAdd == null
                  ? 'No notes have been written for this registration.'
                  : 'No notes yet. Add one to tell the next officer what you '
                        'found.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          else
            for (final HistoryEntry n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.isDark ? t.surfaceRaised : t.background,
                    borderRadius: DmstRadius.brMd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SelectableText(
                        n.reason ?? '',
                        style: DmstTypography.body.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${n.by}, ${DmstFormat.dateTime(n.at)}',
                        style: DmstTypography.caption.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Review history, newest first (internal notes are in [NotesPanel]).
class HistoryPanel extends StatelessWidget {
  /// Creates the panel.
  const HistoryPanel({super.key, required this.history});

  /// Every history entry of the registration.
  final List<HistoryEntry> history;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<HistoryEntry> entries = history
        .where((HistoryEntry h) => !h.isNote)
        .toList(growable: false);
    return AdminPanel(
      title: 'History',
      child: entries.isEmpty
          ? Text(
              'Nothing has happened to this registration yet.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < entries.length; i++)
                  _HistoryRow(entry: entries[i], last: i == entries.length - 1),
              ],
            ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.last});

  final HistoryEntry entry;
  final bool last;

  DmstTone get _tone => switch (entry.action) {
    'APPROVED' || 'VERIFIED' || 'CONTACT_VERIFIED' => DmstTone.success,
    'REJECTED' => DmstTone.danger,
    'CORRECTION_REQUESTED' => DmstTone.warning,
    'SUBMITTED' || 'RESUBMITTED' => DmstTone.info,
    _ => DmstTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Column(
              children: <Widget>[
                Container(
                  margin: const EdgeInsets.only(top: 5),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _tone.color(t),
                    shape: BoxShape.circle,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.only(top: 4),
                      color: t.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    entry.title,
                    style: DmstTypography.bodyStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                  Text(
                    'By ${entry.by} on ${DmstFormat.dateTime(entry.at)}',
                    style: DmstTypography.caption.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                  if (entry.reason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SelectableText(
                        entry.reason!,
                        style: DmstTypography.body.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                  for (final FieldChange c in entry.changes)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        c.opaque
                            ? '${c.label} changed'
                            : '${c.label}: changed from '
                                  '"${c.fromText ?? 'empty'}" to '
                                  '"${c.toText ?? 'empty'}"',
                        style: DmstTypography.body.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The steps a registration passes through, with where this one stands.
/// A real sequence, so the steps are numbered.
class WorkflowSteps extends StatelessWidget {
  /// Creates the list.
  const WorkflowSteps({super.key, required this.record});

  /// The registration.
  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final ReviewRecord r = record;
    final bool decided = r.isFinal;
    final bool verified =
        r.status == 'VERIFIED' ||
        r.history.any((HistoryEntry h) => h.action == 'VERIFIED');
    final List<(String, String, DmstTone)> steps = <(String, String, DmstTone)>[
      (
        'Submitted',
        r.status == 'CORRECTION_REQUESTED' ? 'Sent back' : 'Done',
        r.status == 'CORRECTION_REQUESTED'
            ? DmstTone.warning
            : DmstTone.success,
      ),
      if (r.requireContactVerification)
        (
          'Mobile number verified',
          r.member.contactVerified ? 'Done' : 'Waiting',
          r.member.contactVerified ? DmstTone.success : DmstTone.warning,
        ),
      if (r.identityVerificationEnabled)
        (
          'Identity verified',
          switch (r.member.identityVerification) {
            'VERIFIED' => 'Done',
            'FAILED' => 'Failed',
            _ => 'Waiting',
          },
          switch (r.member.identityVerification) {
            'VERIFIED' => DmstTone.success,
            'FAILED' => DmstTone.danger,
            _ => DmstTone.warning,
          },
        ),
      (
        'Details verified by an officer',
        verified ? 'Done' : (decided ? 'Skipped' : 'Optional'),
        verified ? DmstTone.success : DmstTone.neutral,
      ),
      (
        'Decision',
        switch (r.status) {
          'APPROVED' => 'Approved',
          'REJECTED' => 'Rejected',
          _ => 'Waiting',
        },
        switch (r.status) {
          'APPROVED' => DmstTone.success,
          'REJECTED' => DmstTone.danger,
          _ => DmstTone.neutral,
        },
      ),
    ];
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 24,
                  child: Text(
                    '${i + 1}.',
                    style: DmstTypography.monoNum.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    steps[i].$1,
                    style: DmstTypography.body.copyWith(color: t.textPrimary),
                  ),
                ),
                const SizedBox(width: 8),
                DmstStatusChip.tone(label: steps[i].$2, tone: steps[i].$3),
              ],
            ),
          ),
      ],
    );
  }
}

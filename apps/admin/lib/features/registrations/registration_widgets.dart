import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';

/// Main column with a narrower side column; stacks below 900 px.
class RegTwoColumn extends StatelessWidget {
  /// Creates the layout.
  const RegTwoColumn({super.key, required this.main, required this.side});

  /// Blocks of the main column, top to bottom.
  final List<Widget> main;

  /// Blocks of the side column, top to bottom.
  final List<Widget> side;

  static Widget _stack(List<Widget> blocks) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (int i = 0; i < blocks.length; i++) ...<Widget>[
        if (i > 0) const SizedBox(height: DmstSpacing.md),
        blocks[i],
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) => c.maxWidth < 900
        // Narrow: status and next action first, then the record.
        ? _stack(<Widget>[...side, ...main])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 5, child: _stack(main)),
              const SizedBox(width: DmstSpacing.lg),
              Expanded(flex: 3, child: _stack(side)),
            ],
          ),
  );
}

/// Section heading inside a panel, with an optional trailing widget.
class RegSectionTitle extends StatelessWidget {
  /// Creates the heading.
  const RegSectionTitle(this.title, {super.key, this.trailing});

  /// Heading text.
  final String title;

  /// Widget on the right (a link, a count).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Padding(
      padding: const EdgeInsets.only(bottom: DmstSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: DmstTypography.title2.copyWith(color: t.textPrimary),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// "12 Mar 1974 (52 years)". [age] overrides the age worked out from the
/// date (the server's figure).
String dobWithAge(String? dateOfBirth, {int? age}) {
  if (dateOfBirth == null || dateOfBirth.isEmpty) {
    return age == null
        ? DmstFormat.empty
        : '$age ${age == 1 ? 'year' : 'years'}';
  }
  final int? years = age ?? DmstFormat.age(dateOfBirth);
  final String d = DmstFormat.date(dateOfBirth);
  return years == null ? d : '$d ($years ${years == 1 ? 'year' : 'years'})';
}

/// Place rows (district down to village, plus address and PIN when asked).
List<DmstKeyValue> placeItems(RegLocation l, {bool withAddress = false}) =>
    <DmstKeyValue>[
      DmstKeyValue(label: 'District', value: l.district),
      DmstKeyValue(label: 'Taluk', value: l.taluk),
      DmstKeyValue(label: 'Gram panchayat', value: l.gramPanchayat),
      DmstKeyValue(label: 'Village', value: l.village),
      if (withAddress) ...<DmstKeyValue>[
        DmstKeyValue(label: 'Address', value: l.addressLine),
        DmstKeyValue(label: 'PIN code', value: l.pincode),
      ],
    ];

/// Lines of an address, most specific first.
String? addressText(RegLocation l) {
  final List<String> parts = <String>[
    for (final String? p in <String?>[
      l.addressLine,
      l.village,
      l.gramPanchayat == l.village ? null : l.gramPanchayat,
      l.taluk,
      l.district,
      l.pincode,
    ])
      if (p != null && p.trim().isNotEmpty) p.trim(),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Every recorded detail of a member (the 22 registration fields), grouped:
/// identity, contact, native place, present place, education and work,
/// family and marriage, property, other.
class MemberDetailsPanel extends StatelessWidget {
  /// Creates the panel.
  const MemberDetailsPanel({
    super.key,
    required this.member,
    required this.canViewContact,
    this.title = 'Member details',
  });

  /// The member.
  final MemberDto member;

  /// Whether the administrator holds `registrations.viewContact`.
  final bool canViewContact;

  /// Panel heading.
  final String title;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final MemberDto m = member;
    final bool masked =
        DmstMask.isMasked(m.mobile) ||
        (m.email != null && m.email!.contains('•'));
    // Records from before the Y/N questions keep their dropdown answers.
    final String? oldProperty = m.ownSite == null && m.ownBuilding == null
        ? m.text('propertyOwnership')
        : null;

    List<Widget> group(
      String heading,
      List<DmstKeyValue> items, {
      bool first = false,
    }) => <Widget>[
      if (!first) const SizedBox(height: DmstSpacing.lg),
      Text(
        heading,
        style: DmstTypography.title3.copyWith(color: t.textPrimary),
      ),
      const SizedBox(height: DmstSpacing.sm),
      DmstDescriptionList(items: items),
    ];

    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          RegSectionTitle(title),
          ...group('Identity', first: true, <DmstKeyValue>[
            DmstKeyValue(label: 'Sl No', value: m.serialNo?.toString()),
            DmstKeyValue(
              label: 'Member ID',
              child: m.memberCode.isEmpty
                  ? null
                  : DmstIdBadge(id: m.memberCode, label: 'Member ID'),
            ),
            DmstKeyValue(label: 'Full name', value: m.fullName),
            DmstKeyValue(
              label: 'Father / husband name',
              value: m.fatherOrGuardianName,
            ),
            DmstKeyValue(label: 'Gender', value: m.text('gender')),
            DmstKeyValue(
              label: 'Date of birth / Age',
              value: dobWithAge(m.dateOfBirth, age: m.ageYears),
            ),
            DmstKeyValue(label: 'Caste', value: m.text('casteCategory')),
            DmstKeyValue(label: 'Gotra / Bedagu', value: m.gotraText),
            DmstKeyValue(label: 'Aadhaar number', value: m.aadhaar),
          ]),
          ...group('Contact', <DmstKeyValue>[
            DmstKeyValue(
              label: 'Mobile number',
              value: m.mobile == null ? null : DmstMask.mobileDisplay(m.mobile),
              copyable: m.mobile != null && !DmstMask.isMasked(m.mobile),
            ),
            DmstKeyValue(label: 'Email address', value: m.email),
            DmstKeyValue(label: 'Postal address', value: m.postalAddress),
            DmstKeyValue(
              label: 'Mobile verification',
              child: DmstStatusChip(m.contactVerification ?? 'UNVERIFIED'),
            ),
          ]),
          if (masked && !canViewContact)
            Padding(
              padding: const EdgeInsets.only(top: DmstSpacing.xs),
              child: Text(
                'Contact details are hidden. Your role does not include '
                'viewing mobile numbers and email addresses.',
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ),
          ...group('Native place', placeItems(m.nativePlace)),
          ...group('Present place', placeItems(m.location, withAddress: true)),
          ...group('Education and work', <DmstKeyValue>[
            DmstKeyValue(label: 'Qualification', value: m.text('education')),
            DmstKeyValue(label: 'Job', value: m.text('occupation')),
          ]),
          ...group('Family and marriage', <DmstKeyValue>[
            DmstKeyValue(
              label: 'Relationship to head of family',
              value: m.isHead ? 'Head of family' : m.text('relationship'),
            ),
            DmstKeyValue(
              label: 'Marital status',
              value: m.text('maritalStatus'),
            ),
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
              value: yesNo(m.agricultureLand) ?? m.text('landHolding'),
            ),
            DmstKeyValue(label: 'Own site', value: yesNo(m.ownSite)),
            DmstKeyValue(label: 'Own building', value: yesNo(m.ownBuilding)),
            if (oldProperty != null)
              DmstKeyValue(
                label: 'Property ownership (earlier form)',
                value: oldProperty,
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

/// Address of a family (the present place of its members), as one panel.
class AddressPanel extends StatelessWidget {
  /// Creates the panel.
  const AddressPanel({
    super.key,
    required this.location,
    this.title = 'Present place',
  });

  /// The address.
  final RegLocation location;

  /// Panel heading.
  final String title;

  @override
  Widget build(BuildContext context) => AdminPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RegSectionTitle(title),
        DmstDescriptionList(items: placeItems(location, withAddress: true)),
      ],
    ),
  );
}

/// One member line: name (link), relationship, ID badge and status.
class FamilyMemberLine extends StatelessWidget {
  /// Creates the line.
  const FamilyMemberLine({
    super.key,
    required this.name,
    required this.memberCode,
    this.isHead = false,
    this.relationship,
    this.status,
    this.registrationId,
    this.current = false,
  });

  /// Member name.
  final String name;

  /// Member ID.
  final String memberCode;

  /// Head of the family.
  final bool isHead;

  /// Relationship to the head.
  final String? relationship;

  /// Registration status.
  final String? status;

  /// Registration to open when the name is tapped.
  final String? registrationId;

  /// True for the record currently on screen (not a link).
  final bool current;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String role = isHead ? 'Head of family' : (relationship ?? 'Member');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xs),
      child: Wrap(
        spacing: DmstSpacing.sm,
        runSpacing: DmstSpacing.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (current || registrationId == null)
                  Text(
                    current ? '$name (this registration)' : name,
                    style: DmstTypography.bodyStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  )
                else
                  DmstLink(
                    name,
                    onTap: () => context.go('/registrations/$registrationId'),
                  ),
                Text(
                  role,
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          DmstIdBadge(id: memberCode, label: 'Member ID'),
          if (status != null) DmstStatusChip(status!),
        ],
      ),
    );
  }
}

const Map<String, String> _fieldLabels = <String, String>{
  ...memberFieldLabels,
  'districtId': 'District',
  'talukId': 'Taluk',
  'gramPanchayatId': 'Gram panchayat',
  'villageId': 'Village',
  'addressLine': 'Address',
  'pincode': 'PIN code',
};

const Set<String> _placeIdKeys = <String>{
  'districtId',
  'talukId',
  'gramPanchayatId',
  'villageId',
  ...nativePlaceKeys,
};

/// Label of a changed field for the history ("Occupation").
String changeFieldLabel(String key) =>
    _fieldLabels[key] ?? memberOptionField(key)?.label ?? enumLabel(key);

const Map<String, String> _actionTitles = <String, String>{
  'SUBMITTED': 'Submitted',
  'RESUBMITTED': 'Resubmitted after correction',
  'EDITED': 'Details edited',
  'CONTACT_VERIFIED': 'Mobile number verified',
  'IDENTITY_UPDATED': 'Identity check updated',
  'VERIFIED': 'Verified',
  'APPROVED': 'Approved',
  'REJECTED': 'Rejected',
  'CORRECTION_REQUESTED': 'Correction requested',
  'NOTE': 'Internal note',
};

/// Sentence for a history action ("Correction requested").
String historyActionTitle(String action) =>
    _actionTitles[action] ?? enumLabel(action);

DmstTone _actionTone(String action) => switch (action) {
  'APPROVED' || 'VERIFIED' || 'CONTACT_VERIFIED' => DmstTone.success,
  'REJECTED' => DmstTone.danger,
  'CORRECTION_REQUESTED' => DmstTone.warning,
  'NOTE' || 'EDITED' || 'IDENTITY_UPDATED' => DmstTone.neutral,
  _ => DmstTone.info,
};

/// Review history as a timeline, newest first.
class HistoryTimeline extends StatelessWidget {
  /// Creates the timeline.
  const HistoryTimeline({super.key, required this.entries, this.config});

  /// Entries, newest first.
  final List<HistoryEntry> entries;

  /// Dropdown options, to turn option ids in changes into labels.
  final RegistrationConfig? config;

  String _value(String field, String? v) {
    if (v == null || v.isEmpty) return 'blank';
    if (v == '(previous)') return 'previous value';
    if (v == '(updated)') return 'new value';
    if (field == 'dateOfBirth' || field == 'dateOfMarriage') {
      return DmstFormat.date(v);
    }
    if (memberYesNoKeys.contains(field)) {
      return switch (v) {
        'true' => 'Yes',
        'false' => 'No',
        _ => v,
      };
    }
    final MemberOptionField? f = memberOptionField(field);
    if (f == null) return v;
    for (final OptionItem o
        in config?.options[f.category] ?? const <OptionItem>[]) {
      if (o.id == v) return o.label;
    }
    return 'another option';
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    if (entries.isEmpty) {
      return Text(
        'No activity recorded yet.',
        style: DmstTypography.body.copyWith(color: t.textSecondary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++)
          _entry(context, entries[i], last: i == entries.length - 1),
      ],
    );
  }

  Widget _entry(BuildContext context, HistoryEntry e, {required bool last}) {
    final DmstTokens t = context.dmst;
    final DmstTone tone = _actionTone(e.action);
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
                    color: tone.color(t),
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
          const SizedBox(width: DmstSpacing.xs),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : DmstSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    historyActionTitle(e.action),
                    style: DmstTypography.bodyStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                  Text(
                    e.by == null
                        ? DmstFormat.dateTime(e.at)
                        : '${e.by} on ${DmstFormat.dateTime(e.at)}',
                    style: DmstTypography.caption.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                  if (e.reason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: DmstSpacing.xxs),
                      child: SelectableText(
                        e.reason!,
                        style: DmstTypography.body.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                  for (final FieldChange c in e.changes)
                    Padding(
                      padding: const EdgeInsets.only(top: DmstSpacing.xxs),
                      child: Text(
                        _placeIdKeys.contains(c.field)
                            ? '${changeFieldLabel(c.field)} changed'
                            : '${changeFieldLabel(c.field)}: '
                                  '${_value(c.field, c.from)} changed to '
                                  '${_value(c.field, c.to)}',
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

/// A record the link pointed at does not exist: explanation and a way back.
class RegMissingView extends StatelessWidget {
  /// Creates the view.
  const RegMissingView({
    super.key,
    required this.title,
    required this.backLabel,
    required this.backPath,
  });

  /// "This family does not exist".
  final String title;

  /// "Go to families".
  final String backLabel;

  /// Path of the list.
  final String backPath;

  @override
  Widget build(BuildContext context) => AdminEmptyView(
    icon: LucideIcons.fileSearch,
    title: title,
    message: 'The link may be incomplete, or the ID was typed incorrectly.',
    action: DmstButton.secondary(
      label: backLabel,
      size: DmstButtonSize.md,
      onPressed: () => context.go(backPath),
    ),
  );
}

/// Renders an async record; a 404 becomes [RegMissingView].
class RegRecordView<T> extends StatelessWidget {
  /// Creates the view.
  const RegRecordView({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
    required this.what,
    required this.missingTitle,
    required this.backLabel,
    required this.backPath,
  });

  /// The record.
  final AsyncValue<T> value;

  /// Builds the loaded state.
  final Widget Function(T data) data;

  /// Reloads.
  final VoidCallback onRetry;

  /// "this registration".
  final String what;

  /// Title when the record does not exist.
  final String missingTitle;

  /// Label of the way back.
  final String backLabel;

  /// Path of the list.
  final String backPath;

  @override
  Widget build(BuildContext context) {
    if (value.hasError &&
        !value.isLoading &&
        ApiException.from(value.error!).isNotFound) {
      return RegMissingView(
        title: missingTitle,
        backLabel: backLabel,
        backPath: backPath,
      );
    }
    return AsyncValueView<T>(
      value: value,
      onRetry: onRetry,
      what: what,
      data: data,
    );
  }
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';

/// First line every import file must have.
const String locationImportHeader =
    'district,districtCode,taluk,talukCode,gramPanchayat,village,pincode';

/// The sample file offered for download.
const String locationImportSample =
    '$locationImportHeader\n'
    'Mysuru,MYS,Hunsur,HNS,Bilikere,Bilikere,571103\n'
    'Mysuru,MYS,Hunsur,HNS,Bilikere,Hosakote,\n'
    'Mysuru,MYS,Nanjangud,NJG,,,\n';

/// Bulk import of locations from CSV text: choose or paste the file, check
/// it (nothing is written), then import. Pops `true` when rows were
/// imported.
class LocationImportDialog extends ConsumerStatefulWidget {
  /// Creates the dialog.
  const LocationImportDialog({super.key});

  @override
  ConsumerState<LocationImportDialog> createState() =>
      _LocationImportDialogState();
}

class _LocationImportDialogState extends ConsumerState<LocationImportDialog> {
  final TextEditingController _csv = TextEditingController();
  String? _fileName;
  String? _error;
  bool _busy = false;

  /// Result of the last check of the current text; null after an edit.
  LocationImportResult? _check;

  /// Result of the import, once done.
  LocationImportResult? _done;

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  void _downloadSample() => saveBytes(
    Uint8List.fromList(utf8.encode(locationImportSample)),
    'locations-sample.csv',
    mimeType: 'text/csv',
  );

  Future<void> _choose() async {
    final PickedUpload? file = await pickFile(
      allowedExtensions: const <String>['csv', 'txt'],
    );
    if (file == null || !mounted) return;
    String text;
    try {
      text = utf8.decode(file.bytes);
    } on FormatException {
      setState(
        () => _error =
            '${file.name} is not a plain-text CSV file. In your spreadsheet '
            'choose "Save as CSV UTF-8" and select the file again.',
      );
      return;
    }
    // Spreadsheets add a byte-order mark that would break the header check.
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    setState(() {
      _csv.text = text;
      _fileName = file.name;
      _check = null;
      _error = null;
    });
  }

  Future<void> _run({required bool dryRun}) async {
    final String csv = _csv.text.trim();
    if (csv.length < 10) {
      setState(() => _error = 'Choose a CSV file or paste its rows first.');
      return;
    }
    if (csv.length > 2000000) {
      setState(
        () => _error =
            'This file is too large to import at once. Split it into files '
            'of about 20,000 rows.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final LocationImportResult r = await ref
          .read(mastersRepositoryProvider)
          .importLocations(csv, dryRun: dryRun);
      if (!mounted) return;
      setState(() {
        // A file with problems always comes back as a check.
        if (r.dryRun) {
          _check = r;
        } else {
          _done = r;
        }
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final LocationImportResult? done = _done;
    final LocationImportResult? check = _check;
    final bool ready = check != null && check.errors.isEmpty && check.rows > 0;

    if (done != null) {
      return DmstDialog(
        title: 'Locations imported',
        icon: LucideIcons.circleCheck,
        tone: DmstTone.success,
        maxWidth: 560,
        content: _DoneSummary(done),
        actions: <Widget>[
          DmstButton(
            label: 'Close',
            size: DmstButtonSize.md,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      );
    }

    return DmstDialog(
      title: 'Import locations from CSV',
      maxWidth: 680,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'One row per village. The first line must be exactly:',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: DmstSpacing.xs),
          SelectableText(
            locationImportHeader,
            style: DmstTypography.bodyStrong.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: DmstSpacing.xs),
          Text(
            'District and taluk need a name and a 2 to 6 character code. '
            'Gram panchayat, village and PIN code may be left empty. Values '
            'cannot contain commas. Places that already exist are skipped, '
            'so a file can be imported again safely.',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: DmstSpacing.md),
          Wrap(
            spacing: DmstSpacing.xs,
            runSpacing: DmstSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              DmstButton.secondary(
                label: 'Choose CSV file',
                icon: LucideIcons.fileUp,
                size: DmstButtonSize.md,
                onPressed: _busy ? null : _choose,
              ),
              DmstButton.text(
                label: 'Download sample file',
                icon: LucideIcons.download,
                onPressed: _downloadSample,
              ),
              if (_fileName != null)
                Text(
                  _fileName!,
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstTextArea(
            controller: _csv,
            label: 'File contents',
            hint: 'Choose a file, or paste the rows here',
            minLines: 5,
            maxLines: 9,
            enabled: !_busy,
            onChanged: (_) {
              if (_check != null || _error != null) {
                setState(() {
                  _check = null;
                  _error = null;
                });
              }
            },
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: DmstSpacing.md),
            AdminInlineError(_error),
          ],
          if (check != null) ...<Widget>[
            const SizedBox(height: DmstSpacing.md),
            _CheckSummary(check),
          ],
        ],
      ),
      actions: <Widget>[
        DmstButton.text(
          label: 'Cancel',
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        if (ready)
          DmstButton(
            label:
                'Import ${DmstFormat.number(check.rows)} '
                '${check.rows == 1 ? 'row' : 'rows'}',
            size: DmstButtonSize.md,
            loading: _busy,
            onPressed: () => _run(dryRun: false),
          )
        else
          DmstButton(
            label: 'Check file',
            size: DmstButtonSize.md,
            loading: _busy,
            onPressed: () => _run(dryRun: true),
          ),
      ],
    );
  }
}

class _CheckSummary extends StatelessWidget {
  const _CheckSummary(this.result);

  final LocationImportResult result;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String rows =
        '${DmstFormat.number(result.rows)} '
        '${result.rows == 1 ? 'row' : 'rows'}';
    if (result.rows == 0) {
      return const DmstBanner(
        tone: DmstTone.warning,
        message: 'The file has a header but no rows to import.',
      );
    }
    if (result.errors.isEmpty) {
      return DmstBanner(
        tone: DmstTone.success,
        title: 'No problems found',
        message: '$rows read. Nothing has been saved yet.',
      );
    }
    final int n = result.errors.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DmstBanner(
          tone: DmstTone.danger,
          title: '$n ${n == 1 ? 'problem' : 'problems'} in $rows',
          message:
              'Nothing was imported. Correct these lines in the file and '
              'check it again.',
        ),
        const SizedBox(height: DmstSpacing.xs),
        Container(
          constraints: const BoxConstraints(maxHeight: 180),
          decoration: BoxDecoration(
            border: Border.all(color: t.border),
            borderRadius: DmstRadius.brMd,
          ),
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xxs),
            itemCount: n,
            separatorBuilder: (_, _) => Divider(height: 1, color: t.border),
            itemBuilder: (BuildContext context, int i) => Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DmstSpacing.sm,
                vertical: DmstSpacing.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 76,
                    child: Text(
                      'Line ${result.errors[i].line}',
                      style: DmstTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      result.errors[i].message,
                      style: DmstTypography.body.copyWith(color: t.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DoneSummary extends StatelessWidget {
  const _DoneSummary(this.result);

  final LocationImportResult result;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String rows =
        '${DmstFormat.number(result.rows)} '
        '${result.rows == 1 ? 'row' : 'rows'}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          result.added == 0
              ? '$rows read. Every place in the file already existed, so '
                    'nothing was added.'
              : '$rows read. Places that already existed were skipped.',
          style: DmstTypography.body.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: DmstSpacing.sm),
        AdminDetailRow('Districts added', DmstFormat.number(result.districts)),
        AdminDetailRow('Taluks added', DmstFormat.number(result.taluks)),
        AdminDetailRow(
          'Gram panchayats added',
          DmstFormat.number(result.gramPanchayats),
        ),
        AdminDetailRow('Villages added', DmstFormat.number(result.villages)),
      ],
    );
  }
}

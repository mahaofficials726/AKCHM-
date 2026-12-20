import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'button.dart';
import 'field_label.dart';

/// File upload field: shows the picked file name, upload progress and
/// errors. It does not pick files itself; the app opens its picker in
/// [onPick] and passes the result back through [fileName], [progress] and
/// [errorText].
class DmstFileUploadField extends StatelessWidget {
  /// Creates a file upload field.
  const DmstFileUploadField({
    super.key,
    required this.onPick,
    this.label,
    this.fileName,
    this.fileInfo,
    this.progress,
    this.errorText,
    this.helperText,
    this.placeholder = 'No file chosen',
    this.pickLabel = 'Choose file',
    this.replaceLabel = 'Replace',
    this.onRemove,
    this.onView,
    this.enabled = true,
    this.required = false,
    this.optional = false,
  });

  /// Opens the app's file picker; null disables picking.
  final VoidCallback? onPick;

  /// Label above the field.
  final String? label;

  /// Name of the picked or already uploaded file; null shows the
  /// [placeholder].
  final String? fileName;

  /// Detail under the file name ("PDF, 1.2 MB").
  final String? fileInfo;

  /// Upload progress from 0 to 1; null when not uploading.
  final double? progress;

  /// Error text under the field (e.g. "The file is larger than 5 MB.
  /// Choose a smaller file.").
  final String? errorText;

  /// Helper text under the field (accepted types and size limit).
  final String? helperText;

  /// Text shown when no file is chosen.
  final String placeholder;

  /// Label of the pick button.
  final String pickLabel;

  /// Label of the pick button once a file is chosen.
  final String replaceLabel;

  /// Shows a remove button when a file is chosen.
  final VoidCallback? onRemove;

  /// Makes the file name a link that opens the file.
  final VoidCallback? onView;

  /// Enabled state.
  final bool enabled;

  /// Shows a required marker on the label.
  final bool required;

  /// Shows an "(optional)" marker on the label.
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool hasFile = fileName != null && fileName!.isNotEmpty;
    final bool uploading = progress != null;
    final bool canPick = enabled && onPick != null && !uploading;
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!;
    final String? detail = uploading
        ? 'Uploading ${(progress!.clamp(0, 1) * 100).round()}%'
        : fileInfo;
    final String? footer = errorText ?? helperText;

    return DmstLabeled(
      label: label,
      required: required,
      optional: optional,
      enabled: enabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: enabled ? t.surface : t.disabledFill,
              borderRadius: DmstRadius.brMd,
              border: Border.all(
                color: errorText != null ? t.danger : t.border,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DmstSpacing.md,
                    DmstSpacing.xxs,
                    DmstSpacing.xxs,
                    DmstSpacing.xxs,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        hasFile ? LucideIcons.fileText : LucideIcons.upload,
                        size: 20,
                        color: t.textSecondary,
                      ),
                      const SizedBox(width: DmstSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (hasFile && onView != null)
                              InkWell(
                                onTap: onView,
                                borderRadius: DmstRadius.brXs,
                                child: Text(
                                  fileName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: body.copyWith(
                                    color: t.link,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                    decorationColor: t.link,
                                  ),
                                ),
                              )
                            else
                              Text(
                                hasFile ? fileName! : placeholder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body.copyWith(
                                  color:
                                      hasFile ? t.textPrimary : t.textSecondary,
                                ),
                              ),
                            if (detail != null)
                              Text(
                                detail,
                                style: DmstTypography.caption
                                    .copyWith(color: t.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: DmstSpacing.xs),
                      DmstButton.text(
                        label: hasFile ? replaceLabel : pickLabel,
                        size: DmstButtonSize.sm,
                        onPressed: canPick ? onPick : null,
                      ),
                      if (hasFile && onRemove != null)
                        DmstIconButton(
                          icon: LucideIcons.x,
                          tooltip: 'Remove file',
                          size: 36,
                          iconSize: 16,
                          onPressed: enabled && !uploading ? onRemove : null,
                        ),
                    ],
                  ),
                ),
                if (uploading)
                  LinearProgressIndicator(
                    value: progress!.clamp(0, 1).toDouble(),
                    minHeight: 3,
                    semanticsLabel: 'Upload progress',
                  ),
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: DmstSpacing.md),
              child: Text(
                footer,
                style: DmstTypography.caption.copyWith(
                  color: errorText != null ? t.danger : t.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

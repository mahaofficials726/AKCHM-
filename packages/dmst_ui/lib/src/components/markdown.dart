import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'network_image.dart';

/// Safe Markdown renderer for CMS content.
///
/// Raw HTML is stripped before rendering, links are reported through
/// [onTapLink] only for `http`, `https`, `mailto` and `tel` targets, and
/// images load only from `http`/`https` URLs.
class DmstMarkdown extends StatelessWidget {
  /// Creates a Markdown view.
  const DmstMarkdown(
    this.data, {
    super.key,
    this.onTapLink,
    this.selectable = false,
  });

  /// Markdown source.
  final String data;

  /// Called with the target of a tapped link; the app opens it.
  final ValueChanged<Uri>? onTapLink;

  /// Makes the text selectable.
  final bool selectable;

  static final RegExp _comment = RegExp(r'<!--[\s\S]*?-->');
  static final RegExp _block = RegExp(
    r'<(script|style|iframe|object|embed)\b[\s\S]*?(</\1\s*>|$)',
    caseSensitive: false,
  );
  static final RegExp _tag = RegExp(r'</?[a-zA-Z][a-zA-Z0-9-]*(\s[^<>]*)?/?>');
  static const Set<String> _linkSchemes = <String>{
    'http',
    'https',
    'mailto',
    'tel',
  };

  /// Removes HTML comments, script-like blocks and tags from [source].
  /// Autolinks such as `<https://example.org>` are kept.
  static String stripHtml(String source) => source
      .replaceAll(_comment, '')
      .replaceAll(_block, '')
      .replaceAll(_tag, '');

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final ThemeData theme = Theme.of(context);
    final TextStyle body =
        theme.textTheme.bodyMedium!.copyWith(color: t.textPrimary);
    TextStyle heading(TextStyle s) => s.copyWith(color: t.textPrimary);
    return MarkdownBody(
      data: stripHtml(data),
      selectable: selectable,
      onTapLink: (String text, String? href, String title) {
        final Uri? uri = href == null ? null : Uri.tryParse(href);
        if (uri != null && _linkSchemes.contains(uri.scheme.toLowerCase())) {
          onTapLink?.call(uri);
        }
      },
      imageBuilder: (Uri uri, String? title, String? alt) =>
          uri.scheme == 'http' || uri.scheme == 'https'
              ? DmstNetworkImage(url: uri.toString(), semanticLabel: alt)
              : const SizedBox.shrink(),
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        p: body,
        a: body.copyWith(
          color: t.link,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: t.link,
        ),
        h1: heading(DmstTypography.headline),
        h2: heading(DmstTypography.title1),
        h3: heading(DmstTypography.title2),
        h4: heading(DmstTypography.title3),
        h5: heading(DmstTypography.title3),
        h6: heading(DmstTypography.label),
        strong: const TextStyle(fontWeight: FontWeight.w600),
        em: const TextStyle(fontStyle: FontStyle.italic),
        listBullet: body,
        blockSpacing: DmstSpacing.sm,
        listIndent: DmstSpacing.xl,
        blockquote: body.copyWith(color: t.textSecondary),
        blockquotePadding: const EdgeInsets.fromLTRB(
          DmstSpacing.md,
          DmstSpacing.xs,
          DmstSpacing.md,
          DmstSpacing.xs,
        ),
        blockquoteDecoration: BoxDecoration(
          color: t.disabledFill,
          borderRadius: DmstRadius.brXs,
          border: Border(left: BorderSide(color: t.border, width: 3)),
        ),
        code: body.copyWith(
          fontSize: 13,
          backgroundColor: t.disabledFill,
          fontFeatures: DmstTypography.monoNum.fontFeatures,
        ),
        codeblockPadding: const EdgeInsets.all(DmstSpacing.sm),
        codeblockDecoration: BoxDecoration(
          color: t.disabledFill,
          borderRadius: DmstRadius.brSm,
          border: Border.all(color: t.border),
        ),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.border)),
        ),
        tableHead: body.copyWith(fontWeight: FontWeight.w600),
        tableBody: body,
        tableBorder: TableBorder.all(color: t.border),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: DmstSpacing.sm,
          vertical: DmstSpacing.xs,
        ),
      ),
    );
  }
}

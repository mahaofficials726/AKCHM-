import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

/// Standard page body inside the shell: title row (title, optional subtitle,
/// actions on the right) and the content, centred at max 1440 px with the
/// design-system padding (28 desktop, 16 narrow).
///
/// Give the page exactly one primary (navy) button; other actions are
/// secondary or text buttons.
class AdminPage extends StatelessWidget {
  /// Creates a page.
  const AdminPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.titleTrailing,
    this.actions = const <Widget>[],
    this.scrollable = true,
    this.maxWidth = DmstBreakpoints.adminContentMax,
  });

  /// Page title (sentence case).
  final String title;

  /// One line under the title; only when it adds information.
  final String? subtitle;

  /// Widget right after the title (a status chip, an ID badge).
  final Widget? titleTrailing;

  /// Buttons on the right of the title row.
  final List<Widget> actions;

  /// Page content.
  final Widget child;

  /// When true (default) the whole page scrolls. Set false for pages that
  /// manage their own scrolling; [child] then fills the remaining height.
  final bool scrollable;

  /// Maximum content width. Forms and detail pages may use a narrower value.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final double pad = context.isDesktop
        ? DmstSpacing.adminContent
        : DmstSpacing.adminContentNarrow;

    final Widget header = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: <Widget>[
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: DmstTypography.title1.copyWith(color: t.textPrimary),
                  ),
                ),
                ?titleTrailing,
              ],
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  subtitle!,
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
              ),
          ],
        ),
        if (actions.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
      ],
    );

    Widget frame(Widget content) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad, 4, pad, pad),
          child: content,
        ),
      ),
    );

    if (!scrollable) {
      return frame(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            header,
            const SizedBox(height: 20),
            Expanded(child: child),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      primary: true,
      child: frame(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[header, const SizedBox(height: 20), child],
        ),
      ),
    );
  }
}

/// One bordered surface (radius 16, 1 px border, no shadow) for a table, a
/// form or a group of details. Use sparingly: one container per block of
/// related content, not a grid of equal cards.
class AdminPanel extends StatelessWidget {
  /// Creates a panel.
  const AdminPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.title,
  });

  /// Panel content.
  final Widget child;

  /// Inner padding (use `EdgeInsets.zero` for tables).
  final EdgeInsets padding;

  /// Optional heading inside the panel.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: DmstRadius.brLg,
        border: Border.all(color: t.border),
      ),
      child: Padding(
        padding: padding,
        child: title == null
            ? child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title!,
                    style: DmstTypography.title2.copyWith(color: t.textPrimary),
                  ),
                  const SizedBox(height: 16),
                  child,
                ],
              ),
      ),
    );
  }
}

/// Label and value on one line (stacked on narrow widths) for detail pages.
class AdminDetailRow extends StatelessWidget {
  /// Creates a row showing [value] as text.
  const AdminDetailRow(this.label, this.value, {super.key}) : child = null;

  /// Creates a row with a custom value widget (chip, badge, link).
  const AdminDetailRow.widget(
    this.label, {
    super.key,
    required Widget this.child,
  }) : value = null;

  /// Field name.
  final String label;

  /// Field value; "—" when null or blank.
  final String? value;

  /// Custom value widget.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String text = (value == null || value!.trim().isEmpty) ? '—' : value!;
    final Widget v =
        child ??
        SelectableText(
          text,
          style: DmstTypography.body.copyWith(color: t.textPrimary),
        );
    final Widget l = Text(
      label,
      style: DmstTypography.body.copyWith(color: t.textSecondary),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) => c.maxWidth < 420
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[l, const SizedBox(height: 2), v],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(width: 180, child: l),
                  Expanded(child: v),
                ],
              ),
      ),
    );
  }
}

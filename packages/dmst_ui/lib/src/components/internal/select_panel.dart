import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/tokens.dart';
import '../../tokens/breakpoints.dart';
import '../../tokens/spacing.dart';
import '../../tokens/typography.dart';
import '../button.dart';
import '../option.dart';

/// Opens the option picker for a select field: an overlay anchored to the
/// field on wide layouts, a bottom sheet on narrow ones. Completes with the
/// chosen option, or null when dismissed.
Future<DmstOption<T>?> showDmstSelectPanel<T>({
  required BuildContext context,
  String? title,
  List<DmstOption<T>>? options,
  DmstOptionLoader<T>? loader,
  T? selected,
  bool searchable = false,
  String searchHint = 'Search',
  String emptyText = 'No matches found',
  Duration debounce = const Duration(milliseconds: 300),
}) {
  assert(options != null || loader != null);
  Widget panel({required bool sheet}) => DmstSelectPanel<T>(
    options: options,
    loader: loader,
    selected: selected,
    searchable: searchable,
    searchHint: searchHint,
    emptyText: emptyText,
    debounce: debounce,
    sheet: sheet,
  );

  if (context.isNarrow) {
    return showModalBottomSheet<DmstOption<T>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        final DmstTokens t = sheetContext.dmst;
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DmstSpacing.lg,
                      0,
                      DmstSpacing.lg,
                      DmstSpacing.xs,
                    ),
                    child: Text(
                      title,
                      style: DmstTypography.title2.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                Flexible(child: panel(sheet: true)),
              ],
            ),
          ),
        );
      },
    );
  }

  final NavigatorState navigator = Navigator.of(context);
  final RenderBox box = context.findRenderObject()! as RenderBox;
  final RenderBox overlay =
      navigator.overlay!.context.findRenderObject()! as RenderBox;
  final Rect anchor = Rect.fromPoints(
    box.localToGlobal(Offset.zero, ancestor: overlay),
    box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
  );
  return navigator.push<DmstOption<T>>(
    _SelectPopupRoute<T>(
      anchor: anchor,
      duration: DmstMotion.of(context, DmstMotion.fast),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      child: panel(sheet: false),
    ),
  );
}

class _SelectPopupRoute<T> extends PopupRoute<DmstOption<T>> {
  _SelectPopupRoute({
    required this.anchor,
    required this.duration,
    required this.themes,
    required this.child,
  });

  final Rect anchor;
  final Duration duration;
  final CapturedThemes themes;
  final Widget child;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close options';

  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return themes.wrap(
      Builder(
        builder: (BuildContext context) {
          final DmstTokens t = context.dmst;
          return CustomSingleChildLayout(
            delegate: _PanelLayout(anchor),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: DmstMotion.curve,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: DmstRadius.brMd,
                  boxShadow: t.raisedShadow,
                ),
                child: Material(
                  color: t.surfaceRaised,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: DmstRadius.brMd,
                    side: BorderSide(color: t.border),
                  ),
                  child: child,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PanelLayout extends SingleChildLayoutDelegate {
  _PanelLayout(this.anchor);

  final Rect anchor;

  static const double _gap = 4;
  static const double _margin = 8;
  static const double _maxHeight = 360;
  static const double _minWidth = 240;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double below = constraints.maxHeight - anchor.bottom - _gap - _margin;
    final double above = anchor.top - _gap - _margin;
    final double width = math.min(
      math.max(anchor.width, _minWidth),
      constraints.maxWidth - _margin * 2,
    );
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(120, math.min(_maxHeight, math.max(below, above))),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    double x = anchor.left;
    if (x + childSize.width > size.width - _margin) {
      x = size.width - _margin - childSize.width;
    }
    x = math.max(_margin, x);
    double y = anchor.bottom + _gap;
    if (y + childSize.height > size.height - _margin) {
      y = math.max(_margin, anchor.top - _gap - childSize.height);
    }
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PanelLayout oldDelegate) => anchor != oldDelegate.anchor;
}

/// Search box plus option list with loading, error and empty states.
class DmstSelectPanel<T> extends StatefulWidget {
  /// Creates the panel.
  const DmstSelectPanel({
    super.key,
    this.options,
    this.loader,
    this.selected,
    this.searchable = false,
    this.searchHint = 'Search',
    this.emptyText = 'No matches found',
    this.debounce = const Duration(milliseconds: 300),
    this.sheet = false,
  });

  /// Fixed options, filtered locally.
  final List<DmstOption<T>>? options;

  /// Async loader, called with the search query.
  final DmstOptionLoader<T>? loader;

  /// Currently selected value.
  final T? selected;

  /// Shows the search box.
  final bool searchable;

  /// Search placeholder.
  final String searchHint;

  /// Text shown when nothing matches.
  final String emptyText;

  /// Delay between typing and calling [loader].
  final Duration debounce;

  /// True inside a bottom sheet (taller rows, no search autofocus).
  final bool sheet;

  @override
  State<DmstSelectPanel<T>> createState() => _DmstSelectPanelState<T>();
}

class _DmstSelectPanelState<T> extends State<DmstSelectPanel<T>> {
  final TextEditingController _search = TextEditingController();
  Timer? _timer;
  int _request = 0;
  bool _loading = false;
  bool _failed = false;
  List<DmstOption<T>> _results = <DmstOption<T>>[];

  @override
  void initState() {
    super.initState();
    if (widget.loader != null) {
      _load('');
    } else {
      _results = widget.options!;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQuery(String query) {
    if (widget.loader == null) {
      final String q = query.trim().toLowerCase();
      setState(() {
        _results = q.isEmpty
            ? widget.options!
            : widget.options!
                  .where(
                    (DmstOption<T> o) =>
                        o.label.toLowerCase().contains(q) ||
                        (o.subtitle?.toLowerCase().contains(q) ?? false),
                  )
                  .toList();
      });
      return;
    }
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => _load(query.trim()));
  }

  Future<void> _load(String query) async {
    final int request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final List<DmstOption<T>> items = await widget.loader!(query);
      if (!mounted || request != _request) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } on Object {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle body = Theme.of(context).textTheme.bodyMedium!;
    final Widget content;
    if (_loading) {
      content = Padding(
        padding: const EdgeInsets.all(DmstSpacing.xl),
        child: Center(
          child: Semantics(
            label: 'Loading options',
            child: const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          ),
        ),
      );
    } else if (_failed) {
      content = Padding(
        padding: const EdgeInsets.all(DmstSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'The options could not be loaded. Check your connection.',
              textAlign: TextAlign.center,
              style: body.copyWith(color: t.textSecondary),
            ),
            DmstButton.text(
              label: 'Try again',
              size: DmstButtonSize.sm,
              onPressed: () => _load(_search.text.trim()),
            ),
          ],
        ),
      );
    } else if (_results.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.all(DmstSpacing.lg),
        child: Text(
          widget.emptyText,
          textAlign: TextAlign.center,
          style: body.copyWith(color: t.textSecondary),
        ),
      );
    } else {
      // The inner Material clips row ink to the list while it scrolls.
      content = Material(
        type: MaterialType.transparency,
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: _results.length,
          itemBuilder: (BuildContext context, int i) {
            final DmstOption<T> o = _results[i];
            final bool selected = o.value == widget.selected;
            final Color fg = o.enabled ? t.textPrimary : t.disabledText;
            return Semantics(
              button: true,
              selected: selected,
              enabled: o.enabled,
              child: InkWell(
                onTap: o.enabled ? () => Navigator.of(context).pop(o) : null,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: widget.sheet ? 48 : 40,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DmstSpacing.md,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        if (o.icon != null) ...<Widget>[
                          Icon(o.icon, size: 18, color: t.textSecondary),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                o.label,
                                style: body.copyWith(
                                  color: fg,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                              if (o.subtitle != null)
                                Text(
                                  o.subtitle!,
                                  style: DmstTypography.caption.copyWith(
                                    color: t.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (selected) ...<Widget>[
                          const SizedBox(width: 8),
                          Icon(LucideIcons.check, size: 18, color: t.royal),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.searchable) ...<Widget>[
          Padding(
            padding: const EdgeInsets.all(DmstSpacing.xs),
            child: TextField(
              controller: _search,
              autofocus: !widget.sheet,
              onChanged: _onQuery,
              textInputAction: TextInputAction.search,
              style: body,
              decoration: InputDecoration(
                hintText: widget.searchHint,
                constraints: const BoxConstraints(minHeight: 44),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 40,
                ),
              ),
            ),
          ),
          Divider(height: 1, color: t.border),
        ],
        Flexible(child: content),
      ],
    );
  }
}

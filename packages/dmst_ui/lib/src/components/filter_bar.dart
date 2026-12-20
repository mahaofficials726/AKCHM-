import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';

/// Search box with a search icon, a clear button and debounced change
/// callbacks. 44 px tall to line up with dense filters and medium buttons.
class DmstSearchField extends StatefulWidget {
  /// Creates a search field.
  const DmstSearchField({
    super.key,
    this.controller,
    this.hint = 'Search',
    this.onChanged,
    this.onSubmitted,
    this.debounce = const Duration(milliseconds: 350),
    this.autofocus = false,
    this.enabled = true,
  });

  /// Text controller; one is created when omitted.
  final TextEditingController? controller;

  /// Placeholder; say what can be searched ("Search by name or ID").
  final String hint;

  /// Called with the query after typing pauses for [debounce], and at once
  /// when the field is cleared.
  final ValueChanged<String>? onChanged;

  /// Called when the user presses Enter.
  final ValueChanged<String>? onSubmitted;

  /// Pause after typing before [onChanged] fires.
  final Duration debounce;

  /// Autofocus.
  final bool autofocus;

  /// Enabled state.
  final bool enabled;

  @override
  State<DmstSearchField> createState() => _DmstSearchFieldState();
}

class _DmstSearchFieldState extends State<DmstSearchField> {
  TextEditingController? _own;
  Timer? _timer;

  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(DmstSearchField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _own)?.removeListener(_onText);
      _controller.addListener(_onText);
    }
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeListener(_onText);
    _own?.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _timer?.cancel();
    if (widget.debounce == Duration.zero) {
      widget.onChanged?.call(value);
    } else {
      _timer = Timer(widget.debounce, () => widget.onChanged?.call(value));
    }
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      onChanged: _changed,
      onSubmitted: (String v) {
        _timer?.cancel();
        (widget.onSubmitted ?? widget.onChanged)?.call(v);
      },
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: widget.hint,
        constraints: const BoxConstraints(minHeight: 44),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        prefixIcon: const Icon(LucideIcons.search, size: 18),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 40),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: _clear,
                icon: const Icon(LucideIcons.x, size: 16),
                color: t.textSecondary,
                constraints:
                    const BoxConstraints.tightFor(width: 36, height: 36),
                padding: EdgeInsets.zero,
              ),
        suffixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 40),
      ),
    );
  }
}

/// Row above a table: a search field, filter controls and trailing
/// actions. Wraps onto more lines when space runs out and stacks full
/// width on narrow layouts.
///
/// Use the `dense: true` variants of `DmstDropdown`, `DmstSearchSelect` and
/// `DmstDateField` as filters so every control is 44 px tall.
class DmstFilterBar extends StatelessWidget {
  /// Creates a filter bar.
  const DmstFilterBar({
    super.key,
    this.search,
    this.filters = const <Widget>[],
    this.actions = const <Widget>[],
    this.searchWidth = 280,
    this.filterWidth = 200,
  });

  /// Search control (normally a [DmstSearchField]).
  final Widget? search;

  /// Filter controls.
  final List<Widget> filters;

  /// Trailing actions (e.g. "Clear filters", "Export to Excel").
  final List<Widget> actions;

  /// Width of the search control on wide layouts.
  final double searchWidth;

  /// Width of each filter control on wide layouts.
  final double filterWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool narrow = c.maxWidth.isFinite && c.maxWidth < 560;
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ?search,
              for (final Widget f in filters)
                Padding(
                  padding: EdgeInsets.only(
                    top: f == filters.first && search == null
                        ? 0
                        : DmstSpacing.xs,
                  ),
                  child: f,
                ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: DmstSpacing.xs),
                  child: Wrap(
                    spacing: DmstSpacing.xs,
                    runSpacing: DmstSpacing.xs,
                    children: actions,
                  ),
                ),
            ],
          );
        }
        final Widget controls = Wrap(
          spacing: DmstSpacing.sm,
          runSpacing: DmstSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: <Widget>[
            if (search != null) SizedBox(width: searchWidth, child: search),
            for (final Widget f in filters)
              SizedBox(width: filterWidth, child: f),
          ],
        );
        if (actions.isEmpty) return controls;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(child: controls),
            const SizedBox(width: DmstSpacing.sm),
            Wrap(
              spacing: DmstSpacing.xs,
              runSpacing: DmstSpacing.xs,
              children: actions,
            ),
          ],
        );
      },
    );
  }
}

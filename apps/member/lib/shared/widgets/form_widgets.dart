import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';
import 'brand_field.dart';

String _selectError(BuildContext context, String label) {
  final String display = Localizations.localeOf(context).languageCode == 'kn'
      ? t(context, label)
      : label.toLowerCase();
  return tf(context, 'Select {label}', <String, Object?>{'label': display});
}

OutlineInputBorder _border(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: color, width: width),
    );

/// Decoration matching [BrandTextField] for read-only, tap-to-choose fields.
InputDecoration brandDecoration({
  String? hint,
  IconData? icon,
  String? error,
  Widget? suffix,
}) => InputDecoration(
  hintText: hint,
  hintStyle: TextStyle(fontSize: 16, color: Brand.inkMuted),
  errorText: error,
  errorStyle: const TextStyle(fontSize: 13, color: Brand.error),
  errorMaxLines: 2,
  filled: true,
  fillColor: Colors.white,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  prefixIcon: icon == null ? null : Icon(icon, size: 22, color: Brand.primary),
  prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 48),
  suffixIcon: suffix,
  border: _border(Brand.fieldBorder),
  enabledBorder: _border(Brand.fieldBorder),
  focusedBorder: _border(Brand.primary, 1.6),
  errorBorder: _border(Brand.error),
  focusedErrorBorder: _border(Brand.error, 1.6),
  disabledBorder: _border(Brand.hairline),
);

/// Field caption with a red asterisk when [required].
class RequiredLabel extends StatelessWidget {
  /// Creates the caption.
  const RequiredLabel(this.text, {super.key, this.required = false});

  /// Caption.
  final String text;

  /// Adds " *".
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: t(context, text),
          children: <InlineSpan>[
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Brand.error),
              ),
          ],
        ),
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: Brand.ink,
        ),
      ),
    );
  }
}

/// A field whose value is chosen from a list in a bottom sheet, with search
/// for long lists. Items can be loaded lazily (districts, taluks, ...).
class PickerField<T> extends StatelessWidget {
  /// Creates the field.
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.load,
    required this.itemLabel,
    required this.onChanged,
    this.hint = 'Select',
    this.icon,
    this.required = false,
    this.enabled = true,
    this.disabledHint,
    this.serverError,
    this.isSame,
  });

  /// Caption.
  final String label;

  /// Current value.
  final T? value;

  /// Loads the choices.
  final Future<List<T>> Function() load;

  /// Text for an item.
  final String Function(T item) itemLabel;

  /// Called with the chosen item.
  final ValueChanged<T?> onChanged;

  /// Placeholder.
  final String hint;

  /// Leading icon.
  final IconData? icon;

  /// Must be chosen.
  final bool required;

  /// Can be opened.
  final bool enabled;

  /// Placeholder while disabled (e.g. "Select district first").
  final String? disabledHint;

  /// Error from the server.
  final String? serverError;

  /// Compares items (defaults to ==).
  final bool Function(T a, T b)? isSame;

  Future<void> _open(BuildContext field, FormFieldState<T> state) async {
    final RenderBox box = field.findRenderObject()! as RenderBox;
    final Rect anchor = box.localToGlobal(Offset.zero) & box.size;
    FocusScope.of(field).unfocus();
    final T? picked = await Navigator.of(field).push<T>(
      _DropdownRoute<T>(
        anchor: anchor,
        title: t(field, label),
        load: load,
        itemLabel: itemLabel,
        selected: value,
        isSame: isSame,
        barrierLabel: MaterialLocalizations.of(field).modalBarrierDismissLabel,
      ),
    );
    if (picked != null) {
      state.didChange(picked);
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String localizedLabel = t(context, label);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RequiredLabel(label, required: required),
        FormField<T>(
          // Rebuild the field state when the value is changed from outside.
          key: ValueKey<Object?>(value == null ? null : itemLabel(value as T)),
          initialValue: value,
          validator: (T? v) =>
              required && v == null ? _selectError(context, label) : null,
          builder: (FormFieldState<T> state) {
            final String? error = serverError ?? state.errorText;
            final String text = value == null
                ? t(context, enabled ? hint : (disabledHint ?? hint))
                : itemLabel(value as T);
            return Semantics(
              button: true,
              label: value == null
                  ? tf(context, '{label}, not selected', <String, Object?>{
                      'label': localizedLabel,
                    })
                  : '$localizedLabel, $text',
              excludeSemantics: true,
              child: Builder(
                builder: (BuildContext field) => InkWell(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  onTap: enabled ? () => _open(field, state) : null,
                  child: InputDecorator(
                    isEmpty: value == null,
                    decoration: brandDecoration(
                      icon: icon,
                      error: error,
                      suffix: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Brand.primary,
                      ),
                    ).copyWith(enabled: enabled),
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        color: value == null ? Brand.inkMuted : Brand.ink,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// The choices of a [PickerField], shown in a panel anchored to the field:
/// below it, as wide as it, or above it when there is not enough room below
/// (the on-screen keyboard counts). Long lists scroll and get a search box.
/// Tapping outside, Back, or choosing an item closes it.
class _DropdownRoute<T> extends PopupRoute<T> {
  _DropdownRoute({
    required this.anchor,
    required this.title,
    required this.load,
    required this.itemLabel,
    required this.selected,
    required this.isSame,
    required this.barrierLabel,
  });

  final Rect anchor;
  final String title;
  final Future<List<T>> Function() load;
  final String Function(T item) itemLabel;
  final T? selected;
  final bool Function(T a, T b)? isSame;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _DropdownPanel<T>(route: this);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}

class _DropdownPanel<T> extends StatefulWidget {
  const _DropdownPanel({required this.route});

  final _DropdownRoute<T> route;

  @override
  State<_DropdownPanel<T>> createState() => _DropdownPanelState<T>();
}

class _DropdownPanelState<T> extends State<_DropdownPanel<T>> {
  late Future<List<T>> _items = widget.route.load();
  String _query = '';

  static const double _rowHeight = 48;
  static const double _searchHeight = 60;
  static const double _gap = 6;

  bool _same(T a, T b) => widget.route.isSame?.call(a, b) ?? a == b;

  @override
  Widget build(BuildContext context) {
    final _DropdownRoute<T> r = widget.route;
    final MediaQueryData mq = MediaQuery.of(context);
    final double screenH = mq.size.height;
    // Room below the field (above the keyboard, if shown) and above it
    // (below the status bar).
    final double below =
        screenH -
        mq.viewInsets.bottom -
        mq.padding.bottom -
        r.anchor.bottom -
        _gap -
        8;
    final double above = r.anchor.top - mq.padding.top - _gap - 8;
    return FutureBuilder<List<T>>(
      future: _items,
      builder: (BuildContext context, AsyncSnapshot<List<T>> snap) {
        final List<T> all = snap.data ?? <T>[];
        final bool search = all.length > 8;
        final List<T> shown = _query.isEmpty
            ? all
            : all
                  .where(
                    (T e) => r
                        .itemLabel(e)
                        .toLowerCase()
                        .contains(_query.toLowerCase()),
                  )
                  .toList();
        final double wanted = snap.connectionState != ConnectionState.done
            ? 96
            : snap.hasError || all.isEmpty
            ? 120
            : (search ? _searchHeight : 0) +
                  (shown.isEmpty ? 64 : shown.length * _rowHeight) +
                  8;
        final double desired = wanted.clamp(0.0, 320.0);
        // Below by default; above only when below is too small and above is roomier.
        final bool up = below < desired.clamp(0.0, 200.0) && above > below;
        final double height = desired.clamp(
          0.0,
          (up ? above : below).clamp(96.0, double.infinity),
        );
        final Widget panel = Material(
          color: Colors.white,
          elevation: 8,
          shadowColor: const Color(0x40000000),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              border: Border.all(color: Brand.hairline),
            ),
            child: _content(snap, all, shown, search),
          ),
        );
        return Stack(
          children: <Widget>[
            Positioned(
              left: r.anchor.left,
              width: r.anchor.width,
              top: up ? null : r.anchor.bottom + _gap,
              bottom: up ? screenH - r.anchor.top + _gap : null,
              height: height,
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: r.title,
                child: panel,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _content(
    AsyncSnapshot<List<T>> snap,
    List<T> all,
    List<T> shown,
    bool search,
  ) {
    final _DropdownRoute<T> r = widget.route;
    if (snap.connectionState != ConnectionState.done) {
      return Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.6,
            color: Brand.primary,
          ),
        ),
      );
    }
    if (snap.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                t(
                  context,
                  'Could not load the list. Check your connection and try again.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: Brand.ink),
              ),
              TextButton(
                onPressed: () => setState(() => _items = r.load()),
                child: Text(t(context, 'Retry')),
              ),
            ],
          ),
        ),
      );
    }
    if (all.isEmpty) {
      return Center(
        child: Text(
          t(context, 'No entries yet.'),
          style: TextStyle(fontSize: 14, color: Brand.inkMuted),
        ),
      );
    }
    return Column(
      children: <Widget>[
        if (search)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: TextField(
              onChanged: (String v) => setState(() => _query = v),
              decoration: brandDecoration(
                hint: t(context, 'Search'),
                icon: Icons.search_rounded,
              ),
            ),
          ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    t(context, 'No entries yet.'),
                    style: TextStyle(fontSize: 14, color: Brand.inkMuted),
                  ),
                )
              : Scrollbar(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemExtent: _rowHeight,
                    itemCount: shown.length,
                    itemBuilder: (BuildContext context, int i) {
                      final T item = shown[i];
                      final bool on =
                          r.selected != null && _same(item, r.selected as T);
                      return InkWell(
                        onTap: () => Navigator.of(context).pop(item),
                        child: Container(
                          color: on ? Brand.selected : null,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  r.itemLabel(item),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: on
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: on ? Brand.primary : Brand.ink,
                                  ),
                                ),
                              ),
                              if (on)
                                Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: Brand.primary,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

/// A short list of choices shown as radio buttons in a row (gender, Y/N).
class RadioRow<T> extends StatelessWidget {
  /// Creates the row.
  const RadioRow({
    super.key,
    required this.label,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.required = false,
    this.serverError,
  });

  /// Caption.
  final String label;

  /// Current value.
  final T? value;

  /// Value → text.
  final Map<T, String> choices;

  /// Called on change.
  final ValueChanged<T> onChanged;

  /// Must be chosen.
  final bool required;

  /// Error from the server.
  final String? serverError;

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      key: ValueKey<Object?>(value),
      initialValue: value,
      validator: (T? v) =>
          required && v == null ? _selectError(context, label) : null,
      builder: (FormFieldState<T> state) {
        final String? error = serverError ?? state.errorText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            RequiredLabel(label, required: required),
            RadioGroup<T>(
              groupValue: value,
              onChanged: (T? v) {
                if (v == null) return;
                state.didChange(v);
                onChanged(v);
              },
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) => Wrap(
                  spacing: 4,
                  children: <Widget>[
                    for (final MapEntry<T, String> c in choices.entries)
                      InkWell(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(24),
                        ),
                        onTap: () {
                          state.didChange(c.key);
                          onChanged(c.key);
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Radio<T>(
                                value: c.key,
                                activeColor: Brand.primary,
                              ),
                              // Options sit side by side; a label too long for
                              // the line wraps instead of overflowing.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: box.maxWidth - 64,
                                ),
                                child: Text(
                                  t(context, c.value),
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Brand.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  error,
                  style: const TextStyle(fontSize: 13, color: Brand.error),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Date chosen with the platform date picker.
class DateField extends StatelessWidget {
  /// Creates the field.
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.required = false,
    this.serverError,
    this.validator,
  });

  /// Caption.
  final String label;

  /// Current date.
  final DateTime? value;

  /// Called with the picked date.
  final ValueChanged<DateTime> onChanged;

  /// Earliest selectable date.
  final DateTime firstDate;

  /// Latest selectable date.
  final DateTime lastDate;

  /// Must be chosen.
  final bool required;

  /// Error from the server.
  final String? serverError;

  /// Extra check on the picked date.
  final String? Function(DateTime? value)? validator;

  /// `12 Dec 2026`.
  static String format(DateTime d) {
    const List<String> m = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final String localizedLabel = t(context, label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RequiredLabel(label, required: required),
        FormField<DateTime>(
          key: ValueKey<Object?>(value),
          initialValue: value,
          validator: (DateTime? v) {
            if (required && v == null) return _selectError(context, label);
            return validator?.call(v);
          },
          builder: (FormFieldState<DateTime> state) => Semantics(
            button: true,
            label: value == null
                ? tf(context, '{label}, not selected', <String, Object?>{
                    'label': localizedLabel,
                  })
                : '$localizedLabel, ${format(value!)}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              onTap: () async {
                final DateTime initial =
                    value ??
                    (lastDate.isBefore(DateTime(2000))
                        ? lastDate
                        : DateTime(1990));
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: initial.isAfter(lastDate)
                      ? lastDate
                      : (initial.isBefore(firstDate) ? firstDate : initial),
                  firstDate: firstDate,
                  lastDate: lastDate,
                  initialEntryMode: DatePickerEntryMode.calendar,
                  helpText: localizedLabel,
                );
                if (picked != null) {
                  state.didChange(picked);
                  onChanged(picked);
                }
              },
              child: InputDecorator(
                isEmpty: value == null,
                decoration: brandDecoration(
                  icon: Icons.calendar_month_outlined,
                  error: serverError ?? state.errorText,
                ),
                child: Text(
                  value == null ? t(context, 'Select date') : format(value!),
                  style: TextStyle(
                    fontSize: 16,
                    color: value == null ? Brand.inkMuted : Brand.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// White rounded card with a maroon icon badge and title, holding a form
/// section.
class SectionCard extends StatelessWidget {
  /// Creates the card.
  const SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });

  /// Badge icon.
  final IconData icon;

  /// Section title.
  final String title;

  /// Content.
  final List<Widget> children;

  /// Widget at the end of the title row (e.g. an edit button).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // A Material (not a decorated box) so list tiles inside show ink.
    return Material(
      color: Colors.white,
      elevation: 1.5,
      shadowColor: const Color(0x40000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        side: BorderSide(color: Brand.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Brand.primary,
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Icon(icon, size: 18, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(context, title),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Brand.primary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Vertical gap between form fields.
const SizedBox fieldGap = SizedBox(height: 14);

/// Re-exported so callers need one import.
typedef BrandInput = BrandTextField;

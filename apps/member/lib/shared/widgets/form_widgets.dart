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
  hintStyle: const TextStyle(fontSize: 16, color: Brand.inkMuted),
  errorText: error,
  errorStyle: const TextStyle(fontSize: 13, color: Brand.error),
  errorMaxLines: 2,
  filled: true,
  fillColor: Colors.white,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  prefixIcon: icon == null ? null : Icon(icon, size: 22, color: Brand.maroon),
  prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 48),
  suffixIcon: suffix,
  border: _border(Brand.fieldBorder),
  enabledBorder: _border(Brand.fieldBorder),
  focusedBorder: _border(Brand.maroon, 1.6),
  errorBorder: _border(Brand.error),
  focusedErrorBorder: _border(Brand.error, 1.6),
  disabledBorder: _border(const Color(0xFFE2D3CF)),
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
        style: const TextStyle(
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

  Future<void> _open(BuildContext context, FormFieldState<T> state) async {
    final T? picked = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Brand.cream,
      builder: (_) => _PickerSheet<T>(
        title: t(context, label),
        load: load,
        itemLabel: itemLabel,
        selected: value,
        isSame: isSame,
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
              child: InkWell(
                borderRadius: const BorderRadius.all(Radius.circular(10)),
                onTap: enabled ? () => _open(context, state) : null,
                child: InputDecorator(
                  isEmpty: value == null,
                  decoration: brandDecoration(
                    icon: icon,
                    error: error,
                    suffix: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Brand.maroon,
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
            );
          },
        ),
      ],
    );
  }
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.load,
    required this.itemLabel,
    required this.selected,
    this.isSame,
  });

  final String title;
  final Future<List<T>> Function() load;
  final String Function(T item) itemLabel;
  final T? selected;
  final bool Function(T a, T b)? isSame;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  late Future<List<T>> _items = widget.load();
  String _query = '';

  bool _same(T a, T b) => widget.isSame?.call(a, b) ?? a == b;

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.75;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FutureBuilder<List<T>>(
          future: _items,
          builder: (BuildContext context, AsyncSnapshot<List<T>> snap) {
            final List<Widget> header = <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Brand.maroon,
                  ),
                ),
              ),
            ];
            if (snap.connectionState != ConnectionState.done) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ...header,
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: Brand.maroon),
                  ),
                ],
              );
            }
            if (snap.hasError) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                ...header,
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    t(
                      context,
                      'Could not load the list. Check your connection and try again.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _items = widget.load()),
                  child: Text(t(context, 'Retry')),
                ),
                const SizedBox(height: 16),
                ],
              );
            }
            final List<T> all = snap.data!;
            final List<T> shown = _query.isEmpty
                ? all
                : all
                      .where(
                        (T e) => widget
                            .itemLabel(e)
                            .toLowerCase()
                            .contains(_query.toLowerCase()),
                      )
                      .toList();
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ...header,
                if (all.length > 8)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      autofocus: false,
                      onChanged: (String v) => setState(() => _query = v),
                      decoration: brandDecoration(
                        hint: t(context, 'Search'),
                        icon: Icons.search_rounded,
                      ),
                    ),
                  ),
                if (all.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      t(context, 'No entries yet.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: shown.length,
                    itemBuilder: (BuildContext context, int i) {
                      final T item = shown[i];
                      final bool selected =
                          widget.selected != null &&
                          _same(item, widget.selected as T);
                      return ListTile(
                        title: Text(widget.itemLabel(item)),
                        selected: selected,
                        selectedColor: Brand.maroon,
                        trailing: selected
                            ? const Icon(
                                Icons.check_rounded,
                                color: Brand.maroon,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(item),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            );
          },
        ),
      ),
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
                              Radio<T>(value: c.key, activeColor: Brand.maroon),
                              // Options sit side by side; a label too long for
                              // the line wraps instead of overflowing.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: box.maxWidth - 64,
                                ),
                                child: Text(
                                  t(context, c.value),
                                  style: const TextStyle(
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        side: BorderSide(color: Color(0xFFEBD9D3)),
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
                  decoration: const BoxDecoration(
                    color: Brand.maroon,
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Icon(icon, size: 18, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(context, title),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Brand.maroon,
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

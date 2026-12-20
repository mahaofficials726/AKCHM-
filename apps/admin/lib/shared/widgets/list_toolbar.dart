import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

/// Search box and filters above a table.
///
/// ```dart
/// AdminListToolbar(
///   searchHint: 'Search by name, registration number or mobile',
///   initialSearch: state.query.search,
///   onSearch: list.setSearch,          // debounced by the controller
///   filters: [AdminFilterDropdown<String>(…)],
/// )
/// ```
class AdminListToolbar extends StatelessWidget {
  /// Creates the toolbar.
  const AdminListToolbar({
    super.key,
    this.searchHint,
    this.initialSearch = '',
    this.onSearch,
    this.filters = const <Widget>[],
    this.onClear,
  });

  /// Placeholder naming what can be searched.
  final String? searchHint;

  /// Text to start with (the controller's current search).
  final String initialSearch;

  /// Called on every keystroke; pass `controller.setSearch`. Null hides
  /// the search box.
  final ValueChanged<String>? onSearch;

  /// Filter controls, shown after the search box.
  final List<Widget> filters;

  /// Shows a "Clear filters" text button when set.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (onSearch != null)
          AdminSearchBox(
            hint: searchHint ?? 'Search',
            initialValue: initialSearch,
            onChanged: onSearch!,
          ),
        ...filters,
        if (onClear != null)
          DmstButton.text(
            label: 'Clear filters',
            size: DmstButtonSize.sm,
            onPressed: onClear,
          ),
      ],
    ),
  );
}

/// Compact (40 px) search input with a clear button.
class AdminSearchBox extends StatefulWidget {
  /// Creates the box.
  const AdminSearchBox({
    super.key,
    required this.hint,
    this.initialValue = '',
    this.onChanged,
    this.onSubmitted,
    this.width = 320,
  });

  /// Placeholder.
  final String hint;

  /// Starting text.
  final String initialValue;

  /// Called on every change.
  final ValueChanged<String>? onChanged;

  /// Called on Enter.
  final ValueChanged<String>? onSubmitted;

  /// Box width.
  final double width;

  @override
  State<AdminSearchBox> createState() => _AdminSearchBoxState();
}

class _AdminSearchBoxState extends State<AdminSearchBox> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void didUpdateWidget(AdminSearchBox old) {
    super.didUpdateWidget(old);
    // Follow external resets ("Clear filters").
    if (widget.initialValue != old.initialValue &&
        widget.initialValue != _c.text) {
      _c.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return SizedBox(
      width: widget.width,
      child: ListenableBuilder(
        listenable: _c,
        builder: (BuildContext context, _) => TextField(
          controller: _c,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          textInputAction: TextInputAction.search,
          style: DmstTypography.body.copyWith(color: t.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            constraints: const BoxConstraints(minHeight: 40, maxHeight: 40),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            prefixIcon: const Icon(LucideIcons.search, size: 18),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 40,
            ),
            suffixIcon: _c.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(LucideIcons.x, size: 16),
                    onPressed: () {
                      _c.clear();
                      widget.onChanged?.call('');
                      widget.onSubmitted?.call('');
                    },
                  ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 40,
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice of an [AdminFilterDropdown].
class AdminFilterOption<T> {
  /// Creates an option.
  const AdminFilterOption(this.value, this.label);

  /// Value sent to the API.
  final T value;

  /// Text shown.
  final String label;
}

/// Compact (40 px) filter select. The first entry ([allLabel]) clears the
/// filter.
///
/// ```dart
/// AdminFilterDropdown<String>(
///   allLabel: 'All statuses',
///   value: state.query.filter('status') as String?,
///   options: const [AdminFilterOption('APPROVED', 'Approved'), …],
///   onChanged: (v) => list.setFilter('status', v),
/// )
/// ```
class AdminFilterDropdown<T> extends StatelessWidget {
  /// Creates the dropdown.
  const AdminFilterDropdown({
    super.key,
    required this.allLabel,
    required this.options,
    required this.value,
    required this.onChanged,
    this.width = 200,
    this.enabled = true,
  });

  /// Label of the "no filter" entry ("All statuses").
  final String allLabel;

  /// Choices.
  final List<AdminFilterOption<T>> options;

  /// Selected value; null means no filter.
  final T? value;

  /// Called with the new value (null for "all").
  final ValueChanged<T?> onChanged;

  /// Control width.
  final double width;

  /// Disables the control (e.g. taluk before a district is chosen).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool known =
        value != null &&
        options.any((AdminFilterOption<T> o) => o.value == value);
    return Semantics(
      label: allLabel,
      child: Container(
        width: width,
        height: 40,
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(
          color: enabled ? t.surface : t.disabledFill,
          borderRadius: DmstRadius.brMd,
          border: Border.all(color: known ? t.royal : t.border),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T?>(
            value: known ? value : null,
            isExpanded: true,
            borderRadius: DmstRadius.brMd,
            icon: Icon(
              LucideIcons.chevronDown,
              size: 16,
              color: t.textSecondary,
            ),
            style: DmstTypography.body.copyWith(color: t.textPrimary),
            hint: Text(
              allLabel,
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
            items: <DropdownMenuItem<T?>>[
              DropdownMenuItem<T?>(
                value: null,
                child: Text(allLabel, overflow: TextOverflow.ellipsis),
              ),
              for (final AdminFilterOption<T> o in options)
                DropdownMenuItem<T?>(
                  value: o.value,
                  child: Text(o.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: enabled ? onChanged : null,
          ),
        ),
      ),
    );
  }
}

/// Compact (40 px) date filter button: shows [label] until a date is
/// picked, then the date with a clear button.
///
/// ```dart
/// AdminDateFilter(
///   label: 'From date',
///   value: state.query.filter('from') as DateTime?,
///   onChanged: (d) => list.setFilter('from', d),   // sent as yyyy-MM-dd
/// )
/// ```
class AdminDateFilter extends StatelessWidget {
  /// Creates the filter.
  const AdminDateFilter({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  /// Placeholder, e.g. "From date".
  final String label;

  /// Selected date; null means no filter.
  final DateTime? value;

  /// Called with the picked date, or null when cleared.
  final ValueChanged<DateTime?> onChanged;

  /// Earliest selectable date (default 1 Jan 2000).
  final DateTime? firstDate;

  /// Latest selectable date (default today).
  final DateTime? lastDate;

  static const List<String> _months = <String>[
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

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final DateTime? v = value;
    final DateTime now = DateTime.now();
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: v == null ? t.border : t.royal),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            borderRadius: DmstRadius.brMd,
            onTap: () async {
              final DateTime? picked = await showDatePicker(
                context: context,
                initialDate: v ?? lastDate ?? now,
                firstDate: firstDate ?? DateTime(2000),
                lastDate: lastDate ?? now,
                helpText: label,
              );
              if (picked != null) onChanged(picked);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(LucideIcons.calendar, size: 16, color: t.textSecondary),
                  const SizedBox(width: 8),
                  Text(
                    v == null
                        ? label
                        : '$label: ${v.day} ${_months[v.month - 1]} ${v.year}',
                    style: DmstTypography.body.copyWith(
                      color: v == null ? t.textSecondary : t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (v != null)
            IconButton(
              tooltip: 'Clear ${label.toLowerCase()}',
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.x, size: 16),
              onPressed: () => onChanged(null),
            ),
        ],
      ),
    );
  }
}

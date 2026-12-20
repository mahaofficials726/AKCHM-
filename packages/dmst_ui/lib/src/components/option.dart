import 'package:flutter/widgets.dart';

/// One selectable option of a dropdown, search select, radio group or
/// segmented control.
@immutable
class DmstOption<T> {
  /// Creates an option.
  const DmstOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.enabled = true,
  });

  /// The value reported when the option is chosen.
  final T value;

  /// Visible text.
  final String label;

  /// Optional supporting text under the label.
  final String? subtitle;

  /// Optional leading icon.
  final IconData? icon;

  /// Whether the option can be chosen.
  final bool enabled;
}

/// Loads options for a search query (empty string for the initial list).
typedef DmstOptionLoader<T> = Future<List<DmstOption<T>>> Function(
  String query,
);

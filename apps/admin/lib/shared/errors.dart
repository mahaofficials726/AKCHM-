import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

/// The message to show for anything thrown by an API call.
String errorMessage(Object error) => ApiException.from(error).message;

/// Shows the failure of an action (approve, delete, export…) in a snackbar.
/// Cancelled requests are ignored. Use this for actions; forms show errors
/// inline with [FormSubmitController] and [AdminInlineError].
void showApiError(BuildContext context, Object error) {
  final ApiException e = ApiException.from(error);
  if (e.kind == ApiErrorKind.cancelled) return;
  final DmstTokens t = context.dmst;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: <Widget>[
            Icon(
              LucideIcons.circleAlert,
              size: 18,
              color: t.isDark ? t.danger : DmstColors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(e.message)),
          ],
        ),
        duration: const Duration(seconds: 6),
        showCloseIcon: true,
      ),
    );
}

/// Confirms a completed action in a snackbar: "Role saved", "Page published".
void showAdminMessage(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
}

/// Inline message banner for forms and pages (danger by default).
class AdminInlineError extends StatelessWidget {
  /// Creates a banner with [message]; renders nothing when it is null/empty.
  const AdminInlineError(this.message, {super.key, this.info = false});

  /// Text to show.
  final String? message;

  /// Uses the informational tone instead of danger.
  final bool info;

  @override
  Widget build(BuildContext context) {
    final String? m = message;
    if (m == null || m.isEmpty) return const SizedBox.shrink();
    final DmstTokens t = context.dmst;
    final Color tone = info ? t.info : t.danger;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: info ? t.infoSoft : t.dangerSoft,
          borderRadius: DmstRadius.brMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                info ? LucideIcons.info : LucideIcons.circleAlert,
                size: 18,
                color: tone,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                m,
                style: DmstTypography.body.copyWith(
                  color: t.onSoft(tone),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Submit state of a form: in-flight flag, a general message and
/// field-level messages mapped from `ApiException.fieldErrors`.
///
/// ```dart
/// final FormSubmitController _form = FormSubmitController(fields: {'name', 'code'});
///
/// // build (inside ListenableBuilder(listenable: _form, …)):
/// AdminInlineError(_form.message),
/// DmstTextField(label: 'Name', errorText: _form['name'], onChanged: (_) => _form.clear('name')),
/// DmstButton(label: 'Save district', loading: _form.submitting, onPressed: _save),
///
/// Future<void> _save() async {
///   final bool ok = await _form.run(() => api.post('/admin/masters/districts', body: {...}));
///   if (ok && mounted) { showAdminMessage(context, 'District saved'); Navigator.pop(context, true); }
/// }
/// ```
class FormSubmitController extends ChangeNotifier {
  /// Creates a controller. [fields] are the request field paths this form
  /// renders an input for; server messages for other fields are folded into
  /// [message] so nothing is lost.
  FormSubmitController({Set<String>? fields}) : _known = fields;

  final Set<String>? _known;
  Map<String, String> _fieldErrors = const <String, String>{};
  String? _message;
  bool _submitting = false;

  /// True while [run] is in flight.
  bool get submitting => _submitting;

  /// General message for the banner above the form.
  String? get message => _message;

  /// True when any message is set.
  bool get hasErrors => _message != null || _fieldErrors.isNotEmpty;

  /// Message for [field], for `DmstTextField.errorText`.
  String? operator [](String field) => _fieldErrors[field];

  /// Clears the message of [field] (call from `onChanged`).
  void clear(String field) {
    if (_fieldErrors.containsKey(field)) {
      _fieldErrors = Map<String, String>.of(_fieldErrors)..remove(field);
      notifyListeners();
    }
  }

  /// Clears everything.
  void clearAll() {
    _fieldErrors = const <String, String>{};
    _message = null;
    notifyListeners();
  }

  /// Sets a client-side field message.
  void setFieldError(String field, String message) {
    _fieldErrors = <String, String>{..._fieldErrors, field: message};
    notifyListeners();
  }

  /// Maps a thrown error onto the form.
  void setError(Object error) {
    final ApiException e = ApiException.from(error);
    final Map<String, String> all = e.fieldErrors;
    final Map<String, String> shown = <String, String>{};
    final List<String> other = <String>[];
    all.forEach((String field, String message) {
      if (_known == null || _known.contains(field)) {
        shown[field] = message;
      } else {
        other.add(message);
      }
    });
    _fieldErrors = shown;
    // A pure field-validation failure needs no banner when every message
    // sits next to its field.
    final bool onlyFields =
        e.code == 'VALIDATION_FAILED' && shown.isNotEmpty && other.isEmpty;
    _message = onlyFields ? null : <String>[e.message, ...other].join(' ');
    notifyListeners();
  }

  /// Runs [action] with the in-flight flag set. Returns true on success;
  /// on failure maps the error onto the form and returns false.
  Future<bool> run(Future<void> Function() action) async {
    if (_submitting) return false;
    _submitting = true;
    _message = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();
    try {
      await action();
      return true;
    } on Object catch (e) {
      setError(e);
      return false;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }
}

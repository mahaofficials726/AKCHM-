import 'dart:js_interop';

import 'package:web/web.dart' as web;

JSFunction? _listener;

/// Asks the browser to confirm before the tab is closed or reloaded while
/// [on] is true.
void setUnloadGuardImpl(bool on) {
  if (on && _listener == null) {
    _listener = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.window.addEventListener('beforeunload', _listener);
  } else if (!on && _listener != null) {
    web.window.removeEventListener('beforeunload', _listener);
    _listener = null;
  }
}

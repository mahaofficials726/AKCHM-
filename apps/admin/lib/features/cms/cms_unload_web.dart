import 'dart:js_interop';

import 'package:web/web.dart' as web;

JSFunction? _handler;

/// Turns the browser's "Leave site? Changes may not be saved" prompt on or
/// off for reload, tab close and typing another address.
void setLeaveWarning(bool on) {
  if (on && _handler == null) {
    _handler = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.window.addEventListener('beforeunload', _handler);
  } else if (!on && _handler != null) {
    web.window.removeEventListener('beforeunload', _handler);
    _handler = null;
  }
}

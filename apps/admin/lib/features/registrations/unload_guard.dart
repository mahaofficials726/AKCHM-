import 'unload_guard_stub.dart'
    if (dart.library.js_interop) 'unload_guard_web.dart';

/// While [on] is true the browser asks for confirmation before the tab is
/// closed or reloaded (unsaved form). Always switch it off again on dispose.
void setUnloadGuard(bool on) => setUnloadGuardImpl(on);

import 'package:flutter/foundation.dart';

/// True on Android and iOS, where touch targets must be at least 48 px.
bool get dmstTouchPlatform =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

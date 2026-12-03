import 'package:flutter/widgets.dart';

/// An unfocused desktop/browser window may still be visible beside another.
/// Refresh visible data there, but never treat an unfocused chat as read.
bool messagingCanRefresh(AppLifecycleState? state) =>
    state == null || state == AppLifecycleState.resumed ||
    state == AppLifecycleState.inactive;

bool messagingCanAcknowledge(AppLifecycleState? state) =>
    state == null || state == AppLifecycleState.resumed;

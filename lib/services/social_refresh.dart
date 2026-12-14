import 'dart:async';
import 'package:flutter/widgets.dart';
import 'auth_session.dart';
import 'messaging_realtime.dart';
import 'messaging_visibility.dart';

/// Recipient-specific push is a hint; periodic refresh also covers viewers
/// who are not the author. No subscriptions or timers for signed-out views.
class SocialRefresh {
  SocialRefresh({required this.canRefresh,required this.refresh,AuthSession? session,
    Stream<Map<String,dynamic>>? events}) : _session=session??authSession {
    _owner=_session.user;
    if (_owner == null) return;
    _timer = Timer.periodic(const Duration(seconds:8), (_) => _request());
    _events = (events??messagingRealtime.events).listen((event) {
      if (event['type']=='activity_changed' || event['type']=='ready') {
        _request();
      }
    });
  }
  final bool Function() canRefresh;
  final Future<void> Function() refresh;
  final AuthSession _session;
  late final AuthUser? _owner;
  Timer? _timer, _debounce;
  StreamSubscription<Map<String,dynamic>>? _events;
  bool _disposed = false, _running = false, _pending = false;

  void _request() {
    if (_disposed || !identical(_owner,_session.user)) return;
    if (_running) { _pending = true; return; }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds:350), () => unawaited(_run()));
  }

  Future<void> _run() async {
    if (_disposed || _running || !identical(_owner,_session.user) ||
        !messagingCanRefresh(WidgetsBinding.instance.lifecycleState) || !canRefresh()) {
      return;
    }
    _running = true;
    try { await refresh(); }
    catch (_) { /* Keep confirmed state; retry on the next refresh. */ }
    finally {
      _running = false;
      if (_pending) { _pending = false; _request(); }
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _debounce?.cancel();
    unawaited(_events?.cancel());
  }
}

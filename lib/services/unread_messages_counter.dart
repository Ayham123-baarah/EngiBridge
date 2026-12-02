import 'dart:async';

import 'package:flutter/foundation.dart';

/// Session-scoped unread count. Polling failures retain the last confirmed count.
class UnreadMessagesCounter extends ValueNotifier<int> {
  UnreadMessagesCounter({
    required Future<int> Function() load,
    required bool Function() canRefresh,
    this.interval = const Duration(seconds: 4),
  }) : _load = load, _canRefresh = canRefresh, super(0);

  final Future<int> Function() _load;
  final bool Function() _canRefresh;
  final Duration interval;
  Timer? _timer;
  bool _disposed = false;
  bool _loading = false;
  bool _queued = false;

  void start() {
    if (_disposed || _timer != null) return;
    _timer = Timer.periodic(interval, (_) {
      if (!_loading) unawaited(refresh());
    });
    unawaited(refresh());
  }

  /// Coalesce mutation-triggered refreshes while a request is in progress.
  Future<void> refresh() async {
    if (_disposed || !_canRefresh()) return;
    if (_loading) {
      _queued = true;
      return;
    }
    _loading = true;
    try {
      final count = await _load();
      if (!_disposed && _canRefresh() && !_queued && count >= 0) {
        value = count;
      }
    } catch (_) {
      // The next refresh retries; do not erase a known count on network errors.
    } finally {
      _loading = false;
      if (_queued) {
        _queued = false;
        if (!_disposed) unawaited(refresh());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

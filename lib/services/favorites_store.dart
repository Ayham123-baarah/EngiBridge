import 'sound_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'auth_session.dart';

/// One instance per authenticated workspace, shared across its screens.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore(this.session);
  final AuthSession session;
  final Set<String> _keys = {};
  final Set<String> _busy = {};
  bool _disposed = false;
  bool ready = false;
  bool loading = false;
  String? error;
  List<String> get keys => List.unmodifiable(_keys);
  bool contains(String key) => _keys.contains(key);
  bool busy(String key) => _busy.contains(key);

  bool _notificationScheduled = false;

  void _emit() {
    if (_disposed || _notificationScheduled) return;
    final scheduler = SchedulerBinding.instance;
    // Favorites are shared by retained workspace pages. A load triggered
    // during a sibling's mount must not mark those listeners dirty mid-build.
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      _notificationScheduled = true;
      scheduler.addPostFrameCallback((_) {
        _notificationScheduled = false;
        if (!_disposed) notifyListeners();
      });
      return;
    }
    notifyListeners();
  }

  Future<void> load() async {
    if (loading || _busy.isNotEmpty || _disposed) return;
    loading = true;
    error = null;
    _emit();
    try {
      final result = await session.authorizedRequest('GET', '/favorites');
      final rows = result['items'] as List;
      if (_disposed) return;
      _keys
        ..clear()
        ..addAll(rows.whereType<Map>().map((row) =>
          row['kind'] == 'listing' ? 'listing:${row['id']}' : 'catalog:${row['id']}'));
      ready = true;
    } catch (_) {
      error = 'Could not load favorites. Please retry.';
    } finally {
      loading = false;
      _emit();
    }
  }

  Future<void> toggle(String key) async {
    if (!ready || loading || busy(key) || _disposed) return;
    final separator = key.indexOf(':');
    if (separator < 0) return;
    final saved = !contains(key);
    _busy.add(key);
    _emit();
    try {
      await session.authorizedRequest('PUT', '/favorites', body: {
        'kind': key.substring(0, separator),
        'id': key.substring(separator + 1),
        'saved': saved,
      });
      if (_disposed) return;
      if (saved) { _keys.add(key); soundService.play(EngiSound.interaction); } else { _keys.remove(key); }
    } finally {
      _busy.remove(key);
      _emit();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

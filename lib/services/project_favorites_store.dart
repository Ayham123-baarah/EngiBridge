import 'sound_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'hardware_projects_repository.dart';

/// Independent, account-scoped project bookmarks.
class ProjectFavoritesStore extends ChangeNotifier {
  ProjectFavoritesStore(this.repository);
  final HardwareProjectsRepository repository;
  Set<String> _ids = {};
  final _busy = <String>{};
  bool ready = false;
  bool loading = false;
  bool _disposed = false;

  bool contains(String id) => _ids.contains(id);
  bool busy(String id) => _busy.contains(id);

  bool _notificationScheduled = false;

  void _emit() {
    if (_disposed || _notificationScheduled) return;
    final scheduler = SchedulerBinding.instance;
    // A screen may load bookmarks from initState/didUpdateWidget while
    // sibling screens already listen to the shared store. Do not invalidate
    // those siblings during the current build/layout/paint pass.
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
    if (_disposed || loading || _busy.isNotEmpty) return;
    loading = true;
    _emit();
    try {
      final ids = await repository.savedIds();
      if (_disposed) return;
      _ids = ids;
      ready = true;
    } catch (_) {
      if (!_disposed) ready = false;
    } finally {
      loading = false;
      _emit();
    }
  }

  Future<bool> toggle(String id) async {
    if (_disposed || loading || busy(id)) return false;
    if (!ready) await load();
    if (_disposed || !ready || loading || busy(id)) return false;
    final saved = !contains(id);
    _busy.add(id);
    _emit();
    try {
      await repository.setSaved(id, saved);
      if (_disposed) return false;
      if (saved) {
        _ids.add(id);
        soundService.play(EngiSound.interaction);
      } else {
        _ids.remove(id);
      }
      return true;
    } finally {
      _busy.remove(id);
      _emit();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'auth_session.dart';

/// One connection per authenticated workspace. REST remains authoritative.
class MessagingRealtime {
  MessagingRealtime(this._session);
  final AuthSession _session;
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _events.stream;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry, _heartbeat;
  AuthUser? _owner;
  String? _watch;
  bool _running = false, _ready = false;
  int _generation = 0, _attempts = 0, _lease = 0;
  DateTime? _lastReceived;
  bool get connected => _ready;

  int start() {
    stop();
    final lease = ++_lease;
    _owner = _session.user;
    if (_owner != null) {
      _running = true;
      unawaited(_connect());
    }
    return lease;
  }

  bool _valid(int generation) => _running && generation == _generation &&
      identical(_session.user, _owner);

  Future<void> _connect() async {
    final generation = ++_generation;
    final credentials = _session.messagingSocketCredentials();
    if (!_valid(generation) || credentials == null) return;
    try {
      final channel = WebSocketChannel.connect(credentials.uri);
      _channel = channel;
      _subscription = channel.stream.listen((raw) {
        if (!_valid(generation) || raw is! String) return;
        try {
          final data = jsonDecode(raw);
          if (data is! Map<String, dynamic> || data['type'] is! String) return;
          _lastReceived = DateTime.now();
          if (data['type'] == 'ready') {
            _ready = true;
            _attempts = 0;
            final watch = _watch;
            if (watch != null) _send({'type': 'watch', 'conversationId': watch});
          }
          _events.add(data);
        } catch (_) {
          // Ignore malformed frames, never display unvalidated socket data.
        }
      }, onError: (Object _) => _lost(generation), onDone: () => _lost(generation));
      await channel.ready.timeout(const Duration(seconds: 10));
      if (!_valid(generation)) return;
      _lastReceived = DateTime.now();
      _send({'type': 'auth', 'token': credentials.token});
      _heartbeat = Timer.periodic(const Duration(seconds: 12), (_) {
        if (!_valid(generation) || DateTime.now().difference(_lastReceived!).inSeconds > 30) {
          _lost(generation);
          return;
        }
        _send({'type': 'ping'});
      });
    } catch (_) {
      _lost(generation);
    }
  }

  void _send(Map<String, dynamic> data) {
    try { _channel?.sink.add(jsonEncode(data)); } catch (_) {}
  }

  void watch(String id) {
    _watch = id;
    if (_ready) _send({'type': 'watch', 'conversationId': id});
  }

  void unwatch(String id) {
    if (_watch != id) return;
    _watch = null;
    if (_ready) _send({'type': 'unwatch'});
  }

  void typing(String id) {
    if (_ready && _watch == id) _send({'type': 'typing', 'conversationId': id});
  }

  void _lost(int generation) {
    if (!_valid(generation)) return;
    _generation++;
    _ready = false;
    _events.add({'type': 'disconnected'});
    _closeTransport();
    final seconds = (2 << _attempts.clamp(0, 4).toInt()).clamp(2, 30).toInt();
    _attempts++;
    _retry = Timer(Duration(seconds: seconds), () {
      if (_running && identical(_session.user, _owner)) unawaited(_connect());
    });
  }

  void _closeTransport() {
    _heartbeat?.cancel();
    _heartbeat = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    final channel = _channel;
    _channel = null;
    if (channel != null) unawaited(channel.sink.close().then<void>((_) {}, onError: (Object _) {}));
  }

  void stop({int? lease}) {
    if (lease != null && lease != _lease) return;
    _running = false;
    _ready = false;
    _generation++;
    _retry?.cancel();
    _retry = null;
    _owner = null;
    _watch = null;
    _attempts = 0;
    _closeTransport();
  }
}

final messagingRealtime = MessagingRealtime(authSession);

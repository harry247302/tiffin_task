import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api/api_client.dart';
import 'config.dart';

/// WebSocket client. Emits a topic ('plans', 'menu', 'subscriptions') whenever
/// anyone changes data on the server, and '*' after a reconnect.
class RealtimeService {
  RealtimeService._();
  static final RealtimeService instance = RealtimeService._();

  final _ctrl = StreamController<String>.broadcast();
  Stream<String> get events => _ctrl.stream;

  WebSocketChannel? _ch;
  Timer? _retry;
  bool _want = false;
  bool _retried = false;

  void start() {
    if (_want) return;
    _want = true;
    _connect();
  }

  void stop() {
    _want = false;
    _retried = false;
    _retry?.cancel();
    _ch?.sink.close();
    _ch = null;
  }

  Future<void> _connect() async {
    final token = api.token;
    if (!_want || token == null) return;
    final base = kBaseUrl.replaceFirst(RegExp('^http'), 'ws');
    final uri = Uri.parse('$base/ws').replace(queryParameters: {'token': token});
    try {
      final ch = WebSocketChannel.connect(uri);
      _ch = ch;
      await ch.ready;
      if (_retried) _ctrl.add('*'); // missed events while offline: refresh everything
      ch.stream.listen((m) {
        try {
          _ctrl.add((jsonDecode(m as String) as Map)['topic'] as String);
        } catch (_) {}
      }, onDone: _scheduleRetry, onError: (_) => _scheduleRetry());
    } catch (_) {
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    if (!_want) return;
    _retried = true;
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), _connect);
  }
}

final realtime = RealtimeService.instance;

/// Add to a State to reload whenever one of [realtimeTopics] changes.
mixin RealtimeReload<T extends StatefulWidget> on State<T> {
  StreamSubscription<String>? _rtSub;

  Set<String> get realtimeTopics;
  void onRealtime();

  @override
  void initState() {
    super.initState();
    _rtSub = realtime.events.listen((t) {
      if (mounted && (t == '*' || realtimeTopics.contains(t))) onRealtime();
    });
  }

  @override
  void dispose() {
    _rtSub?.cancel();
    super.dispose();
  }
}

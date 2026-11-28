import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../auth/auth_provider.dart';
import '../config.dart';

/// Counter per topic ('plans', 'menu', 'subscriptions'). Data providers watch their
/// topic's counter, so a realtime event makes them refetch.
class TicksNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void bump(String topic) => state = {...state, topic: (state[topic] ?? 0) + 1};
  void bumpAll() => state = {for (final t in ['plans', 'menu', 'subscriptions']) t: (state[t] ?? 0) + 1};
}

final ticksProvider = NotifierProvider<TicksNotifier, Map<String, int>>(TicksNotifier.new);

/// Maintains exactly one WebSocket while signed in; reconnects with backoff.
class RealtimeNotifier extends Notifier<bool> {
  WebSocketChannel? _ch;
  Timer? _retry;
  StreamSubscription? _sub;
  int _attempt = 0;
  bool _hadOutage = false;
  bool _disposed = false;

  @override
  bool build() {
    final token = ref.watch(authProvider.select((a) => a.token));
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _close();
    });
    _close();
    _attempt = 0;
    _hadOutage = false;
    if (token != null) Future.microtask(() => _connect(token));
    return false; // connected?
  }

  void _close() {
    _retry?.cancel();
    _sub?.cancel();
    _sub = null;
    final c = _ch;
    _ch = null;
    c?.sink.close();
  }

  Future<void> _connect(String token) async {
    if (_disposed || _ch != null) return;
    final base = kApiBaseUrl.replaceFirst(RegExp('^http'), 'ws');
    final uri = Uri.parse('$base/ws').replace(queryParameters: {'token': token});
    try {
      final ch = WebSocketChannel.connect(uri);
      _ch = ch;
      await ch.ready;
      if (_disposed || _ch != ch) return;
      _attempt = 0;
      state = true;
      if (_hadOutage) ref.read(ticksProvider.notifier).bumpAll(); // missed events while offline
      _sub = ch.stream.listen((m) {
        try {
          final topic = (jsonDecode(m as String) as Map)['topic'];
          if (topic is String) ref.read(ticksProvider.notifier).bump(topic);
        } catch (_) {}
      }, onDone: () => _lost(token), onError: (_) => _lost(token));
    } catch (_) {
      _lost(token);
    }
  }

  void _lost(String token) {
    if (_disposed) return;
    _hadOutage = true;
    state = false;
    _sub?.cancel();
    _sub = null;
    _ch = null;
    _retry?.cancel();
    final secs = [2, 4, 8, 15, 30][_attempt.clamp(0, 4)];
    _attempt++;
    _retry = Timer(Duration(seconds: secs), () => _connect(token));
  }
}

final realtimeProvider = NotifierProvider<RealtimeNotifier, bool>(RealtimeNotifier.new);

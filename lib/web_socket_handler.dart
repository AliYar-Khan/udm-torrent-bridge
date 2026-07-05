import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:logging/logging.dart';

import 'torrent_engine.dart';
import 'models/torrent_status.dart';

class WebSocketHandler {
  final Logger _log = Logger('WebSocketHandler');
  final TorrentEngine _engine;
  final Set<WebSocketChannel> _clients = {};
  StreamSubscription<TorrentStatus>? _statusSub;

  WebSocketHandler({required TorrentEngine engine}) : _engine = engine {
    _statusSub = _engine.statusStream.listen(_broadcast);
  }

  void handle(WebSocketChannel channel) {
    _clients.add(channel);
    _log.info('WebSocket client connected (${_clients.length} total)');

    channel.stream.listen(
      (_) {},
      onDone: () {
        _clients.remove(channel);
        _log.info(
            'WebSocket client disconnected (${_clients.length} remaining)');
      },
      onError: (_) {
        _clients.remove(channel);
      },
    );
  }

  void _broadcast(TorrentStatus status) {
    if (_clients.isEmpty) return;

    final eventType = _determineEventType(status);
    final event = TorrentEvent(type: eventType, data: status);
    final json = jsonEncode(event.toJson());

    for (final client in _clients.toList()) {
      try {
        client.sink.add(json);
      } catch (e) {
        _log.warning('Failed to send to client: $e');
        _clients.remove(client);
      }
    }
  }

  String _determineEventType(TorrentStatus status) {
    if (status.state == TorrentState.error) return 'error';
    if (status.progress >= 1.0 && status.state == TorrentState.finished) {
      return 'complete';
    }
    return 'progress';
  }

  void dispose() {
    _statusSub?.cancel();
    for (final client in _clients.toList()) {
      client.sink.close();
    }
    _clients.clear();
  }
}

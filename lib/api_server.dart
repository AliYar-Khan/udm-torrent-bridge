import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:logging/logging.dart';

import 'torrent_engine.dart';
import 'web_socket_handler.dart';

class ApiServer {
  final Logger _log = Logger('ApiServer');
  final TorrentEngine _engine;
  late final WebSocketHandler _wsHandler;
  late final Router _router;
  HttpServer? _server;
  int _port;

  ApiServer({required TorrentEngine engine, int port = 45679})
      : _engine = engine,
        _port = port;

  int get port => _port;

  Future<int> start() async {
    _wsHandler = WebSocketHandler(engine: _engine);
    _router = _buildRouter();

    final handler = Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_corsMiddleware())
        .addHandler(_router);

    final wsUpgrader = webSocketHandler(
      (WebSocketChannel channel, String? protocol) {
        _wsHandler.handle(channel);
      },
    );

    _server = await shelf_io.serve(
      (request) async {
        if (request.requestedUri.path == '/ws') {
          return wsUpgrader(request);
        }
        return handler(request);
      },
      InternetAddress.loopbackIPv4,
      _port,
    );

    _port = _server!.port;
    _log.info('API server listening on 127.0.0.1:$_port');
    return _port;
  }

  Future<void> stop() async {
    _wsHandler.dispose();
    await _server?.close(force: true);
    _server = null;
  }

  Router _buildRouter() {
    final router = Router();

    router.get('/health', (request) {
      final statuses = _engine.getAllStatuses();
      return _jsonResponse(200, {
        'status': 'ok',
        'torrentCount': statuses.length,
        'port': _port,
      });
    });

    router.post('/torrents', (request) async {
      final body = await request.readAsString();
      final payload = jsonDecode(body) as Map<String, dynamic>;
      final url = payload['url'] as String;
      final savePath = payload['savePath'] as String;
      final downloadId = payload['downloadId'] as String?;

      String id;
      if (url.startsWith('magnet:')) {
        id = _engine.addMagnet(url, savePath);
      } else {
        id = _engine.addTorrentFile(url, savePath);
      }

      _log.info('Added torrent: $id ($url)');
      return _jsonResponse(200, {
        'downloadId': downloadId ?? id,
        'torrentId': id,
      });
    });

    router.post('/torrents/file', (request) async {
      final contentType = request.headers['content-type'] ?? '';
      if (!contentType.contains('multipart/form-data')) {
        return _jsonResponse(400, {'error': 'Expected multipart/form-data'});
      }

      final boundary = _extractBoundary(contentType);
      if (boundary == null) {
        return _jsonResponse(400, {'error': 'Missing boundary in Content-Type'});
      }

      final body = await request.readAsString();
      final parts = _parseMultipart(body, boundary);

      final fileBase64 = parts['file'];
      final savePath = parts['savePath'] ?? '';
      final downloadId = parts['downloadId'];

      if (fileBase64 == null) {
        return _jsonResponse(400, {'error': 'Missing file part'});
      }

      final tempDir = Directory.systemTemp;
      final tempFile = File(
        '${tempDir.path}/torrent_${DateTime.now().millisecondsSinceEpoch}.torrent',
      );
      await tempFile.writeAsBytes(base64Decode(fileBase64));

      final id = _engine.addTorrentFile(tempFile.path, savePath);
      await tempFile.delete();

      _log.info('Added torrent from file: $id');
      return _jsonResponse(200, {
        'downloadId': downloadId ?? id,
        'torrentId': id,
      });
    });

    router.get('/torrents', (request) {
      final statuses = _engine.getAllStatuses();
      final list = statuses.values.map((s) => s.toJson()).toList();
      return _jsonResponse(200, list);
    });

    router.get('/torrents/<downloadId>', (request, downloadId) {
      final status = _engine.getStatus(downloadId);
      if (status == null) {
        return _jsonResponse(404, {'error': 'Torrent not found'});
      }
      return _jsonResponse(200, status.toJson());
    });

    router.post('/torrents/<downloadId>/pause', (request, downloadId) {
      _engine.pauseTorrent(downloadId);
      return _jsonResponse(200, {'status': 'paused'});
    });

    router.post('/torrents/<downloadId>/resume', (request, downloadId) {
      _engine.resumeTorrent(downloadId);
      return _jsonResponse(200, {'status': 'resumed'});
    });

    router.post('/torrents/<downloadId>/remove', (request, downloadId) async {
      final body = await request.readAsString();
      final deleteFiles = body.isNotEmpty
          ? (jsonDecode(body) as Map<String, dynamic>)['deleteFiles'] as bool? ??
              false
          : false;
      _engine.removeTorrent(downloadId, deleteFiles: deleteFiles);
      return _jsonResponse(200, {'status': 'removed'});
    });

    router.put('/settings', (request) async {
      final body = await request.readAsString();
      final settings = jsonDecode(body) as Map<String, dynamic>;

      if (settings.containsKey('downloadLimit')) {
        _engine.setDownloadLimit((settings['downloadLimit'] as num).toInt());
      }
      if (settings.containsKey('uploadLimit')) {
        _engine.setUploadLimit((settings['uploadLimit'] as num).toInt());
      }

      return _jsonResponse(200, {'status': 'updated'});
    });

    router.post('/shutdown', (request) async {
      _log.info('Shutdown requested');
      _engine.disposeAll();
      unawaited(stop());
      return _jsonResponse(200, {'status': 'shutting_down'});
    });

    return router;
  }

  Middleware _corsMiddleware() {
    return (handler) {
      return (request) {
        if (request.method == 'OPTIONS') {
          return Response(200, headers: {
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
            'Access-Control-Allow-Headers': 'Content-Type, Authorization',
          });
        }
        return _addCorsHeader(handler(request));
      };
    };
  }

  FutureOr<Response> _addCorsHeader(FutureOr<Response> response) {
    if (response is Future<Response>) {
      return response.then((r) => r.change(headers: {
        'Access-Control-Allow-Origin': '*',
      }));
    }
    return response.change(headers: {
      'Access-Control-Allow-Origin': '*',
    });
  }

  Response _jsonResponse(int status, Object body) {
    final json = jsonEncode(body);
    return Response(status,
        headers: {'content-type': 'application/json'}, body: json);
  }

  String? _extractBoundary(String contentType) {
    final match = RegExp(r'boundary=(.+?)(?:;|$)').firstMatch(contentType);
    return match?.group(1)?.trim();
  }

  Map<String, String> _parseMultipart(String body, String boundary) {
    final result = <String, String>{};

    String? currentField;
    for (final part in body.split('--$boundary')) {
      if (part.trim().isEmpty || part.contains('--')) continue;

      final nameMatch = RegExp(r'name="([^"]+)"').firstMatch(part);
      if (nameMatch != null) {
        currentField = nameMatch.group(1);
        final contentStart = part.indexOf('\r\n\r\n');
        if (contentStart != -1) {
          final value = part.substring(contentStart + 4).trim();
          if (currentField == 'file' && value.isNotEmpty) {
            result['file'] = base64Encode(utf8.encode(value));
          } else if (currentField != null && value.isNotEmpty) {
            result[currentField] = value;
          }
        }
      }
    }

    return result;
  }
}

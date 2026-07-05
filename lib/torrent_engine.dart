import 'dart:async';

import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:logging/logging.dart';

import 'models/torrent_status.dart' as model;

class TorrentEngine {
  final Logger _log = Logger('TorrentEngine');
  final Map<String, int> _idToTorrent = {};
  final Map<int, String> _torrentToId = {};
  int _nextId = 1;
  bool _initialized = false;

  final StreamController<model.TorrentStatus> _statusController =
      StreamController<model.TorrentStatus>.broadcast();

  Stream<model.TorrentStatus> get statusStream => _statusController.stream;

  Future<void> init({
    int downloadLimit = 0,
    int uploadLimit = 0,
    bool fetchTrackers = true,
    String? defaultSavePath,
  }) async {
    if (_initialized) return;
    await LibtorrentFlutter.init(
      downloadLimit: downloadLimit,
      uploadLimit: uploadLimit,
      defaultSavePath: defaultSavePath,
      fetchTrackers: fetchTrackers,
      pollInterval: const Duration(milliseconds: 500),
    );
    _initialized = true;
    final engine = LibtorrentFlutter.instance;
    engine.torrentUpdates.listen(_onTorrentUpdates);
  }

  String addMagnet(String magnetUrl, String savePath) {
    final id = 'torrent_${_nextId++}';
    final engine = LibtorrentFlutter.instance;
    final torrentId = engine.addMagnet(magnetUrl, savePath);
    _idToTorrent[id] = torrentId;
    _torrentToId[torrentId] = id;
    _log.info('Added magnet: $id -> torrent#$torrentId');
    return id;
  }

  String addTorrentFile(String filePath, String savePath) {
    final id = 'torrent_${_nextId++}';
    final engine = LibtorrentFlutter.instance;
    final torrentId = engine.addTorrentFile(filePath, savePath);
    _idToTorrent[id] = torrentId;
    _torrentToId[torrentId] = id;
    _log.info('Added torrent file: $id -> torrent#$torrentId');
    return id;
  }

  void removeTorrent(String downloadId, {bool deleteFiles = false}) {
    final torrentId = _idToTorrent[downloadId];
    if (torrentId == null) return;
    final engine = LibtorrentFlutter.instance;
    engine.removeTorrent(torrentId, deleteFiles: deleteFiles);
    _torrentToId.remove(torrentId);
    _idToTorrent.remove(downloadId);
    _log.info(
      'Removed torrent: $downloadId (torrent#$torrentId, delete=$deleteFiles)',
    );
  }

  void pauseTorrent(String downloadId) {
    final torrentId = _idToTorrent[downloadId];
    if (torrentId == null) return;
    LibtorrentFlutter.instance.pauseTorrent(torrentId);
  }

  void resumeTorrent(String downloadId) {
    final torrentId = _idToTorrent[downloadId];
    if (torrentId == null) return;
    LibtorrentFlutter.instance.resumeTorrent(torrentId);
  }

  model.TorrentStatus? getStatus(String downloadId) {
    final torrentId = _idToTorrent[downloadId];
    if (torrentId == null) return null;
    final engine = LibtorrentFlutter.instance;
    final info = engine.torrents[torrentId];
    if (info == null) return null;
    return _mapStatus(downloadId, torrentId, info);
  }

  Map<String, model.TorrentStatus> getAllStatuses() {
    final engine = LibtorrentFlutter.instance;
    final result = <String, model.TorrentStatus>{};
    for (final entry in _idToTorrent.entries) {
      final info = engine.torrents[entry.value];
      if (info != null) {
        result[entry.key] = _mapStatus(entry.key, entry.value, info);
      }
    }
    return result;
  }

  void setDownloadLimit(int bytes) {
    LibtorrentFlutter.instance.setDownloadLimit(bytes);
  }

  void setUploadLimit(int bytes) {
    LibtorrentFlutter.instance.setUploadLimit(bytes);
  }

  void disposeAll() {
    final engine = LibtorrentFlutter.instance;
    for (final torrentId in _torrentToId.keys) {
      engine.removeTorrent(torrentId, deleteFiles: false);
    }
    _idToTorrent.clear();
    _torrentToId.clear();
  }

  Future<void> dispose() async {
    disposeAll();
    _statusController.close();
    await LibtorrentFlutter.instance.dispose();
  }

  void _onTorrentUpdates(Map<int, TorrentInfo> torrents) {
    for (final entry in torrents.entries) {
      final torrentId = entry.key;
      final info = entry.value;
      final downloadId = _torrentToId[torrentId];
      if (downloadId == null) continue;

      final status = _mapStatus(downloadId, torrentId, info);
      _statusController.add(status);
    }
  }

  model.TorrentStatus _mapStatus(
      String downloadId, int torrentId, TorrentInfo info) {
    final state = _mapState(info);
    return model.TorrentStatus(
      downloadId: downloadId,
      torrentId: torrentId,
      name: info.name,
      infoHash: null,
      state: state,
      progress: info.progress,
      downloadRate: info.downloadRate,
      uploadRate: info.uploadRate,
      totalSize: info.totalWanted,
      totalDone: info.totalDone,
      numPeers: info.numPeers,
      numSeeds: info.numSeeds,
      hasMetadata: info.hasMetadata,
    );
  }

  model.TorrentState _mapState(TorrentInfo info) {
    if (!info.hasMetadata) return model.TorrentState.resolving;
    switch (info.state) {
      case TorrentState.downloading:
      case TorrentState.downloadingMetadata:
      case TorrentState.checkingFiles:
      case TorrentState.checkingResume:
      case TorrentState.allocating:
        return model.TorrentState.downloading;
      case TorrentState.finished:
      case TorrentState.seeding:
        return model.TorrentState.finished;
      case TorrentState.error:
        return model.TorrentState.error;
      default:
        return model.TorrentState.downloading;
    }
  }
}

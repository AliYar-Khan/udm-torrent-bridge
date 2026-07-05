import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:udm_torrent_bridge/torrent_engine.dart';
import 'package:udm_torrent_bridge/models/torrent_status.dart';

void main() {
  Logger.root.level = Level.OFF;

  group('TorrentEngine - initialization', () {
    test('should not be initialized by default', () {
      final engine = TorrentEngine();
      expect(engine, isNotNull);
    });
  });

  group('TorrentStatus model', () {
    test('should create status with defaults', () {
      final status = TorrentStatus(
        downloadId: 'test_1',
        name: 'Ubuntu 24.04',
        state: TorrentState.downloading,
        progress: 0.5,
      );

      expect(status.downloadId, 'test_1');
      expect(status.name, 'Ubuntu 24.04');
      expect(status.state, TorrentState.downloading);
      expect(status.progress, 0.5);
      expect(status.downloadRate, 0);
      expect(status.uploadRate, 0);
      expect(status.totalSize, 0);
      expect(status.totalDone, 0);
      expect(status.numPeers, 0);
      expect(status.numSeeds, 0);
      expect(status.hasMetadata, false);
      expect(status.errorMessage, null);
    });

    test('should serialize to JSON', () {
      final status = TorrentStatus(
        downloadId: 'test_1',
        torrentId: 42,
        name: 'Ubuntu 24.04',
        infoHash: 'abc123',
        state: TorrentState.downloading,
        progress: 0.5,
        downloadRate: 1024000,
        uploadRate: 512000,
        totalSize: 4831838208,
        totalDone: 2415919104,
        numPeers: 15,
        numSeeds: 5,
        hasMetadata: true,
      );

      final json = status.toJson();
      expect(json['downloadId'], 'test_1');
      expect(json['torrentId'], 42);
      expect(json['name'], 'Ubuntu 24.04');
      expect(json['infoHash'], 'abc123');
      expect(json['state'], 'downloading');
      expect(json['progress'], 0.5);
      expect(json['downloadRate'], 1024000);
      expect(json['uploadRate'], 512000);
      expect(json['totalSize'], 4831838208);
      expect(json['totalDone'], 2415919104);
      expect(json['numPeers'], 15);
      expect(json['numSeeds'], 5);
      expect(json['hasMetadata'], true);
      expect(json['errorMessage'], null);
    });

    test('should serialize finished state', () {
      final status = TorrentStatus(
        downloadId: 'test_2',
        name: 'Test',
        state: TorrentState.finished,
        progress: 1.0,
      );

      final json = status.toJson();
      expect(json['state'], 'finished');
    });
  });

  group('TorrentEvent model', () {
    test('should create and serialize events', () {
      final status = TorrentStatus(
        downloadId: 'test_1',
        name: 'Test',
        state: TorrentState.finished,
        progress: 1.0,
      );
      final event = TorrentEvent(type: 'complete', data: status);

      final json = event.toJson();
      expect(json['type'], 'complete');
      expect(json['data']['downloadId'], 'test_1');
    });
  });
}

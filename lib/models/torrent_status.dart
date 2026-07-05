enum TorrentState { resolving, downloading, finished, stopped, error }

class TorrentStatus {
  final String downloadId;
  final int? torrentId;
  final String name;
  final String? infoHash;
  final TorrentState state;
  final double progress;
  final int downloadRate;
  final int uploadRate;
  final int totalSize;
  final int totalDone;
  final int numPeers;
  final int numSeeds;
  final bool hasMetadata;
  final String? errorMessage;

  const TorrentStatus({
    required this.downloadId,
    this.torrentId,
    required this.name,
    this.infoHash,
    required this.state,
    required this.progress,
    this.downloadRate = 0,
    this.uploadRate = 0,
    this.totalSize = 0,
    this.totalDone = 0,
    this.numPeers = 0,
    this.numSeeds = 0,
    this.hasMetadata = false,
    this.errorMessage,
  });

  Map<String, dynamic> toJson() => {
        'downloadId': downloadId,
        'torrentId': torrentId,
        'name': name,
        'infoHash': infoHash,
        'state': state.name,
        'progress': progress,
        'downloadRate': downloadRate,
        'uploadRate': uploadRate,
        'totalSize': totalSize,
        'totalDone': totalDone,
        'numPeers': numPeers,
        'numSeeds': numSeeds,
        'hasMetadata': hasMetadata,
        'errorMessage': errorMessage,
      };
}

class TorrentEvent {
  final String type;
  final TorrentStatus data;

  const TorrentEvent({required this.type, required this.data});

  Map<String, dynamic> toJson() => {
        'type': type,
        'data': data.toJson(),
      };
}

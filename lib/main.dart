import 'dart:io';

import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

import 'torrent_engine.dart';
import 'api_server.dart';

void main(List<String> args) async {
  Logger.root.level = Level.ALL;
  Logger.root.onRecord.listen((record) {
    final line = '${record.level.name}: ${record.time}: ${record.message}';
    if (record.error != null) {
      stderr.writeln('$line\n${record.error}');
    } else {
      stderr.writeln(line);
    }
  });

  WidgetsFlutterBinding.ensureInitialized();

  var port = 45679;
  var downloadLimit = 0;
  var uploadLimit = 0;
  var fetchTrackers = true;
  String? defaultSavePath;

  for (final arg in args) {
    if (arg.startsWith('--port=')) {
      port = int.tryParse(arg.split('=').last) ?? 45679;
    } else if (arg.startsWith('--download-limit=')) {
      downloadLimit = int.tryParse(arg.split('=').last) ?? 0;
    } else if (arg.startsWith('--upload-limit=')) {
      uploadLimit = int.tryParse(arg.split('=').last) ?? 0;
    } else if (arg.startsWith('--fetch-trackers=')) {
      fetchTrackers = arg.split('=').last != 'false';
    } else if (arg.startsWith('--save-path=')) {
      defaultSavePath = arg.split('=').last;
    }
  }

  final torrentEngine = TorrentEngine();
  await torrentEngine.init(
    downloadLimit: downloadLimit,
    uploadLimit: uploadLimit,
    fetchTrackers: fetchTrackers,
    defaultSavePath: defaultSavePath,
  );

  final apiServer = ApiServer(engine: torrentEngine, port: port);
  final actualPort = await apiServer.start();

  stdout.writeln('BRIDGE_READY:$actualPort');
  stdout.flush();

  stdin.listen((_) {});
  await stdin.drain<List<int>>();

  await apiServer.stop();
  await torrentEngine.dispose();
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Native `dart:io` WebSocket transport for Microsoft Edge Neural TTS & MP3 cache.
Future<Uint8List?> edgeSynthesize({
  required String wssUrl,
  required Map<String, dynamic> headers,
  required String configFrame,
  required String ssmlFrame,
  Duration timeout = const Duration(seconds: 4),
}) async {
  WebSocket? socket;
  try {
    socket = await WebSocket.connect(wssUrl, headers: headers).timeout(timeout);
    socket.add(configFrame);
    socket.add(ssmlFrame);

    final audioBuilder = BytesBuilder(copy: false);
    final completer = Completer<Uint8List?>();
    late final StreamSubscription<dynamic> sub;
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.complete(
          audioBuilder.length > 0 ? audioBuilder.toBytes() : null,
        );
      }
    });

    sub = socket.listen(
      (dynamic message) {
        if (message is String) {
          if (message.contains('Path:turn.end')) {
            timer.cancel();
            if (!completer.isCompleted) {
              completer.complete(
                audioBuilder.length > 0 ? audioBuilder.toBytes() : null,
              );
            }
          }
          return;
        }
        if (message is List<int> && message.length > 2) {
          final bytes = message is Uint8List
              ? message
              : Uint8List.fromList(message);
          final headerLen = (bytes[0] << 8) | bytes[1];
          final dataOffset = 2 + headerLen;
          if (dataOffset <= bytes.length) {
            final headerText = String.fromCharCodes(bytes, 2, dataOffset);
            if (headerText.contains('Path:audio')) {
              audioBuilder.add(Uint8List.sublistView(bytes, dataOffset));
            }
          }
        }
      },
      onError: (_) {
        timer.cancel();
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
      onDone: () {
        timer.cancel();
        if (!completer.isCompleted) {
          completer.complete(
            audioBuilder.length > 0 ? audioBuilder.toBytes() : null,
          );
        }
      },
      cancelOnError: true,
    );

    final result = await completer.future;
    await sub.cancel();
    return result;
  } on Object {
    return null;
  } finally {
    try {
      await socket?.close();
    } on Object {
      // Ignore WebSocket close cleanup failure.
    }
  }
}

Future<String?> defaultTtsCacheDirPath() async {
  try {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'tts_cache'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  } on Object {
    return null;
  }
}

Future<Uint8List?> readCachedAudioFile(String filePath) async {
  try {
    final file = File(filePath);
    if (!file.existsSync()) {
      return null;
    }
    final bytes = await file.readAsBytes();
    return bytes.length > 128 ? bytes : null;
  } on Object {
    return null;
  }
}

Future<void> writeCachedAudioFile(String filePath, Uint8List bytes) async {
  try {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  } on Object {
    // Cache writes are best-effort.
  }
}

Future<void> clearCachedAudioDir(String dirPath) async {
  try {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      return;
    }
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.mp3')) {
        await entity.delete();
      }
    }
  } on Object {
    // Ignore cleanup errors.
  }
}

Future<int> countCachedAudioFiles(String dirPath) async {
  try {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      return 0;
    }
    var count = 0;
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.mp3')) {
        count++;
      }
    }
    return count;
  } on Object {
    return 0;
  }
}

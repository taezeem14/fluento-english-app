import 'dart:typed_data';

/// Fallback Web/non-IO transport stub for Edge Neural TTS & file MP3 cache.
Future<Uint8List?> edgeSynthesize({
  required String wssUrl,
  required Map<String, dynamic> headers,
  required String configFrame,
  required String ssmlFrame,
  Duration timeout = const Duration(seconds: 4),
}) async {
  return null;
}

Future<String?> defaultTtsCacheDirPath() async => null;

Future<Uint8List?> readCachedAudioFile(String filePath) async => null;

Future<void> writeCachedAudioFile(String filePath, Uint8List bytes) async {}

Future<void> clearCachedAudioDir(String dirPath) async {}

Future<int> countCachedAudioFiles(String dirPath) async => 0;

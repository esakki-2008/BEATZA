import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Copies an imported audio file into BEATZA's private app storage.
/// This keeps the app's library playable if the original file is moved.
Future<String?> storeAudioFile(String sourcePath, String title) async {
  final source = File(sourcePath);
  if (!await source.exists()) return null;

  final supportDirectory = await getApplicationSupportDirectory();
  final musicDirectory = Directory('${supportDirectory.path}${Platform.pathSeparator}music');
  if (!await musicDirectory.exists()) {
    await musicDirectory.create(recursive: true);
  }
  final managedPrefix = '${musicDirectory.path}${Platform.pathSeparator}';
  if (sourcePath.startsWith(managedPrefix)) return sourcePath;

  final extension = sourcePath.contains('.')
      ? sourcePath.substring(sourcePath.lastIndexOf('.'))
      : '';
  final safeTitle = title
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final baseName = safeTitle.isEmpty ? 'track' : safeTitle;
  final destination = File('${musicDirectory.path}${Platform.pathSeparator}$baseName$extension');
  if (await destination.exists()) return destination.path;

  final copied = await source.copy(destination.path);
  return copied.path;
}

/// Returns the size of a local file in bytes.
Future<int> audioFileSize(String path) async {
  final file = File(path);
  if (!await file.exists()) return 0;
  return file.length();
}

/// Deletes a file only when it is inside BEATZA's managed music directory.
Future<bool> deleteManagedAudioFile(String path) async {
  final supportDirectory = await getApplicationSupportDirectory();
  final musicDirectory = Directory(
    '${supportDirectory.path}${Platform.pathSeparator}music',
  );
  final file = File(path);
  if (!await file.exists() || !await musicDirectory.exists()) return false;

  final resolvedDirectory = await musicDirectory.resolveSymbolicLinks();
  final resolvedFile = await file.resolveSymbolicLinks();
  if (File(resolvedFile).parent.path != resolvedDirectory) return false;

  await file.delete();
  return true;
}

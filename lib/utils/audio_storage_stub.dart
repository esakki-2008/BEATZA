/// Web keeps imported audio in browser-managed storage instead of app files.
Future<String?> storeAudioFile(String sourcePath, String title) async => sourcePath;

/// Estimates the byte size of a browser data URI; browser storage owns the data.
Future<int> audioFileSize(String path) async {
  if (!path.startsWith('data:')) return 0;
  final comma = path.indexOf(',');
  if (comma < 0) return 0;
  final metadata = path.substring(0, comma);
  final payload = path.substring(comma + 1);
  if (metadata.endsWith(';base64')) {
    final unpadded = payload.replaceAll(RegExp(r'=+$'), '');
    return (unpadded.length * 3) ~/ 4;
  }
  return Uri.decodeComponent(payload).length;
}

/// Browser data is released when its library entry is removed.
Future<bool> deleteManagedAudioFile(String path) async => false;

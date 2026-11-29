import 'dart:typed_data';

import 'package:http/http.dart' as http;

final Map<String, Uint8List> _webMediaCache = {};

bool isSocketException(Object error) => false;

bool isFileSystemException(Object error) => false;

String socketErrorDetail(Object error) => '$error';

bool get isAndroidPlatform => false;

Future<Uint8List?> readLocalMediaCache(String cacheKey) async =>
    _webMediaCache[cacheKey];

Future<void> writeLocalMediaCache(String cacheKey, Uint8List bytes) async {
  _webMediaCache[cacheKey] = bytes;
}

Future<void> clearLocalMediaCache() async {
  _webMediaCache.clear();
}

Future<String> saveDownloadedBytes(String filename, Uint8List bytes) async {
  final sizeKb = (bytes.length / 1024).toStringAsFixed(1);
  return 'Berkas $filename ($sizeKb KB) siap. Unduhan penyimpanan lokal penuh tersedia di Android.';
}

Future<List<Map<String, String>>> persistOutboxFilesPlatform(
  List<Map<String, String>> files,
) async => files;

Future<void> cleanupOutboxFilesPlatform(
  List<Map<String, String>> files,
) async {}

Future<http.MultipartFile?> buildMultipartFile({
  required String field,
  required String path,
  String? filename,
  Uint8List? bytes,
}) async {
  if (bytes != null) {
    return http.MultipartFile.fromBytes(
      field,
      bytes,
      filename: filename ?? 'upload.bin',
    );
  }
  if (path.startsWith('blob:') || path.startsWith('http')) {
    final res = await http.get(Uri.parse(path));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Berkas lokal sementara tidak dapat dibaca (HTTP ${res.statusCode}).');
    }
    return http.MultipartFile.fromBytes(
      field,
      res.bodyBytes,
      filename: filename ?? 'upload.jpg',
    );
  }
  return null;
}

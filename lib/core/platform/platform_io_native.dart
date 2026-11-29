import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

bool isSocketException(Object error) => error is SocketException;

bool isFileSystemException(Object error) => error is FileSystemException;

String socketErrorDetail(Object error) =>
    error is SocketException ? (error.osError?.message ?? error.message) : '$error';

bool get isAndroidPlatform => Platform.isAndroid;

Future<Directory> _mediaCacheDir() async {
  final base = await getTemporaryDirectory();
  final dir = Directory(p.join(base.path, 'simpro_media_cache'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<Uint8List?> readLocalMediaCache(String cacheKey) async {
  final dir = await _mediaCacheDir();
  final file = File(p.join(dir.path, '$cacheKey.bin'));
  if (await file.exists()) {
    final bytes = await file.readAsBytes();
    if (bytes.isNotEmpty) return bytes;
  }
  return null;
}

Future<void> writeLocalMediaCache(String cacheKey, Uint8List bytes) async {
  final dir = await _mediaCacheDir();
  final file = File(p.join(dir.path, '$cacheKey.bin'));
  await file.writeAsBytes(bytes, flush: true);
}

Future<void> clearLocalMediaCache() async {
  try {
    final dir = await _mediaCacheDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  } catch (_) {}
}

Future<String> saveDownloadedBytes(String filename, Uint8List bytes) async {
  final dir = await getApplicationDocumentsDirectory();
  final downloadsDir = Directory(p.join(dir.path, 'downloads'));
  if (!await downloadsDir.exists()) {
    await downloadsDir.create(recursive: true);
  }
  var sanitized = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  sanitized = sanitized.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (sanitized.isEmpty || sanitized.replaceAll('.', '').replaceAll('_', '').isEmpty) {
    sanitized = 'dokumen_${DateTime.now().millisecondsSinceEpoch}.bin';
  }
  final file = File(p.join(downloadsDir.path, sanitized));
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<List<Map<String, String>>> persistOutboxFilesPlatform(
  List<Map<String, String>> files,
) async {
  if (files.isEmpty) return const [];
  final docs = await getApplicationDocumentsDirectory();
  final outboxDir = Directory(p.join(docs.path, 'outbox_files'));
  if (!await outboxDir.exists()) {
    await outboxDir.create(recursive: true);
  }

  final copied = <Map<String, String>>[];
  for (var i = 0; i < files.length; i++) {
    final f = files[i];
    final srcPath = f['path'] ?? '';
    if (srcPath.isEmpty) continue;
    final source = File(srcPath);
    if (!await source.exists()) continue;

    if (p.isWithin(outboxDir.path, source.path)) {
      copied.add(f);
      continue;
    }

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final base = p.basename(source.path).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final destPath = p.join(outboxDir.path, '${stamp}_${i}_$base');
    await source.copy(destPath);
    copied.add({
      'field': f['field'] ?? 'file',
      'path': destPath,
      'filename': f['filename'] ?? base,
    });
  }
  return copied;
}

Future<void> cleanupOutboxFilesPlatform(List<Map<String, String>> files) async {
  if (files.isEmpty) return;
  try {
    final docs = await getApplicationDocumentsDirectory();
    final outboxRoot = p.join(docs.path, 'outbox_files');
    for (final file in files) {
      final path = file['path'] ?? '';
      if (path.isNotEmpty && p.isWithin(outboxRoot, path)) {
        final target = File(path);
        if (await target.exists()) {
          await target.delete();
        }
      }
    }
  } catch (_) {}
}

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
  if (path.isEmpty) return null;
  return http.MultipartFile.fromPath(field, path, filename: filename);
}

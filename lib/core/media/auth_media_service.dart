import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../platform/platform_io.dart';

/// Pengunduh dan cache lokal untuk berkas/gambar terproteksi Laravel Sanctum (`/api/v1/media/*` & `/documents/{id}/download`).
class AuthMediaService {
  static const int _maxMemoryEntries = 48;

  final ApiClient apiClient;
  final bool enableDiskCache;
  final Map<String, Future<Uint8List?>> _inFlight = {};
  final Map<String, Uint8List> _memoryCache = {};

  AuthMediaService({
    required this.apiClient,
    this.enableDiskCache = true,
  });

  String _cacheKey(String url) {
    final bytes = utf8.encode(url);
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  void _putMemory(String url, Uint8List bytes) {
    if (bytes.isEmpty) return;
    if (!_memoryCache.containsKey(url) &&
        _memoryCache.length >= _maxMemoryEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
    _memoryCache[url] = bytes;
  }

  /// Ambil bytes gambar dari memori/cache lokal, atau unduh dengan header Bearer token lalu simpan ke cache.
  Future<Uint8List?> loadImageBytes(String url) {
    if (url.trim().isEmpty) return Future.value(null);
    final memCached = _memoryCache[url];
    if (memCached != null && memCached.isNotEmpty) {
      return Future.value(memCached);
    }
    return _inFlight.putIfAbsent(url, () async {
      final key = _cacheKey(url);
      try {
        if (enableDiskCache) {
          final cached = await readLocalMediaCache(key);
          if (cached != null && cached.isNotEmpty) {
            _putMemory(url, cached);
            return cached;
          }
        }

        final res = await apiClient.getBytes(url);
        _putMemory(url, res.bodyBytes);
        if (enableDiskCache) {
          await writeLocalMediaCache(key, res.bodyBytes);
        }
        return res.bodyBytes;
      } catch (e) {
        debugPrint('AuthMediaService fallback cache ($url): $e');
        if (enableDiskCache) {
          try {
            final cached = await readLocalMediaCache(key);
            if (cached != null && cached.isNotEmpty) {
              _putMemory(url, cached);
              return cached;
            }
          } catch (_) {}
        }
        return null;
      } finally {
        _inFlight.remove(url);
      }
    });
  }

  /// Unduh dokumen/PDF terproteksi ke penyimpanan lokal aplikasi dan kembalikan path atau keterangan hasil unduhan.
  Future<String> downloadToFile(String url, {required String filename}) async {
    final res = await apiClient.getBytes(url);
    return saveDownloadedBytes(filename, res.bodyBytes);
  }

  Future<void> clearCache() async {
    _memoryCache.clear();
    if (enableDiskCache) {
      await clearLocalMediaCache();
    }
  }
}

/// Widget gambar yang mendukung Bearer token Sanctum dan cache lokal offline.
class AuthenticatedImage extends StatefulWidget {
  final String url;
  final AuthMediaService mediaService;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const AuthenticatedImage({
    super.key,
    required this.url,
    required this.mediaService,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<AuthenticatedImage> createState() => _AuthenticatedImageState();
}

class _AuthenticatedImageState extends State<AuthenticatedImage> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.mediaService.loadImageBytes(widget.url);
  }

  @override
  void didUpdateWidget(covariant AuthenticatedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _future = widget.mediaService.loadImageBytes(widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFF1F5F9),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFF1F5F9),
            alignment: Alignment.center,
            child: const Icon(
              Icons.broken_image_outlined,
              color: Color(0xFF94A3B8),
              size: 24,
            ),
          );
        }

        return Image.memory(
          bytes,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, _, _) => Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFF1F5F9),
            alignment: Alignment.center,
            child: const Icon(
              Icons.broken_image_outlined,
              color: Color(0xFF94A3B8),
              size: 24,
            ),
          ),
        );
      },
    );

    if (widget.borderRadius != null) {
      return ClipRRect(borderRadius: widget.borderRadius!, child: content);
    }
    return content;
  }
}

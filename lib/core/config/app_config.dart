import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

/// Konfigurasi aplikasi & **Base URL API** yang dinamis.
///
/// Prioritas URL (tertinggi -> terendah):
/// 1. Build-time `--dart-define=API_BASE_URL=...` (opsional).
/// 2. `env.prod.json` (`API_BASE_URL`) yang dibundel langsung sebagai sumber utama.
/// 3. Override manual dari dialog Pengaturan Server (jika `env.prod.json` tidak berubah).
class AppConfig {
  AppConfig._();

  static const String _prefsKey = 'simpro_api_base_url_override';
  static const String _lastEnvUrlKey = 'simpro_last_env_prod_url';

  static const String localDefaultUrl = 'http://127.0.0.1:8080/api/v1';

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String _envFileBaseUrl = '';

  static String get resolvedDefaultUrl => defaultBaseUrl.trim().isNotEmpty
      ? defaultBaseUrl
      : (_envFileBaseUrl.trim().isNotEmpty ? _envFileBaseUrl : localDefaultUrl);

  static String _baseUrl = _normalizeOrDefault(resolvedDefaultUrl);
  static bool _hasOverride = false;

  /// URL dasar aktif tanpa `/` di akhir.
  static String get baseUrl => _baseUrl;

  /// `true` bila user mengganti URL manual di dalam aplikasi.
  static bool get hasOverride => _hasOverride;

  /// Muat konfigurasi Base URL dari `env.prod.json` / `--dart-define` / override tersimpan.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    await _loadEnvProdFile();

    if (_envFileBaseUrl.isNotEmpty) {
      final lastEnvUrl = prefs.getString(_lastEnvUrlKey) ?? '';
      if (lastEnvUrl != _envFileBaseUrl) {
        await prefs.remove(_prefsKey);
        await prefs.setString(_lastEnvUrlKey, _envFileBaseUrl);
      }
    }

    if (defaultBaseUrl.trim().isNotEmpty) {
      await prefs.remove(_prefsKey);
      _baseUrl = _normalizeOrDefault(defaultBaseUrl);
      _hasOverride = false;
      return;
    }

    final saved = prefs.getString(_prefsKey);
    if (saved != null && saved.trim().isNotEmpty) {
      try {
        _baseUrl = normalize(saved);
        _hasOverride = true;
        return;
      } on FormatException {
        await prefs.remove(_prefsKey);
      }
    }
    _baseUrl = _normalizeOrDefault(resolvedDefaultUrl);
    _hasOverride = false;
  }

  static Future<void> _loadEnvProdFile() async {
    try {
      final raw = await rootBundle.loadString('env.prod.json');
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final rawUrl = decoded['API_BASE_URL']?.toString().trim() ?? '';
        if (rawUrl.isNotEmpty) {
          _envFileBaseUrl = normalize(rawUrl);
        }
      }
    } catch (_) {
      // Abaikan jika asset belum tersedia (mis. pada environment unit test murni).
    }
  }

  /// Simpan Base URL baru yang dinormalisasi. Mengembalikan `true` bila host/origin berubah.
  static Future<bool> setBaseUrl(String input) async {
    final oldOrigin = serverOrigin;
    final normalized = normalize(input);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, normalized);
    _baseUrl = normalized;
    _hasOverride = true;
    return oldOrigin != serverOrigin;
  }

  /// Kembalikan URL ke default build (`--dart-define` / lokal).
  static Future<bool> resetBaseUrl() async {
    final oldOrigin = serverOrigin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    _baseUrl = _normalizeOrDefault(resolvedDefaultUrl);
    _hasOverride = false;
    return oldOrigin != serverOrigin;
  }

  /// Normalisasi input URL server dari pengguna:
  /// - IP/localhost tanpa skema -> `http://`, domain publik tanpa skema -> `https://`
  /// - Tanpa path -> tambahkan `/api/v1`
  /// - Hapus trailing slash
  static String normalize(String input) {
    var value = input.trim();
    if (value.isEmpty) {
      throw const FormatException('URL server tidak boleh kosong.');
    }

    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      final lower = value.toLowerCase();
      final isLocalIpOrHost =
          lower.startsWith('10.') ||
          lower.startsWith('192.168.') ||
          lower.startsWith('127.') ||
          lower.startsWith('localhost');
      value = '${isLocalIpOrHost ? 'http' : 'https'}://$value';
    }

    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Format URL server tidak valid.');
    }

    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (path.isEmpty) {
      path = '/api/v1';
    }

    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: path,
    ).toString();
  }

  /// Bangun [Uri] absolut untuk endpoint API relatif (misal `/dashboard`).
  static Uri uri(String path, [Map<String, dynamic>? query]) {
    final isAbsolute =
        path.startsWith('http://') || path.startsWith('https://');
    final cleanPath = isAbsolute
        ? Uri.parse(path)
        : Uri.parse(_baseUrl).replace(
            path:
                '${Uri.parse(_baseUrl).path}${path.startsWith('/') ? path : '/$path'}',
          );
    if (query == null || query.isEmpty) return cleanPath;

    // Keep list values as repeated query keys so Laravel receives arrays.
    final pairs = <String>[];
    for (final entry in query.entries) {
      final value = entry.value;
      if (value == null) continue;
      final values = value is Iterable ? value : [value];
      for (final item in values) {
        final text = '$item';
        if (text.isEmpty) continue;
        pairs.add(
          '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(text)}',
        );
      }
    }
    if (pairs.isEmpty) return cleanPath;

    final existing = cleanPath.queryParametersAll.entries
        .expand(
          (entry) => entry.value.map(
            (value) =>
                '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(value)}',
          ),
        )
        .toList();
    return cleanPath.replace(query: [...existing, ...pairs].join('&'));
  }

  /// Origin server aktif tanpa `/api/v1`, mis. `http://10.0.2.2:8000` atau `https://simpro.domain.com`.
  static String get serverOrigin {
    final base = Uri.parse(_baseUrl);
    return Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
    ).toString();
  }

  /// Endpoint health check Laravel (`/up`) pada [serverOrigin].
  static Uri healthUri([String? customBaseUrl]) {
    final target = customBaseUrl != null ? normalize(customBaseUrl) : _baseUrl;
    final parsed = Uri.parse(target);
    return Uri(
      scheme: parsed.scheme,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
      path: '/up',
    );
  }

  static String _normalizeOrDefault(String input) {
    try {
      return normalize(input);
    } on FormatException {
      return localDefaultUrl;
    }
  }
}

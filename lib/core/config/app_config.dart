import 'package:shared_preferences/shared_preferences.dart';

/// Konfigurasi aplikasi & **Base URL API** yang dinamis.
///
/// Prioritas URL (tertinggi -> terendah):
/// 1. Build-time `--dart-define=API_BASE_URL=...` (opsional jika ingin override).
/// 2. Default production (`https://simpro.arthamasgraha.tech/api/v1`).
class AppConfig {
  AppConfig._();

  static const String _prefsKey = 'simpro_api_base_url_override';

  static const String localDefaultUrl = 'https://simpro.arthamasgraha.tech/api/v1';

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get resolvedDefaultUrl =>
      defaultBaseUrl.trim().isNotEmpty ? defaultBaseUrl : localDefaultUrl;

  static String _baseUrl = _normalizeOrDefault(resolvedDefaultUrl);
  static bool _hasOverride = false;

  /// URL dasar aktif tanpa `/` di akhir.
  static String get baseUrl => _baseUrl;

  /// `true` bila user mengganti URL manual di dalam aplikasi.
  static bool get hasOverride => _hasOverride;

  /// Muat konfigurasi Base URL. Jika `API_BASE_URL` diset saat build (`--dart-define`),
  /// bersihkan override lokal lama agar aplikasi selalu memakai server target build.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    if (defaultBaseUrl.trim().isNotEmpty) {
      await prefs.remove(_prefsKey);
      _baseUrl = _normalizeOrDefault(defaultBaseUrl);
      _hasOverride = false;
      return;
    }
    final saved = prefs.getString(_prefsKey);
    if (saved != null && saved.trim().isNotEmpty) {
      final lower = saved.toLowerCase();
      if (lower.contains('127.0.0.1') ||
          lower.contains('10.0.2.2') ||
          lower.contains('localhost')) {
        await prefs.remove(_prefsKey);
      } else {
        try {
          _baseUrl = normalize(saved);
          _hasOverride = true;
          return;
        } on FormatException {
          await prefs.remove(_prefsKey);
        }
      }
    }
    _baseUrl = _normalizeOrDefault(resolvedDefaultUrl);
    _hasOverride = false;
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
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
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
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final absolute = Uri.parse(path);
      if (query == null || query.isEmpty) return absolute;
      return absolute.replace(
        queryParameters: {
          ...absolute.queryParameters,
          ...query.map((k, v) => MapEntry(k, '$v')),
        },
      );
    }

    final cleanPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse(_baseUrl);
    final sanitizedQuery = query == null || query.isEmpty
        ? null
        : Map.fromEntries(
            query.entries
                .where((e) => e.value != null && '${e.value}'.isNotEmpty)
                .map((e) => MapEntry(e.key, '${e.value}')),
          );

    return base.replace(
      path: '${base.path}$cleanPath',
      queryParameters: sanitizedQuery == null || sanitizedQuery.isEmpty ? null : sanitizedQuery,
    );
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

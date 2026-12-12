import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../platform/platform_io.dart';
import 'api_exception.dart';

typedef TokenReader = Future<String?> Function();

/// Respons sukses API Laravel: `{success, message, data, meta?}`.
class ApiResponse {
  final dynamic data;
  final Map<String, dynamic>? meta;
  final String message;
  final Map<String, dynamic> raw;

  const ApiResponse({
    required this.data,
    required this.message,
    required this.raw,
    this.meta,
  });

  Map<String, dynamic> get dataMap =>
      data is Map<String, dynamic> ? data as Map<String, dynamic> : const {};

  List<dynamic> get dataList => data is List ? data as List<dynamic> : const [];
}

/// Berkas lokal atau bytes untuk upload multipart.
class ApiFile {
  final String field;
  final String path;
  final String? filename;
  final Uint8List? bytes;

  const ApiFile({
    required this.field,
    required this.path,
    this.filename,
    this.bytes,
  });

  Map<String, String> toJson() => {
        'field': field,
        'path': path,
        'filename': ?filename,
      };

  factory ApiFile.fromJson(Map<String, dynamic> json) => ApiFile(
        field: json['field'] as String? ?? 'file',
        path: json['path'] as String? ?? '',
        filename: json['filename'] as String?,
      );
}

/// Klien HTTP tunggal untuk seluruh fitur aplikasi.
class ApiClient {
  final http.Client _client;
  final TokenReader tokenReader;
  final void Function()? onUnauthorized;
  final Duration timeout;

  ApiClient({
    http.Client? client,
    required this.tokenReader,
    this.onUnauthorized,
    this.timeout = const Duration(seconds: 25),
  }) : _client = client ?? http.Client();

  Future<ApiResponse> get(String path, {Map<String, dynamic>? query}) =>
      _send('GET', path, query: query);

  Future<ApiResponse> post(String path, {Object? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);

  Future<ApiResponse> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<ApiResponse> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<ApiResponse> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  /// Kirim request dinamis (dipakai antrean Outbox offline-first).
  Future<ApiResponse> request(
    String method,
    String path, {
    Object? body,
    List<ApiFile> files = const [],
    void Function(int sent, int total)? onProgress,
    String? idempotencyKey,
  }) {
    final normalizedMethod = method.toUpperCase();
    if (files.isNotEmpty) {
      return multipart(
        normalizedMethod,
        path,
        fields: _stringifyFields(body),
        files: files,
        onProgress: onProgress,
        idempotencyKey: idempotencyKey,
      );
    }
    return _send(
      normalizedMethod,
      path,
      body: body,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<ApiResponse> multipart(
    String method,
    String path, {
    Map<String, String> fields = const {},
    List<ApiFile> files = const [],
    void Function(int sent, int total)? onProgress,
    String? idempotencyKey,
  }) async {
    try {
      final upperMethod = method.toUpperCase();
      final needsMethodSpoof = upperMethod == 'PUT' || upperMethod == 'PATCH';
      final request = _ProgressMultipartRequest(
        (upperMethod == 'GET' || needsMethodSpoof) ? 'POST' : upperMethod,
        AppConfig.uri(path),
        onProgress: onProgress,
      );
      request.headers.addAll(
        await _headers(json: false, idempotencyKey: idempotencyKey),
      );
      request.fields.addAll(fields);
      if (needsMethodSpoof && !fields.containsKey('_method')) {
        request.fields['_method'] = upperMethod;
      }
      for (final file in files) {
        final mp = await buildMultipartFile(
          field: file.field,
          path: file.path,
          filename: file.filename,
          bytes: file.bytes,
        );
        if (mp != null) request.files.add(mp);
      }
      final streamed = await _client.send(request).timeout(timeout * 8);
      final response = await http.Response.fromStream(streamed);
      return _handle(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException.network('Server tidak merespons. Coba lagi nanti.');
    } on http.ClientException {
      throw ApiException.network();
    } catch (e) {
      if (isSocketException(e)) {
        throw ApiException.network();
      }
      if (isFileSystemException(e)) {
        throw ApiException('Berkas lampiran tidak ditemukan atau tidak dapat dibaca: $e');
      }
      rethrow;
    }
  }

  /// Unduh bytes biner via GET (gambar/PDF terproteksi Sanctum Bearer token).
  Future<http.Response> getBytes(String urlOrPath, {Map<String, dynamic>? query}) async {
    try {
      final uri = AppConfig.uri(urlOrPath, query);
      final headers = await _headers(json: false);
      final response = await _client.get(uri, headers: headers).timeout(timeout * 3);
      return _validateBinaryResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException.network('Unduhan melewati batas waktu.');
    } on http.ClientException {
      throw ApiException.network();
    } catch (e) {
      if (isSocketException(e)) throw ApiException.network();
      rethrow;
    }
  }

  /// Unduh bytes biner via POST (mis. export PDF/CSV `/reports/export`).
  Future<http.Response> postBytes(String path, {Object? body}) async {
    try {
      final uri = AppConfig.uri(path);
      final headers = await _headers(json: true);
      final encoded = body == null ? null : jsonEncode(body);
      final response = await _client
          .post(uri, headers: headers, body: encoded)
          .timeout(timeout * 3);
      return _validateBinaryResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException.network('Unduhan melewati batas waktu.');
    } on http.ClientException {
      throw ApiException.network();
    } catch (e) {
      if (isSocketException(e)) throw ApiException.network();
      rethrow;
    }
  }

  http.Response _validateBinaryResponse(http.Response response) {
    if (response.statusCode == 401) {
      onUnauthorized?.call();
      throw const ApiException('Sesi Anda berakhir. Silakan login kembali.', statusCode: 401);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var msg = 'Gagal mengunduh berkas (HTTP ${response.statusCode}).';
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic> && decoded['message'] != null) {
          msg = decoded['message'].toString();
        }
      } catch (_) {}
      throw ApiException(msg, statusCode: response.statusCode);
    }
    return response;
  }

  /// Cek konektivitas ke server target lewat endpoint `/up` Laravel.
  Future<Duration> pingServer(String candidateBaseUrl) async {
    final healthUri = AppConfig.healthUri(candidateBaseUrl);
    final sw = Stopwatch()..start();
    try {
      final res = await _client
          .get(healthUri, headers: const {'Accept': 'text/html,application/json'})
          .timeout(const Duration(seconds: 8));
      sw.stop();
      if (res.statusCode >= 200 && res.statusCode < 400) {
        return sw.elapsed;
      }
      throw ApiException(
        'Server merespons dengan status HTTP ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    } on TimeoutException {
      throw ApiException.network('Koneksi ke server timeout (periksa IP/domain & firewall).');
    } on http.ClientException catch (e) {
      throw ApiException.network('Gagal terhubung: ${e.message}');
    } catch (e) {
      if (isSocketException(e)) {
        throw ApiException.network('Tidak dapat menghubungi server (${socketErrorDetail(e)}).');
      }
      rethrow;
    }
  }

  Future<ApiResponse> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    bool auth = true,
    String? idempotencyKey,
  }) async {
    try {
      final uri = AppConfig.uri(path, query);
      final headers = await _headers(
        auth: auth,
        idempotencyKey: idempotencyKey,
      );
      final encoded = body == null ? null : jsonEncode(body);

      late final Future<http.Response> future;
      switch (method) {
        case 'GET':
          future = _client.get(uri, headers: headers);
        case 'POST':
          future = _client.post(uri, headers: headers, body: encoded);
        case 'PUT':
          future = _client.put(uri, headers: headers, body: encoded);
        case 'PATCH':
          future = _client.patch(uri, headers: headers, body: encoded);
        case 'DELETE':
          future = _client.delete(uri, headers: headers, body: encoded);
        default:
          throw ApiException('Metode HTTP tidak didukung: $method');
      }

      final response = await future.timeout(timeout);
      return _handle(response, auth: auth);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException.network('Server tidak merespons. Coba lagi nanti.');
    } on http.ClientException {
      throw ApiException.network();
    } catch (e) {
      if (isSocketException(e)) throw ApiException.network();
      rethrow;
    }
  }

  Future<Map<String, String>> _headers({
    bool json = true,
    bool auth = true,
    String? idempotencyKey,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
    if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey.trim();
    }
    if (auth) {
      final token = await tokenReader();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  ApiResponse _handle(http.Response response, {bool auth = true}) {
    final status = response.statusCode;
    final rawText = utf8.decode(response.bodyBytes);
    Map<String, dynamic> body = const {};
    var parsedJson = false;
    if (rawText.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawText);
        if (decoded is Map<String, dynamic>) {
          body = decoded;
          parsedJson = true;
        }
      } on FormatException {
        // Tangani halaman HTML/non-JSON sesuai status code di bawah.
      }
    }

    if (status >= 200 && status < 300 && rawText.trim().isNotEmpty && !parsedJson) {
      throw const ApiException(
        'Respons server tidak valid (bukan JSON). Pastikan alamat Server API mengarah ke Laravel SIMPRO.',
      );
    }

    final rawMsg = body['message']?.toString().trim();
    final message = (rawMsg != null && rawMsg.isNotEmpty) ? rawMsg : null;

    if (status >= 200 && status < 300) {
      return ApiResponse(
        data: body['data'],
        meta: body['meta'] is Map<String, dynamic>
            ? body['meta'] as Map<String, dynamic>
            : null,
        message: message ?? 'Berhasil.',
        raw: body,
      );
    }

    if (status == 401 && auth) {
      onUnauthorized?.call();
    }

    final errors = <String, List<String>>{};
    final rawErrors = body['errors'];
    if (rawErrors is Map) {
      rawErrors.forEach((key, value) {
        errors['$key'] = value is List
            ? value.map((e) => '$e').toList()
            : ['$value'];
      });
    }

    var resolved = message ?? _defaultMessage(status);
    if (status == 422 && errors.isNotEmpty) {
      resolved = errors.values.first.first;
    }

    final isTooLarge = status == 413 ||
        ApiException.looksLikeTooLargeMessage(rawText) ||
        ApiException.looksLikeTooLargeMessage(resolved);
    if (isTooLarge) {
      final hasServerDiag = parsedJson &&
          (resolved.contains('post_max_size') ||
              resolved.contains('upload_max_filesize') ||
              resolved.contains('server API'));
      throw ApiException(
        hasServerDiag
            ? resolved
            : 'Ukuran gambar terlalu besar. Pilih gambar dengan ukuran lebih kecil atau kompres terlebih dahulu lalu coba lagi.',
        statusCode: 413,
      );
    }

    throw ApiException(resolved, statusCode: status, errors: errors);
  }

  String _defaultMessage(int status) {
    switch (status) {
      case 401:
        return 'Sesi Anda berakhir. Silakan login kembali.';
      case 403:
        return 'Anda tidak memiliki izin untuk aksi ini.';
      case 404:
        return 'Data tidak ditemukan.';
      case 413:
        return 'Ukuran gambar terlalu besar. Pilih gambar dengan ukuran lebih kecil atau kompres terlebih dahulu lalu coba lagi.';
      case 422:
        return 'Data yang dikirim tidak valid.';
      case 429:
        return 'Terlalu banyak permintaan. Coba lagi sebentar.';
      default:
        return status >= 500
            ? 'Terjadi kesalahan pada server. Coba lagi nanti.'
            : 'Permintaan gagal (HTTP $status).';
    }
  }

  Map<String, String> _stringifyFields(Object? body) {
    if (body is! Map) return const {};
    final map = <String, String>{};
    body.forEach((k, v) {
      if (v != null) {
        if (v is bool) {
          map['$k'] = v ? '1' : '0';
        } else if (v is String) {
          map['$k'] = v;
        } else {
          map['$k'] = jsonEncode(v);
        }
      }
    });
    return map;
  }

  void close() => _client.close();
}

class _ProgressMultipartRequest extends http.MultipartRequest {
  _ProgressMultipartRequest(
    super.method,
    super.url, {
    this.onProgress,
  });

  final void Function(int sent, int total)? onProgress;

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    if (onProgress == null) return byteStream;
    final total = contentLength;
    var bytesSent = 0;
    return http.ByteStream(
      byteStream.transform(
        StreamTransformer.fromHandlers(
          handleData: (data, sink) {
            bytesSent += data.length;
            onProgress?.call(bytesSent, total);
            sink.add(data);
          },
        ),
      ),
    );
  }
}

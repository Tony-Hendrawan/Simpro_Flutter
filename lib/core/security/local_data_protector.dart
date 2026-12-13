import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Protects local JSON/cache/outbox data with AES-256-GCM.
///
/// The key is generated once and kept in platform secure storage. Ciphertext
/// includes a version marker, nonce and authentication tag, so tampering or
/// a key mismatch fails closed instead of returning corrupted data.
class LocalDataProtector {
  LocalDataProtector({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _keyName = 'simpro_local_data_key_v1';
  static const _version = 'simpro-aes256gcm-v1:';

  final FlutterSecureStorage _storage;
  final AesGcm _algorithm = AesGcm.with256bits();
  SecretKey? _cachedKey;
  static SecretKey? _testMemoryKey;
  static bool _allowTestFallback = false;

  static void enableTestFallback() => _allowTestFallback = true;

  static void disableTestFallback() => _allowTestFallback = false;

  Future<SecretKey> _secretKey() async {
    final cached = _cachedKey;
    if (cached != null) return cached;

    // Widget tests have no secure-storage channel. This branch is enabled only
    // by AppServices.initForTesting(); production always uses secure storage.
    if (_allowTestFallback) {
      final key = _testMemoryKey ??= await _algorithm.newSecretKey();
      _cachedKey = key;
      return key;
    }

    try {
      final encoded = await _storage.read(key: _keyName);
      if (encoded != null && encoded.isNotEmpty) {
        final key = SecretKey(base64Url.decode(encoded));
        _cachedKey = key;
        return key;
      }

      final key = await _algorithm.newSecretKey();
      final bytes = await key.extractBytes();
      await _storage.write(key: _keyName, value: base64UrlEncode(bytes));
      _cachedKey = key;
      return key;
    } catch (error) {
      // Pure Dart/widget tests have no platform channel. Keep this fallback
      // process-local only; real Android/Web builds use secure storage above.
      final bindingNotInitialized = error.toString().contains(
        'Binding has not yet been initialized',
      );
      final missingTestPlugin = _allowTestFallback &&
          (error is MissingPluginException || error is PlatformException);
      if (!bindingNotInitialized && !missingTestPlugin) rethrow;
      final key = _testMemoryKey ??= await _algorithm.newSecretKey();
      _cachedKey = key;
      return key;
    }
  }

  Future<String> encryptJson(Object value) async {
    final plaintext = utf8.encode(jsonEncode(value));
    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: await _secretKey(),
    );
    final envelope = <String, String>{
      'nonce': base64UrlEncode(box.nonce),
      'ciphertext': base64UrlEncode(box.cipherText),
      'mac': base64UrlEncode(box.mac.bytes),
    };
    return _version + jsonEncode(envelope);
  }

  Future<dynamic> decryptJson(String stored) async {
    if (!stored.startsWith(_version)) {
      // Backward compatibility for data written before encryption. Callers
      // can read it once and the next write will migrate it to ciphertext.
      return jsonDecode(stored);
    }

    final envelope = jsonDecode(stored.substring(_version.length));
    if (envelope is! Map) throw const FormatException('Invalid encrypted data.');
    final box = SecretBox(
      base64Url.decode('${envelope['ciphertext']}'),
      nonce: base64Url.decode('${envelope['nonce']}'),
      mac: Mac(base64Url.decode('${envelope['mac']}')),
    );
    final plaintext = await _algorithm.decrypt(
      box,
      secretKey: await _secretKey(),
    );
    return jsonDecode(utf8.decode(plaintext));
  }

  Future<void> deleteKey() async {
    _cachedKey = null;
    await _storage.delete(key: _keyName);
  }
}

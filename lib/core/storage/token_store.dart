import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan aman token Sanctum (Keystore/Keychain, dengan fallback WebCrypto/Linux).
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'simpro_api_token';
  final FlutterSecureStorage _storage;

  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  bool get _allowPrefsFallback =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.linux;

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (e) {
      debugPrint('SecureTokenStore read fallback: $e');
      if (!_allowPrefsFallback) return null;
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _storage.write(key: _key, value: token);
    } catch (_) {
      if (!_allowPrefsFallback) rethrow;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (e) {
      debugPrint('SecureTokenStore clear error ignored: $e');
    }
    if (_allowPrefsFallback) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_key);
      } catch (e) {
        debugPrint('SecureTokenStore prefs clear error ignored: $e');
      }
    }
  }
}

/// Implementasi in-memory untuk unit test.
class MemoryTokenStore implements TokenStore {
  String? _token;

  MemoryTokenStore([this._token]);

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

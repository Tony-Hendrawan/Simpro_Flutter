import '../../features/authentication/data/models/authentication_model.dart';
import '../db/app_database.dart';
import 'token_store.dart';

/// Menyimpan sesi autentikasi aktif secara aman:
/// - Bearer Token di Keystore/Keychain ([TokenStore])
/// - Profil & daftar permissions di SQLite Drift ([AppDatabase.cacheEntries])
class SessionStore {
  static const _cacheKey = 'auth.current_user';

  final AppDatabase db;
  final TokenStore tokenStore;

  const SessionStore({
    required this.db,
    required this.tokenStore,
  });

  Future<void> saveSession(AuthenticationModel user) async {
    if (user.token.isNotEmpty) {
      await tokenStore.write(user.token);
    }
    await db.writeCache(_cacheKey, user.toJson(includeToken: false));
  }

  Future<void> updateUser(AuthenticationModel user) async {
    await db.writeCache(_cacheKey, user.toJson(includeToken: false));
  }

  Future<AuthenticationModel?> readSession() async {
    final token = await tokenStore.read();
    if (token == null || token.trim().isEmpty) return null;

    final map = await db.readCacheMap(_cacheKey);
    if (map == null) return null;
    return AuthenticationModel.fromJson(map, overrideToken: token);
  }

  Future<bool> hasToken() async {
    final token = await tokenStore.read();
    return token != null && token.trim().isNotEmpty;
  }

  Future<void> clearSession({bool clearEntityCache = true}) async {
    await tokenStore.clear();
    if (clearEntityCache) {
      await db.clearCache();
    } else {
      await db.deleteCache(_cacheKey);
    }
  }
}

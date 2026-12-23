import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../features/authentication/data/data_sources/authentication_remote_data_source.dart';
import '../../features/authentication/data/data_sources/authentication_remote_data_source_impl.dart';
import '../../features/authentication/data/repositories/authentication_repository_impl.dart';
import '../../features/authentication/domain/entities/authentication.dart';
import '../../features/authentication/domain/repositories/authentication_repository.dart';
import '../../features/authentication/domain/use_cases/login_use_case.dart';
import '../../features/authentication/presentation/pages/authentication_page.dart';
import '../config/app_config.dart';
import '../db/app_database.dart';
import '../media/auth_media_service.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import '../notifications/fcm_notification_service.dart';
import '../notifications/local_notification_service.dart';
import '../storage/session_store.dart';
import '../storage/token_store.dart';
import '../security/local_data_protector.dart';
import '../sync/outbox_service.dart';

class AppBranding {
  final String appName;
  final String? appLogoUrl;
  final bool hasCustomLogo;
  final String companyName;

  const AppBranding({
    this.appName = 'SIMPRO',
    this.appLogoUrl,
    this.hasCustomLogo = false,
    this.companyName = 'CV Arthamas Graha',
  });

  factory AppBranding.fromMap(Map<String, dynamic> map) {
    final name = map['app_name']?.toString().trim() ?? '';
    final company = map['company_name']?.toString().trim() ?? '';
    final logoUrl = map['app_logo_url']?.toString().trim() ?? '';
    return AppBranding(
      appName: name.isEmpty ? 'SIMPRO' : name,
      appLogoUrl: logoUrl.isEmpty ? null : logoUrl,
      hasCustomLogo: map['has_custom_logo'] == true,
      companyName: company.isEmpty ? 'CV Arthamas Graha' : company,
    );
  }

  Map<String, dynamic> toMap() => {
    'app_name': appName,
    'app_logo_url': appLogoUrl,
    'has_custom_logo': hasCustomLogo,
    'company_name': companyName,
  };
}

/// Kontainer layanan inti aplikasi (Database Drift, HTTP ApiClient, Outbox Sync, Session).
class AppServices {
  AppServices._({
    required this.db,
    required this.tokenStore,
    required this.sessionStore,
    required this.connectivity,
    bool enableWorkmanager = true,
    bool enableDiskMediaCache = true,
    bool enableSystemNotifications = true,
    http.Client? httpClient,
  }) {
    apiClient = ApiClient(
      client: httpClient,
      tokenReader: tokenStore.read,
      onUnauthorized: _handleUnauthorized,
    );
    media = AuthMediaService(
      apiClient: apiClient,
      enableDiskCache: enableDiskMediaCache,
    );
    localDataProtector = LocalDataProtector();
    outbox = OutboxService(
      db: db,
      apiClient: apiClient,
      protector: localDataProtector,
      connectivity: connectivity,
      enableWorkmanager: enableWorkmanager,
      canSync: () async => (await tokenStore.read())?.trim().isNotEmpty == true,
      onUnauthorized: _handleUnauthorized,
      onItemSynced: (_) {
        syncTickNotifier.value = syncTickNotifier.value + 1;
      },
    );
    localNotifications = LocalNotificationService(
      db: db,
      apiClient: apiClient,
      connectivity: connectivity,
      enableSystemNotifications: enableSystemNotifications,
      canCheck: () async =>
          (await tokenStore.read())?.trim().isNotEmpty == true,
      currentUserKey: () => '${currentUser?.id ?? 'guest'}',
      onUnreadCountChanged: (count) {
        unreadNotificationCountNotifier.value = count;
      },
      onNotificationTap: (route) {
        final target = (route ?? '').isEmpty ? '/notifications' : route!;
        final nav = navigatorKey.currentState;
        if (nav != null && nav.mounted) {
          nav.pushNamed(target);
        }
      },
    );
    fcmNotifications = FcmNotificationService(
      apiClient: apiClient,
      localNotifications: localNotifications,
      onNotificationTap: (route) {
        final nav = navigatorKey.currentState;
        if (nav != null && nav.mounted) nav.pushNamed(route);
      },
    );
    _authRemoteDataSource = AuthenticationRemoteDataSourceImpl(
      apiClient: apiClient,
    );
    authRepository = AuthenticationRepositoryImpl(
      remoteDataSource: _authRemoteDataSource,
      sessionStore: sessionStore,
      onBeforeLogout: _prepareForLogout,
      onUserChanged: (user) {
        currentUserNotifier.value = user;
        if (user != null) {
          unawaited(localNotifications.checkAndNotifyUnread());
          unawaited(fcmNotifications.registerCurrentToken());
        }
      },
    );
    loginUseCase = LoginUseCase(authRepository);
  }

  static AppServices? _instance;

  static AppServices get instance {
    final current = _instance;
    if (current == null) {
      throw StateError(
        'AppServices belum diinisialisasi. Panggil AppServices.init() di main().',
      );
    }
    return current;
  }

  static bool get isInitialized => _instance != null;

  final AppDatabase db;
  final TokenStore tokenStore;
  final SessionStore sessionStore;
  final ConnectivityService connectivity;
  late final ApiClient apiClient;
  late final AuthMediaService media;
  late final OutboxService outbox;
  late final LocalDataProtector localDataProtector;
  late final LocalNotificationService localNotifications;
  late final FcmNotificationService fcmNotifications;
  late final AuthenticationRemoteDataSource _authRemoteDataSource;
  late final AuthenticationRepository authRepository;
  late final LoginUseCase loginUseCase;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<Authentication?> currentUserNotifier =
      ValueNotifier<Authentication?>(null);

  /// Bertambah setiap kali item Outbox berhasil diunggah ke server agar halaman terbuka ikut menyegarkan data.
  final ValueNotifier<int> syncTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> unreadNotificationCountNotifier = ValueNotifier<int>(
    0,
  );
  final ValueNotifier<AppBranding> brandingNotifier =
      ValueNotifier<AppBranding>(const AppBranding());

  bool _handlingUnauthorized = false;
  DateTime? _lastUnauthorizedAt;

  Authentication? get currentUser => currentUserNotifier.value;

  Future<void> disposeRuntime() async {
    await fcmNotifications.dispose();
    localNotifications.dispose();
    await outbox.dispose();
    await connectivity.dispose();
    apiClient.close();
  }

  static Future<AppServices> init() async {
    if (_instance != null) return _instance!;
    await AppConfig.init();
    final db = AppDatabase.open();
    const tokenStore = SecureTokenStore();
    final sessionStore = SessionStore(db: db, tokenStore: tokenStore);
    final connectivity = ConnectivityService();

    final services = AppServices._(
      db: db,
      tokenStore: tokenStore,
      sessionStore: sessionStore,
      connectivity: connectivity,
    );
    _instance = services;

    await services.connectivity.init();
    await services._hydrateSession();
    await services._hydrateBranding();
    await services.outbox.init();
    await services.localNotifications.init();
    await services.fcmNotifications.init(
      hasSession: services.currentUser != null,
    );
    unawaited(services.localNotifications.checkAndNotifyUnread());
    unawaited(services.refreshBranding());
    return services;
  }

  /// Untuk pengujian unit/widget dengan database in-memory.
  @visibleForTesting
  static AppServices initForTesting({
    required AppDatabase db,
    TokenStore? tokenStore,
    ConnectivityService? connectivity,
    http.Client? httpClient,
  }) {
    LocalDataProtector.enableTestFallback();
    final prev = _instance;
    if (prev != null) {
      prev.localNotifications.dispose();
      prev.outbox.dispose();
      prev.apiClient.close();
    }
    final store = tokenStore ?? MemoryTokenStore();
    final sessionStore = SessionStore(db: db, tokenStore: store);
    final services = AppServices._(
      db: db,
      tokenStore: store,
      sessionStore: sessionStore,
      connectivity: connectivity ?? ConnectivityService(),
      enableWorkmanager: false,
      enableDiskMediaCache: false,
      enableSystemNotifications: false,
      httpClient: httpClient,
    );
    _instance = services;
    return services;
  }

  @visibleForTesting
  static Future<void> resetForTesting() async {
    final current = _instance;
    LocalDataProtector.disableTestFallback();
    _instance = null;
    if (current != null) {
      await current.disposeRuntime();
      await current.db.close();
    }
  }

  Future<Authentication?> _hydrateSession() async {
    final cached = await sessionStore.readSession();
    currentUserNotifier.value = cached;
    return cached;
  }

  Future<void> _hydrateBranding() async {
    try {
      final cached = await db.readCacheMap('app.branding');
      if (cached != null) {
        brandingNotifier.value = AppBranding.fromMap(cached);
      }
    } catch (_) {}
  }

  Future<void> refreshBranding() async {
    try {
      final res = await apiClient.get('/branding');
      final branding = AppBranding.fromMap(res.dataMap);
      brandingNotifier.value = branding;
      await db.writeCache('app.branding', branding.toMap());
    } catch (_) {}
  }

  Future<void> updateBranding(AppBranding branding) async {
    brandingNotifier.value = branding;
    try {
      await db.writeCache('app.branding', branding.toMap());
    } catch (_) {}
  }

  Future<void> _prepareForLogout() async {
    await fcmNotifications.unregisterCurrentToken();
    await outbox.cancelBackgroundSync();
    localNotifications.dispose();
    await db.clearOutbox();
    await media.clearCache();
  }

  Future<void> clearForServerSwitch() async {
    await _prepareForLogout();
    await sessionStore.clearSession(clearEntityCache: true);
    await media.clearCache();
    currentUserNotifier.value = null;
  }

  Future<void> _handleUnauthorized() async {
    final now = DateTime.now();
    if (_handlingUnauthorized ||
        (_lastUnauthorizedAt != null &&
            now.difference(_lastUnauthorizedAt!) <
                const Duration(seconds: 3))) {
      return;
    }
    _handlingUnauthorized = true;
    _lastUnauthorizedAt = now;
    try {
      await _prepareForLogout();
      await sessionStore.clearSession(clearEntityCache: false);
      currentUserNotifier.value = null;
      final nav = navigatorKey.currentState;
      if (nav != null && nav.mounted) {
        nav.pushNamedAndRemoveUntil(
          AuthenticationPage.routeName,
          (route) => false,
        );
        final ctx = navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          ScaffoldMessenger.of(ctx)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Sesi Anda telah berakhir atau dicabut. Silakan login kembali.',
                ),
                backgroundColor: Color(0xFFE11D48),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
      }
    } finally {
      _handlingUnauthorized = false;
    }
  }
}

import 'package:fpdart/fpdart.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../data_sources/dashboard_remote_data_source.dart';
import '../models/dashboard_model.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  static const _legacyCacheKey = 'dashboard.summary';
  final DashboardRemoteDataSource remoteDataSource;

  const DashboardRepositoryImpl({
    this.remoteDataSource = const DashboardRemoteDataSource(),
  });

  /// Kunci cache per akun agar snapshot API antar role/pengguna tidak saling tertukar.
  static String cacheKeyForUser(int? userId) {
    if (userId != null && userId > 0) {
      return '$_legacyCacheKey.$userId';
    }
    return _legacyCacheKey;
  }

  String _resolvedCacheKey(AppServices services) {
    return cacheKeyForUser(services.currentUser?.id);
  }

  @override
  Future<Either<String, DashboardSummary>> getDashboardSummary() async {
    if (!AppServices.isInitialized) {
      return const Left('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final key = _resolvedCacheKey(services);
    try {
      final raw = await remoteDataSource.fetchDashboardRaw();
      await services.db.writeCache(key, raw);
      return Right(
        DashboardModel.fromApiMap(
          raw,
          isFromCache: false,
          fetchedAt: DateTime.now(),
        ),
      );
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await readCached(cacheReason: e.message);
        if (cached != null) return Right(cached);
      }
      return Left(e.message);
    } catch (e) {
      final cached = await readCached(
        cacheReason: 'Server tidak dapat dijangkau. Menampilkan data API sebelumnya.',
      );
      if (cached != null) return Right(cached);
      return Left('Gagal memuat data dashboard: $e');
    }
  }

  @override
  Future<DashboardSummary?> getCachedDashboardSummary() => readCached();

  Future<DashboardSummary?> readCached({String? cacheReason}) async {
    if (!AppServices.isInitialized) return null;
    final services = AppServices.instance;
    final key = _resolvedCacheKey(services);
    var map = await services.db.readCacheMap(key);
    var activeKey = key;
    if (map == null && services.currentUser == null) {
      map = await services.db.readCacheMap(_legacyCacheKey);
      activeKey = _legacyCacheKey;
    }
    if (map == null) return null;
    final fetchedAt = await services.db.cacheFetchedAt(activeKey);
    return DashboardModel.fromApiMap(
      map,
      isFromCache: true,
      fetchedAt: fetchedAt,
      cacheReason: cacheReason,
    );
  }
}

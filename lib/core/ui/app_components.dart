import 'package:flutter/material.dart';

import '../di/app_services.dart';
import 'outbox_queue_sheet.dart';

/// Palet warna minimalis terpadu SIMPRO.
class AppColors {
  AppColors._();

  static const background = Color(0xFFF8FAFC);
  static const surface = Colors.white;
  static const border = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const subtle = Color(0xFF94A3B8);
  static const primary = Color(0xFF1D4ED8);
  static const primarySoft = Color(0xFFEFF6FF);
  static const success = Color(0xFF059669);
  static const successSoft = Color(0xFFECFDF5);
  static const warning = Color(0xFFD97706);
  static const warningSoft = Color(0xFFFFFBEB);
  static const danger = Color(0xFFE11D48);
  static const dangerSoft = Color(0xFFFFF1F2);
}

/// Banner status koneksi & antrean sinkronisasi offline di bagian atas halaman.
class OfflineSyncBanner extends StatelessWidget {
  const OfflineSyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AppServices.isInitialized) return const SizedBox.shrink();
    final services = AppServices.instance;

    return StreamBuilder<bool>(
      stream: services.connectivity.onlineStream,
      initialData: services.connectivity.isOnline,
      builder: (context, netSnap) {
        final isOnline = netSnap.data ?? true;

        return StreamBuilder<({int active, int failed})>(
          stream: services.outbox.watchCounts(),
          initialData: (active: 0, failed: 0),
          builder: (context, countSnap) {
            final counts = countSnap.data ?? (active: 0, failed: 0);
            final activeCount = counts.active;
            final failedCount = counts.failed;
            final totalCount = activeCount + failedCount;

            return ValueListenableBuilder<bool>(
              valueListenable: services.outbox.isSyncing,
              builder: (context, syncing, _) {
                if (isOnline && totalCount == 0 && !syncing) {
                  return const SizedBox.shrink();
                }

                final Color bg;
                final Color border;
                final Color fg;
                final IconData icon;
                final String title;

                if (!isOnline) {
                  bg = AppColors.warningSoft;
                  border = const Color(0xFFFDE68A);
                  fg = const Color(0xFF92400E);
                  icon = Icons.wifi_off_rounded;
                  title = activeCount > 0
                      ? 'Mode Offline · $activeCount data menunggu sinyal'
                      : (failedCount > 0
                          ? 'Mode Offline · $failedCount data gagal sinkron'
                          : 'Mode Offline · Menampilkan data cache lokal');
                } else if (syncing) {
                  bg = AppColors.primarySoft;
                  border = const Color(0xFFBFDBFE);
                  fg = AppColors.primary;
                  icon = Icons.cloud_sync_outlined;
                  title = 'Mengunggah $activeCount data ke server...';
                } else if (activeCount > 0) {
                  bg = AppColors.primarySoft;
                  border = const Color(0xFFBFDBFE);
                  fg = AppColors.primary;
                  icon = Icons.cloud_upload_outlined;
                  title = failedCount > 0
                      ? '$activeCount menunggu, $failedCount perlu perbaikan'
                      : '$activeCount data offline siap disinkronkan';
                } else {
                  bg = AppColors.dangerSoft;
                  border = const Color(0xFFFECDD3);
                  fg = AppColors.danger;
                  icon = Icons.error_outline_rounded;
                  title = '$failedCount data gagal sinkron — ketuk untuk tinjau';
                }

                return Material(
                  color: bg,
                  child: InkWell(
                    onTap: () => OutboxQueueSheet.show(context),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: border)),
                      ),
                      child: Row(
                        children: [
                          Icon(icon, size: 16, color: fg),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: fg,
                              ),
                            ),
                          ),
                          if (totalCount > 0)
                            Text(
                              'Lihat',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: fg,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class AppErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const AppErrorCard({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, size: 36, color: AppColors.danger),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba Lagi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AppLoadingSkeleton extends StatelessWidget {
  final int itemCount;
  const AppLoadingSkeleton({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        itemCount,
        (index) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 14,
                width: 160,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 11,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 11,
                width: 210,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pastikan nilai awal `DropdownButtonFormField` selalu berada di dalam daftar opsi valid.
T? safeDropdownValue<T>(T? candidate, Iterable<T> validItems, {T? fallback}) {
  final list = validItems.toList();
  if (list.isEmpty) return null;
  if (list.contains(candidate)) return candidate;
  if (fallback != null && list.contains(fallback)) return fallback;
  return list.first;
}

/// Ekstrak format tanggal `YYYY-MM-DD` secara aman dari string ISO-8601 maupun tanggal polos.
String toIsoDateOnly(String? raw, {String fallback = ''}) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return fallback;
  final parsed = DateTime.tryParse(trimmed);
  if (parsed != null) {
    return parsed.toIso8601String().substring(0, 10);
  }
  if (trimmed.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
    return trimmed.substring(0, 10);
  }
  return trimmed;
}

/// Bersihkan nama file unduhan agar tidak kosong atau merujuk ke path direktori.
String sanitizeDownloadFilename(
  String raw, {
  String defaultBase = 'dokumen',
  String fallbackExtension = 'bin',
}) {
  var sanitized = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  sanitized = sanitized.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (sanitized.isEmpty || sanitized.replaceAll('.', '').replaceAll('_', '').isEmpty) {
    return '${defaultBase}_${DateTime.now().millisecondsSinceEpoch}.$fallbackExtension';
  }
  if (!sanitized.contains('.') && fallbackExtension.isNotEmpty) {
    return '$sanitized.$fallbackExtension';
  }
  return sanitized;
}

/// Parse nominal uang dari format Indonesia (`1.500.000,50`) maupun standar (`1500000.50`).
double parseFlexibleAmount(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'[^0-9.,-]'), '');
  if (s.isEmpty || s == '-') return 0.0;
  final hasDot = s.contains('.');
  final hasComma = s.contains(',');
  if (hasDot && hasComma) {
    if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else {
      s = s.replaceAll(',', '');
    }
  } else if (hasComma) {
    final parts = s.split(',');
    if (parts.length == 2 && parts[1].length <= 2) {
      s = '${parts[0]}.${parts[1]}';
    } else {
      s = s.replaceAll(',', '');
    }
  } else if (hasDot) {
    final parts = s.split('.');
    final looksLikeThousands = parts.length > 2 ||
        (parts.length == 2 &&
            parts[1].length == 3 &&
            parts[0].replaceAll('-', '').isNotEmpty &&
            parts[0].replaceAll('-', '').length <= 3);
    if (looksLikeThousands) {
      s = s.replaceAll('.', '');
    }
  }
  return double.tryParse(s) ?? 0.0;
}

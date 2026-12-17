import 'package:flutter/material.dart';

import '../di/app_services.dart';
import 'app_motion.dart';
import 'outbox_queue_sheet.dart';

/// Palet warna cerah modern terpadu SIMPRO (dominan putih + aksen biru navy #000080).
class AppColors {
  AppColors._();

  static const background = Color(0xFFFFFFFF);
  static const surface = Colors.white;
  static const border = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const iconDefault = Color(0xFF334155);
  static const tileNeutral = Color(0xFFF4F6FA);
  static const muted = Color(0xFF64748B);
  static const subtle = Color(0xFF94A3B8);
  static const primary = Color(0xFF000080);
  static const primarySoft = Color(0xFFECEEF9);
  static const success = Color(0xFF059669);
  static const successSoft = Color(0xFFECFDF5);
  static const warning = Color(0xFFD97706);
  static const warningSoft = Color(0xFFFFFBEB);
  static const danger = Color(0xFFE11D48);
  static const dangerSoft = Color(0xFFFFF1F2);
}

/// Skala tipografi standar SIMPRO v2 (Plus Jakarta Sans + tabular numbers).
class AppTextStyles {
  AppTextStyles._();

  static const pageTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    letterSpacing: -0.3,
    height: 1.25,
  );

  static const kpiNumber = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    letterSpacing: -0.5,
    height: 1.15,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const sectionTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
    letterSpacing: -0.1,
  );

  static const body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
    height: 1.4,
  );

  static const metadata = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
    height: 1.35,
  );
}

/// Format label peran menjadi sentence case yang rapi (mis. "owner" -> "Owner").
String formatRoleSentenceCase(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return 'Pengguna';
  return trimmed
      .split(RegExp(r'\s+'))
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

enum AppStatusTone { neutral, info, success, warning, danger }

/// Pill status kecil dengan titik warna (dot + teks) sesuai DESIGN.md v2.
class AppStatusBadge extends StatelessWidget {
  final String label;
  final AppStatusTone tone;

  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      AppStatusTone.success => (AppColors.successSoft, AppColors.success),
      AppStatusTone.warning => (AppColors.warningSoft, AppColors.warning),
      AppStatusTone.danger => (AppColors.dangerSoft, AppColors.danger),
      AppStatusTone.info => (AppColors.primarySoft, AppColors.primary),
      AppStatusTone.neutral => (AppColors.tileNeutral, AppColors.muted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Header seksi standar: judul kiri, tombol teks "Lihat semua" di kanan tanpa chip.
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppTextStyles.sectionTitle)),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// Chip filter standar tinggi 36px berbentuk pill.
class AppFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu permukaan putih bersih 1px border #E2E8F0 dan shadow sangat tipis.
class AppSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Tombol utama standar: tinggi 48px, radius 12px, solid #1D4ED8.
class AppPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;

  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );

    return SpringPressButton(
      enabled: !loading && onPressed != null,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: expand ? double.infinity : null,
        height: 48,
        child: ElevatedButton(
          onPressed: loading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Tombol sekunder standar: tinggi 48px, putih dengan border 1px #E2E8F0.
class AppSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  const AppSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      enabled: onPressed != null,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: expand ? double.infinity : null,
        height: 48,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.ink,
            side: const BorderSide(color: AppColors.border, width: 1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: AppColors.iconDefault),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty state minimalis: satu ikon outline, satu baris pesan, dan tombol opsional.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: AppColors.iconDefault),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.metadata.copyWith(fontSize: 13),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              AppSecondaryButton(
                label: actionLabel!,
                onPressed: onAction,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Wadah bottom sheet standar: radius atas 24px, drag handle, judul tegas, tombol aksi penuh.
class AppBottomSheetShell extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? bottomAction;

  const AppBottomSheetShell({
    super.key,
    required this.title,
    required this.child,
    this.bottomAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Text(title, style: AppTextStyles.sectionTitle.copyWith(fontSize: 17)),
            ),
            const Divider(height: 1, color: AppColors.border),
            Flexible(child: child),
            if (bottomAction != null) ...[
              const Divider(height: 1, color: AppColors.border),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: bottomAction!,
              ),
            ],
          ],
        ),
      ),
    );
  }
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
                      ? '$activeCount data menunggu dikirim'
                      : (failedCount > 0
                          ? '$failedCount data perlu diperiksa'
                          : 'Offline · Menampilkan data terakhir tersimpan');
                } else if (syncing) {
                  bg = AppColors.primarySoft;
                  border = const Color(0xFFBFDBFE);
                  fg = AppColors.primary;
                  icon = Icons.cloud_sync_outlined;
                  title = activeCount > 0
                      ? 'Menyinkronkan $activeCount data...'
                      : 'Menyegarkan data...';
                } else if (activeCount > 0) {
                  bg = AppColors.primarySoft;
                  border = const Color(0xFFBFDBFE);
                  fg = AppColors.primary;
                  icon = Icons.cloud_upload_outlined;
                  title = failedCount > 0
                      ? '$activeCount menunggu · $failedCount perlu diperiksa'
                      : '$activeCount data siap dikirim';
                } else {
                  bg = AppColors.dangerSoft;
                  border = const Color(0xFFFECDD3);
                  fg = AppColors.danger;
                  icon = Icons.error_outline_rounded;
                  title = '$failedCount data belum tersinkron';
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: List.generate(
          itemCount,
          (index) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              border: index == itemCount - 1
                  ? null
                  : const Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 14,
                  width: 160,
                  decoration: BoxDecoration(
                    color: AppColors.tileNeutral,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 11,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.tileNeutral,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 11,
                  width: 190,
                  decoration: BoxDecoration(
                    color: AppColors.tileNeutral,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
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

import 'package:flutter/material.dart';

import '../db/app_database.dart';
import '../di/app_services.dart';
import 'app_components.dart';
import 'app_formatters.dart';

/// Bottom sheet untuk melihat status dan mengelola antrean unggah offline (Outbox SQLite).
class OutboxQueueSheet extends StatelessWidget {
  const OutboxQueueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      enableDrag: true,
      isDismissible: true,
      barrierColor: const Color(0x99091020),
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => const OutboxQueueSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AppServices.isInitialized) return const SizedBox.shrink();
    final services = AppServices.instance;

    return DraggableScrollableSheet(
      expand: false,
      // Mulai hampir full-screen agar search bar/header dashboard tidak
      // tetap berada di atas panel saat antrean dibuka.
      initialChildSize: 0.90,
      minChildSize: 0.40,
      maxChildSize: 0.96,
      snap: true,
      snapSizes: const [0.40, 0.90, 0.96],
      builder: (context, scrollCtrl) => Column(
        children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_sync_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Antrean Sinkronisasi Offline',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Terkirim otomatis saat internet tersedia',
                          style: TextStyle(fontSize: 11, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: services.outbox.isSyncing,
                    builder: (context, syncing, _) {
                      return TextButton.icon(
                        onPressed: syncing
                            ? null
                            : () async {
                                final messenger = ScaffoldMessenger.maybeOf(context);
                                final res = await services.outbox.flushPending();
                                if (!context.mounted) return;
                                final msg = res.syncedCount > 0
                                    ? '${res.syncedCount} data berhasil disinkronkan ke server.'
                                    : (res.failedCount > 0
                                        ? '${res.failedCount} item ditolak server. Periksa detail error.'
                                        : 'Belum ada perubahan yang dapat diunggah sekarang.');
                                messenger
                                  ?..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(msg),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                              },
                        icon: syncing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded, size: 16),
                        label: const Text('Sinkronkan'),
                      );
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: StreamBuilder<List<OutboxItem>>(
                stream: services.outbox.watchItems(),
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <OutboxItem>[];
                  if (items.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_done_outlined,
                              size: 44,
                              color: AppColors.success,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Semua data sudah tersinkronisasi',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Tidak ada laporan atau pengajuan yang menunggu sinyal.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final isFailed = item.status == 'failed';
                      final isSyncing = item.status == 'syncing';
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isFailed
                                ? const Color(0xFFFECDD3)
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isFailed
                                        ? AppColors.dangerSoft
                                        : isSyncing
                                            ? AppColors.primarySoft
                                            : AppColors.warningSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isFailed
                                        ? 'Perlu Perbaikan'
                                        : isSyncing
                                            ? 'Mengunggah'
                                            : 'Menunggu Sinyal',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isFailed
                                          ? AppColors.danger
                                          : isSyncing
                                              ? AppColors.primary
                                              : AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Dibuat ${AppFormatters.dateTimeShort(item.createdAt)} · Percobaan: ${item.attempts}x',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                            if (item.lastError != null &&
                                item.lastError!.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                item.lastError!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isFailed
                                      ? AppColors.danger
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      services.outbox.discardItem(item),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                    color: AppColors.danger,
                                  ),
                                  label: const Text(
                                    'Hapus',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                ),
                                if (isFailed || item.status == 'pending')
                                  TextButton.icon(
                                    onPressed: () =>
                                        services.outbox.retryItem(item.id),
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text(
                                      'Kirim Ulang',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      );
  }
}

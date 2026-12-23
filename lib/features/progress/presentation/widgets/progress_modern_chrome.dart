import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../domain/entities/progress_report_entity.dart';

/// Latar belakang kanvas putih bersih solid (#FFFFFF) konsisten Beranda, Modul, Notifikasi, Profil & Proyek.
class ProgressRichBackdrop extends StatelessWidget {
  final String assetPath;
  final bool vivid;

  const ProgressRichBackdrop({
    super.key,
    this.assetPath = 'assets/images/progress_backdrop.jpg',
    this.vivid = false,
  });

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: ColoredBox(color: Colors.white),
    );
  }
}

/// Header putih bersih (#FFFFFF) untuk halaman Progres & Riwayat Progres.
class ProgressModernHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Key backButtonKey;
  final VoidCallback onBack;
  final Widget? trailing;
  final bool solidCard;

  const ProgressModernHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    required this.backButtonKey,
    required this.onBack,
    this.trailing,
    this.solidCard = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
          child: Row(
            children: [
              SpringPressButton(
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  key: backButtonKey,
                  tooltip: 'Kembali',
                  onPressed: onBack,
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.ink,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const subtitleStyle = TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted,
                    );
                    var showSubtitle = false;
                    final sub = subtitle?.trim() ?? '';
                    if (sub.isNotEmpty && constraints.maxWidth > 0) {
                      final tp = TextPainter(
                        text: TextSpan(text: sub, style: subtitleStyle),
                        maxLines: 1,
                        textDirection: Directionality.of(context),
                      )..layout(maxWidth: constraints.maxWidth);
                      showSubtitle = !tp.didExceedMaxLines;
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (eyebrow.isNotEmpty)
                          Text(
                            eyebrow,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                              letterSpacing: 0.5,
                            ),
                          ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (showSubtitle) ...[
                          const SizedBox(height: 1),
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subtitleStyle,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (AppServices.isInitialized) ...[
                const SizedBox(width: 6),
                const HeaderSyncIndicator(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Indikator status koneksi & antrean sinkronisasi ringkas di sisi kanan header.
class HeaderSyncIndicator extends StatelessWidget {
  const HeaderSyncIndicator({super.key});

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
                final Widget chip;
                final String keyName;
                final String tooltip;

                if (!isOnline) {
                  keyName = 'sync_offline_$totalCount';
                  tooltip = totalCount > 0
                      ? 'Offline · $totalCount data menunggu'
                      : 'Offline';
                  chip = _buildPill(
                    key: ValueKey(keyName),
                    bg: AppColors.warningSoft,
                    border: const Color(0xFFFDE68A),
                    fg: const Color(0xFF92400E),
                    icon: const Icon(
                      Icons.wifi_off_rounded,
                      size: 14,
                      color: Color(0xFF92400E),
                    ),
                    count: totalCount > 0 ? totalCount : null,
                  );
                } else if (syncing) {
                  keyName = 'sync_active';
                  tooltip = 'Menyinkronkan data...';
                  chip = _buildPill(
                    key: ValueKey(keyName),
                    bg: AppColors.primarySoft,
                    border: const Color(0xFFBFDBFE),
                    fg: AppColors.primary,
                    icon: const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  );
                } else if (failedCount > 0) {
                  keyName = 'sync_failed_$failedCount';
                  tooltip = '$failedCount data gagal dikirim';
                  chip = _buildPill(
                    key: ValueKey(keyName),
                    bg: AppColors.dangerSoft,
                    border: const Color(0xFFFECDD3),
                    fg: AppColors.danger,
                    icon: const Icon(
                      Icons.error_outline_rounded,
                      size: 14,
                      color: AppColors.danger,
                    ),
                    count: failedCount,
                  );
                } else if (activeCount > 0) {
                  keyName = 'sync_pending_$activeCount';
                  tooltip = '$activeCount data menunggu dikirim';
                  chip = _buildPill(
                    key: ValueKey(keyName),
                    bg: AppColors.primarySoft,
                    border: const Color(0xFFBFDBFE),
                    fg: AppColors.primary,
                    icon: const Icon(
                      Icons.cloud_upload_outlined,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    count: activeCount,
                  );
                } else {
                  keyName = 'sync_ok';
                  tooltip = 'Online · Data tersinkron';
                  chip = Container(
                    key: ValueKey(keyName),
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                }

                return Tooltip(
                  message: tooltip,
                  child: SpringPressButton(
                    key: const Key('header_sync_indicator'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => OutboxQueueSheet.show(context),
                    child: AnimatedSize(
                      duration: AppMotion.resolveDuration(
                        context,
                        const Duration(milliseconds: 220),
                      ),
                      curve: AppMotion.easeOut,
                      child: AnimatedSwitcher(
                        duration: AppMotion.resolveDuration(
                          context,
                          const Duration(milliseconds: 220),
                        ),
                        switchInCurve: AppMotion.easeOut,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.88,
                              end: 1.0,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: chip,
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

  Widget _buildPill({
    required Key key,
    required Color bg,
    required Color border,
    required Color fg,
    required Widget icon,
    int? count,
  }) {
    final hasCount = count != null && count > 0;
    return Container(
      key: key,
      height: 28,
      constraints: const BoxConstraints(minWidth: 28),
      padding: EdgeInsets.symmetric(horizontal: hasCount ? 8 : 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          if (hasCount) ...[
            const SizedBox(width: 4),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Baris riwayat laporan progres bersih dengan ikon pastel konsisten Beranda & Modul.
class ProgressReportCardTile extends StatelessWidget {
  final ProgressReportEntity report;
  final int index;
  final bool showProgressDelta;

  const ProgressReportCardTile({
    super.key,
    required this.report,
    this.index = 0,
    this.showProgressDelta = true,
  });

  @override
  Widget build(BuildContext context) {
    return ProgressRevealItem(
      index: index,
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D4ED8).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.trending_up_rounded,
                  size: 22,
                  color: Color(0xFF1D4ED8),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            report.projectName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        if (showProgressDelta && report.currentProgress > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${report.currentProgress.toInt()}% (+${report.addedProgress.toInt()}%)',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report.description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.ink,
                        height: 1.4,
                      ),
                    ),
                    if (report.photos.isNotEmpty && AppServices.isInitialized) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 76,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: report.photos.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (ctx, i) => ProgressTapScale(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: Key('progress_photo_${report.id}_$i'),
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _ProgressPhotoPreviewDialog.show(
                                  ctx,
                                  photos: report.photos,
                                  initialIndex: i,
                                  projectName: report.projectName,
                                ),
                                child: Stack(
                                  children: [
                                    AuthenticatedImage(
                                      url: report.photos[i],
                                      mediaService: AppServices.instance.media,
                                      width: 96,
                                      height: 76,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xAA0F172A),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Icon(
                                          Icons.zoom_in_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 13,
                          color: AppColors.subtle,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${report.reporter} · ${report.reportDate}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.subtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
      ),
    );
  }
}

/// Animasi masuk halus (fade + slide ringan) yang dibatasi stagger-nya agar bebas lag.
class ProgressRevealItem extends StatelessWidget {
  final int index;
  final Widget child;

  const ProgressRevealItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  Widget build(BuildContext context) =>
      AppRevealItem(index: index, child: child);
}

/// Efek skala tekan mikro berbasis GPU agar responsif tanpa lag.
class ProgressTapScale extends StatelessWidget {
  final Widget child;

  const ProgressTapScale({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AppTapScale(child: child);
}

/// Menampilkan pop-up pratinjau foto kompak dengan zoom in/out (dipakai halaman Progres & Survei Lokasi).
Future<void> showPhotoPreviewDialog(
  BuildContext context, {
  required List<String> photos,
  required int initialIndex,
  required String title,
}) => _ProgressPhotoPreviewDialog.show(
  context,
  photos: photos,
  initialIndex: initialIndex,
  projectName: title,
);

/// Pop-up pratinjau foto progres yang kompak (tidak menutupi seluruh layar) dengan fitur zoom in/out.
class _ProgressPhotoPreviewDialog extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final String projectName;

  const _ProgressPhotoPreviewDialog({
    required this.photos,
    required this.initialIndex,
    required this.projectName,
  });

  static Future<void> show(
    BuildContext context, {
    required List<String> photos,
    required int initialIndex,
    required String projectName,
  }) {
    if (photos.isEmpty) return Future.value();
    final safeIdx = initialIndex.clamp(0, photos.length - 1);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'PratinjauFotoProgres',
      barrierColor: const Color(0x7A091020),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogCtx, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.72,
              ),
              child: Material(
                color: Colors.transparent,
                child: _ProgressPhotoPreviewDialog(
                  photos: photos,
                  initialIndex: safeIdx,
                  projectName: projectName,
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, animation, _, child) {
        final scale = Tween<double>(begin: 0.90, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: ScaleTransition(scale: scale, child: child),
        );
      },
    );
  }

  @override
  State<_ProgressPhotoPreviewDialog> createState() =>
      _ProgressPhotoPreviewDialogState();
}

class _ProgressPhotoPreviewDialogState
    extends State<_ProgressPhotoPreviewDialog> {
  static const double _minScale = 1.0;
  static const double _maxScale = 4.5;

  late final TransformationController _transformCtrl;
  late int _currentIndex;
  double _currentScale = 1.0;
  Size _viewportSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _transformCtrl = TransformationController()..addListener(_syncScale);
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_syncScale);
    _transformCtrl.dispose();
    super.dispose();
  }

  void _syncScale() {
    final next = _transformCtrl.value.getMaxScaleOnAxis().clamp(
      _minScale,
      _maxScale,
    );
    if ((next - _currentScale).abs() > 0.01 && mounted) {
      setState(() => _currentScale = next);
    }
  }

  void _applyCenteredScale(double nextScale) {
    final s = nextScale.clamp(_minScale, _maxScale);
    if (s <= 1.02 || _viewportSize == Size.zero) {
      _transformCtrl.value = Matrix4.identity();
      return;
    }
    final dx = (_viewportSize.width * (1 - s)) / 2;
    final dy = (_viewportSize.height * (1 - s)) / 2;
    _transformCtrl.value = Matrix4.diagonal3Values(s, s, 1.0)
      ..setTranslationRaw(dx, dy, 0.0);
  }

  void _switchPhoto(int delta) {
    final next = _currentIndex + delta;
    if (next < 0 || next >= widget.photos.length) return;
    _transformCtrl.value = Matrix4.identity();
    setState(() {
      _currentIndex = next;
      _currentScale = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final zoomPct = (_currentScale * 100).round();

    return ClipRRect(
      key: const Key('photo_preview_card'),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140F172A),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_outlined,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.projectName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (widget.photos.length > 1)
                          Text(
                            'Foto ${_currentIndex + 1} dari ${widget.photos.length}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFFF1F5FB),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const Key('photo_preview_close_button'),
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: const Color(0xFF0F172A),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          _viewportSize = constraints.biggest;
                          return GestureDetector(
                            onDoubleTap: () => _applyCenteredScale(
                              _currentScale > 1.2 ? 1.0 : 2.2,
                            ),
                            child: InteractiveViewer(
                              key: const Key(
                                'photo_preview_interactive_viewer',
                              ),
                              transformationController: _transformCtrl,
                              minScale: _minScale,
                              maxScale: _maxScale,
                              panEnabled: true,
                              scaleEnabled: true,
                              clipBehavior: Clip.hardEdge,
                              child: Center(
                                child: AppServices.isInitialized
                                    ? AuthenticatedImage(
                                        url: widget.photos[_currentIndex],
                                        mediaService:
                                            AppServices.instance.media,
                                        fit: BoxFit.contain,
                                      )
                                    : const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.white54,
                                        size: 36,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (widget.photos.length > 1)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Foto sebelumnya',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentIndex > 0
                              ? () => _switchPhoto(-1)
                              : null,
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            size: 22,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Foto berikutnya',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentIndex < widget.photos.length - 1
                              ? () => _switchPhoto(1)
                              : null,
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 22,
                          ),
                        ),
                      ],
                    )
                  else
                    const Text(
                      'Cubit atau ketuk +/- untuk zoom',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F8FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: const Key('photo_zoom_out_button'),
                          tooltip: 'Perkecil (Zoom Out)',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentScale > 1.05
                              ? () => _applyCenteredScale(_currentScale - 0.6)
                              : null,
                          icon: const Icon(Icons.zoom_out_rounded, size: 18),
                        ),
                        GestureDetector(
                          onTap: () => _applyCenteredScale(1.0),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '$zoomPct%',
                              key: const Key('photo_zoom_label'),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('photo_zoom_in_button'),
                          tooltip: 'Perbesar (Zoom In)',
                          visualDensity: VisualDensity.compact,
                          onPressed: _currentScale < _maxScale - 0.1
                              ? () => _applyCenteredScale(_currentScale + 0.6)
                              : null,
                          icon: const Icon(Icons.zoom_in_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
      ),
    );
  }
}

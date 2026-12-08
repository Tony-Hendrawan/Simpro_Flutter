import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../domain/entities/progress_report_entity.dart';

/// Latar belakang visual arsitektur & blueprint progres lapangan dengan GPU caching (`RepaintBoundary`).
class ProgressRichBackdrop extends StatelessWidget {
  /// Aset gambar latar; dapat diganti agar halaman lain (mis. Survei Lokasi) memakai visual tematik sendiri.
  final String assetPath;

  /// Bila true, gambar tampil lebih tegas (selubung putih tipis) agar latar tidak terlihat polos.
  final bool vivid;

  const ProgressRichBackdrop({
    super.key,
    this.assetPath = 'assets/images/progress_backdrop.jpg',
    this.vivid = false,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: vivid ? Colors.white : const Color(0xFFEAF2FC),
              ),
            ),
            if (vivid) ...[
              Positioned.fill(
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  key: const Key('backdrop_white_overlay'),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ] else ...[
              Positioned.fill(
                child: Opacity(
                  opacity: 0.62,
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x52EAF2FC),
                      Color(0xA6F2F7FF),
                      Color(0xCCEDF4FD),
                    ],
                    stops: [0.0, 0.52, 1.0],
                  ),
                ),
              ),
              Positioned(
                top: 76,
                right: -18,
                child: Transform.rotate(
                  angle: -0.15,
                  child: Opacity(
                    opacity: 0.08,
                    child: SvgPicture.asset(
                      'assets/icons/progress.svg',
                      width: 132,
                      height: 132,
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF1E3A8A),
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 320,
                left: -20,
                child: Transform.rotate(
                  angle: 0.2,
                  child: Opacity(
                    opacity: 0.07,
                    child: SvgPicture.asset(
                      'assets/icons/projects.svg',
                      width: 112,
                      height: 112,
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF1D4ED8),
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 36,
                right: -12,
                child: Transform.rotate(
                  angle: -0.12,
                  child: Opacity(
                    opacity: 0.075,
                    child: SvgPicture.asset(
                      'assets/icons/approvals.svg',
                      width: 118,
                      height: 118,
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF1E3A8A),
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Header minimalis dan modern untuk halaman Progres & Riwayat Progres.
class ProgressModernHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Key backButtonKey;
  final VoidCallback onBack;
  final Widget? trailing;

  /// Bila true, wadah header memakai latar putih solid (100% opak) alih-alih kaca transparan.
  final bool solidCard;

  const ProgressModernHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.backButtonKey,
    required this.onBack,
    this.trailing,
    this.solidCard = false,
  });

  @override
  Widget build(BuildContext context) {
    final container = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: solidCard ? Colors.white : Colors.white.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: solidCard
              ? const Color(0xFFD6E3F4)
              : Colors.white.withValues(alpha: 0.95),
          width: 1.1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x121E3A8A),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          ProgressTapScale(
            child: Tooltip(
              message: 'Kembali',
              child: Material(
                key: backButtonKey,
                color: const Color(0xFFF1F5FB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: const BorderSide(color: Color(0xFFD6E3F4)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: onBack,
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E3A8A),
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.35,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: ProgressRevealItem(
        index: 0,
        child: solidCard
            ? container
            : ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: container,
                ),
              ),
      ),
    );
  }
}

/// Kartu riwayat laporan progres bergaya minimalis & modern.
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
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD6E3F4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A1E3A8A),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    report.projectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (showProgressDelta && report.currentProgress > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${report.currentProgress.toInt()}% (+${report.addedProgress.toInt()}%)',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              report.description,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.ink,
                height: 1.45,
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
            const SizedBox(height: 9),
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
                      fontSize: 11,
                      color: AppColors.subtle,
                    ),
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
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.96),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x300F172A),
                blurRadius: 28,
                offset: Offset(0, 12),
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
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_outlined,
                      size: 16,
                      color: Color(0xFF1E3A8A),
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
                      border: Border.all(color: const Color(0xFFD6E3F4)),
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
                                color: Color(0xFF1E3A8A),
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
      ),
    );
  }
}

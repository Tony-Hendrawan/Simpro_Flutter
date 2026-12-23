import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/system_settings_repository.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';

class DatabaseBackupPage extends StatefulWidget {
  const DatabaseBackupPage({super.key, this.repository});

  static const String routeName = '/settings/backup';

  final SystemSettingsRepository? repository;

  @override
  State<DatabaseBackupPage> createState() => _DatabaseBackupPageState();
}

class _DatabaseBackupPageState extends State<DatabaseBackupPage> {
  late final SystemSettingsRepository _repo;
  DatabaseBackupStatusData _status = const DatabaseBackupStatusData();
  String _selectedSchedule = 'monthly';
  bool _loading = true;
  bool _savingSchedule = false;
  bool _backingUpNow = false;
  String? _error;

  static const _scheduleOptions = <({String id, String label, String hint})>[
    (
      id: 'monthly',
      label: 'Bulanan (Tanggal 1)',
      hint: 'Otomatis setiap tanggal 1 pukul 02:00 WIB',
    ),
  ];

  final _tourHeaderKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? SystemSettingsRepository();
    unawaited(_load());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startSpotlightTour(force: false));
    });
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'database_backup_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.cloud_done_outlined,
          title: 'Cadangan Rutin Data',
          description:
              'Atur jadwal penyimpanan salinan data otomatis atau jalankan pencadangan manual agar data proyek selalu aman.',
          borderRadius: 14,
        ),
      ],
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _repo.fetchBackupStatus();
      if (!mounted) return;
      setState(() {
        _status = data;
        _selectedSchedule = _scheduleOptions.any((o) => o.id == data.schedule)
            ? data.schedule
            : 'monthly';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _scheduleLabel(String id) {
    for (final opt in _scheduleOptions) {
      if (opt.id == id) return opt.label;
    }
    return 'Bulanan (Tanggal 1)';
  }

  Future<void> _showSuccessPopup(String title, String message) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.success,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: SpringPressButton(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(dialogCtx).pop(),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Selesai',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveSchedule() async {
    if (_savingSchedule || _backingUpNow) return;
    setState(() => _savingSchedule = true);
    try {
      final res = await _repo.saveBackupSchedule(_selectedSchedule);
      if (!mounted) return;
      setState(() {
        _savingSchedule = false;
        if (res.status != null) {
          _status = res.status!;
        } else {
          _status = DatabaseBackupStatusData(
            schedule: _selectedSchedule,
            folderName: _status.folderName,
            lastRunAt: _status.lastRunAt,
            lastStatus: _status.lastStatus,
            lastFileName: _status.lastFileName,
            lastFileUrl: _status.lastFileUrl,
            lastSizeBytes: _status.lastSizeBytes,
            lastError: _status.lastError,
            lastTrigger: _status.lastTrigger,
          );
        }
      });
      await _showSuccessPopup(
        'Jadwal Disimpan',
        'Jadwal simpan otomatis (${_scheduleLabel(_selectedSchedule)}) berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingSchedule = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmAndRunBackup() async {
    if (_backingUpNow || _savingSchedule) return;
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: AppMotion.resolveDuration(
        context,
        AppMotion.popupDuration,
      ),
      pageBuilder: (ctx, _, _) => Center(
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.cloud_upload_outlined,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Simpan Cadangan Sekarang?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Salinan data kantor saat ini akan disimpan dengan aman ke penyimpanan arsip perusahaan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pop(ctx, false),
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'Batal',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pop(ctx, true),
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Ya, Simpan',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _backingUpNow = true);
    try {
      final res = await _repo.triggerBackupDriveNow();
      if (!mounted) return;
      setState(() {
        _backingUpNow = false;
        _status = res.status;
      });
      await _showSuccessPopup(
        'Cadangan Tersimpan',
        'Salinan data terbaru berhasil disimpan dengan aman.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _backingUpNow = false);
      unawaited(_load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _copyArchiveLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tautan arsip berhasil disalin.'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _savingSchedule || _backingUpNow;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              key: _tourHeaderKey,
              child: ProgressModernHeader(
                eyebrow: '',
                title: 'Cadangan Rutin',
                backButtonKey: const Key('backup_page_back_button'),
                onBack: () => Navigator.maybePop(context),
                solidCard: true,
                trailing: SpringPressButton(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _startSpotlightTour(force: true),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Icon(
                      Icons.help_outline_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.primary),
                          SizedBox(height: 12),
                          Text(
                            'Memuat data...',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : (_error != null
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: AppErrorCard(
                              message: _error!,
                              onRetry: _load,
                            ),
                          )
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: _load,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: ClampingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.all(16),
                              children: [
                                StaggeredEntrance(
                                  index: 0,
                                  child: _buildScheduleCard(busy),
                                ),
                                const SizedBox(height: 14),
                                StaggeredEntrance(
                                  index: 1,
                                  child: _buildStatusCard(),
                                ),
                              ],
                            ),
                          )),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleCard(bool busy) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_repeat_rounded,
                    size: 20,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jadwal Simpan Otomatis',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Simpan salinan data kantor secara berkala',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Column(
              children: _scheduleOptions.map((opt) {
                final selected = _selectedSchedule == opt.id;
                return SpringPressButton(
                  key: Key('backup_schedule_chip_${opt.id}'),
                  enabled: !busy,
                  borderRadius: BorderRadius.circular(12),
                  onTap: busy
                      ? null
                      : () => setState(() => _selectedSchedule = opt.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: AppMotion.easeOut,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                        width: selected ? 1.5 : 1.1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_repeat_rounded,
                          size: 20,
                          color: selected ? Colors.white : AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                opt.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                opt.hint,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.88)
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: selected
                              ? Colors.white
                              : AppColors.primary.withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: SpringPressButton(
                key: const Key('backup_save_schedule_button'),
                enabled: !busy,
                borderRadius: BorderRadius.circular(14),
                onTap: busy ? null : _saveSchedule,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: busy
                        ? AppColors.primary.withValues(alpha: 0.72)
                        : AppColors.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _savingSchedule
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Menyimpan...',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : const Text(
                          'Simpan Jadwal',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SpringPressButton(
                key: const Key('backup_drive_now_button'),
                enabled: !busy,
                borderRadius: BorderRadius.circular(14),
                onTap: busy ? null : _confirmAndRunBackup,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: _backingUpNow
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Menyimpan Cadangan...',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.cloud_upload_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Cadangkan Sekarang',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final hasRun = _status.lastRunAt.isNotEmpty;
    final isSuccess = _status.lastStatus == 'success';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status Cadangan Terakhir',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            if (!hasRun)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Belum ada riwayat cadangan data.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSuccess
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSuccess
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFFECDD3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isSuccess
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 20,
                          color: isSuccess
                              ? const Color(0xFF047857)
                              : AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isSuccess
                                ? 'Data Aman Tersimpan'
                                : 'Gagal Menyimpan Cadangan',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isSuccess
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF9F1239),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Terakhir disimpan: ${AppFormatters.dateShort(_status.lastRunAt)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Jadwal aktif: ${_scheduleLabel(_status.schedule)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    if (_status.lastError.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _status.lastError,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                    if (_status.lastFileUrl.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SpringPressButton(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _copyArchiveLink(_status.lastFileUrl),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSuccess
                                  ? const Color(0xFFA7F3D0)
                                  : AppColors.border,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.copy_rounded,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Salin Tautan',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Panduan File Cadangan (.sql)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Untuk Pimpinan/Staf: Tidak perlu membuka file .sql. Simpan aman atau serahkan ke Admin IT jika butuh pemulihan data.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '• Untuk Admin IT (cPanel): Restore lewat cPanel → phpMyAdmin → pilih database → tab Import → unggah file .sql.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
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

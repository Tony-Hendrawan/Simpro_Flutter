import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/system_settings_repository.dart';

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
  String _selectedSchedule = 'weekly';
  bool _loading = true;
  bool _savingSchedule = false;
  bool _backingUpNow = false;
  String? _error;

  static const _scheduleOptions = <(String, String)>[
    ('disabled', 'Nonaktif (Manual Saja)'),
    ('weekly', 'Mingguan (Setiap Minggu 02:00 WIB)'),
    ('monthly', 'Bulanan (Setiap Tanggal 1 02:00 WIB)'),
  ];

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? SystemSettingsRepository();
    unawaited(_load());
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
        _selectedSchedule = _scheduleOptions.any((o) => o.$1 == data.schedule)
            ? data.schedule
            : 'weekly';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Backup Database Sekarang?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Arsip database MariaDB akan dibuat dan diunggah ke folder Google Drive Database-Backup (bersifat privat, hanya akun Google yang diberi akses yang dapat membukanya).',
          style: TextStyle(fontSize: 13, height: 1.45, color: AppColors.muted),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Backup Sekarang'),
          ),
        ],
      ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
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

  Future<void> _copyDriveLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tautan Google Drive disalin (hanya dapat diakses akun Google yang berwenang).',
        ),
        backgroundColor: Color(0xFF1D4ED8),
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
            ProgressModernHeader(
              eyebrow: '',
              title: 'Backup Database',
              backButtonKey: const Key('backup_page_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
            ),
            const OfflineSyncBanner(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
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
                                  child: _buildStatusCard(busy),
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
        borderRadius: BorderRadius.circular(14),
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
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.storage_rounded,
                    size: 18,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Backup MariaDB ke Google Drive',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        'Folder: ${_status.folderName} · Privat (tanpa hapus otomatis)',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              key: const Key('backup_schedule_dropdown'),
              initialValue: _selectedSchedule,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Jadwal Backup Otomatis',
                labelStyle: const TextStyle(fontSize: 12.5),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              items: _scheduleOptions
                  .map(
                    (o) => DropdownMenuItem<String>(
                      value: o.$1,
                      child: Text(o.$2, style: const TextStyle(fontSize: 12.5)),
                    ),
                  )
                  .toList(),
              onChanged: busy
                  ? null
                  : (v) {
                      if (v != null) setState(() => _selectedSchedule = v);
                    },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('backup_save_schedule_button'),
                onPressed: busy ? null : _saveSchedule,
                icon: const Icon(Icons.schedule_rounded, size: 17),
                label: Text(
                  _savingSchedule ? 'Menyimpan...' : 'Simpan Jadwal Backup',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(bool busy) {
    final hasRun = _status.lastRunAt.isNotEmpty;
    final isSuccess = _status.lastStatus == 'success';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status Backup Terakhir',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            if (!hasRun)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Belum ada riwayat backup database ke Google Drive.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSuccess
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: isSuccess
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFFECDD3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status: ${isSuccess ? 'Berhasil' : 'Gagal'} (${_status.lastTrigger == 'manual' ? 'Manual' : 'Terjadwal'})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isSuccess
                            ? const Color(0xFF065F46)
                            : const Color(0xFF9F1239),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Waktu: ${AppFormatters.dateShort(_status.lastRunAt)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ink,
                      ),
                    ),
                    if (_status.lastFileName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Berkas: ${_status.lastFileName}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                    if (_status.lastError.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _status.lastError,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                    if (_status.lastFileUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _copyDriveLink(_status.lastFileUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: const Text(
                          'Salin Tautan Google Drive',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (_backingUpNow) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Membuat arsip & mengunggah ke Google Drive (Database-Backup)...',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('backup_drive_now_button'),
                onPressed: busy ? null : _confirmAndRunBackup,
                icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                label: Text(
                  _backingUpNow
                      ? 'Mengunggah ke Google Drive...'
                      : 'Backup Sekarang ke Google Drive',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF047857),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

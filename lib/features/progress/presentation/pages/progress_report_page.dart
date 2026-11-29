import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/models/progress_report_model.dart';
import '../../data/repositories/progress_repository.dart';
import '../widgets/progress_modern_chrome.dart';
import 'progress_history_page.dart';

class ProgressReportPage extends StatefulWidget {
  const ProgressReportPage({super.key});

  static const String routeName = '/progress';

  @override
  State<ProgressReportPage> createState() => _ProgressReportPageState();
}

class _ProgressReportPageState extends State<ProgressReportPage> {
  final _progressRepo = ProgressRepository();
  final _projectsRepo = ProjectsRepository();
  final _picker = ImagePicker();

  List<ProjectModel> _projects = const [];
  List<ProgressReportModel> _reports = const [];
  ProjectModel? _selectedProject;
  double _targetProgress = 0;
  final _notesCtrl = TextEditingController();
  final List<XFile> _pickedPhotos = [];

  bool _loading = true;
  bool _submitting = false;
  bool _fromCache = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
  }

  void _onOutboxSynced() {
    if (mounted) unawaited(_load());
  }

  @override
  void dispose() {
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.removeListener(_onOutboxSynced);
    }
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<ProjectModel> projects = const [];
      try {
        final projRes = await _projectsRepo.fetchProjects();
        projects = projRes.projects
            .where((p) => p.status != 'selesai' && p.status != 'tertunda')
            .toList();
      } catch (_) {
        final cached = await _projectsRepo.readCached();
        if (cached != null) {
          projects = cached.projects
              .where((p) => p.status != 'selesai' && p.status != 'tertunda')
              .toList();
        }
      }

      final progRes = await _progressRepo.fetchReports();
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _reports = progRes.reports;
        _fromCache = progRes.fromCache;
        if (projects.isEmpty) {
          _selectedProject = null;
          _targetProgress = 0;
        } else if (_selectedProject == null) {
          _selectedProject = projects.first;
          _targetProgress = (_selectedProject!.progress + 1).clamp(0, 100);
        } else {
          final updated = projects.where((p) => p.id == _selectedProject!.id);
          if (updated.isNotEmpty) {
            _selectedProject = updated.first;
            if (_targetProgress <= _selectedProject!.progress) {
              _targetProgress = (_selectedProject!.progress + 1).clamp(0, 100);
            }
          } else {
            _selectedProject = projects.first;
            _targetProgress = (_selectedProject!.progress + 1).clamp(0, 100);
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _addValidatedPhotos(List<XFile> candidates) async {
    final accepted = await filterPickedImagesWithinLimit(
      context,
      candidates,
      remainingSlots: (5 - _pickedPhotos.length).clamp(0, 5),
    );
    if (!mounted || accepted.isEmpty) return;
    setState(() => _pickedPhotos.addAll(accepted));
  }

  Future<void> _pickPhotos(ImageSource source) async {
    if (_pickedPhotos.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 5 foto dalam satu laporan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    try {
      if (source == ImageSource.camera) {
        final photo = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1600,
        );
        if (photo != null && mounted) {
          await _addValidatedPhotos([photo]);
        }
      } else {
        final list = await _picker.pickMultiImage(
          imageQuality: 80,
          maxWidth: 1600,
        );
        if (list.isNotEmpty && mounted) {
          final remaining = 5 - _pickedPhotos.length;
          await _addValidatedPhotos(list.take(remaining).toList());
          if (mounted && list.length > remaining) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Sebagian foto dilewati karena batas maksimal 5 file.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _submit() async {
    final project = _selectedProject;
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih proyek aktif terlebih dahulu.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final intVal = _targetProgress.round();
    if (intVal <= project.progress.toInt() || intVal > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Progres baru harus lebih tinggi dari ${project.progress.toInt()}% (maks 100%).',
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_notesCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Deskripsi pekerjaan wajib diisi.'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final photoFiles = <ApiFile>[];
    for (final x in _pickedPhotos.take(5)) {
      photoFiles.add(
        ApiFile(
          field: 'photos[]',
          path: x.path,
          filename: x.name,
          bytes: kIsWeb ? await x.readAsBytes() : null,
        ),
      );
    }
    final outcome = await _progressRepo.submitProgress(
      projectId: project.id,
      projectName: project.name,
      newProgress: intVal,
      notes: _notesCtrl.text,
      photoFiles: photoFiles,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (outcome.status == EnqueueStatus.rejectedByServer) {
      if (outcome.isPayloadTooLarge) {
        await showImageTooLargePopup(context, serverMessage: outcome.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(outcome.message),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    _notesCtrl.clear();
    setState(() => _pickedPhotos.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(outcome.message),
        backgroundColor: outcome.status == EnqueueStatus.syncedImmediately
            ? AppColors.success
            : AppColors.warning,
        behavior: SnackBarBehavior.floating,
      ),
    );
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final canCreate =
        AccessControl.canPermission(AppPermissions.progressCreate);

    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ProgressRichBackdrop(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ProgressModernHeader(
                  eyebrow: 'PROGRES LAPANGAN',
                  title: 'Laporan Progres',
                  backButtonKey: const Key('progress_back_button'),
                  onBack: () => Navigator.maybePop(context),
                  trailing: ProgressTapScale(
                    child: Tooltip(
                      message: 'Riwayat Lengkap',
                      child: Material(
                        key: const Key('progress_history_button'),
                        color: const Color(0xFFEFF6FF),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => Navigator.pushNamed(
                            context,
                            ProgressHistoryPage.routeName,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history_rounded,
                                  color: Color(0xFF1E3A8A),
                                  size: 17,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Riwayat',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E3A8A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const OfflineSyncBanner(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      children: [
                        if (canCreate) _buildFormCard(),
                        const SizedBox(height: 16),
                        _buildPendingOutboxSection(),
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Riwayat Laporan Progres',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              if (_fromCache)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Cache Offline',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.warning,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: _loading && _reports.isEmpty
                              ? const AppLoadingSkeleton(
                                  key: ValueKey('prog_skeleton'),
                                  itemCount: 3,
                                )
                              : (_error != null && _reports.isEmpty)
                                  ? AppErrorCard(
                                      key: const ValueKey('prog_error'),
                                      message: _error!,
                                      onRetry: _load,
                                    )
                                  : _reports.isEmpty
                                      ? Container(
                                          key: const ValueKey('prog_empty'),
                                          padding: const EdgeInsets.all(24),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: const Color(0xFFD6E3F4),
                                            ),
                                          ),
                                          child: const Center(
                                            child: Text(
                                              'Belum ada riwayat progres tercatat.',
                                              style: TextStyle(
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Column(
                                          key: ValueKey(
                                            'prog_list_${_reports.length}',
                                          ),
                                          children: List.generate(
                                            _reports.length,
                                            (i) => ProgressReportCardTile(
                                              report: _reports[i],
                                              index: i,
                                            ),
                                          ),
                                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    final currentPct = _selectedProject?.progress ?? 0;
    final targetInt = _targetProgress.round();
    final delta = targetInt - currentPct.toInt();

    return ProgressRevealItem(
      index: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x101E3A8A),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E3A8A).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.trending_up_rounded,
                    size: 18,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Catat Progres Baru',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_projects.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F8FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD6E3F4)),
                ),
                child: const Text(
                  'Belum ada proyek aktif yang dapat dilaporkan.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              )
            else
              DropdownButtonFormField<int>(
                key: ValueKey(
                  'progress_proj_${_selectedProject?.id}_${_projects.map((p) => p.id).join(',')}',
                ),
                initialValue: safeDropdownValue<int>(
                  _selectedProject?.id,
                  _projects.map((p) => p.id),
                ),
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Pilih Proyek Aktif',
                  labelStyle: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.muted,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF4F8FF),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF1E3A8A),
                      width: 1.4,
                    ),
                  ),
                ),
                items: _projects
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name} (${p.progress.toInt()}%)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  final found = _projects.where((p) => p.id == id).firstOrNull;
                  if (found != null) {
                    setState(() {
                      _selectedProject = found;
                      _targetProgress = (found.progress + 1).clamp(0, 100);
                    });
                  }
                },
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F8FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD6E3F4)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Saat ini: ${currentPct.toInt()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                      if (delta > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '+$delta%',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      Text(
                        'Target: $targetInt%',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF1E3A8A),
                      inactiveTrackColor: const Color(0xFFD6E3F4),
                      thumbColor: const Color(0xFF1E3A8A),
                      overlayColor: const Color(0x221E3A8A),
                      trackHeight: 5,
                    ),
                    child: Slider(
                      value: _targetProgress.clamp(currentPct, 100),
                      min: currentPct.clamp(0, 100),
                      max: 100,
                      divisions: currentPct < 100
                          ? (100 - currentPct.toInt())
                          : null,
                      onChanged: currentPct >= 100
                          ? null
                          : (v) => setState(() => _targetProgress = v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('progress_notes_field'),
              controller: _notesCtrl,
              maxLines: 3,
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Jelaskan pekerjaan yang diselesaikan di lapangan...',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: AppColors.subtle,
                ),
                filled: true,
                fillColor: const Color(0xFFF4F8FF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E3A8A),
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhotos(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text(
                      'Kamera',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E3A8A),
                      backgroundColor: const Color(0xFFF4F8FF),
                      side: const BorderSide(color: Color(0xFFD6E3F4)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhotos(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: Text(
                      'Galeri (${_pickedPhotos.length}/5)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E3A8A),
                      backgroundColor: const Color(0xFFF4F8FF),
                      side: const BorderSide(color: Color(0xFFD6E3F4)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Opsional • maks. 5 foto, ukuran maksimal 20 MB per file (JPG, PNG, WEBP).',
              style: TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: _pickedPhotos.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SizedBox(
                        height: 68,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _pickedPhotos.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (ctx, i) => Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: FutureBuilder<Uint8List>(
                                  future: _pickedPhotos[i].readAsBytes(),
                                  builder: (context, snap) {
                                    if (!snap.hasData) {
                                      return Container(
                                        width: 68,
                                        height: 68,
                                        color: AppColors.background,
                                      );
                                    }
                                    return Image.memory(
                                      snap.data!,
                                      width: 68,
                                      height: 68,
                                      fit: BoxFit.cover,
                                    );
                                  },
                                ),
                              ),
                              Positioned(
                                right: 2,
                                top: 2,
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _pickedPhotos.removeAt(i)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            ProgressTapScale(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('progress_submit_button'),
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(
                    _submitting ? 'Menyimpan...' : 'Kirim Laporan Progres',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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

  Widget _buildPendingOutboxSection() {
    if (!AppServices.isInitialized) return const SizedBox.shrink();
    return StreamBuilder<List<OutboxItem>>(
      stream: AppServices.instance.outbox.watchItems(),
      builder: (context, snap) {
        final items = (snap.data ?? const <OutboxItem>[])
            .where((i) => i.kind == 'progress.create')
            .toList();
        if (items.isEmpty) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${items.length} laporan progres tersimpan di antrean offline',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => OutboxQueueSheet.show(context),
                child: const Text('Kelola', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }
}

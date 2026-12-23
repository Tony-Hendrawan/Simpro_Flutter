import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../domain/entities/progress_report_entity.dart';
import '../../domain/use_cases/get_progress_reports_use_case.dart';
import '../../domain/use_cases/submit_progress_use_case.dart';
import '../blocs/progress_report_bloc.dart';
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
  late final ProgressReportBloc _bloc;

  ProjectModel? _selectedProject;
  double _targetProgress = 0;
  final _notesCtrl = TextEditingController();
  final List<XFile> _pickedPhotos = [];

  List<ProjectModel> get _projects => _bloc.state.projects;
  List<ProgressReportEntity> get _reports => _bloc.state.reports;
  bool get _loading => _bloc.state.loading;
  bool get _submitting => _bloc.state.submitting;
  bool get _fromCache => _bloc.state.fromCache;
  String? get _error => _bloc.state.error;

  @override
  void initState() {
    super.initState();
    _bloc = ProgressReportBloc(
      getReportsUseCase: GetProgressReportsUseCase(_progressRepo),
      submitProgressUseCase: SubmitProgressUseCase(_progressRepo),
      projectsRepository: _projectsRepo,
    );
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startSpotlightTour(force: false));
    });
  }

  final _tourHeaderKey = GlobalKey();
  final _tourHistoryKey = GlobalKey();
  final _tourProjectKey = GlobalKey();
  final _tourNotesKey = GlobalKey();
  final _tourSubmitKey = GlobalKey();
  final _tourListKey = GlobalKey();

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final hasReports = _reports.isNotEmpty;

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'progress_report_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.trending_up_rounded,
          title: 'Laporan Progres Lapangan',
          description:
              'Catat perkembangan pekerjaan harian di lapangan lengkap dengan catatan dan foto bukti.',
          borderRadius: 14,
        ),
        SpotlightStep(
          targetKey: _tourHistoryKey,
          icon: Icons.history_rounded,
          title: 'Buka Riwayat Laporan',
          description:
              'Ketuk tombol Riwayat di pojok kanan atas untuk melihat seluruh laporan progres sebelumnya.',
          borderRadius: 12,
        ),
        SpotlightStep(
          targetKey: _tourProjectKey,
          icon: Icons.apartment_rounded,
          title: 'Pilih Proyek',
          description:
              'Ketuk di sini untuk memilih proyek yang akan dilaporkan progres pengerjaannya.',
          borderRadius: 12,
        ),
        SpotlightStep(
          targetKey: _tourNotesKey,
          icon: Icons.edit_note_rounded,
          title: 'Tulis Catatan Pekerjaan',
          description:
              'Jelaskan secara singkat pekerjaan apa saja yang sudah diselesaikan di lapangan hari ini.',
          borderRadius: 12,
        ),
        SpotlightStep(
          targetKey: _tourSubmitKey,
          icon: Icons.cloud_upload_outlined,
          title: 'Kirim Laporan Progres',
          description:
              'Setelah data dan foto siap, ketuk tombol ini untuk mengirim laporan progres proyek.',
          borderRadius: 12,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.list_alt_rounded,
          title: hasReports
              ? 'Daftar Laporan Terbaru'
              : 'Belum Ada Laporan Terbaru',
          description: hasReports
              ? 'Pantau laporan progres terbaru yang sudah masuk pada daftar di bawah formulir.'
              : 'Belum ada laporan progres yang masuk. Setelah Anda mengirim laporan, hasilnya akan tampil di sini.',
          borderRadius: 14,
        ),
      ],
    );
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
    unawaited(_bloc.close());
    super.dispose();
  }

  double _suggestedTargetProgress(ProjectModel project) {
    final budget = project.budget ?? 0;
    final spent = project.spent ?? 0;
    final financePct = budget > 0
        ? ((spent / budget) * 100).round().clamp(0, 100)
        : 0;
    final minNext = (project.progress + 1).clamp(0, 100);
    return (financePct > project.progress ? financePct : minNext)
        .toDouble()
        .clamp(0, 100);
  }

  Future<void> _load() async {
    final result = await _bloc.load();
    if (!mounted || result.error != null) return;
    final projects = result.projects;
    setState(() {
      if (projects.isEmpty) {
        _selectedProject = null;
        _targetProgress = 0;
      } else if (_selectedProject == null) {
        _selectedProject = projects.first;
        _targetProgress = _suggestedTargetProgress(_selectedProject!);
      } else {
        final updated = projects.where((p) => p.id == _selectedProject!.id);
        if (updated.isNotEmpty) {
          _selectedProject = updated.first;
          if (_targetProgress <= _selectedProject!.progress) {
            _targetProgress = _suggestedTargetProgress(_selectedProject!);
          }
        } else {
          _selectedProject = projects.first;
          _targetProgress = _suggestedTargetProgress(_selectedProject!);
        }
      }
    });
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

  Future<void> _openProjectPickerSheet() async {
    if (_projects.isEmpty) return;
    final picked = await showModalBottomSheet<ProjectModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ProgressProjectPickerSheet(
        projects: _projects,
        selectedId: _selectedProject?.id,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedProject = picked;
        _targetProgress = _suggestedTargetProgress(picked);
      });
    }
  }

  Future<void> _showLocalPhotoPreview(XFile file, int index) async {
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0xCC0F172A),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      file.name.isNotEmpty
                          ? file.name
                          : 'Foto ${index + 1}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.62,
              ),
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).ceil()} KB';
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
                content: Text(
                  'Sebagian foto dilewati karena batas maksimal 5 file.',
                ),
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
    final outcome = await _bloc.submit(
      projectId: project.id,
      projectName: project.name,
      newProgress: intVal,
      notes: _notesCtrl.text,
      photoFiles: photoFiles,
    );
    if (!mounted) return;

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
    final canCreate = AccessControl.canPermission(
      AppPermissions.progressCreate,
    );

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<ProgressReportBloc, ProgressReportState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              key: _tourHeaderKey,
              child: ProgressModernHeader(
                eyebrow: '',
                title: 'Laporan Progres',
                backButtonKey: const Key('progress_back_button'),
                onBack: () => Navigator.maybePop(context),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _startSpotlightTour(force: true),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: const Icon(
                          Icons.help_outline_rounded,
                          size: 17,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      key: _tourHistoryKey,
                      child: TextButton.icon(
                        key: const Key('progress_history_button'),
                        onPressed: () => Navigator.pushNamed(
                          context,
                          ProgressHistoryPage.routeName,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.history_rounded, size: 17),
                        label: const Text(
                          'Riwayat',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF1D4ED8),
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    0,
                    12,
                    0,
                    MediaQuery.paddingOf(context).bottom + 28,
                  ),
                  children: [
                    if (canCreate)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _buildFormCard(),
                      ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _buildPendingOutboxSection(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Riwayat Laporan Progres',
                            style: TextStyle(
                              fontSize: 15,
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
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFE2E8F0),
                    ),
                    Container(
                      key: _tourListKey,
                      child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _loading && _reports.isEmpty
                          ? const Padding(
                              key: ValueKey('prog_skeleton'),
                              padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                              child: AppShimmerSkeleton(itemCount: 3),
                            )
                          : (_error != null && _reports.isEmpty)
                          ? Padding(
                              key: const ValueKey('prog_error'),
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                14,
                                20,
                                0,
                              ),
                              child: AppErrorCard(
                                message: _error!,
                                onRetry: _load,
                              ),
                            )
                          : _reports.isEmpty
                          ? const Padding(
                              key: ValueKey('prog_empty'),
                              padding: EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 40,
                              ),
                              child: Center(
                                child: Text(
                                  'Belum ada riwayat progres tercatat.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                            )
                          : Column(
                              key: ValueKey('prog_list_${_reports.length}'),
                              children: [
                                for (var i = 0; i < _reports.length; i++)
                                  ProgressReportCardTile(
                                    report: _reports[i],
                                    index: i,
                                  ),
                              ],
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
    );
        },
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D4ED8).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.trending_up_rounded,
                    size: 19,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Catat Progres Baru',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      if ((_selectedProject?.budget ?? 0) > 0)
                        Text(
                          'Otomatis dari realisasi biaya: ${(((_selectedProject!.spent ?? 0) / _selectedProject!.budget!) * 100).round().clamp(0, 100)}% (dapat disesuaikan)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                    ],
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Belum ada proyek aktif yang dapat dilaporkan.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              )
            else
              Material(
                key: _tourProjectKey,
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const Key('progress_project_selector'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openProjectPickerSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pilih Proyek Aktif',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _selectedProject != null
                                    ? '${_selectedProject!.code} — ${_selectedProject!.name} (${_selectedProject!.progress.toInt()}%)'
                                    : 'Pilih Proyek',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${currentPct.toInt()}% → $targetInt%',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (delta > 0)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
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
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF1D4ED8),
                      inactiveTrackColor: const Color(0xFFE2E8F0),
                      thumbColor: const Color(0xFF1D4ED8),
                      overlayColor: const Color(0x221D4ED8),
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
                  if (currentPct < 100)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final step in const [5, 10])
                          ActionChip(
                            label: Text('+$step%'),
                            labelStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D4ED8),
                            ),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFBFDBFE)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              setState(() {
                                _targetProgress = (_targetProgress + step)
                                    .clamp(currentPct, 100);
                              });
                            },
                          ),
                        ActionChip(
                          label: const Text('Selesai (100%)'),
                          labelStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D4ED8),
                          ),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _targetProgress = 100),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              key: _tourNotesKey,
              child: TextField(
                key: const Key('progress_notes_field'),
                controller: _notesCtrl,
              maxLines: 3,
              maxLength: 1000,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Jelaskan pekerjaan yang diselesaikan di lapangan...',
                hintStyle: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.subtle,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF1D4ED8),
                    width: 1.5,
                  ),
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
                    icon: const Icon(Icons.camera_alt_outlined, size: 17),
                    label: const Text(
                      'Kamera',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4ED8),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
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
                    icon: const Icon(Icons.photo_library_outlined, size: 17),
                    label: Text(
                      'Galeri (${_pickedPhotos.length}/5)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4ED8),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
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
              'Opsional • maks. 5 foto, maksimal 20 MB per file (JPG, JPEG, PNG, WEBP, HEIC, GIF, BMP).',
              style: TextStyle(fontSize: 11, color: AppColors.muted),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _pickedPhotos.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overview Foto (${_pickedPhotos.length}/5)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (var i = 0; i < _pickedPhotos.length; i++) ...[
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _showLocalPhotoPreview(
                                      _pickedPhotos[i],
                                      i,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: FutureBuilder<Uint8List>(
                                        future: _pickedPhotos[i].readAsBytes(),
                                        builder: (context, snap) {
                                          if (!snap.hasData) {
                                            return Container(
                                              width: 52,
                                              height: 52,
                                              color: const Color(0xFFF1F5F9),
                                            );
                                          }
                                          return Image.memory(
                                            snap.data!,
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => _showLocalPhotoPreview(
                                        _pickedPhotos[i],
                                        i,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _pickedPhotos[i].name.isNotEmpty
                                                ? _pickedPhotos[i].name
                                                : 'Foto ${i + 1}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          FutureBuilder<int>(
                                            future: _pickedPhotos[i].length(),
                                            builder: (_, sizeSnap) => Text(
                                              sizeSnap.hasData
                                                  ? '${_formatFileSize(sizeSnap.data!)} · Ketuk untuk zoom'
                                                  : 'Ketuk untuk zoom',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus foto',
                                    onPressed: () => setState(
                                      () => _pickedPhotos.removeAt(i),
                                    ),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                              if (i < _pickedPhotos.length - 1)
                                const Divider(
                                  height: 12,
                                  thickness: 1,
                                  color: Color(0xFFE2E8F0),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            ProgressTapScale(
              child: SizedBox(
                key: _tourSubmitKey,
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
                    backgroundColor: const Color(0xFF1D4ED8),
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

class _ProgressProjectPickerSheet extends StatefulWidget {
  final List<ProjectModel> projects;
  final int? selectedId;

  const _ProgressProjectPickerSheet({
    required this.projects,
    required this.selectedId,
  });

  @override
  State<_ProgressProjectPickerSheet> createState() =>
      _ProgressProjectPickerSheetState();
}

class _ProgressProjectPickerSheetState
    extends State<_ProgressProjectPickerSheet> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.projects
        : widget.projects
              .where(
                (p) =>
                    p.name.toLowerCase().contains(query) ||
                    p.code.toLowerCase().contains(query),
              )
              .toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pilih Proyek Aktif',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            if (widget.projects.length > 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Cari kode atau nama proyek...',
                    hintStyle: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.subtle,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.only(top: 4, bottom: 16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Divider(
                  height: 1,
                  indent: 20,
                  endIndent: 20,
                  color: Color(0xFFE2E8F0),
                ),
                itemBuilder: (ctx, i) {
                  final p = filtered[i];
                  final selected = p.id == widget.selectedId;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 2,
                    ),
                    title: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: selected
                            ? const Color(0xFF1D4ED8)
                            : AppColors.ink,
                      ),
                    ),
                    subtitle: Text(
                      '${p.code} · Progres saat ini ${p.progress.toInt()}%',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                    trailing: selected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: Color(0xFF1D4ED8),
                          )
                        : null,
                    onTap: () => Navigator.pop(ctx, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

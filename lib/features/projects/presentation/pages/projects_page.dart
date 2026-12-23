import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../clients/data/models/client_model.dart';
import '../../../clients/data/repositories/clients_repository.dart';
import '../../data/repositories/projects_repository.dart';
import '../../domain/entities/project_entity.dart';
import '../../domain/entities/project_submission.dart';
import '../../domain/use_cases/create_project_use_case.dart';
import '../../domain/use_cases/delete_project_use_case.dart';
import '../../domain/use_cases/get_next_project_code_use_case.dart';
import '../../domain/use_cases/get_projects_use_case.dart';
import '../../domain/use_cases/update_project_use_case.dart';
import 'project_detail_page.dart';
import '../blocs/projects_bloc.dart';
import '../blocs/projects_state.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});

  static const String routeName = '/projects';

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  final _repo = ProjectsRepository();
  final _clientsRepo = ClientsRepository();
  final _searchCtrl = TextEditingController();
  late final _createProject = CreateProjectUseCase(_repo);
  late final _deleteProject = DeleteProjectUseCase(_repo);
  late final _getNextProjectCode = GetNextProjectCodeUseCase(_repo);
  late final _updateProject = UpdateProjectUseCase(_repo);
  late final ProjectsBloc _bloc;
  String _selectedStatus = '';
  Timer? _searchDebounce;

  bool _tourChecked = false;
  final _tourHeaderKey = GlobalKey();
  final _tourCreateKey = GlobalKey();
  final _tourSearchKey = GlobalKey();
  final _tourStatusTabsKey = GlobalKey();
  final _tourListKey = GlobalKey();

  static const _statusFilters = [
    ('', 'Semua'),
    ('aktif', 'Aktif'),
    ('perencanaan', 'Perencanaan'),
    ('tertunda', 'Tertunda'),
    ('selesai', 'Selesai'),
  ];

  @override
  void initState() {
    super.initState();
    _bloc = ProjectsBloc(GetProjectsUseCase(_repo));
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tourChecked) {
        _tourChecked = true;
        unawaited(_startSpotlightTour(force: false));
      }
    });
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final canCreate = AccessControl.canPermission(
      AppPermissions.projectsCreate,
    );
    final hasProjects = _bloc.state.projects.isNotEmpty;

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'projects_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.apartment_rounded,
          title: 'Daftar Proyek',
          description:
              'Pantau seluruh proyek perusahaan di sini, mulai dari perencanaan hingga selesai.',
          borderRadius: 14,
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourCreateKey,
            icon: Icons.add_box_outlined,
            title: 'Tambah Proyek Baru',
            description:
                'Ketuk tombol + Tambah untuk mendaftarkan proyek baru lengkap dengan klien, lokasi, dan anggaran.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourSearchKey,
          icon: Icons.search_rounded,
          title: 'Cari Proyek Cepat',
          description:
              'Ketik nama proyek, kode, atau lokasi untuk langsung menemukan proyek yang Anda cari.',
          borderRadius: 24,
        ),
        SpotlightStep(
          targetKey: _tourStatusTabsKey,
          icon: Icons.filter_alt_outlined,
          title: 'Pindah Kategori Status',
          description:
              'Ketuk pilihan Semua, Aktif, Perencanaan, Tertunda, atau Selesai untuk menyaring daftar proyek.',
          borderRadius: 20,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.insights_rounded,
          title: hasProjects
              ? 'Lihat Detail & Progres Proyek'
              : 'Daftar Proyek Masih Kosong',
          description: hasProjects
              ? 'Ketuk kartu proyek untuk membuka rincian anggaran, lokasi, progres lapangan, dan dokumen.'
              : 'Belum ada proyek pada kategori ini. Nanti seluruh kartu proyek akan tampil rapi di area ini.',
          borderRadius: 16,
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
    _searchDebounce?.cancel();
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _load();
    });
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    setState(() => _selectedStatus = '');
    _load();
  }

  Future<void> _load() => _bloc.load(
    search: _searchCtrl.text,
    status: _selectedStatus,
  );

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'selesai':
        return AppColors.success;
      case 'tertunda':
        return AppColors.danger;
      case 'perencanaan':
        return AppColors.warning;
      default:
        return AppColors.primary;
    }
  }

  Future<void> _quickSwitchProjectStatus(
    ProjectEntity project,
    String nextStatus,
  ) async {
    if (nextStatus == project.status.toLowerCase()) return;
    const labels = {
      'perencanaan': 'Perencanaan',
      'aktif': 'Aktif',
      'tertunda': 'Tertunda',
      'selesai': 'Selesai',
    };
    try {
      final saved = await _repo.updateProjectStatus(project.id, nextStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status "${project.name}" diubah menjadi ${labels[saved] ?? saved}.',
          ),
        ),
      );
      unawaited(_load());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengubah status proyek. Coba lagi nanti.'),
        ),
      );
    }
  }

  static final AnimationStyle _sheetAnimStyle = AnimationStyle(
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  Future<void> _openDetailSheet(ProjectEntity project) async {
    final canViewDetail =
        AccessControl.canPermission(AppPermissions.projectsDetail);
    if (!canViewDetail) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Anda belum memiliki izin untuk melihat halaman detail proyek.',
          ),
        ),
      );
      return;
    }
    final canViewFinance =
        AccessControl.canPermission(AppPermissions.financeView);
    final canEdit = AccessControl.canPermission(AppPermissions.projectsEdit);
    final canDelete =
        AccessControl.canPermission(AppPermissions.projectsDelete);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x700F172A),
      sheetAnimationStyle: _sheetAnimStyle,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.9,
          minChildSize: 0.48,
          builder: (ctx, scrollCtrl) {
            final statusColor = _statusColor(project.status);
            return _GlassModalShell(
              header: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.apartment_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  project.code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                project.statusLabel.isNotEmpty
                                    ? project.statusLabel
                                    : project.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          project.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${project.location} · Manajer: ${project.manager}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _GlassIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Tutup',
                    onTap: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              footer: Row(
                children: [
                  if (canDelete) ...[
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        unawaited(_delete(project));
                      },
                      icon: const Icon(Icons.archive_outlined, size: 17),
                      label: const Text('Arsipkan'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: Color(0xFFFECDD3)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (canEdit) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('project_detail_edit_button'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          unawaited(_openFormSheet(project));
                        },
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1D4ED8),
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('project_open_full_detail_button'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ProjectDetailPage(
                              project: project,
                              repository: _repo,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('Detail Proyek'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D4ED8),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              body: FutureBuilder<Map<String, dynamic>>(
                future: _repo.fetchProjectDetail(project.id),
                builder: (ctx, snap) {
                  final data = snap.data;
                  final materials = (data?['materials'] as List? ?? const [])
                      .whereType<Map>()
                      .toList();
                  final equipment = (data?['equipment'] as List? ?? const [])
                      .whereType<Map>()
                      .toList();

                  return ListView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                    children: [
                      _GlassSectionCard(
                        icon: Icons.info_outline_rounded,
                        title: 'Ringkasan Proyek',
                        child: Column(
                          children: [
                            _detailRow('Klien', project.clientName),
                            _detailRow(
                              'Progres Fisik',
                              '${project.progress.toInt()}%',
                            ),
                            _detailRow(
                              'Periode',
                              '${AppFormatters.dateShort(project.startDate)} s/d ${AppFormatters.dateShort(project.endDate)}',
                            ),
                          ],
                        ),
                      ),
                      if (project.hasFinanceData && canViewFinance) ...[
                        const SizedBox(height: 12),
                        _GlassSectionCard(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Keuangan & Anggaran',
                          child: Column(
                            children: [
                              _detailRow(
                                'Nilai Kontrak',
                                AppFormatters.rupiah(project.contractValue),
                              ),
                              _detailRow(
                                'RAB',
                                AppFormatters.rupiah(project.budget),
                              ),
                              _detailRow(
                                'Realisasi Biaya',
                                AppFormatters.rupiah(project.spent),
                              ),
                              _detailRow(
                                'Sisa Anggaran',
                                AppFormatters.rupiah(project.remainingBudget),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (snap.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.all(18),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        if (materials.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _GlassSectionCard(
                            icon: Icons.inventory_2_outlined,
                            title: 'Material Proyek Terpakai',
                            child: Column(
                              children: materials.take(8).map((m) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${m['material_name'] ?? m['name'] ?? '-'}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Text(
                                        '${m['stock'] ?? m['quantity'] ?? 0} ${m['unit'] ?? m['material_unit'] ?? ''}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                        if (equipment.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _GlassSectionCard(
                            icon: Icons.precision_manufacturing_outlined,
                            title: 'Alat Berat Terpasang',
                            child: Column(
                              children: equipment.map((eq) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${eq['name'] ?? '-'} (${eq['code'] ?? ''})',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Text(
                                        '${eq['status'] ?? '-'}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
          const Text(
            ':',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.start,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFormSheet([ProjectEntity? existing]) async {
    final saved = await showModalBottomSheet<ProjectEntity?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x700F172A),
      sheetAnimationStyle: _sheetAnimStyle,
      builder: (_) => _ProjectFormSheet(
        createProject: _createProject,
        clientsRepo: _clientsRepo,
        existing: existing,
        getNextProjectCode: _getNextProjectCode,
        updateProject: _updateProject,
      ),
    );

    if (saved != null && mounted) {
      unawaited(_load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved.isPendingSync
                ? 'Proyek ditampilkan dan masuk antrean sinkronisasi.'
                : 'Proyek berhasil disimpan.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: saved.isPendingSync
              ? AppColors.warning
              : AppColors.success,
        ),
      );
    }
  }

  Future<void> _delete(ProjectEntity project) async {
    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'ArsipkanProyek',
      barrierColor: const Color(0x7A091020),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogCtx, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Material(
                color: Colors.transparent,
                child: _ModernArchiveProjectDialog(project: project),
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
    if (ok != true || !mounted) return;
    try {
      final msg = await _deleteProject(project.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate =
        AccessControl.canPermission(AppPermissions.projectsCreate);
    final hasActiveFilter =
        _searchCtrl.text.trim().isNotEmpty || _selectedStatus.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<ProjectsBloc, ProjectsState>(
          bloc: _bloc,
          builder: (context, state) => Column(
            children: [
              Container(
                key: _tourHeaderKey,
                child: _ProjectsModernHeader(
                  canCreate: canCreate,
                  createButtonKey: _tourCreateKey,
                  onBack: () => Navigator.maybePop(context),
                  onCreate: () => _openFormSheet(),
                  onHelp: () => _startSpotlightTour(force: true),
                ),
              ),
              _ProjectsFilterPanel(
                searchTourKey: _tourSearchKey,
                statusTabsTourKey: _tourStatusTabsKey,
                searchCtrl: _searchCtrl,
                selectedStatus: _selectedStatus,
                statusFilters: _statusFilters,
                onSearchChanged: _onSearchChanged,
                onSearchSubmit: _load,
                onClearSearch: () {
                  _searchDebounce?.cancel();
                  _searchCtrl.clear();
                  setState(() {});
                  _load();
                },
                onStatusSelected: (val) {
                  setState(() => _selectedStatus = val);
                  _load();
                },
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
                      4,
                      0,
                      MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    children: [
                      Container(
                        key: _tourListKey,
                        child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: state.loading && state.projects.isEmpty
                            ? const Padding(
                                key: ValueKey('projects_skeleton'),
                                padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                                child: AppShimmerSkeleton(itemCount: 4),
                              )
                            : (state.error != null && state.projects.isEmpty)
                                ? Padding(
                                    key: const ValueKey('projects_error'),
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      12,
                                      20,
                                      0,
                                    ),
                                    child: AppErrorCard(
                                      message: state.error!,
                                      onRetry: _load,
                                    ),
                                  )
                                : state.projects.isEmpty
                                    ? Padding(
                                        key: const ValueKey('projects_empty'),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 64,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Belum ada proyek ditemukan',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                            if (hasActiveFilter) ...[
                                              const SizedBox(height: 8),
                                              TextButton(
                                                onPressed: _resetFilters,
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      const Color(0xFF1D4ED8),
                                                  textStyle: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                child: const Text(
                                                  'Reset Filter',
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      )
                                    : Column(
                                        key: ValueKey(
                                          'projects_list_${_selectedStatus}_${state.projects.length}',
                                        ),
                                        children: [
                                          for (var i = 0;
                                              i < state.projects.length;
                                              i++) ...[
                                            _buildAnimatedProjectCard(
                                              state.projects[i],
                                              index: i,
                                            ),
                                            if (i < state.projects.length - 1)
                                              const Divider(
                                                height: 1,
                                                thickness: 1,
                                                indent: 78,
                                                endIndent: 20,
                                                color: Color(0xFFE2E8F0),
                                              ),
                                          ],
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
      ),
    );
  }

  Widget _buildAnimatedProjectCard(
    ProjectEntity p, {
    required int index,
  }) {
    final color = _statusColor(p.status);
    final statusLabel =
        p.statusLabel.isNotEmpty ? p.statusLabel : p.status.toUpperCase();

    return StaggeredEntrance(
      key: ValueKey('proj_card_${p.id}'),
      index: index,
      child: _TapScaleWrapper(
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _openDetailSheet(p),
            splashColor: const Color(0xFF1D4ED8).withValues(alpha: 0.06),
            highlightColor: const Color(0xFF1D4ED8).withValues(alpha: 0.03),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.apartment_rounded,
                      color: color,
                      size: 22,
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
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (p.isPendingSync) ...[
                              Tooltip(
                                message: p.localCreatedAt == null
                                    ? 'Menunggu sinkronisasi'
                                    : 'Disimpan lokal ${AppFormatters.dateTimeShort(p.localCreatedAt)}',
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningSoft,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.wifi,
                                        size: 14,
                                        color: AppColors.warning,
                                      ),
                                      SizedBox(width: 1),
                                      Icon(
                                        Icons.priority_high_rounded,
                                        size: 13,
                                        color: AppColors.warning,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            if (AccessControl.canPermission(
                              AppPermissions.projectsEdit,
                            ))
                              PopupMenuButton<String>(
                                tooltip: 'Ubah status proyek',
                                padding: EdgeInsets.zero,
                                onSelected: (next) =>
                                    _quickSwitchProjectStatus(p, next),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'perencanaan',
                                    child: Text('Perencanaan'),
                                  ),
                                  PopupMenuItem(
                                    value: 'aktif',
                                    child: Text('Aktif'),
                                  ),
                                  PopupMenuItem(
                                    value: 'tertunda',
                                    child: Text('Tertunda'),
                                  ),
                                  PopupMenuItem(
                                    value: 'selesai',
                                    child: Text('Selesai'),
                                  ),
                                ],
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: color,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 14,
                                        color: color,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${p.code} · ${p.clientName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                        if (p.isPendingSync && p.localCreatedAt != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Disimpan lokal ${AppFormatters.dateTimeShort(p.localCreatedAt)}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(
                                    begin: 0.0,
                                    end: (p.progress / 100).clamp(0.0, 1.0),
                                  ),
                                  duration: const Duration(milliseconds: 360),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, progressVal, _) =>
                                      LinearProgressIndicator(
                                    value: progressVal,
                                    minHeight: 6,
                                    backgroundColor: const Color(0xFFE2E8F0),
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(color),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${p.progress.toInt()}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: color,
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
          ),
        ),
      ),
    );
  }
}

class _ProjectFormSheet extends StatefulWidget {
  final CreateProjectUseCase createProject;
  final ClientsRepository clientsRepo;
  final ProjectEntity? existing;
  final GetNextProjectCodeUseCase getNextProjectCode;
  final UpdateProjectUseCase updateProject;

  const _ProjectFormSheet({
    required this.createProject,
    required this.clientsRepo,
    this.existing,
    required this.getNextProjectCode,
    required this.updateProject,
  });

  @override
  State<_ProjectFormSheet> createState() => _ProjectFormSheetState();
}

class _ProjectFormSheetState extends State<_ProjectFormSheet> {
  static const _statusCatalog = [
    (
      value: 'aktif',
      label: 'Aktif',
      description:
          'Proyek berjalan normal; laporan progres, material, alat & keuangan aktif.',
      color: Color(0xFF1D4ED8),
    ),
    (
      value: 'perencanaan',
      label: 'Perencanaan',
      description:
          'Tahap persiapan & RAB awal; progres lapangan & sewa alat belum aktif.',
      color: AppColors.warning,
    ),
    (
      value: 'tertunda',
      label: 'Tertunda',
      description:
          'Dijeda sementara; input progres & permintaan material dikunci, alat disarankan ditarik.',
      color: AppColors.danger,
    ),
    (
      value: 'selesai',
      label: 'Selesai',
      description:
          'Progres terverifikasi 100%, serah terima selesai & menutup permintaan material/sewa alat.',
      color: AppColors.success,
    ),
  ];

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _mgrCtrl;
  late final TextEditingController _newClientNameCtrl;
  late final TextEditingController _newClientPhoneCtrl;
  late final TextEditingController _contractCtrl;
  late final TextEditingController _budgetCtrl;
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;

  late String _status;
  int? _clientId;
  List<ClientModel> _clients = const [];
  bool _loadingClients = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final now = DateTime.now();
    _codeCtrl = TextEditingController(text: existing?.code ?? '');
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _locCtrl = TextEditingController(text: existing?.location ?? '');
    _mgrCtrl = TextEditingController(text: existing?.manager ?? '');
    _newClientNameCtrl = TextEditingController();
    _newClientPhoneCtrl = TextEditingController();
    _contractCtrl = TextEditingController(
      text: AppFormatters.formatThousandDots(existing?.contractValue ?? 0),
    );
    _budgetCtrl = TextEditingController(
      text: AppFormatters.formatThousandDots(existing?.budget ?? 0),
    );
    _startCtrl = TextEditingController(
      text: AppFormatters.isoToIndoDate(existing?.startDate, fallback: now),
    );
    _endCtrl = TextEditingController(
      text: AppFormatters.isoToIndoDate(
        existing?.endDate,
        fallback: now.add(const Duration(days: 180)),
      ),
    );
    _status = safeDropdownValue<String>(
      existing?.status,
      _statusCatalog.map((e) => e.value),
      fallback: 'aktif',
    )!;
    _clientId = existing?.clientId;
    unawaited(_initAsyncData());
  }

  Future<void> _initAsyncData() async {
    if (widget.existing == null) {
      try {
        final code = await widget.getNextProjectCode();
        if (mounted && code.isNotEmpty && _codeCtrl.text.isEmpty) {
          _codeCtrl.text = code;
        }
      } catch (_) {}
    }
    try {
      final clientRes = await widget.clientsRepo.fetchClients();
      if (!mounted) return;
      final list = List<ClientModel>.from(clientRes.clients);
      final existingClientId = widget.existing?.clientId;
      if (existingClientId != null &&
          !list.any((c) => c.id == existingClientId)) {
        list.insert(
          0,
          ClientModel(
            id: existingClientId,
            name: widget.existing?.clientName.isNotEmpty == true
                ? widget.existing!.clientName
                : 'Klien #$existingClientId',
            email: '',
            phone: '',
            address: '',
            category: 'Klien',
          ),
        );
      }
      setState(() {
        _clients = list;
        if (widget.existing == null && _clientId == null && list.isNotEmpty) {
          _clientId = list.first.id;
        }
        _loadingClients = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingClients = false);
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _locCtrl.dispose();
    _mgrCtrl.dispose();
    _newClientNameCtrl.dispose();
    _newClientPhoneCtrl.dispose();
    _contractCtrl.dispose();
    _budgetCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl, {bool isEnd = false}) async {
    final startDt = AppFormatters.parseIndoDate(_startCtrl.text);
    final currentDt = AppFormatters.parseIndoDate(ctrl.text);
    final firstDate = isEnd && startDt != null
        ? startDt
        : DateTime(DateTime.now().year - 10, 1, 1);
    final initial = currentDt != null && !currentDt.isBefore(firstDate)
        ? currentDt
        : (firstDate.isAfter(DateTime.now()) ? firstDate : DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: DateTime(DateTime.now().year + 15, 12, 31),
      helpText: isEnd ? 'Pilih Tanggal Selesai' : 'Pilih Tanggal Mulai',
    );
    if (picked == null || !mounted) return;
    setState(() {
      ctrl.text = AppFormatters.formatIndoDate(picked);
    });
  }

  void _applyDurationShortcut(int months) {
    final base = AppFormatters.parseIndoDate(_startCtrl.text) ?? DateTime.now();
    if (AppFormatters.parseIndoDate(_startCtrl.text) == null) {
      _startCtrl.text = AppFormatters.formatIndoDate(base);
    }
    final nextMonth = base.month + months;
    final targetYear = base.year + ((nextMonth - 1) ~/ 12);
    final targetMonth = ((nextMonth - 1) % 12) + 1;
    final maxDay = DateTime(targetYear, targetMonth + 1, 0).day;
    final target = DateTime(
      targetYear,
      targetMonth,
      base.day > maxDay ? maxDay : base.day,
    );
    setState(() {
      _endCtrl.text = AppFormatters.formatIndoDate(target);
    });
  }

  Future<bool> _confirmCompletionIfNeeded() async {
    final existing = widget.existing;
    if (_status != 'selesai' || existing?.status == 'selesai') {
      return true;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Selesaikan Proyek?',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: const Text(
          'Mengubah status menjadi Selesai akan menandai progres 100% rampung dan menutup permintaan material serta sewa alat berat yang masih aktif.',
          style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            key: const Key('project_confirm_complete_button'),
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1D4ED8),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Ya, Selesaikan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final startDt = AppFormatters.parseIndoDate(_startCtrl.text);
    final endDt = AppFormatters.parseIndoDate(_endCtrl.text);
    if (startDt == null || endDt == null) return;

    final confirmedCompletion = await _confirmCompletionIfNeeded();
    if (!confirmedCompletion || !mounted) return;

    setState(() => _saving = true);
    final existing = widget.existing;
    final newClientName =
        _newClientNameCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final newClientPhone = _newClientPhoneCtrl.text.trim();
    final submission = ProjectSubmission(
      projectCode: existing == null ? _codeCtrl.text.trim() : null,
      name: _nameCtrl.text.trim(),
      location: _locCtrl.text.trim(),
      manager: _mgrCtrl.text.trim(),
      clientId: _clientId,
      newClientName: newClientName,
      newClientPhone: newClientPhone,
      contractValue: AppFormatters.digitsOnlyInt(_contractCtrl.text),
      budget: AppFormatters.digitsOnlyInt(_budgetCtrl.text),
      startDate: AppFormatters.formatIsoDate(startDt),
      endDate: AppFormatters.formatIsoDate(endDt),
      status: _status,
    );
    try {
      final savedProject = existing == null
          ? await widget.createProject(submission)
          : await widget.updateProject(existing.id, submission);
      if (!mounted) return;
      Navigator.pop(context, savedProject);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  InputDecoration _glassDeco(
    String label, {
    IconData? icon,
    String? hintText,
    String? prefixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      prefixText: prefixText,
      prefixStyle: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 18, color: AppColors.primary),
      suffixIcon: suffixIcon,
      labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.muted),
      hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.subtle),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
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
        borderSide: const BorderSide(color: Color(0xFF1D4ED8), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    );
  }

  Widget _buildFinancialPreview() {
    final contractVal = AppFormatters.digitsOnlyInt(_contractCtrl.text);
    final budgetVal = AppFormatters.digitsOnlyInt(_budgetCtrl.text);
    final spentVal = widget.existing?.spent?.round();
    final hasAnyInsight =
        contractVal > 0 || budgetVal > 0 || (spentVal != null && spentVal > 0);
    if (!hasAnyInsight) return const SizedBox.shrink();

    final double? ratio = contractVal > 0 ? (budgetVal / contractVal) : null;
    final budgetExceedsContract = contractVal > 0 && budgetVal > contractVal;
    final overSpent = spentVal != null && budgetVal < spentVal;
    final isWarning = budgetExceedsContract || overSpent;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isWarning
              ? AppColors.warningSoft
              : const Color(0xFF1D4ED8).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isWarning
                ? const Color(0xFFFDE68A)
                : const Color(0xFFBFDBFE),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (contractVal > 0 || budgetVal > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Kontrak: ≈ ${AppFormatters.rupiahCompact(contractVal)} · RAB: ≈ ${AppFormatters.rupiahCompact(budgetVal)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
            if (ratio != null)
              Row(
                children: [
                  Icon(
                    Icons.pie_chart_outline_rounded,
                    size: 14,
                    color: isWarning
                        ? AppColors.warning
                        : const Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      budgetExceedsContract
                          ? 'Perhatian: Anggaran RAB (${(ratio * 100).toStringAsFixed(0)}%) melebihi Nilai Kontrak.'
                          : 'Alokasi RAB terhadap Nilai Kontrak: ${(ratio * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: budgetExceedsContract
                            ? AppColors.warning
                            : AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            if (spentVal != null && spentVal > 0) ...[
              const SizedBox(height: 4),
              Text(
                overSpent
                    ? 'Perhatian: Realisasi tercatat ${AppFormatters.rupiah(spentVal)} melebihi RAB baru (${AppFormatters.rupiah(budgetVal)}).'
                    : 'Realisasi tercatat: ${AppFormatters.rupiah(spentVal)} · Proyeksi sisa RAB: ${AppFormatters.rupiah(budgetVal - spentVal)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: overSpent ? FontWeight.w700 : FontWeight.w500,
                  color: overSpent ? AppColors.warning : AppColors.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDurationPreview() {
    final start = AppFormatters.parseIndoDate(_startCtrl.text);
    final end = AppFormatters.parseIndoDate(_endCtrl.text);
    final days = (start != null && end != null && !end.isBefore(start))
        ? end.difference(start).inDays + 1
        : null;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (days != null)
            Row(
              children: [
                const Icon(
                  Icons.timelapse_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Durasi pelaksanaan: ${AppFormatters.number(days)} hari kalender',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in [(3, '+3 Bln'), (6, '+6 Bln'), (12, '+1 Thn')])
                ActionChip(
                  label: Text(
                    preset.$2,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  backgroundColor: AppColors.surface.withValues(alpha: 0.85),
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  onPressed: () => _applyDurationShortcut(preset.$1),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final selectedClientId = _clientId == null
        ? null
        : (_clients.any((c) => c.id == _clientId)
            ? _clientId
            : (_clients.isNotEmpty ? _clients.first.id : null));
    final showNewClientInputs = selectedClientId == null;
    final clientRequired = existing == null && selectedClientId == null;
    final selectedStatusMeta = _statusCatalog.firstWhere(
      (s) => s.value == _status,
      orElse: () => _statusCatalog.first,
    );

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: _GlassModalShell(
          header: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  existing == null
                      ? Icons.add_business_rounded
                      : Icons.edit_note_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'Tambah Proyek Baru' : 'Edit Proyek',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (existing != null)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(
                              existing.code,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: selectedStatusMeta.color
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: selectedStatusMeta.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  selectedStatusMeta.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: selectedStatusMeta.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.82),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              'Progres ${existing.progress.toInt()}%',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Lengkapi detail identitas, RAB & jadwal pelaksanaan',
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _GlassIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Tutup',
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          body: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GlassSectionCard(
                    icon: Icons.apartment_rounded,
                    title: 'Identitas & Penanggung Jawab',
                    child: Column(
                      children: [
                        if (existing == null) ...[
                          TextFormField(
                            controller: _codeCtrl,
                            decoration: _glassDeco(
                              'Kode Proyek',
                              icon: Icons.qr_code_2_rounded,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: _glassDeco(
                            'Nama Proyek',
                            icon: Icons.business_center_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _locCtrl,
                          decoration: _glassDeco(
                            'Lokasi Proyek',
                            icon: Icons.location_on_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _mgrCtrl,
                          decoration: _glassDeco(
                            'Manajer / Penanggung Jawab',
                            icon: Icons.badge_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Wajib diisi'
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _GlassSectionCard(
                    icon: Icons.tune_rounded,
                    title: 'Klien & Status Pelaksanaan',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_loadingClients)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFFD5E1F2)),
                            ),
                            child: const Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Memuat daftar klien...',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          _ModernSelectField<int?>(
                            key: const Key('project_client_dropdown'),
                            label: 'Klien Proyek',
                            sheetTitle: 'Pilih Klien Proyek',
                            sheetSubtitle:
                                'Pilih klien terdaftar atau tambahkan klien baru',
                            enableSearch: _clients.length > 4,
                            value: selectedClientId,
                            options: [
                              const _SelectOption<int?>(
                                value: null,
                                label: 'Klien Baru (Ketik Manual)',
                                subtitle: 'Buat data klien singkat saat simpan',
                                icon: Icons.person_add_alt_1_rounded,
                                accentColor: AppColors.primary,
                              ),
                              ..._clients.map(
                                (c) => _SelectOption<int?>(
                                  value: c.id,
                                  label: c.name,
                                  subtitle: c.category.isNotEmpty
                                      ? c.category
                                      : 'Klien Terdaftar',
                                  icon: Icons.person_outline_rounded,
                                  accentColor: AppColors.primary,
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() => _clientId = v),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: showNewClientInputs
                                  ? Padding(
                                      key: const ValueKey('new_client_inputs'),
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Column(
                                        children: [
                                          TextFormField(
                                            key: const Key(
                                              'project_new_client_name_input',
                                            ),
                                            controller: _newClientNameCtrl,
                                            inputFormatters: [
                                              FilteringTextInputFormatter.allow(
                                                RegExp(r'[A-Za-z\s]'),
                                              ),
                                            ],
                                            textCapitalization:
                                                TextCapitalization.words,
                                            decoration: _glassDeco(
                                              clientRequired
                                                  ? 'Nama Klien Baru (hanya huruf) *'
                                                  : 'Nama Klien Baru (opsional, hanya huruf)',
                                              icon: Icons.person_outline_rounded,
                                            ),
                                            validator: (v) {
                                              final val = (v ?? '').trim();
                                              if (clientRequired && val.isEmpty) {
                                                return 'Pilih klien atau isi nama klien baru';
                                              }
                                              if (val.isNotEmpty &&
                                                  !RegExp(r'^[A-Za-z\s]+$')
                                                      .hasMatch(val)) {
                                                return 'Hanya boleh huruf dan spasi';
                                              }
                                              return null;
                                            },
                                          ),
                                          const SizedBox(height: 10),
                                          TextFormField(
                                            key: const Key(
                                              'project_new_client_phone_input',
                                            ),
                                            controller: _newClientPhoneCtrl,
                                            keyboardType: TextInputType.phone,
                                            inputFormatters: [
                                              FilteringTextInputFormatter
                                                  .digitsOnly,
                                            ],
                                            decoration: _glassDeco(
                                              'Telepon Klien Baru (awalan 62)',
                                              icon: Icons.phone_outlined,
                                              hintText: '628123456789',
                                            ),
                                            validator: (v) {
                                              final val = (v ?? '').trim();
                                              if (val.isNotEmpty &&
                                                  !RegExp(r'^62[0-9]{7,18}$')
                                                      .hasMatch(val)) {
                                                return 'Harus angka diawali 62 (9-20 digit)';
                                              }
                                              return null;
                                            },
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        _ModernSelectField<String>(
                          key: const Key('project_status_dropdown'),
                          label: 'Status Proyek',
                          sheetTitle: 'Ubah Status Proyek',
                          sheetSubtitle:
                              'Status mempengaruhi akses progres & sewa alat',
                          value: selectedStatusMeta.value,
                          options: _statusCatalog
                              .map(
                                (s) => _SelectOption<String>(
                                  value: s.value,
                                  label: s.label,
                                  subtitle: s.description,
                                  accentColor: s.color,
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _status = v),
                        ),
                        const SizedBox(height: 8),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: Container(
                            key: ValueKey('status_info_${selectedStatusMeta.value}'),
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selectedStatusMeta.color
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selectedStatusMeta.color
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              'Verifikasi ${selectedStatusMeta.label}: ${selectedStatusMeta.description}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: selectedStatusMeta.color,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _GlassSectionCard(
                    icon: Icons.payments_outlined,
                    title: 'Nilai Kontrak & Anggaran (RAB)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final contractField = TextFormField(
                              key: const Key('project_contract_field'),
                              controller: _contractCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [RupiahInputFormatter()],
                              onChanged: (_) => setState(() {}),
                              decoration: _glassDeco(
                                'Nilai Kontrak',
                                prefixText: 'Rp ',
                                hintText: '0',
                              ),
                              validator: (v) =>
                                  AppFormatters.digitsOnlyInt(v ?? '') <= 0
                                      ? 'Nilai kontrak wajib lebih dari Rp 0'
                                      : null,
                            );
                            final budgetField = TextFormField(
                              key: const Key('project_budget_field'),
                              controller: _budgetCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [RupiahInputFormatter()],
                              onChanged: (_) => setState(() {}),
                              decoration: _glassDeco(
                                'RAB / Anggaran',
                                prefixText: 'Rp ',
                                hintText: '0',
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Wajib diisi'
                                      : null,
                            );

                            if (constraints.maxWidth >= 420) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: contractField),
                                  const SizedBox(width: 10),
                                  Expanded(child: budgetField),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                contractField,
                                const SizedBox(height: 10),
                                budgetField,
                              ],
                            );
                          },
                        ),
                        _buildFinancialPreview(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _GlassSectionCard(
                    icon: Icons.date_range_rounded,
                    title: 'Jadwal Pelaksanaan (HH/BB/TTTT)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final startField = TextFormField(
                              key: const Key('project_start_date_field'),
                              controller: _startCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [
                                IndonesianDateInputFormatter(),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: _glassDeco(
                                'Mulai (HH/BB/TTTT)',
                                hintText: 'HH/BB/TTTT',
                                suffixIcon: IconButton(
                                  tooltip: 'Pilih dari kalender',
                                  icon: const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 19,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () => _pickDate(_startCtrl),
                                ),
                              ),
                              validator: (v) {
                                final raw = (v ?? '').trim();
                                if (raw.isEmpty) return 'Wajib diisi';
                                if (AppFormatters.parseIndoDate(raw) == null) {
                                  return 'Format HH/BB/TTTT valid';
                                }
                                return null;
                              },
                            );

                            final endField = TextFormField(
                              key: const Key('project_end_date_field'),
                              controller: _endCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [
                                IndonesianDateInputFormatter(),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: _glassDeco(
                                'Selesai (HH/BB/TTTT)',
                                hintText: 'HH/BB/TTTT',
                                suffixIcon: IconButton(
                                  tooltip: 'Pilih dari kalender',
                                  icon: const Icon(
                                    Icons.event_available_rounded,
                                    size: 19,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () =>
                                      _pickDate(_endCtrl, isEnd: true),
                                ),
                              ),
                              validator: (v) {
                                final raw = (v ?? '').trim();
                                if (raw.isEmpty) return 'Wajib diisi';
                                final endDt = AppFormatters.parseIndoDate(raw);
                                if (endDt == null) {
                                  return 'Format HH/BB/TTTT valid';
                                }
                                final startDt = AppFormatters.parseIndoDate(
                                  _startCtrl.text,
                                );
                                if (startDt != null &&
                                    endDt.isBefore(startDt)) {
                                  return 'Harus >= mulai';
                                }
                                return null;
                              },
                            );

                            if (constraints.maxWidth >= 380) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: startField),
                                  const SizedBox(width: 10),
                                  Expanded(child: endField),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                startField,
                                const SizedBox(height: 10),
                                endField,
                              ],
                            );
                          },
                        ),
                        _buildDurationPreview(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          footer: Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.muted,
                    backgroundColor: AppColors.surface.withValues(alpha: 0.7),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Batal',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: ElevatedButton.icon(
                  key: const Key('project_form_submit_button'),
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(
                    _saving
                        ? 'Menyimpan...'
                        : (existing == null
                            ? 'Simpan Proyek'
                            : 'Simpan Perubahan'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassModalShell extends StatelessWidget {
  final Widget header;
  final Widget body;
  final Widget? footer;

  const _GlassModalShell({
    required this.header,
    required this.body,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ColoredBox(
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: header,
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Flexible(child: body),
            if (footer != null)
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  bottomSafe > 0 ? bottomSafe + 8 : 16,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: AppColors.muted),
          ),
        ),
      ),
    );
  }
}

class _GlassSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _GlassSectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D4ED8).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 15, color: const Color(0xFF1D4ED8)),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SelectOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Color? accentColor;

  const _SelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.accentColor,
  });
}

class _ModernSelectField<T> extends StatelessWidget {
  final String label;
  final String sheetTitle;
  final String? sheetSubtitle;
  final T value;
  final List<_SelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool enableSearch;

  const _ModernSelectField({
    super.key,
    required this.label,
    required this.sheetTitle,
    this.sheetSubtitle,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enableSearch = false,
  });

  @override
  Widget build(BuildContext context) {
    final selected = options.firstWhere(
      (o) => o.value == value,
      orElse: () => options.first,
    );
    final accent = selected.accentColor ?? AppColors.primary;

    return FormField<T>(
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final picked = await showModalBottomSheet<({T value})>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  barrierColor: const Color(0x660F172A),
                  builder: (_) => _ModernSelectSheet<T>(
                    title: sheetTitle,
                    subtitle: sheetSubtitle,
                    currentValue: value,
                    options: options,
                    enableSearch: enableSearch,
                  ),
                );
                if (picked != null) {
                  field.didChange(picked.value);
                  onChanged(picked.value);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: field.hasError
                        ? AppColors.danger
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: selected.icon != null
                            ? Icon(selected.icon, size: 17, color: accent)
                            : Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            selected.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          if (selected.subtitle != null &&
                              selected.subtitle!.isNotEmpty)
                            Text(
                              selected.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.subtle,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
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
    );
  }
}

class _ModernSelectSheet<T> extends StatefulWidget {
  final String title;
  final String? subtitle;
  final T currentValue;
  final List<_SelectOption<T>> options;
  final bool enableSearch;

  const _ModernSelectSheet({
    required this.title,
    this.subtitle,
    required this.currentValue,
    required this.options,
    required this.enableSearch,
  });

  @override
  State<_ModernSelectSheet<T>> createState() => _ModernSelectSheetState<T>();
}

class _ModernSelectSheetState<T> extends State<_ModernSelectSheet<T>> {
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
        ? widget.options
        : widget.options
            .where(
              (o) =>
                  o.label.toLowerCase().contains(query) ||
                  (o.subtitle ?? '').toLowerCase().contains(query),
            )
            .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.68,
        ),
        child: _GlassModalShell(
          header: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    if (widget.subtitle != null)
                      Text(
                        widget.subtitle!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              _GlassIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Tutup',
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.enableSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari opsi...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white,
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
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final opt = filtered[index];
                    final isSelected = opt.value == widget.currentValue;
                    final accent = opt.accentColor ?? AppColors.primary;
                    return Material(
                      color: isSelected
                          ? accent.withValues(alpha: 0.10)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(context, (value: opt.value)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? accent.withValues(alpha: 0.6)
                                  : const Color(0xFFE2E8F0),
                              width: isSelected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: opt.icon != null
                                      ? Icon(opt.icon, size: 17, color: accent)
                                      : Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: accent,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      opt.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    if (opt.subtitle != null &&
                                        opt.subtitle!.isNotEmpty)
                                      Text(
                                        opt.subtitle!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: accent,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Latar kanvas bersih solid (#F8FAFC) sesuai DESIGN.md v2 (tanpa gambar/gradient/watermark).
/// Header putih bersih halaman Daftar Proyek dengan tombol back & tombol + Tambah.
class _ProjectsModernHeader extends StatelessWidget {
  final bool canCreate;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback? onHelp;
  final GlobalKey? createButtonKey;

  const _ProjectsModernHeader({
    required this.canCreate,
    required this.onBack,
    required this.onCreate,
    this.onHelp,
    this.createButtonKey,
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
              IconButton(
                key: const Key('projects_back_button'),
                tooltip: 'Kembali',
                onPressed: onBack,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: AppColors.ink,
                  size: 22,
                ),
              ),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'Daftar Proyek',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (onHelp != null) ...[
                SpringPressButton(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onHelp,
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
                const SizedBox(width: 6),
              ],
              if (canCreate)
                Container(
                  key: createButtonKey,
                  child: _TapScaleWrapper(
                  child: Tooltip(
                    message: 'Tambah Proyek',
                    child: Material(
                      key: const Key('projects_create_button'),
                      color: const Color(0xFF1D4ED8),
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: onCreate,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Tambah',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectsFilterPanel extends StatelessWidget {
  final TextEditingController searchCtrl;
  final String selectedStatus;
  final List<(String, String)> statusFilters;
  final VoidCallback onSearchChanged;
  final VoidCallback onSearchSubmit;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onStatusSelected;
  final GlobalKey? searchTourKey;
  final GlobalKey? statusTabsTourKey;

  const _ProjectsFilterPanel({
    required this.searchCtrl,
    required this.selectedStatus,
    required this.statusFilters,
    required this.onSearchChanged,
    required this.onSearchSubmit,
    required this.onClearSearch,
    required this.onStatusSelected,
    this.searchTourKey,
    this.statusTabsTourKey,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: DecoratedBox(
              key: searchTourKey,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A0F172A),
                    blurRadius: 12,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: TextField(
                controller: searchCtrl,
                onChanged: (_) => onSearchChanged(),
                onSubmitted: (_) => onSearchSubmit(),
                style: const TextStyle(fontSize: 13.5, color: AppColors.ink),
                decoration: InputDecoration(
                  hintText: 'Cari nama, kode, atau lokasi proyek...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.subtle,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.muted,
                  ),
                  suffixIcon: searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          key: const ValueKey('proj_search_clear'),
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          onPressed: onClearSearch,
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: const BorderSide(
                      color: Color(0xFF1D4ED8),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            key: statusTabsTourKey,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: List.generate(statusFilters.length, (index) {
                final f = statusFilters[index];
                final selected = selectedStatus == f.$1;
                return Padding(
                  padding: EdgeInsets.only(
                    right: index == statusFilters.length - 1 ? 0 : 20,
                  ),
                  child: InkWell(
                    onTap: () => onStatusSelected(f.$1),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            f.$2,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? const Color(0xFF1D4ED8)
                                  : AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            height: 2.5,
                            width: selected ? 26 : 0,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D4ED8),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
        ],
      ),
    );
  }
}

/// Pop-up modern dan sederhana untuk konfirmasi pengarsipan proyek.
class _ModernArchiveProjectDialog extends StatelessWidget {
  final ProjectEntity project;

  const _ModernArchiveProjectDialog({required this.project});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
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
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFFECDD3),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.archive_rounded,
                  color: AppColors.danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Arsipkan Proyek?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tileNeutral,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${project.code} · ${project.name}',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Proyek akan dipindahkan ke arsip tanpa menghapus riwayat transaksi & rekap keuangan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.muted,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('archive_confirm_button'),
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Ya, Arsipkan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
    );
  }
}

/// Efek sentuh premium (0.96 + spring physics) terhubung ke AppMotion.
class _TapScaleWrapper extends StatelessWidget {
  final Widget child;

  const _TapScaleWrapper({required this.child});

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(14),
      child: child,
    );
  }
}

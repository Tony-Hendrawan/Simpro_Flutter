import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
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
import '../blocs/projects_bloc.dart';
import '../blocs/projects_state.dart';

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
  }

  @override
  void dispose() {
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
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

  static final AnimationStyle _sheetAnimStyle = AnimationStyle(
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  Future<void> _openDetailSheet(ProjectEntity project) async {
    final canEdit = AccessControl.canPermission(AppPermissions.projectsEdit);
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
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(13),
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
              footer: canEdit
                  ? SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        key: const Key('project_detail_edit_button'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          unawaited(_openFormSheet(project));
                        },
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: const Text('Edit Proyek'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    )
                  : null,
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
                      if (project.hasFinanceData) ...[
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFormSheet([ProjectEntity? existing]) async {
    final saved = await showModalBottomSheet<bool>(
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

    if (saved == true && mounted) {
      unawaited(_load());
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
    final canEdit = AccessControl.canPermission(AppPermissions.projectsEdit);
    final canDelete =
        AccessControl.canPermission(AppPermissions.projectsDelete);

    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(child: _ProjectsRichBackdrop()),
          SafeArea(
            bottom: false,
            child: BlocBuilder<ProjectsBloc, ProjectsState>(
              bloc: _bloc,
              builder: (context, state) => Column(
                children: [
                  _ProjectsModernHeader(
                    projectCount: state.projects.length,
                    loading: state.loading,
                    canCreate: canCreate,
                    onBack: () => Navigator.maybePop(context),
                    onCreate: () => _openFormSheet(),
                  ),
                  const OfflineSyncBanner(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      children: [
                        _ProjectsFilterPanel(
                          searchCtrl: _searchCtrl,
                          selectedStatus: _selectedStatus,
                          statusFilters: _statusFilters,
                          onSearchChanged: () => setState(() {}),
                          onSearchSubmit: _load,
                          onClearSearch: () {
                            _searchCtrl.clear();
                            setState(() {});
                            _load();
                          },
                          onStatusSelected: (val) {
                            setState(() => _selectedStatus = val);
                            _load();
                          },
                        ),
                        if (state.fromCache)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Menampilkan daftar tersimpan (offline)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: state.loading && state.projects.isEmpty
                              ? const AppLoadingSkeleton(
                                  key: ValueKey('projects_skeleton'),
                                  itemCount: 4,
                                )
                              : (state.error != null && state.projects.isEmpty)
                                  ? AppErrorCard(
                                      key: const ValueKey('projects_error'),
                                      message: state.error!,
                                      onRetry: _load,
                                    )
                                  : state.projects.isEmpty
                                      ? const Padding(
                                          key: ValueKey('projects_empty'),
                                          padding: EdgeInsets.symmetric(
                                            vertical: 36,
                                          ),
                                          child: Center(
                                            child: Text(
                                              'Tidak ada proyek ditemukan.',
                                              style: TextStyle(
                                                color: AppColors.muted,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Column(
                                          key: ValueKey(
                                            'projects_list_${_selectedStatus}_${state.projects.length}',
                                          ),
                                          children: List.generate(
                                            state.projects.length,
                                            (index) => _buildAnimatedProjectCard(
                                              state.projects[index],
                                              index: index,
                                              canEdit: canEdit,
                                              canDelete: canDelete,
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
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedProjectCard(
    ProjectEntity p, {
    required int index,
    required bool canEdit,
    required bool canDelete,
  }) {
    final color = _statusColor(p.status);
    final delayMs = 200 + (index.clamp(0, 6) * 35);

    return TweenAnimationBuilder<double>(
      key: ValueKey('proj_card_${p.id}'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, animVal, child) => Opacity(
        opacity: animVal,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - animVal)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _TapScaleWrapper(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0E1E3A8A),
                  blurRadius: 16,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Material(
              color: Colors.white.withValues(alpha: 0.92),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFD6E3F4)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openDetailSheet(p),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    p.code,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                p.statusLabel.isNotEmpty
                                    ? p.statusLabel
                                    : p.status.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${p.location} · ${p.clientName}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  begin: 0.0,
                                  end: (p.progress / 100).clamp(0.0, 1.0),
                                ),
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                builder: (context, progressVal, _) =>
                                    LinearProgressIndicator(
                                  value: progressVal,
                                  minHeight: 7,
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
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                      if (p.hasFinanceData) ...[
                        const SizedBox(height: 9),
                        Text(
                          'RAB: ${AppFormatters.rupiahCompact(p.budget)} · Realisasi: ${AppFormatters.rupiahCompact(p.spent)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                      if (canEdit || canDelete) ...[
                        const SizedBox(height: 11),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.end,
                            children: [
                              if (canEdit)
                                FilledButton.tonalIcon(
                                  onPressed: () => _openFormSheet(p),
                                  icon: const Icon(
                                    Icons.edit_rounded,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Edit Proyek',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primarySoft,
                                    foregroundColor: AppColors.primary,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              if (canDelete)
                                OutlinedButton.icon(
                                  onPressed: () => _delete(p),
                                  icon: const Icon(
                                    Icons.archive_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Arsipkan',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.danger,
                                    side: const BorderSide(
                                      color: Color(0xFFFECDD3),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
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
      description: 'Proyek sedang berjalan aktif di lapangan',
      color: AppColors.primary,
    ),
    (
      value: 'perencanaan',
      label: 'Perencanaan',
      description: 'Tahap survei, desain, atau persiapan RAB',
      color: AppColors.warning,
    ),
    (
      value: 'tertunda',
      label: 'Tertunda',
      description: 'Dihentikan sementara & peralatan ditarik',
      color: AppColors.danger,
    ),
    (
      value: 'selesai',
      label: 'Selesai',
      description: 'Pekerjaan rampung 100% & serah terima',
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

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final startDt = AppFormatters.parseIndoDate(_startCtrl.text);
    final endDt = AppFormatters.parseIndoDate(_endCtrl.text);
    if (startDt == null || endDt == null) return;

    setState(() => _saving = true);
    final existing = widget.existing;
    final newClientName = _newClientNameCtrl.text.trim();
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
      if (existing == null) {
        await widget.createProject(submission);
      } else {
        await widget.updateProject(existing.id, submission);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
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
      fillColor: Colors.white.withValues(alpha: 0.85),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD5E1F2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD5E1F2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    );
  }

  Widget _buildFinancialPreview() {
    final contractVal = AppFormatters.digitsOnlyInt(_contractCtrl.text);
    final budgetVal = AppFormatters.digitsOnlyInt(_budgetCtrl.text);
    final spentVal = widget.existing?.spent?.round();
    final hasAnyInsight = contractVal > 0 || (spentVal != null && spentVal > 0);
    if (!hasAnyInsight) return const SizedBox.shrink();

    final double? ratio = contractVal > 0 ? (budgetVal / contractVal) : null;
    final overBudget = spentVal != null && budgetVal < spentVal;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: overBudget
            ? AppColors.warningSoft.withValues(alpha: 0.9)
            : AppColors.primarySoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overBudget
              ? const Color(0xFFFDE68A)
              : const Color(0xFFBFDBFE),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ratio != null)
            Row(
              children: [
                const Icon(
                  Icons.pie_chart_outline_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Alokasi RAB terhadap Nilai Kontrak: ${(ratio * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          if (spentVal != null && spentVal > 0) ...[
            if (ratio != null) const SizedBox(height: 4),
            Text(
              overBudget
                  ? 'Perhatian: Realisasi tercatat ${AppFormatters.rupiah(spentVal)} melebihi RAB baru (${AppFormatters.rupiah(budgetVal)}).'
                  : 'Realisasi tercatat: ${AppFormatters.rupiah(spentVal)} · Proyeksi sisa RAB: ${AppFormatters.rupiah(budgetVal - spentVal)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: overBudget ? FontWeight.w700 : FontWeight.w500,
                color: overBudget ? AppColors.warning : AppColors.muted,
              ),
            ),
          ],
        ],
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
                  backgroundColor: Colors.white.withValues(alpha: 0.85),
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
    final selectedClientId = safeDropdownValue<int?>(
      _clientId,
      _clients.map((c) => c.id),
    );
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
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x331D4ED8),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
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
                            child: showNewClientInputs
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Column(
                                      children: [
                                        TextFormField(
                                          controller: _newClientNameCtrl,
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
                    backgroundColor: Colors.white.withValues(alpha: 0.7),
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
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xF0FFFFFF),
                Color(0xE6EFF6FF),
                Color(0xEEFFFFFF),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.88),
              width: 1.3,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x281D4ED8),
                blurRadius: 28,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -50,
                right: -40,
                child: IgnorePointer(
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.14),
                          AppColors.primary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 40,
                left: -60,
                child: IgnorePointer(
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF38BDF8).withValues(alpha: 0.12),
                          const Color(0xFF38BDF8).withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFF94A3B8).withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                    child: header,
                  ),
                  Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                  Flexible(child: body),
                  if (footer != null)
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        12,
                        18,
                        bottomSafe > 0 ? bottomSafe + 8 : 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.78),
                        border: const Border(
                          top: BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: footer,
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
        color: Colors.white.withValues(alpha: 0.8),
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFDCE6F4)),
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
        color: Colors.white.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.92),
          width: 1.1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B0F172A),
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
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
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
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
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
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: field.hasError
                        ? AppColors.danger
                        : const Color(0xFFD5E1F2),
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
                      fillColor: Colors.white.withValues(alpha: 0.85),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFD5E1F2)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFD5E1F2)),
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
                          ? accent.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.78),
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
                                  : Colors.white.withValues(alpha: 0.9),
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

/// Latar visual bertema proyek dengan aset gambar & ikon arsitektur/konstruksi.
class _ProjectsRichBackdrop extends StatelessWidget {
  const _ProjectsRichBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFFEAF2FC),
            ),
          ),
          // Foto latar atas bangunan & teknik sipil memudar lembut ke kanvas
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 0.24,
                  child: Image.asset(
                    'assets/images/dashboard_backdrop.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x55E2ECFC),
                        Color(0xB8EAF2FC),
                        Color(0xFFEAF2FC),
                      ],
                      stops: [0.0, 0.65, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Aksen latar bawah agar bagian bawah tetap hidup saat gulir
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 240,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 0.10,
                  child: Image.asset(
                    'assets/images/login_backdrop.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFEAF2FC),
                        Color(0x66EAF2FC),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Gelembung cahaya halus bertema biru SIMPRO
          Positioned(
            top: 120,
            right: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF93C5FD).withValues(alpha: 0.22),
              ),
            ),
          ),
          Positioned(
            bottom: 110,
            left: -65,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF60A5FA).withValues(alpha: 0.16),
              ),
            ),
          ),
          // Aset ikon SVG bertema konstruksi & proyek sebagai watermark ringan
          Positioned(
            top: 86,
            right: -12,
            child: Transform.rotate(
              angle: -0.18,
              child: Opacity(
                opacity: 0.08,
                child: SvgPicture.asset(
                  'assets/icons/projects.svg',
                  width: 128,
                  height: 128,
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
            top: 310,
            left: -18,
            child: Transform.rotate(
              angle: 0.22,
              child: Opacity(
                opacity: 0.065,
                child: SvgPicture.asset(
                  'assets/icons/progress.svg',
                  width: 108,
                  height: 108,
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
            bottom: 36,
            right: -14,
            child: Transform.rotate(
              angle: -0.14,
              child: Opacity(
                opacity: 0.075,
                child: SvgPicture.asset(
                  'assets/icons/equipments.svg',
                  width: 124,
                  height: 124,
                  colorFilter: const ColorFilter.mode(
                    Color(0xFF1D4ED8),
                    BlendMode.srcIn,
                  ),
                  placeholderBuilder: (_) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Header modern halaman Daftar Proyek dengan tombol back & tombol + modern.
class _ProjectsModernHeader extends StatelessWidget {
  final int projectCount;
  final bool loading;
  final bool canCreate;
  final VoidCallback onBack;
  final VoidCallback onCreate;

  const _ProjectsModernHeader({
    required this.projectCount,
    required this.loading,
    required this.canCreate,
    required this.onBack,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, animVal, child) => Opacity(
          opacity: animVal,
          child: Transform.translate(
            offset: Offset(0, -8 * (1 - animVal)),
            child: child,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.84),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.95),
                  width: 1.2,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x141E3A8A),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _TapScaleWrapper(
                    child: Tooltip(
                      message: 'Kembali',
                      child: Material(
                        key: const Key('projects_back_button'),
                        color: const Color(0xFFEFF6FF),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: onBack,
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: Color(0xFF1E3A8A),
                              size: 20,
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
                        const Text(
                          'Daftar Proyek',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.35,
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: loading
                              ? const SizedBox.shrink()
                              : Padding(
                                  key: ValueKey(projectCount),
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Text(
                                    '$projectCount proyek tersedia',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (canCreate) ...[
                    const SizedBox(width: 8),
                    _TapScaleWrapper(
                      child: Tooltip(
                        message: 'Tambah Proyek',
                        child: Material(
                          key: const Key('projects_create_button'),
                          color: const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 2,
                          shadowColor: const Color(0x401E3A8A),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: onCreate,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: const Icon(
                                      Icons.add_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Baru',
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
                  ],
                ],
              ),
            ),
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

  const _ProjectsFilterPanel({
    required this.searchCtrl,
    required this.selectedStatus,
    required this.statusFilters,
    required this.onSearchChanged,
    required this.onSearchSubmit,
    required this.onClearSearch,
    required this.onStatusSelected,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, animVal, child) => Opacity(
        opacity: animVal,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - animVal)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B1E3A8A),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            TextField(
              controller: searchCtrl,
              onChanged: (_) => onSearchChanged(),
              onSubmitted: (_) => onSearchSubmit(),
              decoration: InputDecoration(
                hintText: 'Cari nama, kode, atau lokasi proyek...',
                hintStyle:
                    const TextStyle(fontSize: 12.5, color: AppColors.muted),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 19,
                  color: Color(0xFF1E3A8A),
                ),
                suffixIcon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: searchCtrl.text.isNotEmpty
                      ? IconButton(
                          key: const ValueKey('proj_search_clear'),
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: onClearSearch,
                        )
                      : const SizedBox.shrink(),
                ),
                filled: true,
                fillColor: const Color(0xFFF4F8FF),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: const BorderSide(color: Color(0xFFD6E3F4)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E3A8A),
                    width: 1.3,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(statusFilters.length, (index) {
                  final f = statusFilters[index];
                  final selected = selectedStatus == f.$1;
                  return Padding(
                    padding: EdgeInsets.only(
                      right: index == statusFilters.length - 1 ? 0 : 7,
                    ),
                    child: _TapScaleWrapper(
                      child: GestureDetector(
                        onTap: () => onStatusSelected(f.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF1E3A8A)
                                : const Color(0xFFF4F8FF),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: selected
                                  ? const Color(0xFF1E3A8A)
                                  : const Color(0xFFD6E3F4),
                            ),
                          ),
                          child: Text(
                            f.$2,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected ? Colors.white : AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.95),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x280F172A),
                blurRadius: 28,
                offset: Offset(0, 12),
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
                  color: const Color(0xFFF1F5F9),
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
        ),
      ),
    );
  }
}

/// Efek sentuh halus GPU-composited agar interaksi terasa dinamis tanpa lag.
class _TapScaleWrapper extends StatefulWidget {
  final Widget child;

  const _TapScaleWrapper({required this.child});

  @override
  State<_TapScaleWrapper> createState() => _TapScaleWrapperState();
}

class _TapScaleWrapperState extends State<_TapScaleWrapper> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        if (!_pressed) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

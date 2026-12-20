import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/survey_entity.dart';
import '../../domain/entities/survey_mutation_result.dart';
import '../../domain/use_cases/create_survey_use_case.dart';
import '../../domain/use_cases/delete_survey_use_case.dart';
import '../../domain/use_cases/fetch_survey_detail_use_case.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';
import '../../domain/use_cases/submit_survey_draft_use_case.dart';
import '../../domain/use_cases/update_survey_use_case.dart';
import '../blocs/surveys_bloc.dart';
import '../blocs/surveys_state.dart';
import '../widgets/survey_form_widget.dart';
import '../widgets/survey_modern_widgets.dart';

class SurveysPage extends StatefulWidget {
  const SurveysPage({super.key});

  static const String routeName = '/surveys';

  @override
  State<SurveysPage> createState() => _SurveysPageState();
}

class _SurveysPageState extends State<SurveysPage> {
  final _repo = SurveysRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final _createSurvey = CreateSurveyUseCase(_repo);
  late final _deleteSurvey = DeleteSurveyUseCase(_repo);
  late final _fetchSurveyDetail = FetchSurveyDetailUseCase(_repo);
  late final _submitSurveyDraft = SubmitSurveyDraftUseCase(_repo);
  late final _updateSurvey = UpdateSurveyUseCase(_repo);
  late final SurveysBloc _bloc;
  String _selectedStatus = '';
  Timer? _searchDebounce;
  bool _updatingPhotoSetting = false;

  static const _statusFilters = [
    ('', 'Semua'),
    ('pending', 'Menunggu'),
    ('approved', 'Disetujui'),
    ('rejected', 'Ditolak'),
  ];

  @override
  void initState() {
    super.initState();
    _bloc = SurveysBloc(GetSurveysUseCase(_repo));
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
    _searchDebounce?.cancel();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.removeListener(_onOutboxSynced);
    }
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

  Future<void> _load() =>
      _bloc.load(status: _selectedStatus, search: _searchCtrl.text);

  bool get _canManagePhotoSetting {
    if (!AppServices.isInitialized) return false;
    final user = AppServices.instance.currentUserNotifier.value;
    if (user == null) return false;
    return user.isOwner ||
        user.role.trim().toLowerCase() == 'owner' ||
        AccessControl.canPermission(AppPermissions.siteSurveysPhotoSetting);
  }

  Future<void> _togglePhotoSetting(bool nextVal) async {
    if (_updatingPhotoSetting) return;
    setState(() => _updatingPhotoSetting = true);
    try {
      await _repo.updatePhotoRequired(nextVal);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              nextVal
                  ? 'Wajib foto saat survei diaktifkan.'
                  : 'Wajib foto saat survei dinonaktifkan.',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal mengubah pengaturan: $e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _updatingPhotoSetting = false);
    }
  }

  Widget _buildPhotoSettingCard(bool photoRequired) {
    return Container(
      key: const Key('surveys_photo_setting_card'),
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.photo_camera_outlined,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wajib Foto Saat Survei',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'Petugas wajib melampirkan foto lokasi',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            key: const Key('surveys_photo_required_switch'),
            value: photoRequired,
            activeTrackColor: AppColors.primary,
            onChanged: _updatingPhotoSetting ? null : _togglePhotoSetting,
          ),
        ],
      ),
    );
  }

  Future<void> _openSurveyForm({SurveyEntity? existing}) async {
    List<ProjectModel> projects = const [];
    try {
      projects = (await _projectsRepo.fetchProjects()).projects
          .where((p) => p.status != 'selesai' && p.status != 'tertunda')
          .toList();
    } catch (_) {
      projects = ((await _projectsRepo.readCached())?.projects ?? const [])
          .where((p) => p.status != 'selesai' && p.status != 'tertunda')
          .toList();
    }

    if (!mounted) return;
    final outcome = await showModalBottomSheet<SurveyMutationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66091020),
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 340),
        reverseDuration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.56,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          builder: (ctx, scrollCtrl) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
              ),
              child: SingleChildScrollView(
                controller: scrollCtrl,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: SurveySubmissionForm(
                  createSurvey: _createSurvey,
                  submitDraft: _submitSurveyDraft,
                  updateSurvey: _updateSurvey,
                  projects: projects,
                  photoRequired: _bloc.state.photoRequired,
                  existing: existing,
                  showSheetChrome: true,
                  onCancel: () => Navigator.pop(sheetCtx),
                  onSaved: (res) => Navigator.pop(sheetCtx, res),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (outcome != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor:
              outcome.status == SurveyMutationStatus.syncedImmediately
              ? AppColors.success
              : AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (outcome.status == SurveyMutationStatus.syncedImmediately) {
        unawaited(_load());
      }
    }
  }

  Future<void> _confirmDelete(SurveyEntity s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan Survei?'),
        content: Text(
          'Laporan survei "${s.projectName}" beserta seluruh lampirannya akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final msg = await _deleteSurvey(s.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  bool _canEditSurvey(SurveyEntity s) {
    if (s.status != 'draft' && s.status != 'rejected') return false;
    final user = AppServices.isInitialized
        ? AppServices.instance.currentUser
        : null;
    final isAuthor = user != null && s.userId != null && s.userId == user.id;
    return AccessControl.isOwner ||
        AccessControl.canPermission(AppPermissions.siteSurveysEdit) ||
        (isAuthor &&
            (AccessControl.canPermission(AppPermissions.siteSurveysRequestsEdit) ||
                AccessControl.canPermission(AppPermissions.siteSurveysEdit)));
  }

  bool get _canDeleteSurvey =>
      AccessControl.isOwner &&
      AccessControl.canPermission(AppPermissions.siteSurveysDelete);

  void _openDetail(SurveyEntity s) {
    showSurveyDetailSheet(
      context,
      survey: s,
      fetchSurveyDetail: _fetchSurveyDetail,
      actionsBuilder: (sheetCtx, current) {
        final canEdit = _canEditSurvey(current);
        return [
          if (canEdit)
            OutlinedButton.icon(
              key: Key('survey_edit_${current.id}'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                _openSurveyForm(existing: current);
              },
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Ubah / Revisi'),
            ),
          if (_canDeleteSurvey)
            TextButton.icon(
              key: Key('survey_delete_${current.id}'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                _confirmDelete(current);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              icon: const Icon(Icons.delete_outline_rounded, size: 16),
              label: const Text('Hapus'),
            ),
        ];
      },
    );
  }

  bool get _isOwnerOrAdmin {
    if (!AppServices.isInitialized) return false;
    final user = AppServices.instance.currentUser;
    if (user == null) return false;
    final r = user.role.trim().toLowerCase();
    return user.isOwner || r == 'owner' || r == 'admin';
  }

  @override
  Widget build(BuildContext context) {
    final canCreate =
        _isOwnerOrAdmin &&
        (AccessControl.canPermission(AppPermissions.siteSurveysRequestsCreate) ||
            AccessControl.canPermission(AppPermissions.siteSurveysCreate));

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: 'Survei Lokasi',
              backButtonKey: const Key('surveys_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
              trailing: canCreate ? _buildCreateButton() : null,
            ),
            const OfflineSyncBanner(),
            _buildFilterPanel(),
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
                    MediaQuery.paddingOf(context).bottom + 28,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _buildOutboxBanner(),
                    ),
                    if (_canManagePhotoSetting)
                      BlocBuilder<SurveysBloc, SurveysState>(
                        bloc: _bloc,
                        builder: (_, state) =>
                            _buildPhotoSettingCard(state.photoRequired),
                      ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _buildBody(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<SurveysBloc, SurveysState>(
        builder: (context, state) => _buildBodyForState(state),
      ),
    );
  }

  Widget _buildBodyForState(SurveysState state) {
    final hasActiveFilter =
        _searchCtrl.text.trim().isNotEmpty || _selectedStatus.isNotEmpty;

    if (state.loading && state.surveys.isEmpty) {
      return const Padding(
        key: ValueKey('surveys_skeleton'),
        padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: AppShimmerSkeleton(itemCount: 3),
      );
    }
    if (state.error != null && state.surveys.isEmpty) {
      return Padding(
        key: const ValueKey('surveys_error'),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: AppErrorCard(
          message: state.error!,
          onRetry: _load,
        ),
      );
    }
    if (state.surveys.isEmpty) {
      return Padding(
        key: const ValueKey('surveys_empty'),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Belum ada survei ditemukan',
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
                  foregroundColor: const Color(0xFF1D4ED8),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Reset Filter'),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      key: ValueKey('surveys_list_${state.surveys.length}_$_selectedStatus'),
      children: [
        for (var i = 0; i < state.surveys.length; i++)
          ProgressRevealItem(
            index: i,
            child: _buildSurveyCard(state.surveys[i]),
          ),
      ],
    );
  }

  /// Tombol catat survei pill di header (tanpa label Ajukan di mobile).
  Widget _buildCreateButton() {
    return ProgressTapScale(
      child: Tooltip(
        message: 'Survei Baru',
        child: Material(
          key: const Key('surveys_create_button'),
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => _openSurveyForm(),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'Survei Baru',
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
    );
  }

  /// Panel pencarian pill putih dan tab status survei.
  Widget _buildFilterPanel() {
    return SurveyFilterPanel(
      controller: _searchCtrl,
      hint: 'Cari proyek, jenis tanah, atau keterangan...',
      filters: _statusFilters,
      selected: _selectedStatus,
      onTextChanged: _onSearchChanged,
      onSubmit: _load,
      onClear: () {
        _searchDebounce?.cancel();
        _searchCtrl.clear();
        setState(() {});
        _load();
      },
      onSelect: (status) {
        setState(() => _selectedStatus = status);
        _load();
      },
    );
  }

  Widget _buildOutboxBanner() {
    if (!AppServices.isInitialized) return const SizedBox.shrink();
    return StreamBuilder<List<OutboxItem>>(
      stream: AppServices.instance.outbox.watchItems(),
      builder: (context, snap) {
        final items = (snap.data ?? const <OutboxItem>[])
            .where((i) => i.kind.startsWith('survey.'))
            .toList();
        if (items.isEmpty) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${items.length} survei tersimpan offline menunggu sinkronisasi',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => OutboxQueueSheet.show(context),
                child: const Text('Lihat', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSurveyCard(SurveyEntity s) {
    final statusColor = surveyStatusColor(s.status);

    return Container(
      key: Key('survey_card_${s.id}'),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _openDetail(s),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.fact_check_rounded,
                size: 22,
                color: statusColor,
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
                          s.projectName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SurveyStatusBadge(status: s.status),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${s.surveyorName} · ${s.surveyDate}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                  if ((s.accessibility ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Keterangan: ${s.accessibility}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                  if (s.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Catatan peninjau: ${s.notes}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                  if (s.documents.isNotEmpty && AppServices.isInitialized) ...[
                    const SizedBox(height: 10),
                    SurveyDocumentsStrip(survey: s),
                  ],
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

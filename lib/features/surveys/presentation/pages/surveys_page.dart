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
import '../../../../core/ui/spotlight_tutorial_overlay.dart';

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
  int _tabDirection = 1;
  Timer? _searchDebounce;
  bool _updatingPhotoSetting = false;

  static const _statusFilters = [
    ('', 'Semua'),
    ('pending', 'Menunggu'),
    ('approved', 'Disetujui'),
    ('rejected', 'Ditolak'),
  ];

  final _tourHeaderKey = GlobalKey();
  final _tourCreateKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourPhotoSettingKey = GlobalKey();
  final _tourListKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bloc = SurveysBloc(GetSurveysUseCase(_repo));
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startSpotlightTour(force: false));
    });
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final canCreate =
        _isOwnerOrAdmin &&
        (AccessControl.canPermission(AppPermissions.siteSurveysRequestsCreate) ||
            AccessControl.canPermission(AppPermissions.siteSurveysCreate));
    final hasSurveys = _bloc.state.surveys.isNotEmpty;

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'surveys_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.location_on_outlined,
          title: 'Survei Lokasi',
          description:
              'Pantau seluruh laporan survei lokasi proyek, lengkap dengan status peninjauan dan catatan revisi.',
          borderRadius: 14,
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourCreateKey,
            icon: Icons.add_location_alt_outlined,
            title: 'Tambah Survei Baru',
            description:
                'Ketuk tombol ini untuk membuat laporan survei lokasi baru langsung dari lapangan.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Cari & Pindah Kategori Status',
          description:
              'Ketik nama proyek atau pindah kategori status (Semua, Menunggu, Ditolak, Disetujui). Badge angka menunjukkan jumlah yang perlu diperhatikan.',
          borderRadius: 16,
        ),
        SpotlightStep(
          targetKey: _tourPhotoSettingKey,
          icon: Icons.photo_camera_outlined,
          title: 'Pengaturan Wajib Foto Survei',
          description:
              'Atur apakah tim survei wajib mengunggah foto lokasi saat mengirim laporan.',
          borderRadius: 14,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.fact_check_outlined,
          title: hasSurveys
              ? 'Kartu Survei & Catatan Revisi'
              : 'Daftar Survei Masih Kosong',
          description: hasSurveys
              ? 'Ketuk kartu untuk melihat foto & detail. Jika ditolak, catatan revisi akan disorot merah dan tombol Revisi langsung tersedia.'
              : 'Belum ada laporan survei pada kategori ini. Nanti seluruh laporan survei akan tampil rapi di sini.',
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
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nextVal
                        ? 'Wajib foto saat survei diaktifkan.'
                        : 'Wajib foto saat survei dinonaktifkan.',
                  ),
                ),
              ],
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
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text('Gagal mengubah pengaturan: $e')),
              ],
            ),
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
      key: _tourPhotoSettingKey,
      child: Container(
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
    final ok = await showGeneralDialog<bool>(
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
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Hapus Laporan Survei?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Laporan survei "${s.projectName}" beserta seluruh lampirannya akan dihapus permanen.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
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
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Hapus',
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
    if (ok != true || !mounted) return;

    try {
      final msg = await _deleteSurvey(s.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(msg)),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(e.toString())),
              ],
            ),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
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
            SpringPressButton(
              key: Key('survey_edit_${current.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.pop(sheetCtx);
                _openSurveyForm(existing: current);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_outlined, size: 16, color: Colors.white),
                    SizedBox(width: 6),
                    Text(
                      'Ubah / Revisi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_canDeleteSurvey)
            SpringPressButton(
              key: Key('survey_delete_${current.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.pop(sheetCtx);
                _confirmDelete(current);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Hapus',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
              ),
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
            Container(
              key: _tourHeaderKey,
              child: ProgressModernHeader(
                eyebrow: '',
                title: 'Survei Lokasi',
                backButtonKey: const Key('surveys_back_button'),
                onBack: () => Navigator.maybePop(context),
                solidCard: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpringPressButton(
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
                    if (canCreate) ...[
                      const SizedBox(width: 6),
                      Container(
                        key: _tourCreateKey,
                        child: _buildCreateButton(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              key: _tourFilterKey,
              child: _buildFilterPanel(),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    0,
                    8,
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
                    Container(
                      key: _tourListKey,
                      child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: AppMotion.easeOut,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      ),
                      transitionBuilder: (child, animation) {
                        final isIncoming =
                            child.key == ValueKey('surveys_tab_$_selectedStatus');
                        final offsetTween = Tween<Offset>(
                          begin: Offset(
                            isIncoming
                                ? 0.16 * _tabDirection
                                : -0.16 * _tabDirection,
                            0,
                          ),
                          end: Offset.zero,
                        );
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: offsetTween.animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey('surveys_tab_$_selectedStatus'),
                        child: _buildBody(),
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada data survei',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedStatus.isEmpty
                  ? 'Semua hasil survei lokasi akan tampil di sini.'
                  : 'Tidak ada survei pada kategori ini.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            if (hasActiveFilter) ...[
              const SizedBox(height: 12),
              SpringPressButton(
                borderRadius: BorderRadius.circular(999),
                onTap: _resetFilters,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Reset Filter',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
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
          StaggeredEntrance(
            index: i,
            child: _buildSurveyCard(state.surveys[i]),
          ),
      ],
    );
  }

  /// Tombol catat survei pill di header (khusus Owner/Admin).
  Widget _buildCreateButton() {
    return Tooltip(
      message: 'Survei Baru',
      child: SpringPressButton(
        key: const Key('surveys_create_button'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => _openSurveyForm(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: Colors.white, size: 16),
              SizedBox(width: 4),
              Text(
                'Survei Baru',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Panel pencarian filled modern dan kategori pill status survei dengan badge jumlah.
  Widget _buildFilterPanel() {
    return BlocBuilder<SurveysBloc, SurveysState>(
      bloc: _bloc,
      builder: (_, state) {
        final pendingCount = state.surveys
            .where((s) => s.status == 'pending')
            .length;
        final rejectedCount = state.surveys
            .where((s) => s.status == 'rejected')
            .length;
        final badges = <String, int>{
          if (pendingCount > 0) 'pending': pendingCount,
          if (rejectedCount > 0) 'rejected': rejectedCount,
        };
        return SurveyFilterPanel(
          controller: _searchCtrl,
          hint: 'Cari proyek, jenis tanah, atau keterangan...',
          filters: _statusFilters,
          selected: _selectedStatus,
          pillStyle: true,
          badgeCounts: badges,
          onTextChanged: _onSearchChanged,
          onSubmit: _load,
          onClear: () {
            _searchDebounce?.cancel();
            _searchCtrl.clear();
            setState(() {});
            _load();
          },
          onSelect: (status) {
            if (status == _selectedStatus) return;
            final oldIdx = _statusFilters.indexWhere(
              (e) => e.$1 == _selectedStatus,
            );
            final newIdx = _statusFilters.indexWhere((e) => e.$1 == status);
            setState(() {
              _tabDirection = newIdx >= oldIdx ? 1 : -1;
              _selectedStatus = status;
            });
            _load();
          },
        );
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
    final isRejected = s.status == 'rejected';
    final canQuickRevise = isRejected && _canEditSurvey(s);
    final initial = s.surveyorName.trim().isEmpty
        ? '?'
        : s.surveyorName.trim()[0].toUpperCase();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: SpringPressButton(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDetail(s),
        child: Container(
          key: Key('survey_card_${s.id}'),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isRejected
                  ? const Color(0xFFFECDD3)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        initial,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.projectName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${s.surveyorName} · ${s.surveyDate}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SurveyStatusBadge(status: s.status),
                  ],
                ),
                const SizedBox(height: 10),
                SurveyLandSpecsBox(survey: s),
                if ((s.accessibility ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECDD3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 17,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Catatan Revisi',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.danger,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.notes,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF9F1239),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (s.documents.isNotEmpty && AppServices.isInitialized) ...[
                  const SizedBox(height: 10),
                  SurveyDocumentsStrip(survey: s),
                ],
                if (canQuickRevise) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SpringPressButton(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _openSurveyForm(existing: s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 15,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Revisi',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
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
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/survey_entity.dart';
import '../../domain/use_cases/fetch_survey_detail_use_case.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';
import '../../domain/use_cases/review_survey_use_case.dart';
import '../blocs/surveys_bloc.dart';
import '../blocs/surveys_state.dart';
import '../widgets/survey_modern_widgets.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';

class SurveyApprovalsPage extends StatefulWidget {
  const SurveyApprovalsPage({super.key});

  static const String routeName = '/survey-approvals';

  @override
  State<SurveyApprovalsPage> createState() => _SurveyApprovalsPageState();
}

class _SurveyApprovalsPageState extends State<SurveyApprovalsPage> {
  final _repo = SurveysRepository();
  final _searchCtrl = TextEditingController();
  late final _fetchSurveyDetail = FetchSurveyDetailUseCase(_repo);
  late final _reviewSurvey = ReviewSurveyUseCase(_repo);
  late final SurveysBloc _bloc;
  String _selectedStatus = 'all';
  int _tabDirection = 1;

  final _tourHeaderKey = GlobalKey();
  final _tourRefreshKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourListKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bloc = SurveysBloc(GetSurveysUseCase(_repo));
    _load();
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
      storageKey: 'survey_approvals_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.fact_check_outlined,
          title: 'Validasi Survei',
          description:
              'Halaman ini dipakai untuk meninjau laporan survei yang masuk. Anda bisa mengecek hasil, menyetujui, atau meminta revisi dengan mudah.',
          borderRadius: 14,
        ),
        SpotlightStep(
          targetKey: _tourRefreshKey,
          icon: Icons.refresh_rounded,
          title: 'Muat Ulang Data',
          description:
              'Ketuk tombol ini kapan saja untuk mengambil daftar laporan survei terbaru dari server.',
          borderRadius: 12,
        ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_list_rounded,
          title: 'Cari & Pindah Kategori Status',
          description:
              'Cari proyek atau nama surveyor di kolom atas, lalu geser pill kategori (Menunggu, Sedang Ditinjau, Semua, Diterima, Ditolak) untuk pindah tampilan. Angka merah pada Menunggu menandakan laporan yang perlu segera diperiksa.',
          borderRadius: 16,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.assignment_turned_in_outlined,
          title: 'Daftar Survei & Aksi Validasi',
          description:
              'Ketuk kartu untuk melihat detail foto dan lampiran. Pada laporan yang menunggu, gunakan tombol Setujui atau Tolak disertai catatan revisi. Laporan yang ditolak akan disorot merah pada bagian Catatan Revisi. Jika belum ada data, area ini akan menampilkan pesan kosong.',
          borderRadius: 16,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _bloc.load(
      status: _selectedStatus,
      search: _searchCtrl.text,
      approvalsMode: true,
    );
    if (mounted) setState(() {});
  }

  Future<void> _downloadAttachment(SurveyDocumentItem doc) async {
    if (!AppServices.isInitialized || doc.fileUrl.isEmpty) return;
    try {
      final safeName = sanitizeDownloadFilename(
        doc.fileName,
        fallbackExtension: 'pdf',
      );
      final saved = await AppServices.instance.media.downloadToFile(
        doc.fileUrl,
        filename: safeName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tersimpan: $saved'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunduh lampiran: $e'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _review(SurveyEntity s, String action) async {
    String? notes;
    if (action == 'approve') {
      final confirmed = await showGeneralDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Tutup',
        barrierColor: Colors.black.withValues(alpha: 0.45),
        transitionDuration: AppMotion.resolveDuration(
          context,
          AppMotion.popupDuration,
        ),
        pageBuilder: (_, _, _) => Center(
          child: _SurveyApproveConfirmDialog(survey: s),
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
    } else if (action == 'reject') {
      notes = await showGeneralDialog<String>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Tutup',
        barrierColor: Colors.black.withValues(alpha: 0.45),
        transitionDuration: AppMotion.resolveDuration(
          context,
          AppMotion.popupDuration,
        ),
        pageBuilder: (_, _, _) => const Center(child: _SurveyRejectDialog()),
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
      if (notes == null || notes.isEmpty || !mounted) return;
    }

    try {
      final msg = await _reviewSurvey(
        id: s.id,
        action: action,
        reviewerNotes: notes,
      );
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

  static const List<(String, String)> _statusFilters = [
    ('pending', 'Menunggu'),
    ('review', 'Sedang Ditinjau'),
    ('all', 'Semua'),
    ('approved', 'Diterima'),
    ('rejected', 'Ditolak'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHero(),
            BlocBuilder<SurveysBloc, SurveysState>(
              bloc: _bloc,
              builder: (_, state) {
                final pendingCount = state.surveys
                    .where((s) => s.status == 'pending')
                    .length;
                return Container(
                  key: _tourFilterKey,
                  child: SurveyFilterPanel(
                    controller: _searchCtrl,
                    hint: 'Cari proyek atau nama surveyor...',
                    filters: _statusFilters,
                    selected: _selectedStatus,
                    pillStyle: true,
                    badgeCounts: pendingCount > 0
                        ? {'pending': pendingCount}
                        : const {},
                    onTextChanged: () => setState(() {}),
                    onSubmit: _load,
                    onClear: () {
                      _searchCtrl.clear();
                      setState(() {});
                      _load();
                    },
                    onSelect: (status) {
                      if (status == _selectedStatus) return;
                      final oldIdx = _statusFilters.indexWhere(
                        (e) => e.$1 == _selectedStatus,
                      );
                      final newIdx = _statusFilters.indexWhere(
                        (e) => e.$1 == status,
                      );
                      setState(() {
                        _tabDirection = newIdx >= oldIdx ? 1 : -1;
                        _selectedStatus = status;
                      });
                      _load();
                    },
                  ),
                );
          },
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
                              child.key == ValueKey('approvals_tab_$_selectedStatus');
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
                          key: ValueKey('approvals_tab_$_selectedStatus'),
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
    if (state.loading && state.surveys.isEmpty) {
      return const Padding(
        key: ValueKey('approvals_skeleton'),
        padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: AppShimmerSkeleton(itemCount: 3),
      );
    }
    if (state.error != null && state.surveys.isEmpty) {
      return Padding(
        key: const ValueKey('approvals_error'),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: AppErrorCard(
          message: state.error!,
          onRetry: _load,
        ),
      );
    }
    if (state.surveys.isEmpty) {
      return Padding(
        key: const ValueKey('approvals_empty'),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.fact_check_outlined,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada data survei',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedStatus == 'all'
                  ? 'Semua pengajuan survei lokasi akan tampil di sini.'
                  : 'Tidak ada survei pada kategori ini.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ],
        ),
      );
    }
    return Column(
      key: ValueKey('approvals_list_${state.surveys.length}_$_selectedStatus'),
      children: [
        for (var i = 0; i < state.surveys.length; i++)
          _buildCard(state.surveys[i], i),
      ],
    );
  }

  /// Item daftar validasi datar putih bersih: avatar surveyor, spesifikasi fisik lahan, dan aksi tinjau.
  Widget _buildCard(SurveyEntity s, int index) {
    final canApprove = AccessControl.canPermission(
      AppPermissions.siteSurveysApprove,
    );
    final canReview =
        canApprove && (s.status == 'pending' || s.status == 'review');
    final accent = surveyStatusColor(s.status);
    final initial = s.surveyorName.trim().isEmpty
        ? '?'
        : s.surveyorName.trim()[0].toUpperCase();

    return StaggeredEntrance(
      index: index,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: SpringPressButton(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showSurveyDetailSheet(
            context,
            survey: s,
            fetchSurveyDetail: _fetchSurveyDetail,
            onOpenDocument: _downloadAttachment,
            actionsBuilder: canReview
                ? (sheetCtx, current) => [
                    Row(
                      children: [
                        Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(sheetCtx);
                                _review(current, 'reject');
                              },
                              icon: const Icon(Icons.close_rounded, size: 17),
                              label: const Text(
                                'Tolak',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFDC2626),
                                side: const BorderSide(
                                  color: Color(0xFFFECACA),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(sheetCtx);
                                _review(
                                  current,
                                  current.status == 'pending'
                                      ? 'start_review'
                                      : 'approve',
                                );
                              },
                              icon: Icon(
                                current.status == 'pending'
                                    ? Icons.fact_check_outlined
                                    : Icons.verified_rounded,
                                size: 17,
                              ),
                              label: Text(
                                current.status == 'pending'
                                    ? 'Mulai Tinjau'
                                    : 'Terima',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: current.status == 'pending'
                                    ? const Color(0xFF1D4ED8)
                                    : AppColors.success,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ]
                  : null,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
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
                      color: accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                SurveyDocumentsStrip(
                  survey: s,
                  onOpenDocument: _downloadAttachment,
                ),
              ],
              if (canReview) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _review(s, 'reject'),
                        child: Container(
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Color(0xFFDC2626),
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Tolak',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _review(
                          s,
                          s.status == 'pending' ? 'start_review' : 'approve',
                        ),
                        child: Container(
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: s.status == 'pending'
                                ? AppColors.primary
                                : AppColors.success,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                s.status == 'pending'
                                    ? Icons.fact_check_outlined
                                    : Icons.verified_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.status == 'pending'
                                    ? 'Mulai Tinjau'
                                    : 'Terima',
                                style: const TextStyle(
                                  fontSize: 12.5,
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

  /// Header putih bersih tanpa strip angka di bawahnya agar fokus ke filter & daftar.
  Widget _buildHero() {
    return Container(
      key: _tourHeaderKey,
      child: ProgressModernHeader(
        eyebrow: '',
        title: 'Validasi Survei',
        backButtonKey: const Key('survey_approvals_back_button'),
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
            const SizedBox(width: 6),
            Container(
              key: _tourRefreshKey,
              child: SpringPressButton(
                key: const Key('survey_approvals_refresh_button'),
                borderRadius: BorderRadius.circular(12),
                onTap: _load,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.primary,
                    size: 19,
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

class _SurveyApproveConfirmDialog extends StatelessWidget {
  final SurveyEntity survey;

  const _SurveyApproveConfirmDialog({required this.survey});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.verified_rounded,
              size: 20,
              color: Color(0xFF1D4ED8),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Terima Survei Ini?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        'Laporan survei untuk proyek "${survey.projectName}" oleh ${survey.surveyorName} akan disetujui dan diteruskan.',
        style: const TextStyle(
          fontSize: 13,
          height: 1.45,
          color: AppColors.muted,
        ),
      ),
      actions: [
        SpringPressButton(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.pop(context, false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Text(
              'Batal',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ),
        ),
        SpringPressButton(
          key: const Key('survey_approve_confirm_button'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.pop(context, true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Ya, Terima',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SurveyRejectDialog extends StatefulWidget {
  const _SurveyRejectDialog();

  @override
  State<_SurveyRejectDialog> createState() => _SurveyRejectDialogState();
}

class _SurveyRejectDialogState extends State<_SurveyRejectDialog> {
  static const List<String> _quickReasons = [
    'Foto kurang jelas',
    'Data lahan belum lengkap',
    'Keterangan kurang detail',
  ];

  final _ctrl = TextEditingController();
  bool _showEmptyError = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _applyReason(String reason) {
    final current = _ctrl.text.trim();
    if (!current.toLowerCase().contains(reason.toLowerCase())) {
      _ctrl.text = current.isEmpty ? reason : '$current, $reason';
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    }
    if (_showEmptyError) {
      setState(() => _showEmptyError = false);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.edit_note_rounded,
                    size: 20,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Catatan Revisi Survei',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < _quickReasons.length; i++)
                  ActionChip(
                    key: Key('survey_reject_reason_$i'),
                    label: Text(
                      _quickReasons[i],
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onPressed: () => _applyReason(_quickReasons[i]),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('survey_reject_notes_field'),
              controller: _ctrl,
              maxLines: 3,
              autofocus: true,
              onChanged: (_) {
                if (_showEmptyError && _ctrl.text.trim().isNotEmpty) {
                  setState(() => _showEmptyError = false);
                }
              },
              decoration: surveyInputDecoration(
                'Alasan penolakan / revisi',
                icon: Icons.chat_bubble_outline_rounded,
                required: true,
              ).copyWith(
                errorText: _showEmptyError
                    ? 'Alasan penolakan wajib diisi'
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SpringPressButton(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SpringPressButton(
                    key: const Key('survey_reject_confirm_button'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      final trimmed = _ctrl.text.trim();
                      if (trimmed.isEmpty) {
                        setState(() => _showEmptyError = true);
                        return;
                      }
                      Navigator.pop(context, trimmed);
                    },
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Kirim Revisi',
                        style: TextStyle(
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
    );
  }
}

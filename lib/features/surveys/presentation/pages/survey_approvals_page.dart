import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/survey_entity.dart';
import '../../domain/use_cases/fetch_survey_detail_use_case.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';
import '../../domain/use_cases/review_survey_use_case.dart';
import '../blocs/surveys_bloc.dart';
import '../blocs/surveys_state.dart';
import '../widgets/survey_modern_widgets.dart';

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
  String _selectedStatus = 'pending';

  @override
  void initState() {
    super.initState();
    _bloc = SurveysBloc(GetSurveysUseCase(_repo));
    _load();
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
    if (action == 'reject') {
      notes = await showDialog<String>(
        context: context,
        builder: (_) => const _SurveyRejectDialog(),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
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

  static const List<(String, String)> _statusFilters = [
    ('pending', 'Menunggu'),
    ('review', 'Sedang Ditinjau'),
    ('approved', 'Diterima'),
    ('rejected', 'Ditolak'),
    ('all', 'Semua'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ProgressRichBackdrop(
            assetPath: 'assets/images/validation_backdrop.jpg',
            vivid: true,
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHero(),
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
                        SurveyFilterPanel(
                          controller: _searchCtrl,
                          hint: 'Cari proyek atau nama surveyor...',
                          filters: _statusFilters,
                          selected: _selectedStatus,
                          onTextChanged: () => setState(() {}),
                          onSubmit: _load,
                          onClear: () {
                            _searchCtrl.clear();
                            setState(() {});
                            _load();
                          },
                          onSelect: (status) {
                            setState(() => _selectedStatus = status);
                            _load();
                          },
                        ),
                        const SizedBox(height: 12),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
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
        ],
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
      return const AppLoadingSkeleton(
        key: ValueKey('approvals_skeleton'),
        itemCount: 3,
      );
    }
    if (state.error != null && state.surveys.isEmpty) {
      return AppErrorCard(
        key: const ValueKey('approvals_error'),
        message: state.error!,
        onRetry: _load,
      );
    }
    if (state.surveys.isEmpty) {
      return Container(
        key: const ValueKey('approvals_empty'),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD6E3F4)),
        ),
        child: const Center(
          child: Text(
            'Tidak ada survei pada filter ini.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    return Column(
      key: ValueKey('approvals_list_${state.surveys.length}_$_selectedStatus'),
      children: [
        for (var i = 0; i < state.surveys.length; i++)
          ProgressRevealItem(index: i, child: _buildCard(state.surveys[i])),
      ],
    );
  }

  /// Kartu validasi: garis aksen status, avatar surveyor, spesifikasi fisik lahan (Luas/Elevasi/Tanah/Kontur), dan aksi tinjau.
  Widget _buildCard(SurveyEntity s) {
    final canReview = s.status == 'pending' || s.status == 'review';
    final accent = surveyStatusColor(s.status);
    final initial = s.surveyorName.trim().isEmpty
        ? '?'
        : s.surveyorName.trim()[0].toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141E3A8A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => showSurveyDetailSheet(
                  context,
                  survey: s,
                  fetchSurveyDetail: _fetchSurveyDetail,
                  onOpenDocument: _downloadAttachment,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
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
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                      if (s.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Catatan revisi: ${s.notes}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                      if (s.documents.isNotEmpty &&
                          AppServices.isInitialized) ...[
                        const SizedBox(height: 10),
                        SurveyDocumentsStrip(
                          survey: s,
                          onOpenDocument: _downloadAttachment,
                        ),
                      ],
                      if (canReview) ...[
                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFE3ECF8)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            ProgressTapScale(
                              child: TextButton.icon(
                                onPressed: () => _review(s, 'reject'),
                                icon: const Icon(Icons.close_rounded, size: 16),
                                label: const Text(
                                  'Tolak',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (s.status == 'pending')
                              ProgressTapScale(
                                child: ElevatedButton.icon(
                                  onPressed: () => _review(s, 'start_review'),
                                  icon: const Icon(
                                    Icons.fact_check_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Mulai Tinjau',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1E3A8A),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            if (s.status == 'review')
                              ProgressTapScale(
                                child: ElevatedButton.icon(
                                  onPressed: () => _review(s, 'approve'),
                                  icon: const Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Terima',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.success,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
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
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 5,
              child: ColoredBox(color: accent),
            ),
          ],
        ),
      ),
    );
  }

  /// Header identik halaman Survei Lokasi + ringkasan jumlah survei per status.
  Widget _buildHero() {
    int count(String st) =>
        _bloc.state.surveys.where((s) => s.status == st).length;
    Widget stat(String label, int value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      children: [
        ProgressModernHeader(
          eyebrow: 'PERSETUJUAN',
          title: 'Validasi Survei Lokasi',
          backButtonKey: const Key('survey_approvals_back_button'),
          onBack: () => Navigator.maybePop(context),
          solidCard: true,
          trailing: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: ProgressRevealItem(
            index: 1,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD6E3F4)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0B1E3A8A),
                    blurRadius: 14,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  stat('Menunggu', count('pending'), AppColors.warning),
                  const SizedBox(width: 6),
                  stat(
                    'Sedang Ditinjau',
                    count('review'),
                    const Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 6),
                  stat('Diterima', count('approved'), AppColors.success),
                  const SizedBox(width: 6),
                  stat('Ditolak', count('rejected'), AppColors.danger),
                ],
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
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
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
            const SizedBox(height: 14),
            TextField(
              key: const Key('survey_reject_notes_field'),
              controller: _ctrl,
              maxLines: 3,
              autofocus: true,
              decoration: surveyInputDecoration(
                'Alasan penolakan / revisi',
                icon: Icons.chat_bubble_outline_rounded,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.muted,
                      side: const BorderSide(color: Color(0xFFD6E3F4)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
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
                  flex: 2,
                  child: ElevatedButton(
                    key: const Key('survey_reject_confirm_button'),
                    onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Tolak & Kirim Revisi',
                      style: TextStyle(fontWeight: FontWeight.w700),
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

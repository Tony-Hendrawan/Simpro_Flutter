import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/models/survey_model.dart';
import '../../data/repositories/surveys_repository.dart';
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

  List<SurveyModel> _surveys = const [];
  String _selectedStatus = '';
  bool _photoRequired = false;
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  static const _statusFilters = [
    ('', 'Semua'),
    ('draft', 'Draf'),
    ('pending', 'Menunggu'),
    ('review', 'Sedang Ditinjau'),
    ('approved', 'Diterima'),
    ('rejected', 'Ditolak'),
  ];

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
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _repo.fetchSurveys(
        status: _selectedStatus,
        search: _searchCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _surveys = res.surveys;
        _photoRequired = res.photoRequired;
        _fromCache = res.fromCache;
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

  Future<void> _openSurveyForm({SurveyModel? existing}) async {
    List<ProjectModel> projects = const [];
    try {
      projects = (await _projectsRepo.fetchProjects())
          .projects
          .where((p) => p.status != 'selesai' && p.status != 'tertunda')
          .toList();
    } catch (_) {
      projects = ((await _projectsRepo.readCached())?.projects ?? const [])
          .where((p) => p.status != 'selesai' && p.status != 'tertunda')
          .toList();
    }

    if (!mounted) return;
    final outcome = await showModalBottomSheet<EnqueueOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66091020),
      builder: (sheetCtx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: Color(0xFFD6E3F4), width: 1.2),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: SurveySubmissionForm(
              repo: _repo,
              projects: projects,
              photoRequired: _photoRequired,
              existing: existing,
              showSheetChrome: true,
              onCancel: () => Navigator.pop(sheetCtx),
              onSaved: (res) => Navigator.pop(sheetCtx, res),
            ),
          ),
        ),
      ),
    );

    if (outcome != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor: outcome.status == EnqueueStatus.syncedImmediately
              ? AppColors.success
              : AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (outcome.status == EnqueueStatus.syncedImmediately) {
        unawaited(_load());
      }
    }
  }

  Future<void> _submitDraft(SurveyModel s) async {
    final outcome = await _repo.submitDraft(
      s.id,
      label: 'Ajukan Survei — ${s.projectName}',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(outcome.message),
        backgroundColor: outcome.status == EnqueueStatus.rejectedByServer
            ? AppColors.danger
            : (outcome.status == EnqueueStatus.syncedImmediately
                ? AppColors.success
                : AppColors.warning),
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (outcome.status == EnqueueStatus.syncedImmediately) {
      unawaited(_load());
    }
  }

  Future<void> _confirmDelete(SurveyModel s) async {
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
      final msg = await _repo.deleteSurvey(s.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  bool _canEditSurvey(SurveyModel s) {
    if (s.status != 'draft' && s.status != 'rejected') return false;
    final user =
        AppServices.isInitialized ? AppServices.instance.currentUser : null;
    final isAuthor = user != null && s.userId != null && s.userId == user.id;
    return AccessControl.isOwner ||
        AccessControl.canPermission(AppPermissions.siteSurveysEdit) ||
        (isAuthor && AccessControl.canPermission(AppPermissions.siteSurveysCreate));
  }

  bool get _canDeleteSurvey =>
      AccessControl.isOwner &&
      AccessControl.canPermission(AppPermissions.siteSurveysDelete);

  void _openDetail(SurveyModel s) {
    showSurveyDetailSheet(
      context,
      survey: s,
      repo: _repo,
      actionsBuilder: (sheetCtx, current) {
        final canEdit = _canEditSurvey(current);
        final canSubmit =
            (current.status == 'draft' || current.status == 'rejected') &&
                (canEdit ||
                    AccessControl.canPermission(AppPermissions.siteSurveysCreate));
        return [
          if (canEdit)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheetCtx);
                _openSurveyForm(existing: current);
              },
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Ubah / Revisi'),
            ),
          if (canSubmit)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(sheetCtx);
                _submitDraft(current);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Ajukan Peninjauan'),
            ),
          if (_canDeleteSurvey)
            TextButton.icon(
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

  @override
  Widget build(BuildContext context) {
    final canCreate =
        AccessControl.canPermission(AppPermissions.siteSurveysCreate);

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
                ProgressModernHeader(
                  eyebrow: 'LAPANGAN',
                  title: 'Survei Lokasi',
                  backButtonKey: const Key('surveys_back_button'),
                  onBack: () => Navigator.maybePop(context),
                  solidCard: true,
                  trailing: canCreate ? _buildCreateButton() : null,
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
                        _buildFilterPanel(),
                        const SizedBox(height: 12),
                        _buildOutboxBanner(),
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
    if (_loading && _surveys.isEmpty) {
      return const AppLoadingSkeleton(
        key: ValueKey('surveys_skeleton'),
        itemCount: 3,
      );
    }
    if (_error != null && _surveys.isEmpty) {
      return AppErrorCard(
        key: const ValueKey('surveys_error'),
        message: _error!,
        onRetry: _load,
      );
    }
    if (_surveys.isEmpty) {
      return Container(
        key: const ValueKey('surveys_empty'),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD6E3F4)),
        ),
        child: const Center(
          child: Text(
            'Belum ada data survei lokasi.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    return Column(
      key: ValueKey('surveys_list_${_surveys.length}_$_selectedStatus'),
      children: [
        for (var i = 0; i < _surveys.length; i++)
          ProgressRevealItem(index: i, child: _buildSurveyCard(_surveys[i])),
      ],
    );
  }

  /// Tombol ajukan survei bergaya navy modern di header.
  Widget _buildCreateButton() {
    return ProgressTapScale(
      child: Tooltip(
        message: 'Ajukan Survei',
        child: Material(
          key: const Key('surveys_create_button'),
          color: const Color(0xFF1E3A8A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => _openSurveyForm(),
            child: const SizedBox(
              width: 40,
              height: 38,
              child: Icon(
                Icons.add_location_alt_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Panel kaca berisi pencarian dan filter status survei.
  Widget _buildFilterPanel() {
    return SurveyFilterPanel(
      controller: _searchCtrl,
      hint: 'Cari proyek, jenis tanah, atau keterangan...',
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
      footer: _fromCache
          ? const Text(
              'Menampilkan daftar tersimpan (offline)',
              style: TextStyle(fontSize: 11, color: AppColors.warning),
            )
          : null,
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
              const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.warning),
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

  Widget _buildSurveyCard(SurveyModel s) {
    final canEdit = _canEditSurvey(s);
    final canSubmit = s.status == 'draft' || s.status == 'rejected';
    final canDelete = _canDeleteSurvey;

    return SurveyCardShell(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDetail(s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.projectName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.loose,
                  child: SurveyStatusBadge(status: s.status),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${s.surveyorName} · ${s.surveyDate}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            if (s.landCondition.isNotEmpty ||
                s.areaSize != null ||
                s.elevation != null) ...[
              const SizedBox(height: 6),
              Text(
                [
                  if (s.landCondition.isNotEmpty) 'Kondisi: ${s.landCondition}',
                  if (s.areaSize != null)
                    'Luas: ${formatSurveyMetric(s.areaSize, unit: 'm²')}',
                  if (s.elevation != null)
                    'Elevasi: ${formatSurveyMetric(s.elevation, unit: 'mdpl')}',
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppColors.ink),
              ),
            ],
            if ((s.accessibility ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Keterangan: ${s.accessibility}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
            if (s.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Catatan peninjau: ${s.notes}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
              ),
            ],
            if (s.documents.isNotEmpty && AppServices.isInitialized) ...[
              const SizedBox(height: 10),
              SurveyDocumentsStrip(survey: s),
            ],
            if (canEdit || canSubmit || canDelete) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (canDelete)
                    TextButton.icon(
                      key: Key('survey_delete_${s.id}'),
                      onPressed: () => _confirmDelete(s),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text(
                        'Hapus',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  if (canEdit)
                    TextButton.icon(
                      key: Key('survey_edit_${s.id}'),
                      onPressed: () => _openSurveyForm(existing: s),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text(
                        'Ubah / Revisi',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  if (canSubmit)
                    TextButton.icon(
                      key: Key('survey_submit_${s.id}'),
                      onPressed: () => _submitDraft(s),
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: const Text(
                        'Ajukan Peninjauan',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/models/survey_model.dart';
import '../../data/repositories/surveys_repository.dart';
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
    ('draft', 'Draft'),
    ('pending', 'Diajukan'),
    ('review', 'Review'),
    ('approved', 'Disetujui'),
    ('rejected', 'Revisi'),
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

  Future<void> _openCreateSheet() async {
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
      builder: (_) => _SurveyCreateSheet(
        repo: _repo,
        projects: projects,
        photoRequired: _photoRequired,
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
    try {
      final msg = await _repo.submitDraft(s.id);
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

  /// Tombol tambah survei bergaya navy modern di header.
  Widget _buildCreateButton() {
    return ProgressTapScale(
      child: Tooltip(
        message: 'Buat Survei',
        child: Material(
          key: const Key('surveys_create_button'),
          color: const Color(0xFF1E3A8A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: _openCreateSheet,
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
      hint: 'Cari proyek, jenis tanah, atau akses...',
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
    return SurveyCardShell(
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
          if (s.landCondition.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Kondisi: ${s.landCondition}'
              '${s.areaSize != null ? ' · Luas: ${s.areaSize}' : ''}'
              '${s.elevation != null ? ' · Elevasi: ${s.elevation} m' : ''}',
              style: const TextStyle(fontSize: 12, color: AppColors.ink),
            ),
          ],
          if ((s.accessibility ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Akses: ${s.accessibility}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
          if (s.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Catatan reviewer: ${s.notes}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
            ),
          ],
          if (s.documents.isNotEmpty && AppServices.isInitialized) ...[
            const SizedBox(height: 10),
            SurveyDocumentsStrip(survey: s),
          ],
          if (s.status == 'draft' || s.status == 'rejected') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _submitDraft(s),
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text(
                  'Ajukan Review',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SurveyCreateSheet extends StatefulWidget {
  final SurveysRepository repo;
  final List<ProjectModel> projects;
  final bool photoRequired;

  const _SurveyCreateSheet({
    required this.repo,
    required this.projects,
    required this.photoRequired,
  });

  @override
  State<_SurveyCreateSheet> createState() => _SurveyCreateSheetState();
}

class _SurveyCreateSheetState extends State<_SurveyCreateSheet> {
  static const int _maxAttachments = 10;
  final _formKey = GlobalKey<FormState>();
  final _newProjectCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _elevCtrl = TextEditingController();
  static const List<String> _soilOptions = [
    'Tanah Lempung/Liat',
    'Tanah Berpasir',
    'Tanah Berbatu',
    'Tanah Gambut',
    'Tanah Humus',
    'Tanah Kapur',
    'Tanah Campuran',
  ];
  static const List<String> _contourOptions = [
    'Datar',
    'Landai',
    'Bergelombang',
    'Miring',
    'Curam',
    'Berbukit',
  ];
  String _soil = _soilOptions.first;
  String _contour = _contourOptions.first;
  final _accessCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _photos = [];

  int? _selectedProjectId;
  bool _createNewProject = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedProjectId =
        widget.projects.isNotEmpty ? widget.projects.first.id : null;
    _createNewProject = widget.projects.isEmpty;
  }

  @override
  void dispose() {
    _newProjectCtrl.dispose();
    _areaCtrl.dispose();
    _elevCtrl.dispose();
    _accessCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImages({required bool camera}) async {
    if (_photos.length >= _maxAttachments) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 10 lampiran survei per pengajuan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    try {
      if (camera) {
        final img = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1600,
        );
        if (!mounted) return;
        if (img != null) setState(() => _photos.add(img));
      } else {
        final imgs = await _picker.pickMultiImage(
          imageQuality: 80,
          maxWidth: 1600,
        );
        if (!mounted) return;
        if (imgs.isNotEmpty) {
          final remaining = _maxAttachments - _photos.length;
          setState(() => _photos.addAll(imgs.take(remaining)));
          if (imgs.length > remaining) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Sebagian lampiran dilewati karena batas maksimal 10 file.'),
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
          content: Text('Gagal mengambil lampiran: $e'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _submit(String submitType) async {
    if (!_formKey.currentState!.validate()) return;
    if (submitType == 'pending' && widget.photoRequired && _photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lampirkan minimal 1 foto lokasi sebelum mengajukan review.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final useNewProject = _createNewProject || widget.projects.isEmpty;
    final projectId = useNewProject ? null : _selectedProjectId;
    final newProjectName = useNewProject ? _newProjectCtrl.text.trim() : null;
    final projectName = (newProjectName != null && newProjectName.isNotEmpty)
        ? newProjectName
        : (widget.projects.where((p) => p.id == projectId).firstOrNull?.name ??
            'Survei Proyek');

    final apiFiles = <ApiFile>[];
    for (final x in _photos.take(_maxAttachments)) {
      apiFiles.add(
        ApiFile(
          field: 'documents[]',
          path: x.path,
          filename: x.name,
          bytes: kIsWeb ? await x.readAsBytes() : null,
        ),
      );
    }

    final outcome = await widget.repo.createSurvey(
      label:
          '${submitType == 'pending' ? 'Survei' : 'Draf Survei'} — $projectName',
      projectId: projectId,
      newProjectName: newProjectName,
      areaSize: double.tryParse(_areaCtrl.text.trim()),
      elevation: double.tryParse(_elevCtrl.text.trim()),
      soilType: _soil,
      contour: _contour,
      accessibility: _accessCtrl.text,
      submitType: submitType,
      files: apiFiles,
    );

    if (!mounted) return;
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    Navigator.pop(context, outcome);
  }

  /// Kartu seksi dengan animasi masuk halus bertahap.
  Widget _section(int index, Widget child) =>
      ProgressRevealItem(index: index, child: child);

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.add_location_alt_rounded,
            size: 20,
            color: Color(0xFF1E3A8A),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Input Survei Lokasi',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Catat kondisi lahan dan lampirkan foto lokasi',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
        Material(
          color: const Color(0xFFF1F5FB),
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('survey_sheet_close_button'),
            customBorder: const CircleBorder(),
            onTap: _saving ? null : () => Navigator.pop(context),
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.muted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProjectField(bool useNewProject) {
    final Widget field = useNewProject
        ? TextFormField(
            key: const ValueKey('survey_new_project'),
            controller: _newProjectCtrl,
            decoration: surveyInputDecoration(
              'Nama Proyek Baru',
              icon: Icons.edit_location_alt_outlined,
            ),
            validator: (v) {
              final val = (v ?? '').trim();
              if (val.length < 3) return 'Minimal 3 karakter';
              if (!RegExp(r'^[A-Za-z0-9\s\-\.\,\/]+$').hasMatch(val)) {
                return 'Gunakan huruf, angka, spasi, -, ., ,, atau /';
              }
              return null;
            },
          )
        : SurveyDropdownField<int>(
            key: const ValueKey('survey_project_dropdown'),
            label: 'Pilih Proyek',
            icon: Icons.apartment_rounded,
            value: safeDropdownValue<int>(
              _selectedProjectId,
              widget.projects.map((p) => p.id),
            ),
            options: widget.projects.map((p) => p.id).toList(),
            labelOf: (id) {
              final p = widget.projects.firstWhere((e) => e.id == id);
              return '${p.code} — ${p.name}';
            },
            onChanged: (v) => setState(() => _selectedProjectId = v),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.projects.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F8FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD6E3F4)),
            ),
            child: Material(
              color: Colors.transparent,
              child: SwitchListTile(
                key: const Key('survey_new_project_switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeThumbColor: const Color(0xFF1E3A8A),
                title: const Text(
                  'Buat Proyek Perencanaan Baru',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                value: _createNewProject,
                onChanged: (v) => setState(() => _createNewProject = v),
              ),
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: field,
          ),
        ),
      ],
    );
  }

  Widget _buildAttachmentArea() {
    ButtonStyle outlined() => OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1E3A8A),
          side: const BorderSide(color: Color(0xFFBFD3EE)),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ProgressTapScale(
                child: OutlinedButton.icon(
                  style: outlined(),
                  onPressed: () => _pickImages(camera: true),
                  icon: const Icon(Icons.camera_alt_outlined, size: 17),
                  label: const Text(
                    'Foto',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ProgressTapScale(
                child: OutlinedButton.icon(
                  style: outlined(),
                  onPressed: () => _pickImages(camera: false),
                  icon: const Icon(Icons.attach_file_rounded, size: 17),
                  label: Text(
                    'Lampiran (${_photos.length}/$_maxAttachments)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _photos.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < _photos.length; i++)
                        InputChip(
                          backgroundColor: const Color(0xFFEFF6FF),
                          side: const BorderSide(color: Color(0xFFD6E3F4)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          label: Text(
                            _photos[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onDeleted: () =>
                              setState(() => _photos.removeAt(i)),
                        ),
                    ],
                  ),
                ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: widget.photoRequired && _photos.isEmpty
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Text(
                    'Catatan kebijakan: Pengajuan review mewajibkan minimal 1 foto/dokumen lokasi.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF92400E)),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _buildActions() {
    return Row(
      children: [
        Expanded(
          child: ProgressTapScale(
            child: OutlinedButton(
              key: const Key('survey_save_draft_button'),
              onPressed: _saving ? null : () => _submit('draft'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1E3A8A),
                side: const BorderSide(color: Color(0xFFBFD3EE)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Simpan Draf',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ProgressTapScale(
            child: ElevatedButton.icon(
              key: const Key('survey_submit_button'),
              onPressed: _saving ? null : () => _submit('pending'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 16),
              label: const Text(
                'Ajukan Review',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final useNewProject = _createNewProject || widget.projects.isEmpty;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(
              color: Color(0xFFD6E3F4),
              width: 1.2,
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6E3F4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                _section(0, _buildHeader()),
                const SizedBox(height: 16),
                _section(1, _buildProjectField(useNewProject)),
                const SizedBox(height: 10),
                _section(
                  2,
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: surveyInputDecoration(
                            'Luas Lahan (m2 / Ha)',
                            icon: Icons.square_foot_rounded,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _elevCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: surveyInputDecoration(
                            'Elevasi (mdpl)',
                            icon: Icons.terrain_rounded,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _section(
                  3,
                  SurveyDropdownField<String>(
                    key: const Key('survey_soil_dropdown'),
                    label: 'Jenis Tanah',
                    icon: Icons.layers_rounded,
                    value: _soil,
                    options: _soilOptions,
                    labelOf: (v) => v,
                    onChanged: (v) => setState(() => _soil = v ?? _soil),
                  ),
                ),
                const SizedBox(height: 10),
                _section(
                  4,
                  SurveyDropdownField<String>(
                    key: const Key('survey_contour_dropdown'),
                    label: 'Kontur Lahan',
                    icon: Icons.landscape_rounded,
                    value: _contour,
                    options: _contourOptions,
                    labelOf: (v) => v,
                    onChanged: (v) =>
                        setState(() => _contour = v ?? _contour),
                  ),
                ),
                const SizedBox(height: 10),
                _section(
                  5,
                  TextFormField(
                    controller: _accessCtrl,
                    maxLines: 2,
                    decoration: surveyInputDecoration(
                      'Aksesibilitas & Catatan Lapangan',
                      icon: Icons.route_rounded,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _section(6, _buildAttachmentArea()),
                const SizedBox(height: 16),
                _section(6, _buildActions()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

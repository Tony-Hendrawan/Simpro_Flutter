import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../domain/entities/survey_attachment.dart';
import '../../domain/entities/survey_entity.dart';
import '../../domain/entities/survey_mutation_result.dart';
import '../../domain/entities/survey_submission.dart';
import '../../domain/use_cases/create_survey_use_case.dart';
import '../../domain/use_cases/submit_survey_draft_use_case.dart';
import '../../domain/use_cases/update_survey_use_case.dart';
import 'survey_modern_widgets.dart';

/// Form terintegrasi untuk pengajuan survei baru (`POST /site-surveys`) maupun
/// revisi/edit draf/penolakan (`PUT /site-surveys/{id}`), mendukung sinkronisasi Outbox offline.
class SurveySubmissionForm extends StatefulWidget {
  final CreateSurveyUseCase createSurvey;
  final SubmitSurveyDraftUseCase submitDraft;
  final UpdateSurveyUseCase updateSurvey;
  final List<ProjectModel> projects;
  final bool photoRequired;
  final SurveyEntity? existing;
  final ValueChanged<SurveyMutationResult> onSaved;
  final bool showSheetChrome;
  final VoidCallback? onCancel;

  const SurveySubmissionForm({
    super.key,
    required this.createSurvey,
    required this.submitDraft,
    required this.updateSurvey,
    required this.projects,
    required this.photoRequired,
    this.existing,
    required this.onSaved,
    this.showSheetChrome = true,
    this.onCancel,
  });

  @override
  State<SurveySubmissionForm> createState() => _SurveySubmissionFormState();
}

class _SurveySubmissionFormState extends State<SurveySubmissionForm> {
  static const int _maxAttachments = 10;
  static const List<String> _defaultSoilOptions = [
    'Tanah Lempung/Liat',
    'Tanah Keras/Padas',
    'Tanah Berpasir',
    'Tanah Berbatu',
    'Tanah Gambut',
    'Tanah Humus',
    'Tanah Kapur',
    'Tanah Campuran',
  ];
  static const List<String> _defaultContourOptions = [
    'Datar',
    'Landai',
    'Bergelombang',
    'Miring',
    'Miring / Berbukit',
    'Curam',
    'Berbukit',
  ];
  static const List<(String, String)> _areaSuggestions = [
    ('100 m²', '100'),
    ('250 m²', '250'),
    ('500 m²', '500'),
    ('1.000 m²', '1000'),
    ('2.500 m²', '2500'),
    ('5.000 m²', '5000'),
  ];
  static const List<(String, String)> _elevationSuggestions = [
    ('0 mdpl', '0'),
    ('25 mdpl', '25'),
    ('100 mdpl', '100'),
    ('300 mdpl', '300'),
    ('700 mdpl', '700'),
  ];
  static const List<String> _projectPrefixSuggestions = [
    'Pembangunan ',
    'Renovasi ',
    'Survei Lahan ',
    'Gudang ',
  ];
  static const List<String> _accessibilitySuggestions = [
    'Akses truk logistik lancar',
    'Jalan masuk cor beton',
    'Listrik & air tersedia',
    'Perlu perataan lahan',
    'Area bebas banjir',
  ];

  final _formKey = GlobalKey<FormState>();
  final _newProjectCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _elevCtrl = TextEditingController();
  final _accessCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _photos = [];

  late String _soil;
  late String _contour;
  late List<String> _soilOptions;
  late List<String> _contourOptions;
  int? _selectedProjectId;
  bool _createNewProject = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;
  int get _existingDocsCount => widget.existing?.documents.length ?? 0;
  int get _remainingSlots =>
      (_maxAttachments - _existingDocsCount).clamp(0, _maxAttachments);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _soilOptions = List<String>.from(_defaultSoilOptions);
    _contourOptions = List<String>.from(_defaultContourOptions);

    if (e != null) {
      if ((e.soilType ?? '').isNotEmpty && !_soilOptions.contains(e.soilType)) {
        _soilOptions.insert(0, e.soilType!);
      }
      if ((e.contour ?? '').isNotEmpty &&
          !_contourOptions.contains(e.contour)) {
        _contourOptions.insert(0, e.contour!);
      }
      _soil = (e.soilType ?? '').isNotEmpty ? e.soilType! : _soilOptions.first;
      _contour = (e.contour ?? '').isNotEmpty
          ? e.contour!
          : _contourOptions.first;
      if (e.areaSize != null) {
        _areaCtrl.text = e.areaSize == e.areaSize!.roundToDouble()
            ? '${e.areaSize!.toInt()}'
            : '${e.areaSize}';
      }
      if (e.elevation != null) {
        _elevCtrl.text = e.elevation == e.elevation!.roundToDouble()
            ? '${e.elevation!.toInt()}'
            : '${e.elevation}';
      }
      _accessCtrl.text = e.accessibility ?? '';
      _selectedProjectId =
          e.projectId ??
          (widget.projects.isNotEmpty ? widget.projects.first.id : null);
      _createNewProject = false;
    } else {
      _soil = _soilOptions.first;
      _contour = _contourOptions.first;
      _selectedProjectId = widget.projects.isNotEmpty
          ? widget.projects.first.id
          : null;
      _createNewProject = widget.projects.isEmpty;
    }
  }

  @override
  void dispose() {
    _newProjectCtrl.dispose();
    _areaCtrl.dispose();
    _elevCtrl.dispose();
    _accessCtrl.dispose();
    super.dispose();
  }

  List<ProjectModel> get _selectableProjects {
    final list = List<ProjectModel>.from(widget.projects);
    final e = widget.existing;
    if (e != null &&
        e.projectId != null &&
        !list.any((p) => p.id == e.projectId)) {
      list.insert(
        0,
        ProjectModel(
          id: e.projectId!,
          code: e.projectCode.isNotEmpty ? e.projectCode : '#${e.projectId}',
          name: e.projectName,
          location: e.projectLocation.isNotEmpty ? e.projectLocation : '-',
          clientName: '-',
          progress: 0,
          status: 'aktif',
          manager: e.surveyorName,
        ),
      );
    }
    return list;
  }

  Future<void> _addValidatedFiles(List<XFile> candidates) async {
    final accepted = await filterPickedImagesWithinLimit(
      context,
      candidates,
      remainingSlots: (_remainingSlots - _photos.length).clamp(
        0,
        _remainingSlots,
      ),
    );
    if (!mounted || accepted.isEmpty) return;
    setState(() => _photos.addAll(accepted));
  }

  Future<void> _pickImages({required bool camera}) async {
    if (_photos.length >= _remainingSlots) {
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
          imageQuality: 72,
          maxWidth: 1280,
        );
        if (!mounted || img == null) return;
        await _addValidatedFiles([img]);
      } else {
        final imgs = await _picker.pickMultiImage(
          imageQuality: 72,
          maxWidth: 1280,
        );
        if (!mounted || imgs.isEmpty) return;
        final remaining = _remainingSlots - _photos.length;
        await _addValidatedFiles(imgs.take(remaining).toList());
        if (mounted && imgs.length > remaining) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sebagian lampiran dilewati karena batas maksimal 10 file.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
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

  Future<void> _submit({
    required String submitType,
    bool submitAfterUpdate = false,
  }) async {
    if (!_formKey.currentState!.validate()) return;
    final hasAnyPhoto = _photos.isNotEmpty || _existingDocsCount > 0;
    if ((submitType == 'pending' || submitAfterUpdate) &&
        widget.photoRequired &&
        !hasAnyPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lampirkan minimal 1 foto lokasi sebelum mengajukan peninjauan.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final projects = _selectableProjects;
    final useNewProject =
        !_isEditing && (_createNewProject || projects.isEmpty);
    final projectId = useNewProject ? null : _selectedProjectId;
    final newProjectName = useNewProject ? _newProjectCtrl.text.trim() : null;
    final projectName = (newProjectName != null && newProjectName.isNotEmpty)
        ? newProjectName
        : (projects.where((p) => p.id == projectId).firstOrNull?.name ??
              widget.existing?.projectName ??
              'Survei Proyek');

    final attachments = <SurveyAttachment>[];
    for (final x in _photos.take(_remainingSlots)) {
      attachments.add(
        SurveyAttachment(
          field: 'documents[]',
          path: x.path,
          filename: x.name,
          bytes: kIsWeb ? await x.readAsBytes() : null,
        ),
      );
    }

    final parsedArea = parseSurveyMetric(_areaCtrl.text);
    final parsedElev = parseSurveyMetric(_elevCtrl.text);

    late SurveyMutationResult outcome;
    if (_isEditing) {
      final targetProjectId = projectId ?? widget.existing!.projectId;
      if (targetProjectId == null) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih proyek tujuan terlebih dahulu.'),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      outcome = await widget.updateSurvey(
        widget.existing!.id,
        SurveySubmission(
          label: 'Revisi Survei — $projectName',
          projectId: targetProjectId,
          areaSize: parsedArea,
          elevation: parsedElev,
          soilType: _soil,
          contour: _contour,
          accessibility: _accessCtrl.text,
          attachments: attachments,
        ),
      );
      if (submitAfterUpdate &&
          outcome.status == SurveyMutationStatus.syncedImmediately) {
        outcome = await widget.submitDraft(
          widget.existing!.id,
          label: 'Ajukan Revisi Survei — $projectName',
        );
      }
    } else {
      outcome = await widget.createSurvey(
        SurveySubmission(
          label:
              '${submitType == 'pending' ? 'Survei' : 'Draf Survei'} — $projectName',
          projectId: projectId,
          newProjectName: newProjectName,
          areaSize: parsedArea,
          elevation: parsedElev,
          soilType: _soil,
          contour: _contour,
          accessibility: _accessCtrl.text,
          submitType: submitType,
          attachments: attachments,
        ),
      );
    }

    if (!mounted) return;
    if (outcome.status == SurveyMutationStatus.rejectedByServer) {
      setState(() => _saving = false);
      if (outcome.isPayloadTooLarge) {
        await showImageTooLargePopup(context, serverMessage: outcome.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(outcome.message),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return;
    }

    setState(() => _saving = false);
    if (!_isEditing && !widget.showSheetChrome) {
      _newProjectCtrl.clear();
      _areaCtrl.clear();
      _elevCtrl.clear();
      _accessCtrl.clear();
      _photos.clear();
    }
    widget.onSaved(outcome);
  }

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
          child: Icon(
            _isEditing
                ? Icons.edit_location_alt_rounded
                : Icons.add_location_alt_rounded,
            size: 20,
            color: const Color(0xFF1E3A8A),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing ? 'Revisi Laporan Survei' : 'Input Survei Lokasi',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _isEditing
                    ? 'Perbarui data hasil survei dan lampiran lalu ajukan ulang'
                    : 'Catat kondisi lahan, keterangan hasil survei & foto lokasi',
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
        if (widget.showSheetChrome)
          Material(
            color: const Color(0xFFF1F5FB),
            shape: const CircleBorder(),
            child: InkWell(
              key: const Key('survey_sheet_close_button'),
              customBorder: const CircleBorder(),
              onTap: _saving
                  ? null
                  : (widget.onCancel ?? () => Navigator.pop(context)),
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
    final projects = _selectableProjects;
    final Widget field = useNewProject
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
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
              ),
              const SizedBox(height: 6),
              _SurveySuggestionStrip(
                items: [
                  for (final prefix in _projectPrefixSuggestions)
                    (
                      label: prefix.trim(),
                      keyName: 'project_suggest_${prefix.trim()}',
                      selected: _newProjectCtrl.text.startsWith(prefix),
                      onTap: () => setState(() {
                        final current = _newProjectCtrl.text.trimLeft();
                        if (!current.startsWith(prefix)) {
                          _newProjectCtrl.text = '$prefix$current';
                          _newProjectCtrl.selection = TextSelection.collapsed(
                            offset: _newProjectCtrl.text.length,
                          );
                        }
                      }),
                    ),
                ],
              ),
            ],
          )
        : SurveyDropdownField<int>(
            key: const ValueKey('survey_project_dropdown'),
            label: 'Pilih Proyek',
            icon: Icons.apartment_rounded,
            value: safeDropdownValue<int>(
              _selectedProjectId,
              projects.map((p) => p.id),
            ),
            options: projects.map((p) => p.id).toList(),
            labelOf: (id) {
              final p = projects.firstWhere((e) => e.id == id);
              return '${p.code} — ${p.name}';
            },
            onChanged: (v) => setState(() => _selectedProjectId = v),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_isEditing && projects.isNotEmpty)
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    final totalSelected = _existingDocsCount + _photos.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ProgressTapScale(
                child: OutlinedButton.icon(
                  style: outlined(),
                  onPressed: _remainingSlots <= 0
                      ? null
                      : () => _pickImages(camera: true),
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
                  onPressed: _remainingSlots <= 0
                      ? null
                      : () => _pickImages(camera: false),
                  icon: const Icon(Icons.attach_file_rounded, size: 17),
                  label: Text(
                    'Lampiran ($totalSelected/$_maxAttachments)',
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
                          onDeleted: () => setState(() => _photos.removeAt(i)),
                        ),
                    ],
                  ),
                ),
        ),
        if (widget.photoRequired && totalSelected == 0)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.warningSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Text(
              'Catatan kebijakan: Pengajuan peninjauan mewajibkan minimal 1 foto/dokumen lokasi.',
              style: TextStyle(fontSize: 11, color: Color(0xFF92400E)),
            ),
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
              onPressed: _saving ? null : () => _submit(submitType: 'draft'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1E3A8A),
                side: const BorderSide(color: Color(0xFFBFD3EE)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                _isEditing ? 'Simpan Revisi' : 'Simpan Draf',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ProgressTapScale(
            child: ElevatedButton.icon(
              key: const Key('survey_submit_button'),
              onPressed: _saving
                  ? null
                  : () => _submit(
                      submitType: 'pending',
                      submitAfterUpdate: _isEditing,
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
              label: Text(
                _isEditing ? 'Simpan & Ajukan' : 'Ajukan Peninjauan',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final useNewProject =
        !_isEditing && (_createNewProject || _selectableProjects.isEmpty);

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showSheetChrome) ...[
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
          ],
          if (_isEditing && (widget.existing?.notes.isNotEmpty ?? false)) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECDD3)),
              ),
              child: Text(
                'Catatan Peninjau: ${widget.existing!.notes}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
          _section(1, _buildProjectField(useNewProject)),
          const SizedBox(height: 10),
          _section(
            2,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('survey_area_field'),
                        controller: _areaCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: surveyInputDecoration(
                          'Luas Lahan (m²)',
                          icon: Icons.square_foot_rounded,
                        ),
                        validator: (v) {
                          final raw = (v ?? '').trim();
                          if (raw.isEmpty) return null;
                          final parsed = parseSurveyMetric(raw);
                          if (parsed == null ||
                              parsed <= 0 ||
                              parsed > 10000000) {
                            return 'Harus > 0 m²';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: const Key('survey_elevation_field'),
                        controller: _elevCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: surveyInputDecoration(
                          'Elevasi (mdpl)',
                          icon: Icons.terrain_rounded,
                        ),
                        validator: (v) {
                          final raw = (v ?? '').trim();
                          if (raw.isEmpty) return null;
                          final parsed = parseSurveyMetric(raw);
                          if (parsed == null || parsed < 0 || parsed > 9000) {
                            return '0 - 9.000 mdpl';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _SurveySuggestionStrip(
                  prefixLabel: 'Luas:',
                  items: [
                    for (final preset in _areaSuggestions)
                      (
                        label: preset.$1,
                        keyName: 'area_suggest_${preset.$2}',
                        selected:
                            parseSurveyMetric(_areaCtrl.text) ==
                            double.tryParse(preset.$2),
                        onTap: () => setState(() => _areaCtrl.text = preset.$2),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                _SurveySuggestionStrip(
                  prefixLabel: 'Elevasi:',
                  items: [
                    for (final preset in _elevationSuggestions)
                      (
                        label: preset.$1,
                        keyName: 'elev_suggest_${preset.$2}',
                        selected:
                            parseSurveyMetric(_elevCtrl.text) ==
                            double.tryParse(preset.$2),
                        onTap: () => setState(() => _elevCtrl.text = preset.$2),
                      ),
                  ],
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
              onChanged: (v) => setState(() => _contour = v ?? _contour),
            ),
          ),
          const SizedBox(height: 10),
          _section(
            5,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  key: const Key('survey_accessibility_field'),
                  controller: _accessCtrl,
                  onChanged: (_) => setState(() {}),
                  maxLines: 3,
                  decoration: surveyInputDecoration(
                    'Keterangan Hasil Survei',
                    icon: Icons.notes_rounded,
                  ),
                ),
                const SizedBox(height: 8),
                _SurveySuggestionStrip(
                  prefixLabel: 'Saran:',
                  items: [
                    for (var i = 0; i < _accessibilitySuggestions.length; i++)
                      (
                        label: _accessibilitySuggestions[i],
                        keyName: 'access_suggest_$i',
                        selected: _accessCtrl.text.toLowerCase().contains(
                          _accessibilitySuggestions[i].toLowerCase(),
                        ),
                        onTap: () => _appendAccessibilitySuggestion(
                          _accessibilitySuggestions[i],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _section(6, _buildAttachmentArea()),
          const SizedBox(height: 16),
          _section(6, _buildActions()),
        ],
      ),
    );
  }

  void _appendAccessibilitySuggestion(String note) {
    final current = _accessCtrl.text.trim();
    if (current.toLowerCase().contains(note.toLowerCase())) return;
    setState(() {
      _accessCtrl.text = current.isEmpty ? note : '$current, $note';
      _accessCtrl.selection = TextSelection.collapsed(
        offset: _accessCtrl.text.length,
      );
    });
  }
}

class _SurveySuggestionStrip extends StatelessWidget {
  final String? prefixLabel;
  final List<
    ({String label, String keyName, bool selected, VoidCallback onTap})
  >
  items;

  const _SurveySuggestionStrip({this.prefixLabel, required this.items});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length + (prefixLabel != null ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          if (prefixLabel != null && index == 0) {
            return Center(
              child: Text(
                prefixLabel!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                ),
              ),
            );
          }
          final item = items[prefixLabel != null ? index - 1 : index];
          return Material(
            color: item.selected
                ? const Color(0xFF1E3A8A)
                : const Color(0xFFEFF6FF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: item.selected
                    ? const Color(0xFF1E3A8A)
                    : const Color(0xFFD6E3F4),
              ),
            ),
            child: InkWell(
              key: Key(item.keyName),
              borderRadius: BorderRadius.circular(10),
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Center(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: item.selected
                          ? Colors.white
                          : const Color(0xFF1E3A8A),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

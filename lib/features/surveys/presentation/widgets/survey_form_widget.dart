import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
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
  final bool showDraftButton;
  final bool showInlineActions;
  final ValueChanged<bool>? onSubmittingChanged;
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
    this.showDraftButton = true,
    this.showInlineActions = true,
    this.onSubmittingChanged,
    this.onCancel,
  });

  @override
  State<SurveySubmissionForm> createState() => SurveySubmissionFormState();
}

class SurveySubmissionFormState extends State<SurveySubmissionForm> {
  static const int _maxAttachments = 5;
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
  final _projectSectionKey = GlobalKey();
  final _areaSectionKey = GlobalKey();
  final _accessSectionKey = GlobalKey();
  final _attachmentSectionKey = GlobalKey();
  final _newProjectCtrl = TextEditingController();
  final _instantClientNameCtrl = TextEditingController();
  final _instantClientPhoneCtrl = TextEditingController();
  final _instantLocationCtrl = TextEditingController();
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
  bool _clientSectionExpanded = false;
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

  bool get _canCreateInstantClient {
    if (!AppServices.isInitialized) return false;
    final user = AppServices.instance.currentUser;
    if (user == null) return false;
    final r = user.role.trim().toLowerCase();
    return user.isOwner || r == 'owner' || r == 'admin';
  }

  @override
  void dispose() {
    _newProjectCtrl.dispose();
    _instantClientNameCtrl.dispose();
    _instantClientPhoneCtrl.dispose();
    _instantLocationCtrl.dispose();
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
                      file.name.isNotEmpty ? file.name : 'Foto ${index + 1}',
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
        final result = await FilePicker.platform.pickFiles(
          allowMultiple: true,
          type: FileType.custom,
          allowedExtensions: const [
            'jpg',
            'jpeg',
            'png',
            'webp',
            'heic',
            'heif',
            'gif',
            'bmp',
            'pdf',
          ],
          withData: kIsWeb,
        );
        if (!mounted || result == null || result.files.isEmpty) return;

        final picked = <XFile>[];
        for (final pf in result.files) {
          if (pf.bytes != null) {
            picked.add(XFile.fromData(pf.bytes!, name: pf.name, path: pf.path));
          } else if (pf.path != null && pf.path!.isNotEmpty) {
            picked.add(XFile(pf.path!, name: pf.name));
          }
        }
        if (picked.isEmpty) return;

        final remaining = _remainingSlots - _photos.length;
        await _addValidatedFiles(picked.take(remaining).toList());
        if (mounted && picked.length > remaining) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sebagian lampiran dilewati karena batas maksimal 5 berkas.',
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

  void submitPending() {
    if (_saving) return;
    _submit(submitType: 'pending', submitAfterUpdate: _isEditing);
  }

  void _setSaving(bool value) {
    setState(() => _saving = value);
    widget.onSubmittingChanged?.call(value);
  }

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: 0.12,
    );
  }

  void _scrollToFirstInvalidField() {
    final useNewProject =
        !_isEditing && (_createNewProject || _selectableProjects.isEmpty);
    if (useNewProject) {
      final projectName = _newProjectCtrl.text.trim();
      if (projectName.length < 3 ||
          !RegExp(r'^[A-Za-z0-9\s\-\.\,\/]+$').hasMatch(projectName)) {
        _scrollToSection(_projectSectionKey);
        return;
      }
    }
    final areaRaw = _areaCtrl.text.trim();
    if (areaRaw.isNotEmpty) {
      final area = parseSurveyMetric(areaRaw);
      if (area == null || area <= 0 || area > 10000000) {
        _scrollToSection(_areaSectionKey);
        return;
      }
    }
    final elevRaw = _elevCtrl.text.trim();
    if (elevRaw.isNotEmpty) {
      final elev = parseSurveyMetric(elevRaw);
      if (elev == null || elev < 0 || elev > 9000) {
        _scrollToSection(_areaSectionKey);
        return;
      }
    }
    final words = _accessCtrl.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    if (words < 10) {
      _scrollToSection(_accessSectionKey);
    }
  }

  Future<void> submitDraft() => _submit(submitType: 'draft');

  Future<void> _submit({
    required String submitType,
    bool submitAfterUpdate = false,
  }) async {
    if (!_formKey.currentState!.validate()) {
      _scrollToFirstInvalidField();
      return;
    }
    final hasAnyPhoto = _photos.isNotEmpty || _existingDocsCount > 0;
    if ((submitType == 'pending' || submitAfterUpdate) &&
        widget.photoRequired &&
        !hasAnyPhoto) {
      _scrollToSection(_attachmentSectionKey);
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

    _setSaving(true);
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
        _setSaving(false);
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
          instantClientName: _canCreateInstantClient
              ? _instantClientNameCtrl.text
              : null,
          instantClientPhone: _canCreateInstantClient
              ? _instantClientPhoneCtrl.text
              : null,
          instantLocation: _canCreateInstantClient
              ? _instantLocationCtrl.text
              : null,
          attachments: attachments,
        ),
      );
    }

    if (!mounted) return;
    if (outcome.status == SurveyMutationStatus.rejectedByServer) {
      _setSaving(false);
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

    _setSaving(false);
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
      StaggeredEntrance(index: index, child: child);

  Widget _buildFormCard({
    required IconData icon,
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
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
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            _isEditing
                ? Icons.edit_location_alt_rounded
                : Icons.add_location_alt_rounded,
            size: 20,
            color: AppColors.primary,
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
                  required: true,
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
              if (_canCreateInstantClient) ...[
                const SizedBox(height: 10),
                SpringPressButton(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(
                    () => _clientSectionExpanded = !_clientSectionExpanded,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Data Klien & Lokasi (Opsional)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _clientSectionExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          curve: AppMotion.easeOut,
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: AppMotion.easeOut,
                  alignment: Alignment.topCenter,
                  child: _clientSectionExpanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      key: const ValueKey(
                                        'survey_instant_client_name',
                                      ),
                                      controller: _instantClientNameCtrl,
                                      decoration: surveyInputDecoration(
                                        'Nama Klien',
                                        icon: Icons.person_outline_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      key: const ValueKey(
                                        'survey_instant_client_phone',
                                      ),
                                      controller: _instantClientPhoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: surveyInputDecoration(
                                        'No. Telepon',
                                        icon: Icons.phone_outlined,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                key: const ValueKey('survey_instant_location'),
                                controller: _instantLocationCtrl,
                                decoration: surveyInputDecoration(
                                  'Alamat / Lokasi Proyek',
                                  icon: Icons.location_on_outlined,
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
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
        : InkWell(
            key: const ValueKey('survey_project_dropdown'),
            borderRadius: BorderRadius.circular(14),
            onTap: _saving ? null : () => _openProjectPicker(projects),
            child: InputDecorator(
              decoration: surveyInputDecoration(
                'Pilih Proyek',
                icon: Icons.apartment_rounded,
                required: true,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      () {
                        final selected = projects
                            .where((p) => p.id == _selectedProjectId)
                            .firstOrNull;
                        if (selected == null) return 'Pilih proyek aktif...';
                        return selected.code.isNotEmpty
                            ? '${selected.code} — ${selected.name}'
                            : selected.name;
                      }(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _selectedProjectId == null
                            ? AppColors.muted
                            : AppColors.ink,
                      ),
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
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_isEditing && projects.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: _ProjectModeTab(
                  label: 'Pilih Proyek Aktif',
                  selected: !useNewProject,
                  onTap: _saving
                      ? null
                      : () => setState(() => _createNewProject = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProjectModeTab(
                  key: const Key('survey_new_project_switch'),
                  label: 'Proyek Baru',
                  selected: useNewProject,
                  onTap: _saving
                      ? null
                      : () => setState(() => _createNewProject = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(key: ValueKey(useNewProject), child: field),
          ),
        ),
      ],
    );
  }

  Widget _buildAttachmentArea() {
    final totalSelected = _existingDocsCount + _photos.length;
    final canPickMore = _remainingSlots > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SpringPressButton(
                  enabled: canPickMore,
                  borderRadius: BorderRadius.circular(12),
                  onTap: canPickMore ? () => _pickImages(camera: true) : null,
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 17,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Kamera',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SpringPressButton(
                  enabled: canPickMore,
                  borderRadius: BorderRadius.circular(12),
                  onTap: canPickMore ? () => _pickImages(camera: false) : null,
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 17,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Galeri/File ($totalSelected/$_maxAttachments)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
        ),
        const SizedBox(height: 6),
        const Text(
          'Maks. 5 berkas (20 MB/file) · JPG, PNG, WEBP, HEIC, PDF.',
          style: TextStyle(fontSize: 11, color: AppColors.muted),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          child: _photos.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _photos.length; i++)
                        SizedBox(
                          width: 78,
                          height: 78,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: _photos[i].name
                                        .toLowerCase()
                                        .endsWith('.pdf')
                                    ? Container(
                                        decoration: BoxDecoration(
                                          color: AppColors.dangerSoft,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFFFECDD3),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.picture_as_pdf_rounded,
                                          size: 28,
                                          color: AppColors.danger,
                                        ),
                                      )
                                    : GestureDetector(
                                        onTap: () => _showLocalPhotoPreview(
                                          _photos[i],
                                          i,
                                        ),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: FutureBuilder<Uint8List>(
                                            future: _photos[i].readAsBytes(),
                                            builder: (context, snap) {
                                              if (!snap.hasData) {
                                                return Container(
                                                  color: const Color(
                                                    0xFFF1F5F9,
                                                  ),
                                                );
                                              }
                                              return Image.memory(
                                                snap.data!,
                                                fit: BoxFit.cover,
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                              ),
                              Positioned(
                                top: -5,
                                right: -5,
                                child: SpringPressButton(
                                  borderRadius: BorderRadius.circular(99),
                                  onTap: () =>
                                      setState(() => _photos.removeAt(i)),
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: AppColors.danger,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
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

  Future<void> _openProjectPicker(List<ProjectModel> projects) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SurveyProjectPickerSheet(
        projects: projects,
        selectedId: _selectedProjectId,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedProjectId = picked);
    }
  }

  Widget _buildActions() {
    if (!widget.showInlineActions) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        Expanded(
          child: ProgressTapScale(
            child: ElevatedButton.icon(
              key: const Key('survey_save_draft_button'),
              onPressed: _saving ? null : () => _submit(submitType: 'draft'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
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
                  : const Icon(Icons.save_rounded, size: 16),
              label: Text(
                _isEditing ? 'Simpan Perubahan' : 'Simpan Survei',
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
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            _section(0, _buildHeader()),
            const SizedBox(height: 16),
          ],
          if (_isEditing && (widget.existing?.notes.isNotEmpty ?? false)) ...[
            _section(
              0,
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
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
                      size: 18,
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
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.danger,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.existing!.notes,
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
            ),
          ],
          _section(
            1,
            KeyedSubtree(
              key: _projectSectionKey,
              child: _buildFormCard(
                icon: Icons.apartment_rounded,
                title: 'Proyek & Lokasi',
                child: _buildProjectField(useNewProject),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _section(
            2,
            KeyedSubtree(
              key: _areaSectionKey,
              child: _buildFormCard(
                icon: Icons.square_foot_rounded,
                title: 'Spesifikasi Lahan',
                child: Column(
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
                              if (parsed == null ||
                                  parsed < 0 ||
                                  parsed > 9000) {
                                return '0 - 9.000 mdpl';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
                            onTap: () =>
                                setState(() => _areaCtrl.text = preset.$2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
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
                            onTap: () =>
                                setState(() => _elevCtrl.text = preset.$2),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _section(
            3,
            KeyedSubtree(
              key: _accessSectionKey,
              child: _buildFormCard(
                icon: Icons.terrain_rounded,
                title: 'Kondisi & Keterangan',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SurveyDropdownField<String>(
                      key: const Key('survey_soil_dropdown'),
                      label: 'Jenis Tanah',
                      icon: Icons.layers_rounded,
                      value: _soil,
                      options: _soilOptions,
                      labelOf: (v) => v,
                      onChanged: (v) => setState(() => _soil = v ?? _soil),
                    ),
                    const SizedBox(height: 10),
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
                    const SizedBox(height: 10),
                    TextFormField(
                      key: const Key('survey_accessibility_field'),
                      controller: _accessCtrl,
                      onChanged: (_) => setState(() {}),
                      maxLines: 3,
                      decoration: surveyInputDecoration(
                        'Keterangan Hasil Survei',
                        icon: Icons.notes_rounded,
                        required: true,
                      ),
                      validator: (v) {
                        final trimmed = (v ?? '').trim();
                        final wordCount = trimmed
                            .split(RegExp(r'\s+'))
                            .where((w) => w.isNotEmpty)
                            .length;
                        if (wordCount < 10) {
                          return 'Keterangan hasil survei wajib diisi minimal 10 kata';
                        }
                        return null;
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 5, left: 4),
                      child: Builder(
                        builder: (_) {
                          final wordCount = _accessCtrl.text
                              .trim()
                              .split(RegExp(r'\s+'))
                              .where((w) => w.isNotEmpty)
                              .length;
                          final ok = wordCount >= 10;
                          return Text(
                            '$wordCount / 10 kata minimal',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ok ? AppColors.success : AppColors.muted,
                            ),
                          );
                        },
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
            ),
          ),
          const SizedBox(height: 12),
          _section(
            4,
            KeyedSubtree(
              key: _attachmentSectionKey,
              child: _buildFormCard(
                icon: Icons.photo_camera_outlined,
                title: 'Lampiran Foto',
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: widget.photoRequired
                        ? AppColors.dangerSoft
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    widget.photoRequired ? 'Wajib' : 'Opsional',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: widget.photoRequired
                          ? AppColors.danger
                          : AppColors.muted,
                    ),
                  ),
                ),
                child: _buildAttachmentArea(),
              ),
            ),
          ),
          if (widget.showInlineActions) ...[
            const SizedBox(height: 16),
            _section(5, _buildActions()),
          ],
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
          return SpringPressButton(
            key: Key(item.keyName),
            borderRadius: BorderRadius.circular(20),
            onTap: item.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: AppMotion.easeOut,
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: item.selected
                    ? AppColors.primary
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: item.selected
                      ? AppColors.primary
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Center(
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: item.selected ? Colors.white : AppColors.ink,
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

class _ProjectModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _ProjectModeTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      enabled: onTap != null,
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: AppMotion.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
            width: 1.1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _SurveyProjectPickerSheet extends StatefulWidget {
  final List<ProjectModel> projects;
  final int? selectedId;

  const _SurveyProjectPickerSheet({
    required this.projects,
    required this.selectedId,
  });

  @override
  State<_SurveyProjectPickerSheet> createState() =>
      _SurveyProjectPickerSheetState();
}

class _SurveyProjectPickerSheetState extends State<_SurveyProjectPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.projects.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.code.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Pilih Proyek Aktif',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Cari kode atau nama proyek...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'Proyek tidak ditemukan.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const ClampingScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                        itemBuilder: (context, index) {
                          final project = filtered[index];
                          final isSelected = project.id == widget.selectedId;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            title: Text(
                              project.name,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.ink,
                              ),
                            ),
                            subtitle: project.code.isNotEmpty
                                ? Text(
                                    project.code,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.muted,
                                    ),
                                  )
                                : null,
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    size: 20,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(context, project.id),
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

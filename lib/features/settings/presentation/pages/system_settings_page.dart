import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/modern_select_field.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import 'database_backup_page.dart';
import '../../data/repositories/system_settings_repository.dart';
import '../../domain/entities/system_settings_entity.dart';
import '../../domain/use_cases/get_system_settings_use_case.dart';
import '../../domain/use_cases/save_system_settings_use_case.dart';
import '../blocs/system_settings_bloc.dart';
import '../blocs/system_settings_event.dart';
import '../blocs/system_settings_state.dart';

class SystemSettingsPage extends StatefulWidget {
  const SystemSettingsPage({super.key});

  static const String routeName = '/settings';

  @override
  State<SystemSettingsPage> createState() => _SystemSettingsPageState();
}

class _SystemSettingsPageState extends State<SystemSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _appNameCtrl = TextEditingController(text: 'SIMPRO');
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  late final SystemSettingsBloc _bloc;
  bool _photoRequired = false;
  bool _canEdit = false;
  bool _guideExpanded = false;
  bool _tourChecked = false;
  final _tourSummaryKey = GlobalKey();
  final _tourSaveKey = GlobalKey();
  String? _appLogoUrl;
  bool _hasCustomLogo = false;
  bool _removeLogo = false;
  ApiFile? _pickedLogoFile;
  Uint8List? _pickedLogoBytes;

  @override
  void initState() {
    super.initState();
    final repository = SystemSettingsRepository();
    _bloc = SystemSettingsBloc(
      getSettingsUseCase: GetSystemSettingsUseCase(repository),
      saveSettingsUseCase: SaveSystemSettingsUseCase(repository),
    )..add(const SystemSettingsLoadRequested());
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
    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'system_settings_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.business_rounded,
          title: 'Identitas Perusahaan',
          description:
              'Ringkasan nama aplikasi, logo, dan nama usaha yang tampil pada halaman depan dan laporan.',
          borderRadius: 18,
        ),
        if (_canEdit)
          SpotlightStep(
            targetKey: _tourSaveKey,
            icon: Icons.save_rounded,
            title: 'Simpan Perubahan',
            description:
                'Setelah mengubah logo atau kontak perusahaan, ketuk tombol ini agar perubahan langsung aktif.',
            borderRadius: 16,
          ),
      ],
    );
  }

  @override
  void dispose() {
    _appNameCtrl.dispose();
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  void _load() {
    _bloc.add(const SystemSettingsLoadRequested());
  }

  Future<void> _pickLogo() async {
    if (!_canEdit) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'svg'],
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file == null || !mounted) return;
    if (file.size > 2 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ukuran logo maksimal 2 MB.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() {
      _pickedLogoFile = ApiFile(
        field: 'app_logo',
        path: file.path ?? '',
        filename: file.name,
        bytes: kIsWeb ? file.bytes : (file.path == null ? file.bytes : null),
      );
      _pickedLogoBytes = file.bytes;
      _removeLogo = false;
    });
  }

  Future<void> _confirmRemoveLogo() async {
    if (!_canEdit) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Hapus Logo Kustom?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Logo akan dikembalikan ke logo default SIMPRO setelah Anda menyimpan perubahan.',
          style: TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Logo'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _pickedLogoFile = null;
        _pickedLogoBytes = null;
        _removeLogo = true;
        _hasCustomLogo = false;
        _appLogoUrl = null;
      });
    }
  }

  void _save() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _bloc.add(
      SystemSettingsSaveRequested(
        SystemSettingsEntity(
          appName: _appNameCtrl.text.trim().isEmpty
              ? 'SIMPRO'
              : _appNameCtrl.text.trim(),
          appLogoUrl: _appLogoUrl,
          hasCustomLogo: _hasCustomLogo,
          companyName: _nameCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          siteSurveyPhotoRequired: _photoRequired,
          canEditSettings: _canEdit,
          logoFile: _pickedLogoFile,
          removeLogo: _removeLogo,
        ),
      ),
    );
  }

  Future<void> _showSuccessPopup(String message) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.success,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Perubahan Disimpan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message.trim().isNotEmpty
                  ? message
                  : 'Identitas perusahaan berhasil diperbarui.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: SpringPressButton(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(dialogCtx).pop(),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Selesai',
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
      ),
    );
  }

  Widget _fieldLabel(String text, {bool required = true}) {
    return Text.rich(
      TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Color(0xFF475569),
        ),
        children: required
            ? const [
                TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ]
            : const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: 'Pengaturan',
              backButtonKey: const Key('settings_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
              trailing: SpringPressButton(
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
            ),
            Expanded(
              child: BlocConsumer<SystemSettingsBloc, SystemSettingsState>(
                bloc: _bloc,
                listenWhen: (previous, current) =>
                    previous.settings != current.settings ||
                    previous.feedbackId != current.feedbackId,
                listener: (context, state) {
                  final settings = state.settings;
                  if (settings != null) {
                    setState(() {
                      _appNameCtrl.text = settings.appName;
                      _appLogoUrl = settings.appLogoUrl;
                      _hasCustomLogo = settings.hasCustomLogo;
                      _nameCtrl.text = settings.companyName;
                      _addressCtrl.text = settings.address;
                      _phoneCtrl.text = settings.phone;
                      _emailCtrl.text = settings.email;
                      _photoRequired = settings.siteSurveyPhotoRequired;
                      _canEdit = settings.canEditSettings;
                      _pickedLogoFile = null;
                      _pickedLogoBytes = null;
                      _removeLogo = false;
                    });
                  }
                  if (state.feedback != null) {
                    if (state.feedbackSuccess) {
                      _showSuccessPopup(state.feedback!);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(state.feedback!),
                          backgroundColor: AppColors.danger,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
                builder: (context, state) {
                  if (state.loading) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.primary),
                          SizedBox(height: 12),
                          Text(
                            'Memuat data...',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  if (state.error != null) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: AppErrorCard(
                        message: state.error!,
                        onRetry: _load,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      Expanded(
                        child: ListView(
                          physics: const ClampingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          children: [
                            StaggeredEntrance(
                              index: 0,
                              child: Container(
                                key: _tourSummaryKey,
                                padding: const EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF000080),
                                      Color(0xFF1E3A8A),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x26000080),
                                      blurRadius: 14,
                                      offset: Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.business_rounded,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _appNameCtrl.text.trim().isEmpty
                                                ? 'SIMPRO'
                                                : _appNameCtrl.text.trim(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _nameCtrl.text.trim().isEmpty
                                                ? 'Nama usaha belum diisi'
                                                : _nameCtrl.text.trim(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFFDCE7FF),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (!_canEdit) ...[
                              Container(
                                padding: const EdgeInsets.all(11),
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.warningSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFFCD34D),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.lock_outline_rounded,
                                      size: 17,
                                      color: Color(0xFFB45309),
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Mode Lihat Saja — hubungi Admin atau Direktur untuk mengubah.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SpringPressButton(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(
                                () => _guideExpanded = !_guideExpanded,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.lightbulb_outline_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Text(
                                        'Panduan singkat pemakaian',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: _guideExpanded ? 0.5 : 0.0,
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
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
                              child: _guideExpanded
                                  ? Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(top: 6),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.primarySoft,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFBFDBFE),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Isi nama aplikasi, logo, dan kontak perusahaan di sini. Data ini otomatis dipakai pada halaman depan, invoice, dan laporan.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.4,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          SpringPressButton(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            onTap: () => _startSpotlightTour(
                                              force: true,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 11,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.play_arrow_rounded,
                                                    size: 15,
                                                    color: Colors.white,
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'Mulai Tur Panduan',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            const SizedBox(height: 12),
                            Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  StaggeredEntrance(
                                    index: 0,
                                    child: Material(
                                      color: AppColors.surface,
                                      clipBehavior: Clip.antiAlias,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Nama Aplikasi & Logo Perusahaan',
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            _fieldLabel('NAMA APLIKASI'),
                                            const SizedBox(height: 6),
                                            TextFormField(
                                              key: const Key(
                                                'settings_app_name_field',
                                              ),
                                              controller: _appNameCtrl,
                                              enabled: _canEdit,
                                              onChanged: (_) => setState(() {}),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.ink,
                                              ),
                                              decoration: _deco(
                                                'Contoh: SIMPRO',
                                                Icons.apps_rounded,
                                              ),
                                              validator: (v) {
                                                final val = (v ?? '').trim();
                                                if (val.isEmpty) {
                                                  return 'Nama aplikasi wajib diisi';
                                                }
                                                if (val.length > 50) {
                                                  return 'Maksimal 50 karakter';
                                                }
                                                return null;
                                              },
                                            ),
                                            const SizedBox(height: 14),
                                            _fieldLabel(
                                              'LOGO PERUSAHAAN',
                                              required: false,
                                            ),
                                            const SizedBox(height: 8),
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF8FAFC),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: AppColors.border,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  _buildLogoPreviewBox(
                                                    size: 52,
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Wrap(
                                                      spacing: 8,
                                                      runSpacing: 6,
                                                      children: [
                                                        SpringPressButton(
                                                          enabled: _canEdit,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                          onTap: _canEdit
                                                              ? _pickLogo
                                                              : null,
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      12,
                                                                  vertical: 8,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: Colors.white,
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    10,
                                                                  ),
                                                              border: Border.all(
                                                                color: AppColors
                                                                    .border,
                                                              ),
                                                            ),
                                                            child: const Row(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                Icon(
                                                                  Icons
                                                                      .image_outlined,
                                                                  size: 16,
                                                                  color: AppColors
                                                                      .primary,
                                                                ),
                                                                SizedBox(
                                                                  width: 6,
                                                                ),
                                                                Text(
                                                                  'Pilih Logo',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: AppColors
                                                                        .ink,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                        if (_hasCustomLogo ||
                                                            _pickedLogoFile !=
                                                                null)
                                                          SpringPressButton(
                                                            enabled: _canEdit,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  10,
                                                                ),
                                                            onTap: _canEdit
                                                                ? _confirmRemoveLogo
                                                                : null,
                                                            child: Container(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        12,
                                                                    vertical: 8,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: AppColors
                                                                    .dangerSoft,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      10,
                                                                    ),
                                                              ),
                                                              child: const Row(
                                                                mainAxisSize:
                                                                    MainAxisSize
                                                                        .min,
                                                                children: [
                                                                  Icon(
                                                                    Icons
                                                                        .delete_outline_rounded,
                                                                    size: 16,
                                                                    color: AppColors
                                                                        .danger,
                                                                  ),
                                                                  SizedBox(
                                                                    width: 5,
                                                                  ),
                                                                  Text(
                                                                    'Hapus',
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: AppColors
                                                                          .danger,
                                                                    ),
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
                                            ),
                                            const SizedBox(height: 6),
                                            const Text(
                                              'Format gambar: PNG, JPG, WEBP, SVG (maks. 2 MB).',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  StaggeredEntrance(
                                    index: 1,
                                    child: Material(
                                      color: AppColors.surface,
                                      clipBehavior: Clip.antiAlias,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Profil & Kontak Kantor',
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            _fieldLabel('NAMA PERUSAHAAN'),
                                            const SizedBox(height: 6),
                                            TextFormField(
                                              controller: _nameCtrl,
                                              enabled: _canEdit,
                                              onChanged: (_) => setState(() {}),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.ink,
                                              ),
                                              decoration: _deco(
                                                'Masukkan nama perusahaan',
                                                Icons.business_outlined,
                                              ),
                                              validator: (v) =>
                                                  (v == null ||
                                                      v.trim().isEmpty)
                                                  ? 'Wajib diisi'
                                                  : null,
                                            ),
                                            const SizedBox(height: 12),
                                            _fieldLabel('ALAMAT KANTOR'),
                                            const SizedBox(height: 6),
                                            TextFormField(
                                              controller: _addressCtrl,
                                              enabled: _canEdit,
                                              maxLines: 2,
                                              onChanged: (_) => setState(() {}),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.ink,
                                              ),
                                              decoration: _deco(
                                                'Masukkan alamat lengkap',
                                                Icons.location_on_outlined,
                                              ),
                                              validator: (v) =>
                                                  (v == null ||
                                                      v.trim().isEmpty)
                                                  ? 'Wajib diisi'
                                                  : null,
                                            ),
                                            const SizedBox(height: 12),
                                            _fieldLabel('NOMOR TELEPON'),
                                            const SizedBox(height: 6),
                                            TextFormField(
                                              controller: _phoneCtrl,
                                              enabled: _canEdit,
                                              keyboardType: TextInputType.phone,
                                              onChanged: (_) => setState(() {}),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.ink,
                                              ),
                                              decoration: _deco(
                                                'Contoh: 08123456789',
                                                Icons.phone_outlined,
                                              ),
                                              validator: (v) {
                                                final val = (v ?? '').trim();
                                                if (val.isEmpty) {
                                                  return 'Telepon wajib diisi';
                                                }
                                                if (val.length > 50) {
                                                  return 'Telepon maksimal 50 karakter';
                                                }
                                                return null;
                                              },
                                            ),
                                            const SizedBox(height: 12),
                                            _fieldLabel('ALAMAT EMAIL'),
                                            const SizedBox(height: 6),
                                            TextFormField(
                                              controller: _emailCtrl,
                                              enabled: _canEdit,
                                              keyboardType:
                                                  TextInputType.emailAddress,
                                              onChanged: (_) => setState(() {}),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.ink,
                                              ),
                                              decoration: _deco(
                                                'nama@perusahaan.com',
                                                Icons.mail_outline_rounded,
                                              ),
                                              validator: (v) {
                                                final val = (v ?? '').trim();
                                                if (val.isEmpty) {
                                                  return 'Email wajib diisi';
                                                }
                                                if (!RegExp(
                                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                                ).hasMatch(val)) {
                                                  return 'Format email tidak valid';
                                                }
                                                if (val.length > 255) {
                                                  return 'Email maksimal 255 karakter';
                                                }
                                                return null;
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            StaggeredEntrance(
                              index: 2,
                              child: _buildLetterheadPreviewCard(),
                            ),
                            if (AccessControl.isOwner ||
                                AccessControl.canPermission(
                                  AppPermissions.settingsBackupDatabase,
                                )) ...[
                              const SizedBox(height: 12),
                              SpringPressButton(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const DatabaseBackupPage(),
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: AppColors.primarySoft,
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.cloud_done_outlined,
                                          size: 20,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Cadangan Rutin Data',
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            Text(
                                              'Atur jadwal simpan salinan data otomatis.',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_canEdit)
                        Container(
                          key: _tourSaveKey,
                          padding: EdgeInsets.fromLTRB(
                            16,
                            12,
                            16,
                            MediaQuery.paddingOf(context).bottom + 14,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: SpringPressButton(
                              key: const Key('settings_save_button'),
                              enabled: !state.saving,
                              borderRadius: BorderRadius.circular(14),
                              onTap: state.saving ? null : _save,
                              child: Container(
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: state.saving
                                      ? AppColors.primary.withValues(
                                          alpha: 0.72,
                                        )
                                      : AppColors.primary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: state.saving
                                    ? const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Menyimpan...',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const Text(
                                        'Simpan Perubahan',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPreviewBox({double size = 48}) {
    if (_pickedLogoBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          _pickedLogoBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    if ((_appLogoUrl ?? '').isNotEmpty && AppServices.isInitialized) {
      return AuthenticatedImage(
        url: _appLogoUrl!,
        mediaService: AppServices.instance.media,
        width: size,
        height: size,
        borderRadius: BorderRadius.circular(10),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: const Icon(
        Icons.apartment_rounded,
        color: Color(0xFF1D4ED8),
        size: 24,
      ),
    );
  }

  Widget _buildLetterheadPreviewCard() {
    final comp = _nameCtrl.text.trim().isEmpty
        ? 'CV Arthamas Graha'
        : _nameCtrl.text.trim();
    final addr = _addressCtrl.text.trim().isEmpty
        ? '-'
        : _addressCtrl.text.trim();
    final phone = _phoneCtrl.text.trim().isEmpty
        ? '-'
        : _phoneCtrl.text.trim();
    final email = _emailCtrl.text.trim().isEmpty
        ? '-'
        : _emailCtrl.text.trim();

    return Material(
      key: const Key('settings_letterhead_preview_card'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pratinjau Kop Surat Dokumen',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildLogoPreviewBox(size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comp,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        addr,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                      Text(
                        'Telp: $phone · Email: $email',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 16, thickness: 1.5, color: Color(0xFF94A3B8)),
            const Text(
              'Kop ini otomatis diterapkan pada dokumen cetak dan laporan.',
              style: TextStyle(fontSize: 10.5, color: AppColors.subtle),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _deco(String hint, IconData icon) {
    return appCleanInputDecoration('', icon: icon).copyWith(
      hintText: hint,
      labelText: null,
      hintStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: Color(0xFF64748B),
      ),
    );
  }
}

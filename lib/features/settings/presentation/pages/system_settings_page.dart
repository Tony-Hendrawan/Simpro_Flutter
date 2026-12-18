import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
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
          'Logo akan dikembalikan ke logo default SIMPRO setelah Anda menyimpan pengaturan.',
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
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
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
              title: 'Info Perusahaan & Website',
              backButtonKey: const Key('settings_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
            ),
            const OfflineSyncBanner(),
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(state.feedback!),
                      backgroundColor: state.feedbackSuccess
                          ? AppColors.success
                          : AppColors.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              builder: (context, state) => state.loading
                  ? const Center(child: CircularProgressIndicator())
                  : (state.error != null
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: AppErrorCard(
                              message: state.error!,
                              onRetry: _load,
                            ),
                          )
                        : ListView(
                            physics: const ClampingScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
                              StaggeredEntrance(
                                index: 0,
                                child: Material(
                                  color: AppColors.surface,
                                  clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Identitas Website & Logo',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        TextFormField(
                                          key: const Key('settings_app_name_field'),
                                          controller: _appNameCtrl,
                                          enabled: _canEdit,
                                          onChanged: (_) => setState(() {}),
                                          decoration: _deco('Nama Website / Aplikasi'),
                                          validator: (v) {
                                            final val = (v ?? '').trim();
                                            if (val.isEmpty) {
                                              return 'Nama website wajib diisi';
                                            }
                                            if (val.length > 50) {
                                              return 'Maksimal 50 karakter';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            _buildLogoPreviewBox(size: 52),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                children: [
                                                  OutlinedButton.icon(
                                                    onPressed: _canEdit ? _pickLogo : null,
                                                    icon: const Icon(
                                                      Icons.image_outlined,
                                                      size: 16,
                                                    ),
                                                    label: const Text(
                                                      'Pilih Logo',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  if (_hasCustomLogo || _pickedLogoFile != null)
                                                    OutlinedButton.icon(
                                                      onPressed: _canEdit ? _confirmRemoveLogo : null,
                                                      icon: const Icon(
                                                        Icons.delete_outline_rounded,
                                                        size: 16,
                                                        color: AppColors.danger,
                                                      ),
                                                      label: const Text(
                                                        'Hapus Logo',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: AppColors.danger,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'Format: PNG, JPG, WEBP, SVG (maks. 2 MB).',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                        const Divider(height: 24),
                                        const Text(
                                          'Profil Perusahaan',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          controller: _nameCtrl,
                                          enabled: _canEdit,
                                          onChanged: (_) => setState(() {}),
                                          decoration: _deco('Nama Perusahaan'),
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty)
                                              ? 'Wajib diisi'
                                              : null,
                                        ),
                                        const SizedBox(height: 10),
                                        TextFormField(
                                          controller: _addressCtrl,
                                          enabled: _canEdit,
                                          maxLines: 2,
                                          onChanged: (_) => setState(() {}),
                                          decoration: _deco('Alamat'),
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty)
                                              ? 'Wajib diisi'
                                              : null,
                                        ),
                                        const SizedBox(height: 10),
                                        TextFormField(
                                          controller: _phoneCtrl,
                                          enabled: _canEdit,
                                          keyboardType: TextInputType.phone,
                                          onChanged: (_) => setState(() {}),
                                          decoration: _deco('Telepon'),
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
                                        const SizedBox(height: 10),
                                        TextFormField(
                                          controller: _emailCtrl,
                                          enabled: _canEdit,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          onChanged: (_) => setState(() {}),
                                          decoration: _deco('Email'),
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
                                        const SizedBox(height: 12),
                                        SwitchListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: const Text(
                                            'Wajibkan Foto/Dokumen Survei Lokasi',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                          subtitle: const Text(
                                            'Pengawas wajib melampirkan bukti foto saat submit survei.',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                          value: _photoRequired,
                                          onChanged: _canEdit
                                              ? (v) => setState(
                                                  () => _photoRequired = v,
                                                )
                                              : null,
                                        ),
                                        if (_canEdit) ...[
                                          const SizedBox(height: 14),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: state.saving
                                                  ? null
                                                  : _save,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                                foregroundColor: Colors.white,
                                                elevation: 0,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 13,
                                                    ),
                                              ),
                                              child: Text(
                                                state.saving
                                                    ? 'Menyimpan...'
                                                    : 'Simpan Info Perusahaan & Website',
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
                              const SizedBox(height: 14),
                              StaggeredEntrance(
                                index: 1,
                                child: _buildLetterheadPreviewCard(),
                              ),
                            ],
                          )),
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
        borderRadius: BorderRadius.circular(14),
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
              'Kop ini otomatis diterapkan pada dokumen PDF dan pratinjau laporan.',
              style: TextStyle(fontSize: 10.5, color: AppColors.subtle),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12.5),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
    );
  }
}

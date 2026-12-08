import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ui/app_components.dart';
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
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  late final SystemSettingsBloc _bloc;
  bool _photoRequired = false;
  bool _canEdit = false;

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

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    _bloc.add(
      SystemSettingsSaveRequested(
        SystemSettingsEntity(
          companyName: _nameCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          siteSurveyPhotoRequired: _photoRequired,
          canEditSettings: _canEdit,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pengaturan Sistem',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: Column(
        children: [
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
                    _nameCtrl.text = settings.companyName;
                    _addressCtrl.text = settings.address;
                    _phoneCtrl.text = settings.phone;
                    _emailCtrl.text = settings.email;
                    _photoRequired = settings.siteSurveyPhotoRequired;
                    _canEdit = settings.canEditSettings;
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
                            padding: const EdgeInsets.all(16),
                            children: [
                              Material(
                                color: Colors.white,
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
                                                    : 'Simpan Pengaturan',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )),
            ),
          ),
        ],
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

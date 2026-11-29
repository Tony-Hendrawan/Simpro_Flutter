import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';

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

  bool _photoRequired = false;
  bool _canEdit = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!AppServices.isInitialized) {
      if (!mounted) return;
      setState(() {
        _error = 'Layanan aplikasi belum siap.';
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AppServices.instance.apiClient.get('/settings');
      final d = res.dataMap;
      if (!mounted) return;
      setState(() {
        final company = d['company_name']?.toString() ?? '';
        _nameCtrl.text = company.isNotEmpty ? company : 'CV Arthamas Graha';
        _addressCtrl.text = d['address']?.toString() ?? '';
        _phoneCtrl.text = d['phone']?.toString() ?? '';
        _emailCtrl.text = d['email']?.toString() ?? '';
        _photoRequired = d['site_survey_photo_required'] == true;
        _canEdit = d['can_edit_settings'] == true;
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

  Future<void> _save() async {
    if (!AppServices.isInitialized) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final res = await AppServices.instance.apiClient.put(
        '/settings',
        body: {
          'company_name': _nameCtrl.text.trim(),
          'address': _addressCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'site_survey_photo_required': _photoRequired,
        },
      );
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : (_error != null
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: AppErrorCard(message: _error!, onRetry: _load),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Material(
                            color: Colors.white,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: _deco('Email'),
                                      validator: (v) {
                                        final val = (v ?? '').trim();
                                        if (val.isEmpty) {
                                          return 'Email wajib diisi';
                                        }
                                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                            .hasMatch(val)) {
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
                                          ? (v) =>
                                              setState(() => _photoRequired = v)
                                          : null,
                                    ),
                                    if (_canEdit) ...[
                                      const SizedBox(height: 14),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: _saving ? null : _save,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                          ),
                                          child: Text(
                                            _saving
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

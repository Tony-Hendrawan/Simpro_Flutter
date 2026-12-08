import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/platform/platform_io.dart';
import '../../../../core/ui/app_components.dart';

class ReportsExportPage extends StatefulWidget {
  const ReportsExportPage({super.key});

  static const String routeName = '/reports-export';

  @override
  State<ReportsExportPage> createState() => _ReportsExportPageState();
}

class _ReportsExportPageState extends State<ReportsExportPage> {
  String _selectedType = 'proyek';
  String _selectedProject = 'all';
  String _selectedFormat = 'pdf';

  List<String> _availableTypes = const ['proyek', 'keuangan', 'material', 'progres'];
  List<Map<String, dynamic>> _projects = const [];
  bool _loadingMeta = true;
  bool _exporting = false;
  String? _metaError;
  Map<String, dynamic>? _jsonPreview;

  static const _typeLabels = {
    'proyek': 'Laporan Proyek',
    'keuangan': 'Laporan Keuangan',
    'material': 'Laporan Pengadaan Material',
    'progres': 'Laporan Progres Lapangan',
  };

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  static const String _reportsMetaCacheKey = 'reports_export_meta_v1';

  Future<void> _loadMeta() async {
    if (!AppServices.isInitialized) {
      if (!mounted) return;
      setState(() {
        _metaError = 'Layanan aplikasi belum siap.';
        _loadingMeta = false;
      });
      return;
    }
    setState(() {
      _loadingMeta = true;
      _metaError = null;
    });

    final db = AppServices.instance.db;
    final cached = await db.readCacheMap(_reportsMetaCacheKey);
    if (cached != null && mounted) {
      _applyMetaMap(cached);
    }

    try {
      final res = await AppServices.instance.apiClient.get('/reports');
      await db.writeCache(_reportsMetaCacheKey, res.dataMap);
      if (!mounted) return;
      _applyMetaMap(res.dataMap);
    } catch (e) {
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _metaError = null;
          _loadingMeta = false;
        });
        return;
      }
      setState(() {
        _metaError = 'Mode offline: belum ada riwayat laporan tersimpan.';
        _loadingMeta = false;
      });
    }
  }

  void _applyMetaMap(Map<String, dynamic> dataMap) {
    final types = (dataMap['available_report_types'] as List? ?? const [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    final projects = (dataMap['projects'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    setState(() {
      if (types.isNotEmpty) {
        _availableTypes = types;
        if (!_availableTypes.contains(_selectedType)) {
          _selectedType = _availableTypes.first;
        }
      }
      _projects = projects;
      final projIds = ['all', ...projects.map((p) => '${p['id']}')];
      _selectedProject =
          safeDropdownValue<String>(_selectedProject, projIds, fallback: 'all')!;
      _loadingMeta = false;
    });
  }

  Future<void> _export() async {
    if (!AppServices.isInitialized) return;
    if (!AccessControl.canPermission(AppPermissions.reportsExport)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun Anda tidak memiliki izin ekspor laporan.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() {
      _exporting = true;
      _jsonPreview = null;
    });
    try {
      if (_selectedFormat == 'json') {
        final res = await AppServices.instance.apiClient.post(
          '/reports/export',
          body: {
            'report_type': _selectedType,
            'project_id': _selectedProject,
            'format': 'json',
          },
        );
        if (!mounted) return;
        setState(() {
          _jsonPreview = res.dataMap;
          _exporting = false;
        });
      } else {
        final response = await AppServices.instance.apiClient.postBytes(
          '/reports/export',
          body: {
            'report_type': _selectedType,
            'project_id': _selectedProject,
            'format': _selectedFormat,
          },
        );
        final ext = _selectedFormat == 'excel' ? 'csv' : 'pdf';
        final filename =
            'laporan_${_selectedType}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        final savedLocation = await saveDownloadedBytes(
          filename,
          response.bodyBytes,
        );
        if (!mounted) return;
        setState(() => _exporting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Berhasil disimpan: $savedLocation'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canExport =
        AccessControl.canPermission(AppPermissions.reportsExport);
    final projValues = ['all', ..._projects.map((p) => '${p['id']}')];
    final safeProject = safeDropdownValue<String>(
      _selectedProject,
      projValues,
      fallback: 'all',
    );
    final safeFormat = safeDropdownValue<String>(
      _selectedFormat,
      const ['json', 'pdf', 'excel'],
      fallback: 'pdf',
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Generate Laporan',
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
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_loadingMeta) const LinearProgressIndicator(minHeight: 2),
                if (_metaError != null) ...[
                  AppErrorCard(message: _metaError!, onRetry: _loadMeta),
                  const SizedBox(height: 12),
                ],
                if (!canExport)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Text(
                      'Anda tidak memiliki izin ekspor laporan.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Jenis Laporan',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _availableTypes.map((type) {
                          return ChoiceChip(
                            label: Text(
                              _typeLabels[type] ?? type,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: _selectedType == type,
                            onSelected: (_) =>
                                setState(() => _selectedType = type),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: safeProject,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Cakupan Proyek',
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text(
                              'Semua Proyek',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ..._projects.map(
                            (p) => DropdownMenuItem(
                              value: '${p['id']}',
                              child: Text(
                                '${p['project_code']} — ${p['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedProject = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: safeFormat,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Format Keluaran',
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'json',
                            child: Text(
                              'Pratinjau Langsung di Aplikasi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'pdf',
                            child: Text(
                              'Dokumen PDF (.pdf)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'excel',
                            child: Text(
                              'Spreadsheet Excel/CSV (.csv)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedFormat = v);
                        },
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: (!canExport || _exporting) ? null : _export,
                          icon: _exporting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.file_download_outlined),
                          label: Text(
                            _selectedFormat == 'json'
                                ? 'Tampilkan Laporan'
                                : 'Generate & Simpan File',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_jsonPreview != null) ...[
                  const SizedBox(height: 14),
                  _buildPreviewCard(_jsonPreview!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(Map<String, dynamic> data) {
    final headers = (data['headers'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    final rows = (data['rows'] as List? ?? const [])
        .whereType<List>()
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_typeLabels[data['report_type']] ?? 'Laporan'} (${data['total_count'] ?? rows.length} baris)',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            const Text('Tidak ada data untuk filter ini.')
          else
            ...rows.take(20).map(
              (row) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < row.length && i < headers.length; i++)
                      Text(
                        '${headers[i]}: ${row[i]}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: i == 0 ? FontWeight.bold : FontWeight.normal,
                          color: AppColors.ink,
                        ),
                      ),
                    const Divider(height: 12),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

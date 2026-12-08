import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/platform/platform_io.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/pdf_preview_page.dart';
import '../../data/repositories/reports_repository.dart';
import '../../domain/entities/report_export_result.dart';
import '../../domain/use_cases/export_report_use_case.dart';
import '../../domain/use_cases/get_reports_metadata_use_case.dart';
import '../blocs/reports_export_bloc.dart';
import '../blocs/reports_export_event.dart';
import '../blocs/reports_export_state.dart';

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

  late final ReportsExportBloc _bloc;

  static const _typeLabels = {
    'proyek': 'Laporan Proyek',
    'keuangan': 'Laporan Keuangan',
    'material': 'Laporan Pengadaan Material',
    'progres': 'Laporan Progres Lapangan',
  };

  @override
  void initState() {
    super.initState();
    final repository = ReportsRepository();
    _bloc = ReportsExportBloc(
      getMetadataUseCase: GetReportsMetadataUseCase(repository),
      exportReportUseCase: ExportReportUseCase(repository),
    )..add(const ReportsMetadataLoadRequested());
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    super.dispose();
  }

  void _loadMeta() {
    _bloc.add(const ReportsMetadataLoadRequested());
  }

  void _export() {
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
    _bloc.add(
      ReportExportRequested(
        reportType: _selectedType,
        projectId: _selectedProject,
        format: _selectedFormat,
      ),
    );
  }

  Future<void> _saveExportFile(ReportExportResult result) async {
    final ext = result.format == 'excel' ? 'csv' : 'pdf';
    final filename =
        'laporan_${result.reportType}_${DateTime.now().millisecondsSinceEpoch}.$ext';
    try {
      final savedLocation = await saveDownloadedBytes(filename, result.bytes!);
      if (!mounted) return;
      if (ext == 'pdf') {
        await PdfPreviewPage.openBytes(
          context,
          bytes: result.bytes!,
          title: 'Laporan ${result.reportType}',
          savedLocationHint: savedLocation,
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil disimpan: $savedLocation'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canExport = AccessControl.canPermission(AppPermissions.reportsExport);
    return BlocConsumer<ReportsExportBloc, ReportsExportState>(
      bloc: _bloc,
      listenWhen: (previous, current) =>
          previous.metadata != current.metadata ||
          previous.exportResult != current.exportResult ||
          previous.feedbackId != current.feedbackId,
      listener: (context, state) {
        final metadata = state.metadata;
        if (metadata != null) {
          setState(() {
            if (metadata.availableTypes.isNotEmpty &&
                !metadata.availableTypes.contains(_selectedType)) {
              _selectedType = metadata.availableTypes.first;
            }
            final projectIds = [
              'all',
              ...metadata.projects.map((project) => project.id),
            ];
            _selectedProject = safeDropdownValue<String>(
              _selectedProject,
              projectIds,
              fallback: 'all',
            )!;
          });
        }
        final result = state.exportResult;
        if (result?.bytes != null) unawaited(_saveExportFile(result!));
        if (state.feedback != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.feedback!),
              backgroundColor: state.feedbackSuccess
                  ? AppColors.success
                  : AppColors.danger,
            ),
          );
        }
      },
      builder: (context, state) {
        final availableTypes = state.metadata?.availableTypes.isNotEmpty == true
            ? state.metadata!.availableTypes
            : const ['proyek', 'keuangan', 'material', 'progres'];
        final projects = state.metadata?.projects ?? const [];
        final projectValues = ['all', ...projects.map((project) => project.id)];
        final safeProject = safeDropdownValue<String>(
          _selectedProject,
          projectValues,
          fallback: 'all',
        );
        final safeFormat = safeDropdownValue<String>(_selectedFormat, const [
          'json',
          'pdf',
          'excel',
        ], fallback: 'pdf');
        final jsonPreview = state.exportResult?.preview;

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
                    if (state.loadingMetadata)
                      const LinearProgressIndicator(minHeight: 2),
                    if (state.metadataError != null) ...[
                      AppErrorCard(
                        message: state.metadataError!,
                        onRetry: _loadMeta,
                      ),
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
                            children: availableTypes.map((type) {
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
                              ...projects.map(
                                (project) => DropdownMenuItem(
                                  value: project.id,
                                  child: Text(
                                    '${project.projectCode} — ${project.name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _selectedProject = v);
                              }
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
                              if (v != null) {
                                setState(() => _selectedFormat = v);
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: (!canExport || state.exporting)
                                  ? null
                                  : _export,
                              icon: state.exporting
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                            ),
                          ),
                          if (state.exportResult?.bytes != null &&
                              state.exportResult?.format == 'pdf') ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ViewDocumentButton(
                                onPressed: () => PdfPreviewPage.openBytes(
                                  context,
                                  bytes: state.exportResult!.bytes!,
                                  title: 'Laporan ${state.exportResult!.reportType}',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (jsonPreview != null) ...[
                      const SizedBox(height: 14),
                      _buildPreviewCard(jsonPreview),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreviewCard(Map<String, dynamic> data) {
    final headers = (data['headers'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    final rows = (data['rows'] as List? ?? const []).whereType<List>().toList();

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
            ...rows
                .take(20)
                .map(
                  (row) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (
                          var i = 0;
                          i < row.length && i < headers.length;
                          i++
                        )
                          Text(
                            '${headers[i]}: ${row[i]}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: i == 0
                                  ? FontWeight.bold
                                  : FontWeight.normal,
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

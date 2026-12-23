import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/platform/platform_io.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/modern_select_field.dart';
import '../../../../core/ui/pdf_preview_page.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/reports_repository.dart';
import '../../domain/entities/report_export_result.dart';
import '../../domain/entities/report_preview_entity.dart';
import '../../domain/entities/report_project_entity.dart';
import '../../domain/entities/reports_metadata_entity.dart';
import '../../domain/repositories/reports_repository_contract.dart';
import '../../domain/use_cases/export_report_use_case.dart';
import '../../domain/use_cases/get_reports_metadata_use_case.dart';
import '../blocs/reports_export_bloc.dart';
import '../blocs/reports_export_event.dart';
import '../blocs/reports_export_state.dart';

class ReportsExportPage extends StatefulWidget {
  final ReportsRepositoryContract? repository;

  const ReportsExportPage({super.key, this.repository});

  static const String routeName = '/reports-export';

  @override
  State<ReportsExportPage> createState() => _ReportsExportPageState();
}

class _ReportsExportPageState extends State<ReportsExportPage> {
  String _selectedType = 'proyek';
  String _selectedProject = 'all';
  String _selectedFormat = 'pdf';
  String _selectedStatus = '';
  String _datePreset = 'all';
  DateTime? _dateFrom;
  DateTime? _dateTo;
  bool _includeSummary = true;
  bool _includeNotes = true;
  bool _includeDetails = true;
  final Set<String> _reportSections = {
    'keuangan',
    'material',
    'invoice',
    'aset',
    'proyek',
    'progres',
  };
  int _tabIndex = 0;
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourExportKey = GlobalKey();

  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  late final ReportsExportBloc _bloc;

  static const _typeLabels = {
    'proyek': 'Proyek',
    'keuangan': 'Keuangan',
    'material': 'Material',
    'progres': 'Progres',
    'invoice': 'Invoice & Kwitansi',
    'aset': 'Alat Berat & Aset',
    'bulanan': 'Laporan Lengkap Bulanan',
  };

  static const _typeIcons = {
    'proyek': Icons.apartment_rounded,
    'keuangan': Icons.account_balance_wallet_rounded,
    'material': Icons.inventory_2_rounded,
    'progres': Icons.trending_up_rounded,
    'invoice': Icons.receipt_long_rounded,
    'aset': Icons.construction_rounded,
    'bulanan': Icons.summarize_rounded,
  };

  static const Map<String, Map<String, String>> _fallbackFilterOptions = {
    'proyek': {
      'aktif': 'Aktif',
      'perencanaan': 'Perencanaan',
      'tertunda': 'Tertunda',
      'selesai': 'Selesai',
      'dibatalkan': 'Dibatalkan',
    },
    'keuangan': {'income': 'Pemasukan', 'expense': 'Pengeluaran'},
    'material': {
      'pending': 'Menunggu ACC',
      'approved': 'Disetujui',
      'delivered': 'Diterima / Terkirim',
      'rejected': 'Ditolak',
    },
    'progres': {'completed': 'Selesai (100%)', 'ongoing': 'Sedang Berjalan'},
  };

  @override
  @override
  void initState() {
    super.initState();
    final repo = widget.repository ?? ReportsRepository();
    _bloc = ReportsExportBloc(
      getMetadataUseCase: GetReportsMetadataUseCase(repo),
      exportReportUseCase: ExportReportUseCase(repo),
      repository: repo,
    )..add(const ReportsMetadataLoadRequested());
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
      storageKey: 'reports_export_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Laporan',
          description:
              'Lihat jenis laporan yang sedang dipilih, jumlah data yang siap dicetak, dan format file aktif.',
          borderRadius: 18,
        ),
        SpotlightStep(
          targetKey: _tourExportKey,
          icon: Icons.file_download_outlined,
          title: 'Unduh Laporan PDF / Excel',
          description:
              'Pilih jenis laporan, proyek, dan periode waktu, lalu tekan tombol Unduh Laporan untuk membuat file siap pakai.',
          borderRadius: 16,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  String? _toApiDate(DateTime? d) {
    if (d == null) return null;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _toDisplayDate(DateTime? d) {
    if (d == null) return 'Pilih Tanggal';
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  void _loadMeta() {
    _bloc.add(const ReportsMetadataLoadRequested());
  }

  void _loadPreview({bool debounced = false}) {
    _debounce?.cancel();
    void dispatch() {
      _bloc.add(
        ReportPreviewLoadRequested(
          reportType: _selectedType,
          projectId: _selectedProject,
          dateFrom: _toApiDate(_dateFrom),
          dateTo: _toApiDate(_dateTo),
          statusFilter: _selectedStatus.isEmpty ? null : _selectedStatus,
          search: _searchCtrl.text.trim().isEmpty
              ? null
              : _searchCtrl.text.trim(),
          includeSummary: _includeSummary,
          includeNotes: _includeNotes,
          includeDetails: _includeDetails,
          reportSections: _selectedType == 'bulanan'
              ? _reportSections.toList()
              : const [],
        ),
      );
    }

    if (debounced) {
      _debounce = Timer(const Duration(milliseconds: 300), dispatch);
    } else {
      dispatch();
    }
  }

  void _applyDatePreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _datePreset = preset;
      switch (preset) {
        case 'today':
          _dateFrom = today;
          _dateTo = today;
          break;
        case '7d':
          _dateFrom = today.subtract(const Duration(days: 6));
          _dateTo = today;
          break;
        case 'month':
          _dateFrom = DateTime(now.year, now.month, 1);
          _dateTo = today;
          break;
        case 'year':
          _dateFrom = DateTime(now.year, 1, 1);
          _dateTo = today;
          break;
        default:
          _dateFrom = null;
          _dateTo = null;
      }
    });
    _loadPreview();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart
        ? (_dateFrom ?? DateTime.now())
        : (_dateTo ?? _dateFrom ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: isStart ? 'Pilih Tanggal Mulai' : 'Pilih Tanggal Selesai',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _datePreset = 'custom';
      if (isStart) {
        _dateFrom = picked;
        if (_dateTo != null && _dateTo!.isBefore(picked)) {
          _dateTo = picked;
        }
      } else {
        _dateTo = picked;
        if (_dateFrom != null && picked.isBefore(_dateFrom!)) {
          _dateFrom = picked;
        }
      }
    });
    _loadPreview();
  }

  void _resetFilters() {
    setState(() {
      _selectedProject = 'all';
      _selectedStatus = '';
      _datePreset = 'all';
      _dateFrom = null;
      _dateTo = null;
      _includeSummary = true;
      _includeNotes = true;
      _includeDetails = true;
      _reportSections
        ..clear()
        ..addAll(const [
          'keuangan',
          'material',
          'invoice',
          'aset',
          'proyek',
          'progres',
        ]);
      _searchCtrl.clear();
    });
    _loadPreview();
  }

  Future<void> _openProjectPickerSheet(
    List<ReportProjectEntity> projects,
  ) async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = projects.where((p) {
            if (q.isEmpty) return true;
            return p.name.toLowerCase().contains(q) ||
                (p.projectCode ?? '').toLowerCase().contains(q);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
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
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const Text(
                  'Pilih Proyek Laporan',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  onChanged: (_) => setSheetState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari kode atau nama proyek...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.all_inclusive_rounded,
                          color: Color(0xFF1D4ED8),
                        ),
                        title: const Text(
                          'Semua Proyek',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: _selectedProject == 'all'
                            ? const Icon(
                                Icons.check_circle,
                                color: Color(0xFF1D4ED8),
                                size: 18,
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, 'all'),
                      ),
                      const Divider(height: 1),
                      ...filtered.map(
                        (p) => ListTile(
                          dense: true,
                          title: Text(
                            p.projectCode != null && p.projectCode!.isNotEmpty
                                ? '${p.projectCode} — ${p.name}'
                                : p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: _selectedProject == p.id
                              ? const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF1D4ED8),
                                  size: 18,
                                )
                              : null,
                          onTap: () => Navigator.pop(ctx, p.id),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
    if (picked != null && picked != _selectedProject && mounted) {
      setState(() => _selectedProject = picked);
      _loadPreview();
    }
  }

  void _export() {
    if (widget.repository == null && !AppServices.isInitialized) return;
    if (widget.repository == null &&
        !AccessControl.canPermission(AppPermissions.reportsExport)) {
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
        dateFrom: _toApiDate(_dateFrom),
        dateTo: _toApiDate(_dateTo),
        statusFilter: _selectedStatus.isEmpty ? null : _selectedStatus,
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        includeSummary: _includeSummary,
        includeNotes: _includeNotes,
        includeDetails: _includeDetails,
        reportSections: _selectedType == 'bulanan'
            ? _reportSections.toList()
            : const [],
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
          title:
              'Laporan ${_typeLabels[result.reportType] ?? result.reportType}',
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

  void _openRowDetailSheet(List<String> headers, List<dynamic> row) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const Text(
                'Detail Baris Laporan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ...List.generate(headers.length, (i) {
                final val = i < row.length ? '${row[i] ?? '-'}' : '-';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          headers[i],
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: Text(
                          val,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _requiredLabel(String text) {
    return Text.rich(
      TextSpan(
        text: '$text ',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        children: const [
          TextSpan(
            text: '*',
            style: TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Map<String, String> _statusOptionsFor(
    String type,
    ReportsMetadataEntity? meta,
  ) {
    final fromMeta = meta?.availableReports
        .where((r) => r.type == type)
        .firstOrNull;
    if (fromMeta != null && fromMeta.filterOptions.isNotEmpty) {
      return fromMeta.filterOptions;
    }
    return _fallbackFilterOptions[type] ?? const {};
  }

  @override
  Widget build(BuildContext context) {
    final canExport =
        widget.repository != null ||
        AccessControl.canPermission(AppPermissions.reportsExport);

    return BlocConsumer<ReportsExportBloc, ReportsExportState>(
      bloc: _bloc,
      listener: (context, state) {
        final types = state.metadata?.availableTypes ?? const <String>[];
        if (types.isNotEmpty && !types.contains(_selectedType)) {
          setState(() {
            _selectedType = types.first;
            _selectedStatus = '';
          });
        }
        if (state.metadata != null &&
            state.preview == null &&
            !state.loadingPreview &&
            state.previewError == null) {
          _loadPreview();
        }
        if (state.feedback != null && state.feedback!.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.feedback!),
              backgroundColor: state.feedbackSuccess
                  ? AppColors.success
                  : AppColors.danger,
            ),
          );
        }
        final result = state.exportResult;
        if (result != null && result.bytes != null) {
          unawaited(_saveExportFile(result));
        }
      },
      builder: (context, state) {
        final meta = state.metadata;
        final types = meta?.availableTypes ?? const <String>[];
        final projects = meta?.projects ?? const <ReportProjectEntity>[];
        final recentExports =
            meta?.recentExports ?? const <RecentReportExportEntity>[];
        final showHistoryTab =
            (meta?.canViewRecentExports ?? false) || recentExports.isNotEmpty;

        final selectedProjectLabel = _selectedProject == 'all'
            ? 'Semua Proyek'
            : projects
                      .where((p) => p.id == _selectedProject)
                      .map(
                        (p) =>
                            p.projectCode != null && p.projectCode!.isNotEmpty
                            ? '${p.projectCode} — ${p.name}'
                            : p.name,
                      )
                      .firstOrNull ??
                  'Semua Proyek';

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              ProgressModernHeader(
                eyebrow: '',
                title: 'Laporan Proyek',
                backButtonKey: const Key('reports_back_button'),
                onBack: () => Navigator.of(context).pop(),
                solidCard: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpringPressButton(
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
                    IconButton(
                      onPressed: _loadMeta,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppColors.ink,
                        size: 20,
                      ),
                      tooltip: 'Muat Ulang',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: state.loadingMetadata && meta == null
                    ? const Center(child: CircularProgressIndicator())
                    : state.metadataError != null && meta == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 36,
                                color: AppColors.danger,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                state.metadataError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _loadMeta,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        children: [
                          StaggeredEntrance(
                            index: 0,
                            child: _buildMonitorStrip(
                              types.length,
                              state.preview?.totalCount ?? 0,
                              recentExports.length,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Panduan singkat collapsible untuk user non-IT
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
                                          '1. Pilih jenis laporan & proyek.\n2. Atur periode waktu bila perlu.\n3. Pilih PDF (siap cetak) atau Excel (bisa diedit), lalu tekan Unduh Laporan.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.45,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        SpringPressButton(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          onTap: () =>
                                              _startSpotlightTour(force: true),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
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
                                                    fontWeight: FontWeight.w700,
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
                          if (state.isOffline) ...[
                            Container(
                              padding: const EdgeInsets.all(11),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFDE68A),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.wifi_off_rounded,
                                    size: 18,
                                    color: Color(0xFFD97706),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Mode Offline — menampilkan pratinjau cache lokal. Ekspor PDF/Excel server dinonaktifkan sementara.',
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
                          if (showHistoryTab) ...[
                            _buildSegmentedTabs(),
                            const SizedBox(height: 12),
                          ],
                          if (_tabIndex == 1 && showHistoryTab)
                            _buildRecentExportsSection(recentExports)
                          else ...[
                            _buildFilterCard(
                              types: types,
                              projects: projects,
                              selectedProjectLabel: selectedProjectLabel,
                              statusOptions: _statusOptionsFor(
                                _selectedType,
                                meta,
                              ),
                              canExport: canExport,
                              state: state,
                            ),
                            const SizedBox(height: 12),
                            _buildPreviewSection(state),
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

  Widget _buildMonitorStrip(int typesCount, int totalRows, int historyCount) {
    final activeTypeLabel = _typeLabels[_selectedType] ?? _selectedType;
    return Container(
      key: _tourSummaryKey,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF000080), Color(0xFF1E3A8A)],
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
      child: Column(
        key: const Key('reports_monitor_strip'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jenis Laporan Aktif',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDCE7FF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activeTypeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _selectedFormat.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Data',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFFDCE7FF),
                        ),
                      ),
                      Text(
                        '$totalRows baris',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF86EFAC),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Riwayat Unduh',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFFDCE7FF),
                        ),
                      ),
                      Text(
                        '$historyCount file ($typesCount jenis)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    Widget tabBtn(int idx, String label) {
      final selected = _tabIndex == idx;
      return Expanded(
        child: Material(
          color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: Key('reports_tab_$idx'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _tabIndex = idx),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [tabBtn(0, 'Buat & Pratinjau'), tabBtn(1, 'Riwayat Ekspor')],
      ),
    );
  }

  Widget _buildFilterCard({
    required List<String> types,
    required List<ReportProjectEntity> projects,
    required String selectedProjectLabel,
    required Map<String, String> statusOptions,
    required bool canExport,
    required ReportsExportState state,
  }) {
    final presets = const [
      ('today', 'Hari Ini'),
      ('7d', '7 Hari Terakhir'),
      ('month', 'Bulan Ini'),
      ('year', 'Tahun Ini'),
      ('all', 'Semua Periode'),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _requiredLabel('Jenis Laporan'),
              TextButton.icon(
                key: const Key('reports_reset_filter_button'),
                onPressed: _resetFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 15),
                label: const Text(
                  'Reset Filter',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: types.map((t) {
                final selected = t == _selectedType;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('report_type_chip_$t'),
                    avatar: Icon(
                      _typeIcons[t] ?? Icons.description_outlined,
                      size: 16,
                      color: selected ? Colors.white : const Color(0xFF1D4ED8),
                    ),
                    label: Text(_typeLabels[t] ?? t),
                    selected: selected,
                    selectedColor: const Color(0xFF1D4ED8),
                    backgroundColor: const Color(0xFFF8FAFC),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.ink,
                    ),
                    side: BorderSide(
                      color: selected
                          ? const Color(0xFF1D4ED8)
                          : AppColors.border,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedType = t;
                        _selectedStatus = '';
                      });
                      _loadPreview();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          if (_selectedType == 'bulanan') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bagian Laporan Bulanan',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih data yang ingin dimasukkan ke laporan terpadu.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 0,
                    children:
                        const [
                              ('keuangan', 'Keuangan'),
                              ('material', 'Material'),
                              ('invoice', 'Invoice & Kwitansi'),
                              ('aset', 'Alat & Aset'),
                              ('proyek', 'Proyek'),
                              ('progres', 'Progres'),
                            ]
                            .map(
                              (entry) => FilterChip(
                                label: Text(
                                  entry.$2,
                                  style: TextStyle(fontSize: 11),
                                ),
                                selected: _reportSections.contains(entry.$1),
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _reportSections.add(entry.$1);
                                    } else if (_reportSections.length > 1) {
                                      _reportSections.remove(entry.$1);
                                    }
                                  });
                                  _loadPreview();
                                },
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Proyek',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              if (_selectedProject != 'all')
                GestureDetector(
                  onTap: () {
                    setState(() => _selectedProject = 'all');
                    _loadPreview();
                  },
                  child: const Text(
                    'Semua Proyek',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          InkWell(
            key: const Key('reports_project_filter_button'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openProjectPickerSheet(projects),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.folder_outlined,
                    size: 18,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selectedProjectLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Periode Tanggal',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: presets.map((p) {
                final active = _datePreset == p.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    key: Key('report_date_preset_${p.$1}'),
                    label: Text(
                      p.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? const Color(0xFF1D4ED8) : AppColors.ink,
                      ),
                    ),
                    backgroundColor: active
                        ? const Color(0xFFEFF6FF)
                        : const Color(0xFFF8FAFC),
                    side: BorderSide(
                      color: active
                          ? const Color(0xFF93C5FD)
                          : AppColors.border,
                    ),
                    onPressed: () => _applyDatePreset(p.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickDate(isStart: true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _dateFrom == null
                                ? 'Dari (DD/MM/YYYY)'
                                : _toDisplayDate(_dateFrom),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickDate(isStart: false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _dateTo == null
                                ? 'Sampai (DD/MM/YYYY)'
                                : _toDisplayDate(_dateTo),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (statusOptions.isNotEmpty) ...[
            const SizedBox(height: 12),
            ModernSelectField<String>(
              key: Key('report_status_dropdown_$_selectedType'),
              label: 'Filter Status',
              hint: 'Semua',
              icon: Icons.filter_list_rounded,
              value: statusOptions.containsKey(_selectedStatus)
                  ? _selectedStatus
                  : '',
              options: [
                const ModernSelectOption<String>(
                  value: '',
                  label: 'Semua',
                  subtitle: 'Tampilkan seluruh status',
                  icon: Icons.apps_rounded,
                ),
                ...statusOptions.entries.map(
                  (e) => ModernSelectOption<String>(
                    value: e.key,
                    label: e.value,
                    icon: Icons.label_outline_rounded,
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _selectedStatus = v ?? '');
                _loadPreview();
              },
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => _loadPreview(debounced: true),
            decoration:
                appCleanInputDecoration(
                  'Cari nama, catatan, atau petugas...',
                  icon: Icons.search_rounded,
                ).copyWith(
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                            _loadPreview();
                          },
                        )
                      : null,
                ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Opsi Bagian Laporan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilterChip(
                label: const Text('Ringkasan Eksekutif'),
                selected: _includeSummary,
                selectedColor: const Color(0xFFEFF6FF),
                onSelected: (v) {
                  setState(() => _includeSummary = v);
                  _loadPreview();
                },
              ),
              FilterChip(
                label: const Text('Catatan / Keterangan'),
                selected: _includeNotes,
                selectedColor: const Color(0xFFEFF6FF),
                onSelected: (v) {
                  setState(() => _includeNotes = v);
                  _loadPreview();
                },
              ),
              FilterChip(
                label: const Text('Detail Item'),
                selected: _includeDetails,
                selectedColor: const Color(0xFFEFF6FF),
                onSelected: (v) {
                  setState(() => _includeDetails = v);
                  _loadPreview();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          _requiredLabel('Format Ekspor'),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _formatOptionCard(
                  format: 'pdf',
                  label: 'Dokumen PDF',
                  icon: Icons.picture_as_pdf_rounded,
                  color: const Color(0xFFDC2626),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _formatOptionCard(
                  format: 'excel',
                  label: 'Excel (CSV)',
                  icon: Icons.table_view_rounded,
                  color: const Color(0xFF047857),
                ),
              ),
            ],
          ),
          if (state.exporting) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          state.exportStage.isNotEmpty
                              ? state.exportStage
                              : 'Memproses laporan...',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                      Text(
                        '${state.exportProgress}%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: state.exportProgress / 100.0,
                    ),
                    duration: const Duration(milliseconds: 180),
                    builder: (_, value, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFDBEAFE),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          state.exportProgress >= 100
                              ? AppColors.success
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (canExport) ...[
            const SizedBox(height: 14),
            SizedBox(
              key: _tourExportKey,
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('reports_export_submit_button'),
                onPressed: (state.exporting || state.isOffline)
                    ? null
                    : _export,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  state.exporting
                      ? 'Mengekspor (${state.exportProgress}%)...'
                      : (_selectedFormat == 'excel'
                            ? 'Generate & Unduh Excel (CSV)'
                            : 'Generate & Unduh PDF'),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _formatOptionCard({
    required String format,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    final selected = _selectedFormat == format;
    return InkWell(
      key: Key('report_format_card_$format'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selectedFormat = format),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.08)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? color : AppColors.muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? color : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewSection(ReportsExportState state) {
    final preview = state.preview;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pratinjau Data Laporan',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('reports_refresh_preview_button'),
                onPressed: state.loadingPreview ? null : () => _loadPreview(),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text(
                  'Perbarui Pratinjau',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (state.loadingPreview)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.previewError != null && preview == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                state.previewError!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            )
          else if (preview != null) ...[
            Text(
              '${preview.projectLabel} • ${preview.periodLabel} • ${preview.totalCount} data',
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            if (preview.summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: preview.summary.map((m) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${m.label}: ${m.value}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 10),
            if (preview.rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Tidak ada baris data yang ditampilkan untuk filter/opsi saat ini.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              )
            else
              ...preview.rows.take(15).map((row) {
                final title = row.length > 1
                    ? '${row[0]} — ${row[1]}'
                    : (row.isNotEmpty ? '${row[0]}' : '-');
                final subtitle = row.length > 2
                    ? '${preview.headers.length > 2 ? preview.headers[2] : ''}: ${row[2]}'
                    : '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _openRowDetailSheet(preview.headers, row),
                        child: const Text(
                          'Lihat Detail',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentExportsSection(List<RecentReportExportEntity> items) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            'Belum ada riwayat ekspor laporan.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ),
      );
    }
    return Column(
      children: items.map((item) {
        final isExcel =
            item.action.toLowerCase().contains('excel') ||
            item.action.toLowerCase().contains('csv');
        final badgeColor = isExcel
            ? const Color(0xFF047857)
            : const Color(0xFFDC2626);
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isExcel
                      ? Icons.table_view_rounded
                      : Icons.picture_as_pdf_rounded,
                  size: 18,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.action,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.user,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

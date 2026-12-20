import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/documents_repository.dart';
import '../../domain/entities/document_entity.dart';
import '../../domain/use_cases/delete_document_use_case.dart';
import '../../domain/use_cases/get_documents_use_case.dart';
import '../../domain/use_cases/toggle_document_archive_use_case.dart';
import '../../domain/use_cases/upload_document_use_case.dart';
import '../blocs/documents_bloc.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  static const String routeName = '/documents';

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  int _tabIndex = 0; // 0 = active, 1 = archived
  int _tabDirection = 1;
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final DocumentsBloc _bloc;
  late final UploadDocumentUseCase _uploadDocumentUseCase;

  List<ProjectModel> _projects = const [];
  String _selectedCategory = 'semua';
  int? _selectedProjectId;
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourArchiveKey = GlobalKey();
  final _tourUploadKey = GlobalKey();
  final _tourFilterKey = GlobalKey();

  static const _categories = [
    ('semua', 'Semua'),
    ('legal', 'Legalitas'),
    ('kontrak', 'Kontrak SPK'),
    ('gambar_kerja', 'Gambar DED'),
    ('rab', 'RAB'),
    ('laporan', 'Laporan'),
    ('lainnya', 'Lainnya'),
  ];

  @override
  void initState() {
    super.initState();
    final repository = DocumentsRepository();
    _uploadDocumentUseCase = UploadDocumentUseCase(repository);
    _bloc = DocumentsBloc(
      getDocumentsUseCase: GetDocumentsUseCase(repository),
      toggleArchiveUseCase: ToggleDocumentArchiveUseCase(repository),
      deleteDocumentUseCase: DeleteDocumentUseCase(repository),
    );
    unawaited(_loadProjects());
    _load();
  }

  Future<void> _loadProjects() async {
    try {
      final list = (await _projectsRepo.fetchProjects()).projects;
      if (mounted) setState(() => _projects = list);
    } catch (_) {
      try {
        final list = (await _projectsRepo.readCached())?.projects ?? const [];
        if (mounted) setState(() => _projects = list);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    final tab = _tabIndex == 1 ? 'archived' : 'active';
    await _bloc.load(
      tab: tab,
      category: _selectedCategory,
      search: _searchCtrl.text,
    );
    if (mounted && !_tourChecked) {
      _tourChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_startSpotlightTour(force: false));
      });
    }
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final canCreate = AccessControl.canPermission(
      AppPermissions.documentsCreate,
    );
    final canArchiveView =
        canCreate ||
        AccessControl.canPermission(AppPermissions.documentsDelete) ||
        AccessControl.isOwner;

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'documents_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Manajemen Dokumen',
          description:
              'Lihat total berkas proyek, jumlah dokumen aktif, dan yang tersimpan di arsip.',
          borderRadius: 18,
        ),
        if (canArchiveView)
          SpotlightStep(
            targetKey: _tourArchiveKey,
            icon: Icons.inventory_2_outlined,
            title: 'Ikon Arsip Dokumen',
            description:
                'Ketuk ikon arsip ini untuk beralih cepat antara Dokumen Aktif dan Dokumen Diarsipkan.',
            borderRadius: 20,
          ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourUploadKey,
            icon: Icons.upload_file_rounded,
            title: 'Unggah Dokumen Baru',
            description:
                'Ketuk + Unggah untuk menyimpan kontrak, gambar kerja, RAB, atau laporan proyek.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Cari & Filter Dokumen',
          description:
              'Cari berdasarkan judul, pilih proyek tujuan, atau saring kategori berkas sesuai kebutuhan.',
          borderRadius: 16,
        ),
      ],
    );
  }

  Future<void> _openUploadSheet({DocumentEntity? editDoc}) async {
    List<ProjectModel> projects = _projects;
    if (projects.isEmpty) {
      try {
        projects = (await _projectsRepo.fetchProjects()).projects;
      } catch (_) {
        projects = (await _projectsRepo.readCached())?.projects ?? const [];
      }
      if (mounted && projects.isNotEmpty) {
        setState(() => _projects = projects);
      }
    }
    if (!mounted) return;
    if (projects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada proyek terdaftar. Buat proyek dahulu sebelum mengunggah dokumen.',
          ),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UploadDocumentSheet(
        uploadDocumentUseCase: _uploadDocumentUseCase,
        projects: projects,
        categories: _categories.where((c) => c.$1 != 'semua').toList(),
        decoBuilder: _deco,
        initialDoc: editDoc,
      ),
    );
    if (ok == true && mounted) unawaited(_load());
  }

  String _inferExtension(DocumentEntity doc) {
    final nameDot = doc.name.lastIndexOf('.');
    if (nameDot >= 0 && nameDot < doc.name.length - 1) {
      return doc.name.substring(nameDot + 1);
    }
    final path = doc.filePath ?? '';
    final pathDot = path.lastIndexOf('.');
    if (pathDot >= 0 && pathDot < path.length - 1) {
      final candidate = path.substring(pathDot + 1).split('?').first;
      if (RegExp(r'^[A-Za-z0-9]{1,8}$').hasMatch(candidate)) return candidate;
    }
    return 'pdf';
  }

  Future<void> _copyExternalUrl(DocumentEntity doc) async {
    final link = (doc.externalUrl ?? doc.googleDriveUrl ?? '').trim();
    if (link.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('URL hasil pekerjaan disalin ke clipboard.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveToDevice(DocumentEntity doc) async {
    if (!AppServices.isInitialized) return;
    final url = (doc.filePath ?? '').trim();
    if (!doc.hasSystemFile || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Berkas dokumen tidak tersedia di server.'),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    try {
      final ext = _inferExtension(doc);
      final safeName = sanitizeDownloadFilename(
        doc.name,
        fallbackExtension: ext,
      );
      final res = await AppServices.instance.apiClient.getBytes(url);
      final pickedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan Dokumen',
        fileName: safeName,
        bytes: res.bodyBytes,
      );
      if (pickedPath == null || !mounted) return;
      final outFile = File(pickedPath);
      if (!await outFile.exists() || await outFile.length() == 0) {
        await outFile.writeAsBytes(res.bodyBytes, flush: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dokumen berhasil disimpan: $safeName'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan dokumen: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _download(DocumentEntity doc) async {
    if (!AppServices.isInitialized) return;
    final url = (doc.previewUrl ?? doc.filePath ?? '').trim();
    if (!doc.hasSystemFile || url.isEmpty) {
      if ((doc.externalUrl ?? '').trim().isNotEmpty) {
        await _copyExternalUrl(doc);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Berkas dokumen tidak tersedia di server.'),
            backgroundColor: AppColors.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    try {
      final ext = _inferExtension(doc).toLowerCase();
      final safeName = sanitizeDownloadFilename(
        doc.name,
        fallbackExtension: ext,
      );
      final savedLocation = await AppServices.instance.media.downloadToFile(
        url,
        filename: safeName,
      );
      if (!mounted) return;
      if (ext == 'pdf' && !kIsWeb) {
        await PdfPreviewPage.openFile(
          context,
          filePath: savedLocation,
          title: doc.name,
        );
        return;
      }
      if ((doc.isImage ||
              const ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(ext)) &&
          !kIsWeb) {
        await showDialog<void>(
          context: context,
          builder: (dCtx) => Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          doc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(dCtx),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: InteractiveViewer(
                    child: Image.file(
                      File(savedLocation),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(dCtx);
                        _saveToDevice(doc);
                      },
                      icon: const Icon(Icons.download_rounded, size: 17),
                      label: const Text('Unduh & Simpan Gambar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF047857),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        return;
      }
      await _saveToDevice(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _toggleArchive(DocumentEntity doc) async {
    try {
      final message = await _bloc.toggleArchive(doc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deleteDocument(DocumentEntity doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Hapus Dokumen?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Dokumen "${doc.name}" akan dihapus permanen.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final message = await _bloc.delete(doc.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  ({IconData icon, Color color, String label}) _categoryVisual(String cat) {
    switch (cat.toLowerCase()) {
      case 'legal':
        return (
          icon: Icons.gavel_rounded,
          color: const Color(0xFF7C3AED),
          label: 'Legalitas',
        );
      case 'kontrak':
        return (
          icon: Icons.handshake_rounded,
          color: AppColors.primary,
          label: 'Kontrak SPK',
        );
      case 'gambar_kerja':
        return (
          icon: Icons.architecture_rounded,
          color: const Color(0xFF0284C7),
          label: 'Gambar DED',
        );
      case 'rab':
        return (
          icon: Icons.calculate_rounded,
          color: AppColors.success,
          label: 'RAB',
        );
      case 'laporan':
        return (
          icon: Icons.summarize_rounded,
          color: AppColors.warning,
          label: 'Laporan',
        );
      default:
        return (
          icon: Icons.insert_drive_file_rounded,
          color: AppColors.muted,
          label: 'Dokumen',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.documentsCreate,
    );
    final canDelete = AccessControl.canPermission(
      AppPermissions.documentsDelete,
    );

    final canArchiveView = canCreate || canDelete || AccessControl.isOwner;

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<DocumentsBloc, DocumentsState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressModernHeader(
                    eyebrow: '',
                    title: 'Manajemen Dokumen',
                    backButtonKey: const Key('documents_back_button'),
                    onBack: () => Navigator.maybePop(context),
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
                              border: Border.all(
                                color: const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: const Icon(
                              Icons.help_outline_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        if (canArchiveView) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: _tabIndex == 1
                                ? 'Kembali ke Dokumen Aktif'
                                : 'Lihat Arsip Dokumen',
                            child: Container(
                              key: _tourArchiveKey,
                              child: SpringPressButton(
                                key: const Key('documents_archive_icon_button'),
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  setState(() {
                                    _tabDirection = _tabIndex == 0 ? 1 : -1;
                                    _tabIndex = _tabIndex == 0 ? 1 : 0;
                                  });
                                  _load();
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  curve: AppMotion.easeOut,
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: _tabIndex == 1
                                        ? AppColors.warningSoft
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _tabIndex == 1
                                          ? const Color(0xFFFCD34D)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Icon(
                                    _tabIndex == 1
                                        ? Icons.unarchive_outlined
                                        : Icons.inventory_2_outlined,
                                    size: 17,
                                    color: _tabIndex == 1
                                        ? const Color(0xFFB45309)
                                        : AppColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (canCreate) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: _tourUploadKey,
                            child: _ModernDocUploadButton(
                              key: const Key('documents_upload_button'),
                              onTap: () => _openUploadSheet(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: ColoredBox(
                      color: Colors.white,
                      child: RefreshIndicator(
                        color: const Color(0xFF1D4ED8),
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: ClampingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.all(16),
                          children: [
                            _buildMonitorStrip(state.documents),
                    const SizedBox(height: 10),
                    // Panduan singkat collapsible untuk user non-IT
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setState(() => _guideExpanded = !_guideExpanded),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Simpan kontrak, gambar kerja, RAB, dan laporan proyek di sini. Gunakan ikon arsip di pojok kanan atas untuk melihat dokumen yang disimpan ke arsip.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  SpringPressButton(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () =>
                                        _startSpotlightTour(force: true),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(10),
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
                    const SizedBox(height: 10),
                    _buildSegmentedTabs(),
                    const SizedBox(height: 10),
                    Container(
                      key: _tourFilterKey,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            key: const Key('documents_search_input'),
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _load(),
                            decoration:
                                _deco(
                                  'Cari nama dokumen atau proyek...',
                                ).copyWith(
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 18,
                                    color: AppColors.muted,
                                  ),
                                  suffixIcon: _searchCtrl.text.isEmpty
                                      ? null
                                      : IconButton(
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            setState(() {});
                                            _load();
                                          },
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  key: const Key(
                                    'documents_project_filter_button',
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _openProjectFilterSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _selectedProjectId == null
                                          ? AppColors.tileNeutral
                                          : AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _selectedProjectId == null
                                            ? Colors.transparent
                                            : const Color(0xFFBFDBFE),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.apartment_rounded,
                                          size: 16,
                                          color: _selectedProjectId == null
                                              ? AppColors.muted
                                              : const Color(0xFF1D4ED8),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _selectedProjectId == null
                                                ? 'Semua Proyek'
                                                : (_projects
                                                          .where(
                                                            (p) =>
                                                                p.id ==
                                                                _selectedProjectId,
                                                          )
                                                          .firstOrNull
                                                          ?.name ??
                                                      'Proyek Terpilih'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: _selectedProjectId == null
                                                  ? AppColors.ink
                                                  : const Color(0xFF1D4ED8),
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: AppColors.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_selectedProjectId != null) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  key: const Key(
                                    'documents_project_reset_button',
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () =>
                                      setState(() => _selectedProjectId = null),
                                  child: Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _categories.map((c) {
                                final selected = _selectedCategory == c.$1;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(
                                      c.$2,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : AppColors.ink,
                                      ),
                                    ),
                                    selected: selected,
                                    selectedColor: const Color(0xFF1D4ED8),
                                    backgroundColor: Colors.white,
                                    side: BorderSide(
                                      color: selected
                                          ? const Color(0xFF1D4ED8)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                    showCheckmark: false,
                                    onSelected: (_) {
                                      setState(() => _selectedCategory = c.$1);
                                      _load();
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.fromCache)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Menampilkan daftar tersimpan (offline)',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) {
                        final offset = Offset(_tabDirection * 0.14, 0);
                        return SlideTransition(
                          position: Tween<Offset>(
                            begin: offset,
                            end: Offset.zero,
                          ).animate(anim),
                          child: FadeTransition(opacity: anim, child: child),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey('docs_tab_$_tabIndex'),
                        child: _buildBodyList(state, canCreate, canDelete),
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
        );
        },
      ),
    );
  }

  Future<void> _openProjectFilterSheet() async {
    final picked = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const Text(
                'Filter Proyek',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      title: const Text('Semua Proyek'),
                      trailing: _selectedProjectId == null
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF1D4ED8),
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, -1),
                    ),
                    for (final p in _projects)
                      ListTile(
                        title: Text(
                          '${p.code} — ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: _selectedProjectId == p.id
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFF1D4ED8),
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, p.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedProjectId = picked == -1 ? null : picked);
    }
  }

  Widget _buildMonitorStrip(List<DocumentEntity> documents) {
    final activeCount = documents.where((d) => !d.isArchived).length;
    final archivedCount = documents.where((d) => d.isArchived).length;
    return StaggeredEntrance(
      index: 0,
      child: Container(
        key: const Key('documents_monitor_strip'),
        padding: const EdgeInsets.all(14),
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
        child: Container(
          key: _tourSummaryKey,
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Berkas',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDCE7FF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${documents.length} File',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Dokumen Aktif',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFDCE7FF),
                            ),
                          ),
                          Text(
                            '$activeCount',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF86EFAC),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Diarsipkan',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFDCE7FF),
                            ),
                          ),
                          Text(
                            '$archivedCount',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFDE68A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
            key: Key('documents_tab_$idx'),
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (_tabIndex == idx) return;
              setState(() {
                _tabDirection = idx > _tabIndex ? 1 : -1;
                _tabIndex = idx;
              });
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.muted,
                  ),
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
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          tabBtn(0, 'Aktif'),
          const SizedBox(width: 4),
          tabBtn(1, 'Diarsipkan'),
        ],
      ),
    );
  }

  Widget _buildBodyList(
    DocumentsState state,
    bool canCreate,
    bool canDelete,
  ) {
    final documents = state.documents;
    if (state.loading && documents.isEmpty) {
      return const AppShimmerSkeleton(itemCount: 4);
    }
    if (state.error != null && documents.isEmpty) {
      return AppErrorCard(message: state.error!, onRetry: _load);
    }
    final visibleDocs = documents.where((d) {
      if (_selectedProjectId != null && d.projectId != _selectedProjectId) {
        return false;
      }
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isNotEmpty) {
        return d.name.toLowerCase().contains(q) ||
            d.projectName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    if (visibleDocs.isEmpty) {
      final hasFilter = _selectedCategory != 'semua' || _searchCtrl.text.trim().isNotEmpty;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.folder_open_rounded,
              size: 38,
              color: AppColors.subtle,
            ),
            const SizedBox(height: 10),
            Text(
              hasFilter
                  ? 'Dokumen tidak ditemukan'
                  : (_tabIndex == 1
                        ? 'Belum ada dokumen diarsipkan.'
                        : 'Belum ada dokumen proyek.'),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            if (hasFilter) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedCategory = 'semua';
                    _searchCtrl.clear();
                  });
                  _load();
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reset Filter'),
              ),
            ] else if (canCreate && _tabIndex == 0) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _openUploadSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                ),
                icon: const Icon(Icons.upload_file_rounded, size: 16),
                label: const Text('Unggah Dokumen'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      children: visibleDocs.map((doc) {
        final vis = _categoryVisual(doc.category);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _openDetailSheet(doc, canCreate, canDelete),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: vis.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(vis.icon, size: 20, color: vis.color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                '${doc.projectName} · ${doc.size}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: vis.color.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            vis.label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: vis.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Oleh ${doc.uploadedBy} · ${AppFormatters.dateTimeShort(doc.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.subtle,
                            ),
                          ),
                        ),
                        if (doc.isPendingSync)
                          Container(
                            key: Key('doc_pending_wifi_${doc.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.wifi_off_rounded,
                                  size: 11,
                                  color: Color(0xFFD97706),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Offline',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (doc.isArchived)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: const Text(
                              'Diarsipkan',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFD97706),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _openDetailSheet(
    DocumentEntity doc,
    bool canCreate,
    bool canDelete,
  ) async {
    final vis = _categoryVisual(doc.category);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: vis.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(vis.icon, size: 20, color: vis.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doc.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          '${vis.label} · ${doc.projectName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Ukuran: ${doc.size} · Diunggah oleh ${doc.uploadedBy} (${AppFormatters.dateTimeShort(doc.createdAt)})',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              if (doc.metadata.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Detail Kategori',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final e in doc.metadata.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1),
                          child: Text(
                            '${e.key}: ${e.value}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (doc.customFields.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final cf in doc.customFields)
                  Text(
                    '${cf['label'] ?? '-'}: ${cf['value'] ?? '-'}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ink,
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              if (doc.hasSystemFile) ...[
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _download(doc);
                        },
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                        label: const Text(
                          'Buka / Pratinjau Berkas',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      key: const Key('documents_detail_save_button'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _saveToDevice(doc);
                      },
                      icon: const Icon(Icons.download_rounded, size: 17),
                      label: const Text(
                        'Unduh',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF047857),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if ((doc.externalUrl ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _copyExternalUrl(doc);
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text(
                      'Salin URL Hasil Pekerjaan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
              if (canCreate && !doc.isPendingSync) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('documents_detail_edit_button'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openUploadSheet(editDoc: doc);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text(
                      'Edit Dokumen',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
              if (canCreate || canDelete) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (canCreate)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _toggleArchive(doc);
                          },
                          icon: Icon(
                            doc.isArchived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            size: 16,
                          ),
                          label: Text(
                            doc.isArchived ? 'Aktifkan Kembali' : 'Arsipkan',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    if (canCreate && canDelete) const SizedBox(width: 8),
                    if (canDelete)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _deleteDocument(doc);
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: Color(0xFFDC2626),
                          ),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFECACA)),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(String label) => appCleanInputDecoration(label);
}

class _UploadDocumentSheet extends StatefulWidget {
  final UploadDocumentUseCase uploadDocumentUseCase;
  final List<ProjectModel> projects;
  final List<(String, String)> categories;
  final InputDecoration Function(String) decoBuilder;
  final DocumentEntity? initialDoc;

  const _UploadDocumentSheet({
    required this.uploadDocumentUseCase,
    required this.projects,
    required this.categories,
    required this.decoBuilder,
    this.initialDoc,
  });

  @override
  State<_UploadDocumentSheet> createState() => _UploadDocumentSheetState();
}

class _UploadDocumentSheetState extends State<_UploadDocumentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _externalUrlCtrl = TextEditingController();

  late int _projectId;
  String _category = 'laporan';
  String? _pickedPath;
  Uint8List? _pickedBytes;
  String? _pickedName;
  bool _saving = false;
  int _progressPercent = 0;
  Timer? _smoothTimer;

  final Map<String, TextEditingController> _metaCtrls = {};
  final List<(TextEditingController key, TextEditingController val)>
      _customRows = [];

  static const Map<String, List<String>> _suggestions = {
    'legal': [
      'IMB / PBG Proyek',
      'SIUP & NIB Perusahaan',
      'Sertifikat Laik Fungsi',
      'Akta & Legalitas Lahan',
    ],
    'kontrak': [
      'SPK Kontraktor Utama',
      'Kontrak Kerja Induk',
      'Addendum Kontrak',
      'Berita Acara Serah Terima',
    ],
    'gambar_kerja': [
      'Shop Drawing Struktur',
      'As-Built Drawing MEP',
      'Denah Arsitektur Revisi',
      'Detail Potongan Pondasi',
    ],
    'rab': [
      'RAB Awal Proyek',
      'BOQ Pekerjaan Sipil',
      'Revisi RAB Addendum',
      'Rekapitulasi Volume',
    ],
    'laporan': [
      'Laporan Mingguan Progres',
      'Laporan Bulanan Proyek',
      'Laporan Harian Lapangan',
      'Laporan K3 & Inspeksi',
    ],
    'lainnya': [
      'Surat Izin Kerja',
      'Notulen Rapat Lapangan',
      'Dokumentasi Lapangan',
      'Memo Internal Proyek',
    ],
  };

  static const Map<String, List<(String key, String label, String hint)>>
      _categoryFields = {
    'legal': [
      ('nomor_izin', 'Nomor Izin / Registrasi', 'Cth: SK-PBG/2026/001'),
      ('instansi', 'Instansi Penerbit', 'Cth: DPMPTSP / Pemda'),
      ('masa_berlaku', 'Masa Berlaku', 'Cth: 31 Des 2028 / Permanen'),
    ],
    'kontrak': [
      ('nomor_kontrak', 'Nomor Kontrak / SPK', 'Cth: SPK/AG/2026/014'),
      ('pihak_terkait', 'Pihak Terkait / Vendor', 'Cth: PT Mitra Konstruksi'),
      ('nilai_kontrak', 'Nilai Kontrak (Rp)', 'Cth: 1.500.000.000'),
    ],
    'gambar_kerja': [
      ('nomor_gambar', 'Nomor Lembar / Kode Gambar', 'Cth: STR-01 / MEP-04'),
      ('revisi', 'Versi Revisi', 'Cth: Rev. 02 (Final)'),
      ('skala', 'Skala / Format', 'Cth: 1:100 (A1)'),
    ],
    'rab': [
      ('versi_rab', 'Versi / Tahap RAB', 'Cth: RAB Addendum 1'),
      ('total_anggaran', 'Total Anggaran (Rp)', 'Cth: 850.000.000'),
      ('periode_rab', 'Periode / Lingkup', 'Cth: Tahap Pondasi & Struktur'),
    ],
    'laporan': [
      ('periode_laporan', 'Periode Laporan', 'Cth: Minggu ke-12 / Des 2026'),
      ('penulis', 'Disusun Oleh', 'Cth: Site Manager / Pengawas'),
      ('ringkasan', 'Ringkasan Singkat', 'Cth: Progres fisik mencapai 72%'),
    ],
    'lainnya': [
      ('nomor_referensi', 'Nomor Referensi', 'Cth: DOC-REF-2026'),
      ('keterangan', 'Keterangan Tambahan', 'Catatan singkat dokumen...'),
    ],
  };

  bool get _isEdit => widget.initialDoc != null;

  @override
  void initState() {
    super.initState();
    final doc = widget.initialDoc;
    _projectId = doc?.projectId ?? widget.projects.first.id;
    if (doc != null && widget.categories.any((c) => c.$1 == doc.category)) {
      _category = doc.category;
    } else if (widget.categories.isNotEmpty) {
      _category = widget.categories.any((c) => c.$1 == 'laporan')
          ? 'laporan'
          : widget.categories.first.$1;
    }
    if (doc != null) {
      _nameCtrl.text = doc.name;
      _externalUrlCtrl.text = doc.externalUrl ?? '';
    }
    _syncMetaControllers(initialValues: doc?.metadata);
    if (doc != null && doc.customFields.isNotEmpty) {
      for (final cf in doc.customFields) {
        _customRows.add((
          TextEditingController(text: cf['label'] ?? ''),
          TextEditingController(text: cf['value'] ?? ''),
        ));
      }
    }
  }

  void _syncMetaControllers({Map<String, String>? initialValues}) {
    final fields = _categoryFields[_category] ?? const [];
    final keepKeys = fields.map((f) => f.$1).toSet();
    final toRemove =
        _metaCtrls.keys.where((k) => !keepKeys.contains(k)).toList();
    for (final k in toRemove) {
      _metaCtrls.remove(k)?.dispose();
    }
    for (final (key, _, _) in fields) {
      _metaCtrls.putIfAbsent(
        key,
        () => TextEditingController(text: initialValues?[key] ?? ''),
      );
    }
  }

  @override
  void dispose() {
    _smoothTimer?.cancel();
    _nameCtrl.dispose();
    _externalUrlCtrl.dispose();
    for (final c in _metaCtrls.values) {
      c.dispose();
    }
    for (final (k, v) in _customRows) {
      k.dispose();
      v.dispose();
    }
    super.dispose();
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

  String _stageText(int pct) {
    if (pct >= 100) return 'Dokumen berhasil disimpan!';
    if (pct >= 75) return 'Menyinkronkan ke Google Drive...';
    if (pct >= 35) return 'Mengunggah ke server lokal (overview)...';
    return 'Menyiapkan berkas & metadata...';
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.platform.pickFiles(withData: kIsWeb);
      if (!mounted) return;
      if (picked != null && picked.files.isNotEmpty) {
        final f = picked.files.single;
        if (f.size > 20 * 1024 * 1024) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ukuran file melebihi batas maksimal 20 MB.'),
              backgroundColor: AppColors.danger,
            ),
          );
          return;
        }
        final localPath = kIsWeb ? null : f.path;
        if (localPath != null || f.bytes != null) {
          setState(() {
            _pickedPath = localPath;
            _pickedBytes = f.bytes;
            _pickedName = f.name;
            if (_nameCtrl.text.trim().isEmpty) {
              _nameCtrl.text = f.name;
            }
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih berkas: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!AppServices.isInitialized) return;
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final hasNewFile = _pickedPath != null || _pickedBytes != null;
    final hasExistingFile = _isEdit && (widget.initialDoc?.hasSystemFile ?? false);
    final hasExtUrl = _externalUrlCtrl.text.trim().isNotEmpty;

    if (!hasNewFile && !hasExistingFile && !hasExtUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unggah berkas dokumen atau isi URL Eksternal Hasil Pekerjaan.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final metadataMap = <String, String>{};
    for (final entry in _metaCtrls.entries) {
      final val = entry.value.text.trim();
      if (val.isNotEmpty) metadataMap[entry.key] = val;
    }

    final customList = <Map<String, String>>[];
    for (final (kCtrl, vCtrl) in _customRows) {
      final k = kCtrl.text.trim();
      final v = vCtrl.text.trim();
      if (k.isNotEmpty && v.isNotEmpty) {
        customList.add({'label': k, 'value': v});
      }
    }

    final fields = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'category': _category,
      'project_id': '$_projectId',
      'external_url': _externalUrlCtrl.text.trim(),
      'metadata': jsonEncode(metadataMap),
      'custom_fields': jsonEncode(customList),
    };

    setState(() {
      _saving = true;
      _progressPercent = 1;
    });
    _smoothTimer?.cancel();
    _smoothTimer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted || !_saving) {
        t.cancel();
        return;
      }
      if (_progressPercent < 90) {
        setState(() => _progressPercent = (_progressPercent + 3).clamp(1, 90));
      }
    });

    try {
      void onProgress(int sent, int total) {
        if (!mounted || total <= 0) return;
        final pct = ((sent / total) * 95).round().clamp(1, 95);
        if (pct > _progressPercent) {
          setState(() => _progressPercent = pct);
        }
      }

      if (_isEdit) {
        await widget.uploadDocumentUseCase.update(
          widget.initialDoc!.id,
          fields: fields,
          path: _pickedPath,
          bytes: _pickedBytes,
          filename: _pickedName,
          onProgress: onProgress,
        );
      } else {
        await widget.uploadDocumentUseCase(
          fields: fields,
          path: _pickedPath,
          bytes: _pickedBytes,
          filename: _pickedName,
          onProgress: onProgress,
        );
      }
      _smoothTimer?.cancel();
      if (!mounted) return;
      setState(() => _progressPercent = 100);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      Navigator.pop(context, true);
    } on DocumentOfflineQueuedException catch (e) {
      _smoothTimer?.cancel();
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(e.message)),
            ],
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      _smoothTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _saving = false;
        _progressPercent = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeProject = safeDropdownValue<int>(
      _projectId,
      widget.projects.map((p) => p.id),
      fallback: widget.projects.first.id,
    )!;
    final safeCat = safeDropdownValue<String>(
      _category,
      widget.categories.map((c) => c.$1),
      fallback: widget.categories.first.$1,
    )!;
    final catSuggestions = _suggestions[safeCat] ?? const [];
    final catFields = _categoryFields[safeCat] ?? const [];

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEdit ? 'Edit Dokumen Proyek' : 'Unggah Dokumen Proyek',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _requiredLabel('Proyek Tujuan'),
              const SizedBox(height: 5),
              DropdownButtonFormField<int>(
                initialValue: safeProject,
                isExpanded: true,
                decoration: widget.decoBuilder('Pilih Proyek'),
                items: widget.projects
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (v) {
                        if (v != null) setState(() => _projectId = v);
                      },
              ),
              const SizedBox(height: 10),
              _requiredLabel('Kategori Dokumen'),
              const SizedBox(height: 5),
              DropdownButtonFormField<String>(
                initialValue: safeCat,
                isExpanded: true,
                decoration: widget.decoBuilder('Pilih Kategori'),
                items: widget.categories
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c.$1,
                        child: Text(
                          c.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (v) {
                        if (v != null && v != _category) {
                          setState(() {
                            _category = v;
                            _syncMetaControllers();
                          });
                        }
                      },
              ),
              if (catSuggestions.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Isi Cepat (Suggestion)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: catSuggestions.map((s) {
                    return ActionChip(
                      label: Text(
                        s,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                      backgroundColor: const Color(0xFFEFF6FF),
                      side: const BorderSide(color: Color(0xFFBFDBFE)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 0,
                      ),
                      onPressed: _saving
                          ? null
                          : () => setState(() => _nameCtrl.text = s),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 10),
              _requiredLabel('Nama Dokumen'),
              const SizedBox(height: 5),
              TextFormField(
                controller: _nameCtrl,
                enabled: !_saving,
                decoration: widget.decoBuilder('Cth: Shop Drawing Lantai 2'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama dokumen wajib diisi'
                    : null,
              ),
              if (catFields.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Informasi Spesifik Kategori',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...catFields.map((f) {
                        final ctrl = _metaCtrls[f.$1]!;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextFormField(
                            controller: ctrl,
                            enabled: !_saving,
                            decoration: widget.decoBuilder(f.$2).copyWith(
                              hintText: f.$3,
                              hintStyle: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _isEdit
                  ? const Text(
                      'Ganti Berkas Dokumen (Opsional, maks 20 MB)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    )
                  : _requiredLabel('Berkas Dokumen (Maks 20 MB, Semua Ekstensi)'),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : _pickFile,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    side: BorderSide(
                      color: (_pickedPath != null || _pickedBytes != null)
                          ? const Color(0xFF1D4ED8)
                          : AppColors.border,
                    ),
                  ),
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(
                    (_pickedPath == null && _pickedBytes == null)
                        ? (_isEdit && (widget.initialDoc?.hasSystemFile ?? false)
                            ? 'Berkas saat ini tersimpan — Ketuk untuk mengganti'
                            : 'Pilih Berkas (PDF, DOCX, XLSX, DWG, JPG, ZIP, dll)')
                        : (_pickedName ?? 'Berkas Dipilih'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'URL Eksternal Hasil Pekerjaan (Opsional)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 5),
              TextFormField(
                controller: _externalUrlCtrl,
                enabled: !_saving,
                decoration: widget.decoBuilder('https://... (harus dapat dibuka)'),
                validator: (v) {
                  final val = (v ?? '').trim();
                  if (val.isNotEmpty) {
                    final uri = Uri.tryParse(val);
                    if (uri == null ||
                        !(uri.isScheme('http') || uri.isScheme('https'))) {
                      return 'URL harus diawali http:// atau https://';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Kolom Custom (Opsional)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _customRows.add((
                                TextEditingController(),
                                TextEditingController(),
                              ));
                            }),
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    label: const Text(
                      'Tambah Kolom Custom',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              ...List.generate(_customRows.length, (i) {
                final (kCtrl, vCtrl) = _customRows[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: kCtrl,
                          enabled: !_saving,
                          decoration: widget.decoBuilder('Nama Kolom'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: vCtrl,
                          enabled: !_saving,
                          decoration: widget.decoBuilder('Isi / Nilai'),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 20,
                        ),
                        onPressed: _saving
                            ? null
                            : () {
                                setState(() {
                                  final removed = _customRows.removeAt(i);
                                  removed.$1.dispose();
                                  removed.$2.dispose();
                                });
                              },
                      ),
                    ],
                  ),
                );
              }),
              if (_saving) ...[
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
                              _stageText(_progressPercent),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E3A8A),
                              ),
                            ),
                          ),
                          Text(
                            '$_progressPercent%',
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
                          end: _progressPercent / 100.0,
                        ),
                        duration: const Duration(milliseconds: 180),
                        builder: (_, value, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            backgroundColor: const Color(0xFFDBEAFE),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _progressPercent >= 100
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
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _saving
                        ? 'Menyimpan ($_progressPercent%)...'
                        : (_isEdit
                            ? 'Simpan Perubahan'
                            : 'Kirim & Unggah Dokumen'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModernDocUploadButton extends StatefulWidget {
  final VoidCallback onTap;

  const _ModernDocUploadButton({super.key, required this.onTap});

  @override
  State<_ModernDocUploadButton> createState() => _ModernDocUploadButtonState();
}

class _ModernDocUploadButtonState extends State<_ModernDocUploadButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1D4ED8),
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [
              BoxShadow(
                color: Color(0x331D4ED8),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.upload_file_rounded, size: 16, color: Colors.white),
              SizedBox(width: 5),
              Text(
                'Unggah',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

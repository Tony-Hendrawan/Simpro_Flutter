import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/models/document_model.dart';
import '../../domain/entities/document_entity.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  static const String routeName = '/documents';

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();

  List<DocumentEntity> _documents = const [];
  String _selectedCategory = 'semua';
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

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
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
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
    final tab = _tabCtrl.index == 1 ? 'archived' : 'active';
    final cacheKey = 'documents.list.$tab';
    final services = AppServices.instance;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await services.apiClient.get(
        '/documents',
        query: {
          'tab': tab,
          if (_selectedCategory != 'semua') 'category': _selectedCategory,
          if (_searchCtrl.text.trim().isNotEmpty)
            'search': _searchCtrl.text.trim(),
          'per_page': 40,
        },
      );
      if (_selectedCategory == 'semua' && _searchCtrl.text.trim().isEmpty) {
        await services.db.writeCache(cacheKey, res.dataList);
      }
      final list = _parseList(res.dataList);
      if (!mounted) return;
      setState(() {
        _documents = list;
        _fromCache = false;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheList(cacheKey);
        if (cached != null && mounted) {
          setState(() {
            _documents = _parseList(cached);
            _fromCache = true;
            _loading = false;
          });
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _error = e.message;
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

  List<DocumentEntity> _parseList(List<dynamic> raw) {
    return raw.whereType<Map>().map((item) {
      final m = Map<String, dynamic>.from(item);
      final proj = m['project'] is Map
          ? Map<String, dynamic>.from(m['project'] as Map)
          : null;
      final downloadUrl = m['download_url']?.toString();
      return DocumentModel(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: m['name']?.toString() ?? '-',
        category: m['category']?.toString() ?? 'lainnya',
        projectName: proj?['name']?.toString() ?? '-',
        projectId: (m['project_id'] as num?)?.toInt(),
        size: m['size']?.toString() ?? '-',
        uploadedBy: m['uploaded_by']?.toString() ?? '-',
        isArchived: m['is_archived'] == true,
        createdAt: DateTime.tryParse('${m['created_at'] ?? ''}'),
        googleDriveUrl: m['google_drive_url']?.toString(),
        hasSystemFile: m['has_system_file'] is bool
            ? m['has_system_file'] as bool
            : ((downloadUrl ?? '').trim().isNotEmpty),
        filePath: downloadUrl,
      );
    }).toList();
  }

  Future<void> _openUploadSheet() async {
    List<ProjectModel> projects = const [];
    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (_) {
      projects = (await _projectsRepo.readCached())?.projects ?? const [];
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UploadDocumentSheet(
        projects: projects,
        categories: _categories.where((c) => c.$1 != 'semua').toList(),
        decoBuilder: _deco,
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

  Future<void> _copyDriveLink(DocumentEntity doc) async {
    final driveUrl = (doc.googleDriveUrl ?? '').trim();
    if (driveUrl.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: driveUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tautan Google Drive disalin ke clipboard.',
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _download(DocumentEntity doc) async {
    if (!AppServices.isInitialized) return;
    final url = (doc.filePath ?? '').trim();
    if (!doc.hasSystemFile || url.isEmpty) {
      if ((doc.googleDriveUrl ?? '').trim().isNotEmpty) {
        await _copyDriveLink(doc);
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
      final safeName = sanitizeDownloadFilename(
        doc.name,
        fallbackExtension: _inferExtension(doc),
      );
      final savedLocation = await AppServices.instance.media.downloadToFile(
        url,
        filename: safeName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tersimpan: $savedLocation'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _toggleArchive(DocumentEntity doc) async {
    if (!AppServices.isInitialized) return;
    try {
      final action = doc.isArchived ? 'restore' : 'archive';
      final res = await AppServices.instance.apiClient.patch(
        '/documents/${doc.id}/$action',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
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
        backgroundColor: Colors.white,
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
    if (confirm != true || !mounted || !AppServices.isInitialized) return;

    try {
      final res = await AppServices.instance.apiClient.delete(
        '/documents/${doc.id}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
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
    final canCreate =
        AccessControl.canPermission(AppPermissions.documentsCreate);
    final canDelete =
        AccessControl.canPermission(AppPermissions.documentsDelete);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          key: const Key('documents_back_button'),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.ink,
            size: 19,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Dokumen Proyek',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (canCreate)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                key: const Key('documents_upload_button'),
                onPressed: _openUploadSheet,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  backgroundColor: AppColors.primarySoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.upload_file_rounded, size: 17),
                label: const Text(
                  'Unggah',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.muted,
          indicatorColor: AppColors.primary,
          labelStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(text: 'Dokumen Aktif'),
            Tab(text: 'Arsip'),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineSyncBanner(),
          Expanded(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFEEF4FD), AppColors.background],
                  stops: [0.0, 0.35],
                ),
              ),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFDCE6F4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _load(),
                            decoration:
                                _deco('Cari nama dokumen atau proyek...').copyWith(
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 18),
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
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _categories.map((c) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(
                                      c.$2,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    selected: _selectedCategory == c.$1,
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
                    if (_fromCache)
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
                    if (_loading && _documents.isEmpty)
                      const AppLoadingSkeleton(itemCount: 4)
                    else if (_error != null && _documents.isEmpty)
                      AppErrorCard(message: _error!, onRetry: _load)
                    else if (_documents.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 34,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFDCE6F4)),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              size: 38,
                              color: AppColors.subtle,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Belum ada dokumen proyek.',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._documents.map((doc) {
                        final vis = _categoryVisual(doc.category);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFDCE6F4)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x080F172A),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: vis.color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      vis.icon,
                                      size: 20,
                                      color: vis.color,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          doc.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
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
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: vis.color.withValues(alpha: 0.11),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        vis.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: vis.color,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Oleh ${doc.uploadedBy} · ${AppFormatters.dateTimeShort(doc.createdAt)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.subtle,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F5F9),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                alignment: WrapAlignment.end,
                                children: [
                                  if (canDelete)
                                    TextButton(
                                      onPressed: () => _deleteDocument(doc),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.danger,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Hapus',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  if (canCreate)
                                    TextButton(
                                      onPressed: () => _toggleArchive(doc),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.muted,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        doc.isArchived
                                            ? 'Pulihkan'
                                            : 'Arsipkan',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  if (doc.hasSystemFile)
                                    OutlinedButton.icon(
                                      onPressed: () => _download(doc),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primary,
                                        side: const BorderSide(
                                          color: Color(0xFFBFDBFE),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.download_outlined,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Unduh',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    )
                                  else if ((doc.googleDriveUrl ?? '')
                                      .trim()
                                      .isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () => _copyDriveLink(doc),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primary,
                                        side: const BorderSide(
                                          color: Color(0xFFBFDBFE),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.link_rounded,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Salin Link Drive',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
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

class _UploadDocumentSheet extends StatefulWidget {
  final List<ProjectModel> projects;
  final List<(String, String)> categories;
  final InputDecoration Function(String) decoBuilder;

  const _UploadDocumentSheet({
    required this.projects,
    required this.categories,
    required this.decoBuilder,
  });

  @override
  State<_UploadDocumentSheet> createState() => _UploadDocumentSheetState();
}

class _UploadDocumentSheetState extends State<_UploadDocumentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _driveCtrl = TextEditingController();

  late int _projectId;
  String _category = 'laporan';
  String? _pickedPath;
  Uint8List? _pickedBytes;
  String? _pickedName;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _projectId = widget.projects.first.id;
    if (widget.categories.isNotEmpty) {
      _category = widget.categories.any((c) => c.$1 == 'laporan')
          ? 'laporan'
          : widget.categories.first.$1;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _driveCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.platform.pickFiles(withData: kIsWeb);
      if (!mounted) return;
      if (picked != null && picked.files.isNotEmpty) {
        final f = picked.files.single;
        if (f.size > 25 * 1024 * 1024) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ukuran file melebihi batas maksimal 25 MB.'),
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
    if (!_formKey.currentState!.validate()) return;
    final hasFile = _pickedPath != null || _pickedBytes != null;
    final hasDrive = _driveCtrl.text.trim().isNotEmpty;
    if (!hasFile && !hasDrive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih file dokumen atau isi tautan Google Drive.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await AppServices.instance.apiClient.request(
        'POST',
        '/documents',
        body: {
          'name': _nameCtrl.text.trim(),
          'category': _category,
          'project_id': '$_projectId',
          if (hasDrive) 'google_drive_url': _driveCtrl.text.trim(),
        },
        files: hasFile
            ? [
                ApiFile(
                  field: 'document_file',
                  path: _pickedPath ?? '',
                  filename: _pickedName,
                  bytes: _pickedBytes,
                ),
              ]
            : const [],
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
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

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unggah Dokumen Proyek',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: safeProject,
                isExpanded: true,
                decoration: widget.decoBuilder('Proyek'),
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
                onChanged: (v) {
                  if (v != null) setState(() => _projectId = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: safeCat,
                isExpanded: true,
                decoration: widget.decoBuilder('Kategori'),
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
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder('Nama Dokumen'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nama dokumen wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _driveCtrl,
                decoration: widget.decoBuilder('Tautan Google Drive (opsional)'),
                validator: (v) {
                  final val = (v ?? '').trim();
                  if (val.isNotEmpty) {
                    final uri = Uri.tryParse(val);
                    if (uri == null ||
                        !(uri.isScheme('http') || uri.isScheme('https'))) {
                      return 'Tautan harus diawali http:// atau https://';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickFile,
                icon: const Icon(Icons.attach_file, size: 16),
                label: Text(
                  (_pickedPath == null && _pickedBytes == null)
                      ? 'Pilih File (maks 25 MB)'
                      : (_pickedName ?? 'File Dipilih'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan Dokumen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/pdf_preview_page.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/invoices_repository.dart';
import '../../domain/entities/invoice_project_autofill.dart';
import '../../domain/entities/company_document_entity.dart';
import '../../domain/use_cases/get_invoices_use_case.dart';
import '../../domain/use_cases/create_invoice_use_case.dart';
import '../../domain/use_cases/get_invoice_project_autofill_use_case.dart';
import '../../domain/use_cases/manage_invoice_use_case.dart';
import '../../domain/use_cases/toggle_invoice_paid_use_case.dart';
import '../blocs/invoices_bloc.dart';

class InvoicesPage extends StatefulWidget {
  final InvoicesRepository? repository;
  final ProjectsRepository? projectsRepository;
  final bool? canCreateOverride;

  const InvoicesPage({
    super.key,
    this.repository,
    this.projectsRepository,
    this.canCreateOverride,
  });

  static const String routeName = '/invoices';

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  late final InvoicesRepository _repo;
  late final ProjectsRepository _projectsRepo;
  late final InvoicesBloc _bloc;
  late final ToggleInvoicePaidUseCase _togglePaidUseCase;
  late final ManageInvoiceUseCase _manageInvoiceUseCase;
  final _searchCtrl = TextEditingController();

  List<CompanyDocumentEntity> _items = const [];
  CompanyDocumentStats _stats = const CompanyDocumentStats();
  Map<String, String> _catalog = InvoicesRepository.defaultTypeLabels;
  Map<String, String> _nextNumbers = const {};

  String _selectedType = '';
  String _selectedStatus = '';
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? InvoicesRepository();
    _projectsRepo = widget.projectsRepository ?? ProjectsRepository();
    _bloc = InvoicesBloc(getInvoicesUseCase: GetInvoicesUseCase(_repo));
    _togglePaidUseCase = ToggleInvoicePaidUseCase(_repo);
    _manageInvoiceUseCase = ManageInvoiceUseCase(_repo);
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _bloc.load(
      documentType: _selectedType,
      status: _selectedStatus,
      search: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      final res = result.result;
      if (res != null) {
        _items = res.items;
        _stats = res.stats;
        if (res.catalogLabels.isNotEmpty) _catalog = res.catalogLabels;
        if (res.nextNumbers.isNotEmpty) _nextNumbers = res.nextNumbers;
        _fromCache = res.fromCache;
      }
      _error = result.error;
      _loading = result.loading;
    });
  }

  void _showSnack(String message, {required bool isSuccess}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isSuccess ? AppColors.success : AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<T?> _showPartialBottomSheet<T>({required Widget child}) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x660F172A),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: FractionallySizedBox(
          heightFactor: 0.72,
          child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    );
  }

  Future<void> _downloadPdf(CompanyDocumentEntity doc) async {
    if (!AppServices.isInitialized) return;
    try {
      final safeNum = doc.documentNumber.replaceAll(RegExp(r'[/\\ ]'), '_');
      final saved = await AppServices.instance.media.downloadToFile(
        '/invoices/${doc.id}/pdf',
        filename: '${doc.documentType}_$safeNum.pdf',
      );
      if (!mounted) return;
      await PdfPreviewPage.openFile(
        context,
        filePath: saved,
        title: '${doc.typeLabel} ${doc.documentNumber}',
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _togglePaid(CompanyDocumentEntity doc) async {
    try {
      final res = await _togglePaidUseCase(doc.id);
      if (!mounted) return;
      _showSnack(res.message, isSuccess: true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _archiveToProject(CompanyDocumentEntity doc) async {
    try {
      final msg = await _manageInvoiceUseCase.archive(doc.id);
      if (!mounted) return;
      _showSnack(msg, isSuccess: true);
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _revoke(CompanyDocumentEntity doc) async {
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (_) => const _RevokeDocumentDialog(),
    );
    if (confirmedReason == null || !mounted) return;

    try {
      final res = await _manageInvoiceUseCase.revoke(
        doc.id,
        reason: confirmedReason.isEmpty ? null : confirmedReason,
      );
      if (!mounted) return;
      _showSnack(res.message, isSuccess: true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _deleteDocument(CompanyDocumentEntity doc) async {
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
          '${doc.typeLabel} ${doc.documentNumber} akan dihapus dari daftar.',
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
      final msg = await _manageInvoiceUseCase.delete(doc.id);
      if (!mounted) return;
      _showSnack(msg, isSuccess: true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _openCreateSheet() async {
    List<ProjectModel> projects = const [];
    Map<int, ProjectAutofillEntry> autofillMap = const {};
    var suggestedNumbers = Map<String, String>.from(_nextNumbers);

    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (_) {
      try {
        projects = (await _projectsRepo.readCached())?.projects ?? const [];
      } catch (_) {}
    }

    try {
      final af = await GetInvoiceProjectAutofillUseCase(_repo)();
      autofillMap = af.byProject;
      if (af.nextNumbers.isNotEmpty) {
        suggestedNumbers = af.nextNumbers;
      }
    } catch (_) {}

    if (!mounted) return;

    final created = await _showPartialBottomSheet<bool>(
      child: _CreateInvoiceSheetBody(
        createInvoiceUseCase: CreateInvoiceUseCase(_repo),
        catalog: _catalog,
        projects: projects,
        autofillMap: autofillMap,
        suggestedNumbers: suggestedNumbers,
      ),
    );

    if (created == true && mounted) {
      _showSnack('Dokumen perusahaan berhasil diterbitkan.', isSuccess: true);
      await _load();
    }
  }

  Future<void> _openDetailSheet(
    CompanyDocumentEntity summaryDoc,
    bool canManage,
  ) async {
    CompanyDocumentEntity detail = summaryDoc;
    try {
      detail = await _manageInvoiceUseCase.detail(summaryDoc.id);
    } catch (_) {}
    if (!mounted) return;

    await _showPartialBottomSheet<void>(
      child: _InvoiceDetailSheet(
        detail: detail,
        canManage: canManage,
        onDownloadPdf: () => _downloadPdf(detail),
        onTogglePaid: () => _togglePaid(detail),
        onArchiveToProject: () => _archiveToProject(detail),
        onRevoke: () => _revoke(detail),
        onDelete: () => _deleteDocument(detail),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage =
        widget.canCreateOverride ??
        AccessControl.canPermission(AppPermissions.financeCreate);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          key: const Key('invoices_back_button'),
          tooltip: 'Kembali',
          onPressed: () => Navigator.maybePop(context),
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.ink,
              size: 16,
            ),
          ),
        ),
        titleSpacing: 4,
        title: const Text(
          'Invoice & Dokumen',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (canManage)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                key: const Key('invoices_create_button'),
                onPressed: _openCreateSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text(
                  'Buat',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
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
                  stops: [0.0, 0.36],
                ),
              ),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    _InvoicesSummaryCard(stats: _stats),
                    const SizedBox(height: 12),
                    _buildCompactFilterBar(),
                    if (_fromCache)
                      const Padding(
                        padding: EdgeInsets.only(top: 8, left: 4),
                        child: Text(
                          'Menampilkan daftar tersimpan (offline)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    if (_loading && _items.isEmpty)
                      const AppLoadingSkeleton(itemCount: 4)
                    else if (_error != null && _items.isEmpty)
                      AppErrorCard(message: _error!, onRetry: _load)
                    else if (_items.isEmpty)
                      _EmptyInvoicesCard(
                        filtered:
                            _selectedType.isNotEmpty ||
                            _selectedStatus.isNotEmpty ||
                            _searchCtrl.text.trim().isNotEmpty,
                      )
                    else
                      for (final doc in _items)
                        _MinimalInvoiceCard(
                          doc: doc,
                          canManage: canManage,
                          onTap: () => _openDetailSheet(doc, canManage),
                          onDownloadPdf: () => _downloadPdf(doc),
                          onTogglePaid: () => _togglePaid(doc),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactFilterBar() {
    final activeTypeLabel = _selectedType.isEmpty
        ? 'Semua Jenis'
        : (_catalog[_selectedType] ?? _selectedType);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE6F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            key: const Key('invoices_search_input'),
            controller: _searchCtrl,
            onSubmitted: (_) => _load(),
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
            decoration: _invoiceFieldDeco('Cari nomor, penerima, atau perihal')
                .copyWith(
                  labelText: null,
                  hintText: 'Cari nomor surat atau penerima...',
                  hintStyle: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.subtle,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in const [
                        ('', 'Semua'),
                        ('unpaid', 'Belum Lunas'),
                        ('paid', 'Lunas'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _StatusFilterPill(
                            label: s.$2,
                            selected: _selectedStatus == s.$1,
                            onTap: () {
                              setState(() => _selectedStatus = s.$1);
                              _load();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                key: const Key('invoice_type_filter_button'),
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                initialValue: _selectedType,
                onSelected: (value) {
                  setState(() => _selectedType = value);
                  _load();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem<String>(
                    value: '',
                    child: Text('Semua Jenis', style: TextStyle(fontSize: 13)),
                  ),
                  for (final entry in _catalog.entries)
                    PopupMenuItem<String>(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedType.isEmpty
                        ? const Color(0xFFF1F5F9)
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 96),
                        child: Text(
                          activeTypeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _selectedType.isEmpty
                                ? AppColors.muted
                                : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _selectedType.isEmpty
                            ? AppColors.muted
                            : AppColors.primary,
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
}

class _StatusFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _InvoicesSummaryCard extends StatelessWidget {
  final CompanyDocumentStats stats;

  const _InvoicesSummaryCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE6F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BELUM LUNAS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${stats.unpaidCount} Dokumen',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: stats.unpaidCount > 0
                          ? AppColors.warning
                          : AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Total ${stats.totalCount} dokumen',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const VerticalDivider(
              width: 24,
              thickness: 1,
              color: Color(0xFFF1F5F9),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL NOMINAL',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppFormatters.rupiah(stats.totalAmount),
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${stats.paidCount} dokumen lunas',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyInvoicesCard extends StatelessWidget {
  final bool filtered;

  const _EmptyInvoicesCard({required this.filtered});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE6F4)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              size: 30,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            filtered
                ? 'Dokumen tidak ditemukan'
                : 'Belum ada invoice atau dokumen',
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            filtered
                ? 'Coba ubah filter status atau kata kunci pencarian.'
                : 'Ketuk tombol + Buat di kanan atas untuk menerbitkan dokumen baru.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _MinimalInvoiceCard extends StatelessWidget {
  final CompanyDocumentEntity doc;
  final bool canManage;
  final VoidCallback onTap;
  final VoidCallback onDownloadPdf;
  final VoidCallback onTogglePaid;

  const _MinimalInvoiceCard({
    required this.doc,
    required this.canManage,
    required this.onTap,
    required this.onDownloadPdf,
    required this.onTogglePaid,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFDCE6F4)),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        fit: FlexFit.loose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            doc.typeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _StatusBadge(doc: doc),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    doc.recipientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${doc.documentNumber} · ${AppFormatters.dateShort(doc.issuedDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted,
                    ),
                  ),
                  if (doc.projectName != '-') ...[
                    const SizedBox(height: 2),
                    Text(
                      doc.projectName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.subtle,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            AppFormatters.rupiah(doc.totalAmount),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                        ),
                      ),
                      if (canManage && !doc.isRevoked && doc.isBillingType) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          key: Key('invoice_toggle_paid_${doc.id}'),
                          onPressed: onTogglePaid,
                          style: TextButton.styleFrom(
                            foregroundColor: doc.isPaid
                                ? AppColors.warning
                                : AppColors.success,
                            backgroundColor: doc.isPaid
                                ? AppColors.warningSoft
                                : AppColors.successSoft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(
                            doc.isPaid ? 'Belum Lunas' : 'Tandai Lunas',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: onDownloadPdf,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 14,
                        ),
                        label: const Text(
                          'PDF',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final CompanyDocumentEntity doc;

  const _StatusBadge({required this.doc});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final String label;

    if (doc.isRevoked) {
      bg = AppColors.dangerSoft;
      fg = AppColors.danger;
      label = 'DICABUT';
    } else if (!doc.isBillingType) {
      bg = AppColors.primarySoft;
      fg = AppColors.primary;
      label = doc.statusLabel.trim().isNotEmpty
          ? doc.statusLabel.toUpperCase()
          : 'TERBIT';
    } else if (doc.isPaid) {
      bg = AppColors.successSoft;
      fg = AppColors.success;
      label = 'LUNAS';
    } else {
      bg = AppColors.warningSoft;
      fg = AppColors.warning;
      label = 'BELUM LUNAS';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _InvoiceDetailSheet extends StatelessWidget {
  final CompanyDocumentEntity detail;
  final bool canManage;
  final VoidCallback onDownloadPdf;
  final VoidCallback onTogglePaid;
  final VoidCallback onArchiveToProject;
  final VoidCallback onRevoke;
  final VoidCallback onDelete;

  const _InvoiceDetailSheet({
    required this.detail,
    required this.canManage,
    required this.onDownloadPdf,
    required this.onTogglePaid,
    required this.onArchiveToProject,
    required this.onRevoke,
    required this.onDelete,
  });

  Widget _infoRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.typeLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail.documentNumber,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(doc: detail),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFF1F5F9)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            children: [
              _infoRow('Penerima', detail.recipientName, bold: true),
              if (detail.projectName != '-')
                _infoRow('Proyek', detail.projectName),
              if (detail.subject != null && detail.subject!.isNotEmpty)
                _infoRow('Perihal', detail.subject!),
              _infoRow(
                'Tgl Terbit',
                AppFormatters.dateShort(detail.issuedDate),
              ),
              if (detail.dueDate != null && detail.dueDate!.isNotEmpty)
                _infoRow(
                  'Jatuh Tempo',
                  AppFormatters.dateShort(detail.dueDate),
                ),
              _infoRow(
                'Total Nominal',
                AppFormatters.rupiah(detail.totalAmount),
                bold: true,
              ),
              if (detail.isRevoked &&
                  detail.revocationReason != null &&
                  detail.revocationReason!.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Dicabut: ${detail.revocationReason}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (detail.items.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Daftar Item',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final item in detail.items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${AppFormatters.number(item.qty)} ${item.unit} × ${AppFormatters.rupiah(item.unitPrice)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(item.lineTotal),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      onDownloadPdf();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                    label: const Text('Unduh PDF'),
                  ),
                  if (canManage && !detail.isRevoked) ...[
                    if (detail.isBillingType)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          onTogglePaid();
                        },
                        icon: Icon(
                          detail.isPaid
                              ? Icons.unpublished_outlined
                              : Icons.check_circle_outline_rounded,
                          size: 17,
                        ),
                        label: Text(
                          detail.isPaid ? 'Tandai Belum Lunas' : 'Tandai Lunas',
                        ),
                      ),
                    if (detail.projectId != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          onArchiveToProject();
                        },
                        icon: const Icon(Icons.folder_copy_outlined, size: 17),
                        label: const Text('Arsip ke Proyek'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onRevoke();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.warning,
                      ),
                      icon: const Icon(Icons.block_rounded, size: 17),
                      label: const Text('Cabut'),
                    ),
                  ],
                  if (canManage)
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onDelete();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Hapus'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

InputDecoration _invoiceFieldDeco(String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.muted),
    filled: true,
    fillColor: const Color(0xFFF8FAFC),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}

double _parseFlexibleAmount(String raw) => parseFlexibleAmount(raw);

class _RevokeDocumentDialog extends StatefulWidget {
  const _RevokeDocumentDialog();

  @override
  State<_RevokeDocumentDialog> createState() => _RevokeDocumentDialogState();
}

class _RevokeDocumentDialogState extends State<_RevokeDocumentDialog> {
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Cabut Keabsahan Dokumen?',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: _reasonCtrl,
        maxLines: 2,
        decoration: _invoiceFieldDeco('Alasan pencabutan (opsional)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _reasonCtrl.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          child: const Text('Cabut Dokumen'),
        ),
      ],
    );
  }
}

class _InvoiceLineControllers {
  final desc = TextEditingController();
  final qty = TextEditingController(text: '1');
  final unit = TextEditingController(text: 'paket');
  final price = TextEditingController();

  void dispose() {
    desc.dispose();
    qty.dispose();
    unit.dispose();
    price.dispose();
  }
}

class _CreateInvoiceSheetBody extends StatefulWidget {
  final CreateInvoiceUseCase createInvoiceUseCase;
  final Map<String, String> catalog;
  final List<ProjectModel> projects;
  final Map<int, ProjectAutofillEntry> autofillMap;
  final Map<String, String> suggestedNumbers;

  const _CreateInvoiceSheetBody({
    required this.createInvoiceUseCase,
    required this.catalog,
    required this.projects,
    required this.autofillMap,
    required this.suggestedNumbers,
  });

  @override
  State<_CreateInvoiceSheetBody> createState() =>
      _CreateInvoiceSheetBodyState();
}

class _CreateInvoiceSheetBodyState extends State<_CreateInvoiceSheetBody> {
  late final Map<String, String> _effectiveCatalog;
  late String _docType;
  int? _projectId;
  String _status = 'unpaid';
  bool _saving = false;
  bool _showAdvanced = false;
  String? _formError;

  late final TextEditingController _numberCtrl;
  final _subjectCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _issuedCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _dueCtrl = TextEditingController();
  final _taxCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  final List<_InvoiceLineControllers> _itemRows = [_InvoiceLineControllers()];

  @override
  void initState() {
    super.initState();
    _effectiveCatalog = widget.catalog.isNotEmpty
        ? widget.catalog
        : InvoicesRepository.defaultTypeLabels;
    _docType = _effectiveCatalog.keys.first;
    _projectId = widget.projects.isNotEmpty ? widget.projects.first.id : null;
    _numberCtrl = TextEditingController(
      text: widget.suggestedNumbers[_docType] ?? '',
    );
    _applyProjectAutofill(_projectId);
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _subjectCtrl.dispose();
    _recipientCtrl.dispose();
    _addressCtrl.dispose();
    _issuedCtrl.dispose();
    _dueCtrl.dispose();
    _taxCtrl.dispose();
    _notesCtrl.dispose();
    for (final row in _itemRows) {
      row.dispose();
    }
    super.dispose();
  }

  double get _computedTotal {
    var subtotal = 0.0;
    for (final r in _itemRows) {
      final qty = _parseFlexibleAmount(r.qty.text);
      final price = _parseFlexibleAmount(r.price.text);
      subtotal += qty * price;
    }
    return subtotal + _parseFlexibleAmount(_taxCtrl.text);
  }

  void _applyProjectAutofill(int? pid) {
    if (pid == null) return;
    final entry = widget.autofillMap[pid];
    if (entry != null) {
      if (entry.recipientName.isNotEmpty) {
        _recipientCtrl.text = entry.recipientName;
      }
      if (entry.recipientAddress.isNotEmpty) {
        _addressCtrl.text = entry.recipientAddress;
      }
      return;
    }
    final proj = widget.projects.where((p) => p.id == pid).firstOrNull;
    if (proj != null) {
      if (proj.clientName != '-' && proj.clientName.trim().isNotEmpty) {
        _recipientCtrl.text = proj.clientName;
      }
      if (proj.location != '-' && proj.location.trim().isNotEmpty) {
        _addressCtrl.text = proj.location;
      }
    }
  }

  Future<void> _submit() async {
    if (_recipientCtrl.text.trim().isEmpty || _issuedCtrl.text.trim().isEmpty) {
      setState(
        () => _formError = 'Nama penerima dan tanggal terbit wajib diisi.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      final parsedItems = _itemRows
          .where((r) => r.desc.text.trim().isNotEmpty)
          .map(
            (r) => CompanyDocumentItemEntity(
              description: r.desc.text.trim(),
              qty: _parseFlexibleAmount(r.qty.text) > 0
                  ? _parseFlexibleAmount(r.qty.text)
                  : 1,
              unit: r.unit.text.trim().isEmpty ? 'unit' : r.unit.text.trim(),
              unitPrice: _parseFlexibleAmount(r.price.text),
            ),
          )
          .toList();

      await widget.createInvoiceUseCase(
        documentType: _docType,
        projectId: _projectId,
        documentNumber: _numberCtrl.text,
        subject: _subjectCtrl.text,
        issuedDate: toIsoDateOnly(_issuedCtrl.text),
        dueDate: toIsoDateOnly(_dueCtrl.text),
        recipientName: _recipientCtrl.text,
        recipientAddress: _addressCtrl.text,
        items: parsedItems,
        taxAmount: _parseFlexibleAmount(_taxCtrl.text),
        status: (_docType == 'invoice' || _docType == 'receipt')
            ? _status
            : 'paid',
        notes: _notesCtrl.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Buat Dokumen Baru',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'Isi ringkas dokumen atau invoice perusahaan',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('create_invoice_close_button'),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFF1F5F9)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            children: [
              if (_formError != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              DropdownButtonFormField<String>(
                initialValue: safeDropdownValue<String>(
                  _docType,
                  _effectiveCatalog.keys,
                  fallback: _effectiveCatalog.keys.first,
                ),
                isExpanded: true,
                decoration: _invoiceFieldDeco('Jenis Dokumen'),
                items: _effectiveCatalog.entries
                    .map(
                      (e) => DropdownMenuItem<String>(
                        value: e.key,
                        child: Text(
                          e.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _docType = v;
                    final nextNum = widget.suggestedNumbers[v];
                    if (nextNum != null && nextNum.isNotEmpty) {
                      _numberCtrl.text = nextNum;
                    }
                  });
                },
              ),
              const SizedBox(height: 10),
              if (widget.projects.isNotEmpty) ...[
                DropdownButtonFormField<int?>(
                  initialValue: safeDropdownValue<int?>(
                    _projectId,
                    widget.projects.map((p) => p.id),
                  ),
                  isExpanded: true,
                  decoration: _invoiceFieldDeco('Proyek Terkait (Autofill)'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Umum / Tanpa Proyek',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...widget.projects.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _projectId = v;
                      _applyProjectAutofill(v);
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _recipientCtrl,
                decoration: _invoiceFieldDeco('Nama Penerima / Klien *'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Item Pekerjaan / Tagihan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(
                      () => _itemRows.add(_InvoiceLineControllers()),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(
                      'Tambah Item',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < _itemRows.length; i++)
                Container(
                  key: ObjectKey(_itemRows[i]),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _itemRows[i].desc,
                        decoration: _invoiceFieldDeco(
                          'Uraian pekerjaan / barang',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _itemRows[i].qty,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: _invoiceFieldDeco('Qty'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _itemRows[i].unit,
                              decoration: _invoiceFieldDeco('Satuan'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _itemRows[i].price,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: _invoiceFieldDeco('Harga (Rp)'),
                            ),
                          ),
                          if (_itemRows.length > 1)
                            IconButton(
                              onPressed: () {
                                final removed = _itemRows[i];
                                setState(() => _itemRows.removeAt(i));
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => removed.dispose(),
                                );
                              },
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _issuedCtrl,
                      decoration: _invoiceFieldDeco('Tgl Terbit (YYYY-MM-DD)'),
                    ),
                  ),
                  if (_docType == 'invoice' || _docType == 'receipt') ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: safeDropdownValue<String>(_status, const [
                          'unpaid',
                          'paid',
                        ], fallback: 'unpaid'),
                        decoration: _invoiceFieldDeco('Status'),
                        items: const [
                          DropdownMenuItem(
                            value: 'unpaid',
                            child: Text(
                              'Belum Lunas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'paid',
                            child: Text(
                              'Lunas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                key: const Key('create_invoice_advanced_toggle'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        _showAdvanced
                            ? Icons.expand_less_rounded
                            : Icons.tune_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _showAdvanced
                              ? 'Sembunyikan Opsi Lanjutan'
                              : 'Opsi Lanjutan (Nomor, Alamat, Pajak, Catatan)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: _showAdvanced
                    ? Column(
                        children: [
                          const SizedBox(height: 8),
                          TextField(
                            controller: _numberCtrl,
                            decoration: _invoiceFieldDeco(
                              'Nomor Dokumen (otomatis jika kosong)',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _subjectCtrl,
                            decoration: _invoiceFieldDeco('Perihal / Subjek'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _addressCtrl,
                            decoration: _invoiceFieldDeco('Alamat Penerima'),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _dueCtrl,
                                  decoration: _invoiceFieldDeco(
                                    'Jatuh Tempo (YYYY-MM-DD)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _taxCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: _invoiceFieldDeco('Pajak (Rp)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _notesCtrl,
                            maxLines: 2,
                            decoration: _invoiceFieldDeco('Catatan Tambahan'),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            MediaQuery.paddingOf(context).bottom + 14,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFBFD),
            border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimasi Total',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                    Text(
                      AppFormatters.rupiah(_computedTotal),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Terbitkan',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

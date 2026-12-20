import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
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
  final _searchCtrl = TextEditingController();

  String _selectedType = '';
  String _selectedStatus = '';
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourAddKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourListKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? InvoicesRepository();
    _projectsRepo = widget.projectsRepository ?? ProjectsRepository();
    _bloc = InvoicesBloc(
      getInvoicesUseCase: GetInvoicesUseCase(_repo),
      togglePaidUseCase: ToggleInvoicePaidUseCase(_repo),
      manageInvoiceUseCase: ManageInvoiceUseCase(_repo),
    );
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    await _bloc.load(
      documentType: _selectedType,
      status: _selectedStatus,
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
    final hasItems = _bloc.state.items.isNotEmpty;
    final canCreate =
        widget.canCreateOverride ??
        AccessControl.canPermission(AppPermissions.financeCreate);

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'invoices_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Invoice & Kwitansi',
          description:
              'Pantau jumlah total dokumen, berapa yang belum lunas, dan yang sudah lunas beserta total nominalnya.',
          borderRadius: 18,
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.add_box_outlined,
            title: 'Buat Dokumen Baru',
            description:
                'Ketuk tombol + Buat untuk menerbitkan Invoice tagihan atau Kwitansi pembayaran baru.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Cari & Saring Dokumen',
          description:
              'Ketik nomor/nama proyek, pilih jenis dokumen (Invoice/Kwitansi), atau saring status Belum Lunas & Lunas.',
          borderRadius: 18,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.receipt_long_outlined,
          title: hasItems
              ? 'Kartu Dokumen & Aksi Cepat'
              : 'Belum Ada Dokumen',
          description: hasItems
              ? 'Ketuk kartu untuk melihat detail, simpan PDF, ubah, atau tandai Lunas / Belum Lunas.'
              : 'Belum ada Invoice atau Kwitansi. Nanti seluruh dokumen tagihan dan pembayaran akan tampil rapi di sini.',
          borderRadius: 16,
        ),
      ],
    );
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
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 320),
        reverseDuration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: FractionallySizedBox(
          heightFactor: 0.72,
          child: Material(
            color: AppColors.surface,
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

  Future<void> _savePdfToDevice(CompanyDocumentEntity doc) async {
    if (!AppServices.isInitialized) {
      _showSnack('Layanan aplikasi belum siap.', isSuccess: false);
      return;
    }
    try {
      final safeNum = doc.documentNumber.replaceAll(RegExp(r'[/\\ ]'), '_');
      final fileName = '${doc.documentType}_$safeNum.pdf';
      final res = await AppServices.instance.apiClient.getBytes(
        '/invoices/${doc.id}/pdf',
      );
      final pickedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan ${doc.typeLabel} PDF',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: res.bodyBytes,
      );
      if (pickedPath == null || !mounted) return;
      final outFile = File(pickedPath);
      if (!await outFile.exists() || await outFile.length() == 0) {
        await outFile.writeAsBytes(res.bodyBytes, flush: true);
      }
      if (!mounted) return;
      _showSnack('PDF berhasil disimpan: $fileName', isSuccess: true);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Gagal menyimpan PDF: $e', isSuccess: false);
    }
  }

  Future<void> _togglePaid(CompanyDocumentEntity doc) async {
    final markingPaid = !doc.isPaid;
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Konfirmasi Status Pembayaran',
      barrierColor: Colors.black54,
      transitionDuration: AppMotion.popupDuration,
      pageBuilder: (dialogCtx, _, _) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              elevation: 16,
              shadowColor: const Color(0x330F172A),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: markingPaid
                              ? AppColors.successSoft
                              : AppColors.warningSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          markingPaid
                              ? Icons.check_circle_outline_rounded
                              : Icons.undo_rounded,
                          size: 28,
                          color: markingPaid
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        markingPaid
                            ? 'Tandai Dokumen Lunas?'
                            : 'Ubah ke Belum Lunas?',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        markingPaid
                            ? 'Dokumen ${doc.documentNumber} senilai ${AppFormatters.rupiah(doc.totalAmount)} akan ditandai sebagai sudah dibayar.'
                            : 'Status dokumen ${doc.documentNumber} akan dikembalikan menjadi Belum Lunas.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: SpringPressButton(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => Navigator.pop(dialogCtx, false),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.border,
                                    width: 1.2,
                                  ),
                                ),
                                child: const Text(
                                  'Batal',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SpringPressButton(
                              key: const Key('invoice_confirm_toggle_paid'),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => Navigator.pop(dialogCtx, true),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: markingPaid
                                      ? AppColors.success
                                      : AppColors.warning,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Text(
                                  'Setuju',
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: AppMotion.easeOut,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.05),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;

    try {
      final message = await _bloc.togglePaid(doc.id);
      if (!mounted) return;
      _showSnack(message, isSuccess: true);
      await _load();
    } on InvoiceOfflineQueuedException catch (e) {
      if (!mounted) return;
      _showSnack(e.message, isSuccess: true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _archiveToProject(CompanyDocumentEntity doc) async {
    try {
      final msg = await _bloc.archive(doc.id);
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
      final message = await _bloc.revoke(
        doc.id,
        reason: confirmedReason.isEmpty ? null : confirmedReason,
      );
      if (!mounted) return;
      _showSnack(message, isSuccess: true);
      await _load();
    } on InvoiceOfflineQueuedException catch (e) {
      if (!mounted) return;
      _showSnack(e.message, isSuccess: true);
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
        backgroundColor: AppColors.surface,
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
      final msg = await _bloc.deleteDocument(doc.id);
      if (!mounted) return;
      _showSnack(msg, isSuccess: true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isSuccess: false);
    }
  }

  Future<void> _openCreateSheet({CompanyDocumentEntity? editDoc}) async {
    List<ProjectModel> projects = const [];
    Map<int, ProjectAutofillEntry> autofillMap = const {};
    var suggestedNumbers = Map<String, String>.from(_bloc.state.nextNumbers);
    List<UnpaidInvoiceRef> unpaidInvoices = const [];
    List<RecipientClientOption> clients = const [];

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
      unpaidInvoices = af.unpaidInvoices;
      clients = af.clients;
    } catch (_) {}

    if (!mounted) return;

    final saved = await _showPartialBottomSheet<bool>(
      child: _CreateInvoiceSheetBody(
        createInvoiceUseCase: CreateInvoiceUseCase(_repo),
        manageInvoiceUseCase: ManageInvoiceUseCase(_repo),
        catalog: _bloc.state.catalog,
        projects: projects,
        autofillMap: autofillMap,
        suggestedNumbers: suggestedNumbers,
        unpaidInvoices: unpaidInvoices,
        clients: clients,
        existingCount: _bloc.state.items.length,
        initialDoc: editDoc,
      ),
    );

    if (saved == true && mounted) {
      _showSnack(
        editDoc != null
            ? 'Dokumen berhasil diperbarui.'
            : 'Dokumen perusahaan berhasil diterbitkan.',
        isSuccess: true,
      );
      await _load();
    }
  }

  Future<void> _openDetailSheet(
    CompanyDocumentEntity summaryDoc,
    bool canManage,
  ) async {
    CompanyDocumentEntity detail = summaryDoc;
    try {
      detail = await _bloc.detail(summaryDoc.id);
    } catch (_) {}
    if (!mounted) return;

    await _showPartialBottomSheet<void>(
      child: _InvoiceDetailSheet(
        detail: detail,
        canManage: canManage,
        onDownloadPdf: () => _downloadPdf(detail),
        onSavePdf: () => _savePdfToDevice(detail),
        onEdit: canManage ? () => _openCreateSheet(editDoc: detail) : null,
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

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<InvoicesBloc, InvoicesState>(
        builder: (context, state) {
          final items = state.items;
          final stats = state.stats;
          final catalog = state.catalog;
          final loading = state.loading;
          final fromCache = state.fromCache;
          final error = state.error;

          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressModernHeader(
                    eyebrow: '',
                    title: 'Invoice & Kwitansi',
                    subtitle: 'Pembuatan Invoice Tagihan & Kwitansi Pembayaran',
                    backButtonKey: const Key('invoices_back_button'),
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
                        if (canManage) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: _tourAddKey,
                            child: _ModernCreateButton(
                              key: const Key('invoices_create_button'),
                              onTap: () => _openCreateSheet(),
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
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: ClampingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                          children: [
                            StaggeredEntrance(
                              index: 0,
                              child: Container(
                                key: _tourSummaryKey,
                                child: _InvoicesSummaryCard(stats: stats),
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
                                  color: const Color(0xFFF8FAFC),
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
                                            'Buat Invoice tagihan atau Kwitansi pembayaran dari tombol + Buat. Ketuk dokumen untuk melihat detail, mengunduh PDF, atau menandai Lunas.',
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
                            const SizedBox(height: 10),
                            Container(
                              key: _tourFilterKey,
                              child: _buildCompactFilterBar(catalog),
                            ),
                            if (fromCache)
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
                            if (loading && items.isEmpty)
                              const AppShimmerSkeleton(itemCount: 4)
                            else if (error != null && items.isEmpty)
                              AppErrorCard(message: error, onRetry: _load)
                            else if (items.isEmpty)
                              Container(
                                key: _tourListKey,
                                child: _EmptyInvoicesCard(
                                  filtered:
                                      _selectedType.isNotEmpty ||
                                      _selectedStatus.isNotEmpty ||
                                      _searchCtrl.text.trim().isNotEmpty,
                                  canManage: canManage,
                                  onReset: () {
                                    setState(() {
                                      _selectedType = '';
                                      _selectedStatus = '';
                                      _searchCtrl.clear();
                                    });
                                    _load();
                                  },
                                  onCreate: _openCreateSheet,
                                ),
                              )
                            else
                              for (var i = 0; i < items.length; i++)
                                StaggeredEntrance(
                                  key: ValueKey('inv_stagger_${items[i].id}'),
                                  index: i,
                                  child: KeyedSubtree(
                                    key: i == 0 ? _tourListKey : null,
                                    child: SpringPressButton(
                                      borderRadius: BorderRadius.circular(14),
                                      child: _MinimalInvoiceCard(
                                        doc: items[i],
                                        canManage: canManage,
                                        onTap: () => _openDetailSheet(
                                          items[i],
                                          canManage,
                                        ),
                                        onDownloadPdf: () =>
                                            _downloadPdf(items[i]),
                                        onSavePdf: () =>
                                            _savePdfToDevice(items[i]),
                                        onTogglePaid: () =>
                                            _togglePaid(items[i]),
                                      ),
                                    ),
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

  Widget _buildCompactFilterBar(Map<String, String> catalog) {
    final activeTypeLabel = _selectedType.isEmpty
        ? 'Semua Jenis'
        : (catalog[_selectedType] ?? _selectedType);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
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
            onChanged: (_) => setState(() {}),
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
          SizedBox(
            width: double.infinity,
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
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: _selectedType.isEmpty
                      ? AppColors.tileNeutral
                      : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: const Key('invoice_type_filter_button'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _openTypeFilterSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _selectedType.isEmpty
                              ? Colors.transparent
                              : const Color(0xFFBFDBFE),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.filter_list_rounded,
                            size: 16,
                            color: _selectedType.isEmpty
                                ? AppColors.muted
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeTypeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _selectedType.isEmpty
                                    ? AppColors.ink
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: _selectedType.isEmpty
                                ? AppColors.muted
                                : AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_selectedType.isNotEmpty) ...[
                const SizedBox(width: 6),
                Material(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: const Key('invoice_type_reset_button'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _selectedType = '');
                      _load();
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openTypeFilterSheet() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x660F172A),
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 280),
        reverseDuration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      ),
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.paddingOf(ctx).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'Pilih Jenis Dokumen',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _TypeFilterOptionTile(
                    label: 'Semua Jenis',
                    selected: _selectedType.isEmpty,
                    onTap: () => Navigator.pop(ctx, ''),
                  ),
                  for (final entry in _bloc.state.catalog.entries)
                    _TypeFilterOptionTile(
                      label: entry.value,
                      selected: _selectedType == entry.key,
                      onTap: () => Navigator.pop(ctx, entry.key),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null && mounted) {
      setState(() => _selectedType = selected);
      _load();
    }
  }
}

class _TypeFilterOptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TypeFilterOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? const Color(0xFF93C5FD) : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? AppColors.primary : AppColors.ink,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernCreateButton extends StatefulWidget {
  final VoidCallback onTap;

  const _ModernCreateButton({super.key, required this.onTap});

  @override
  State<_ModernCreateButton> createState() => _ModernCreateButtonState();
}

class _ModernCreateButtonState extends State<_ModernCreateButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.94 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x331D4ED8),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 17, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'Buat',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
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
      color: selected ? AppColors.primary : AppColors.tileNeutral,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Nilai Dokumen',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDCE7FF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppFormatters.rupiah(stats.totalAmount),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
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
                  '${stats.totalCount} Dokumen',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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
                        'Belum Lunas',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFFDCE7FF),
                        ),
                      ),
                      Text(
                        '${stats.unpaidCount} Dokumen',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFDE68A),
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
                        'Sudah Lunas',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFFDCE7FF),
                        ),
                      ),
                      Text(
                        '${stats.paidCount} Dokumen',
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
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyInvoicesCard extends StatelessWidget {
  final bool filtered;
  final bool canManage;
  final VoidCallback onReset;
  final VoidCallback onCreate;

  const _EmptyInvoicesCard({
    required this.filtered,
    required this.canManage,
    required this.onReset,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
              color: Color(0xFF1D4ED8),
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
          if (filtered) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reset Filter'),
            ),
          ] else if (canManage) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCreate,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1D4ED8),
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Buat Dokumen'),
            ),
          ],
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
  final VoidCallback onSavePdf;
  final VoidCallback onTogglePaid;

  const _MinimalInvoiceCard({
    required this.doc,
    required this.canManage,
    required this.onTap,
    required this.onDownloadPdf,
    required this.onSavePdf,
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
          color: AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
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
                  const Divider(height: 1, color: AppColors.tileNeutral),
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
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      if (canManage && !doc.isRevoked && doc.isBillingType) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: doc.isPaid
                              ? 'Ubah ke Belum Lunas'
                              : 'Tandai Lunas',
                          child: SpringPressButton(
                            borderRadius: BorderRadius.circular(20),
                            onTap: onTogglePaid,
                            child: AnimatedContainer(
                              key: Key('invoice_toggle_paid_${doc.id}'),
                              duration: const Duration(milliseconds: 200),
                              curve: AppMotion.easeOut,
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: doc.isPaid
                                    ? AppColors.warningSoft
                                    : AppColors.successSoft,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Icon(
                                doc.isPaid
                                    ? Icons.undo_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 18,
                                color: doc.isPaid
                                    ? AppColors.warning
                                    : AppColors.success,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      ViewDocumentButton(onPressed: onDownloadPdf),
                      const SizedBox(width: 6),
                      Material(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          key: Key('invoice_card_save_pdf_${doc.id}'),
                          borderRadius: BorderRadius.circular(20),
                          onTap: onSavePdf,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            child: Icon(
                              Icons.download_rounded,
                              size: 15,
                              color: AppColors.success,
                            ),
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
  final VoidCallback onSavePdf;
  final VoidCallback? onEdit;
  final VoidCallback onTogglePaid;
  final VoidCallback onArchiveToProject;
  final VoidCallback onRevoke;
  final VoidCallback onDelete;

  const _InvoiceDetailSheet({
    required this.detail,
    required this.canManage,
    required this.onDownloadPdf,
    required this.onSavePdf,
    this.onEdit,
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
        const Divider(height: 1, color: AppColors.tileNeutral),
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
              if (detail.billingCategory != null &&
                  detail.billingCategory!.isNotEmpty)
                _infoRow(
                  detail.documentType == 'receipt'
                      ? 'Kategori Pembayaran'
                      : 'Termin / Kategori',
                  detail.billingCategory!,
                ),
              if (detail.paymentMethod != null &&
                  detail.paymentMethod!.isNotEmpty)
                _infoRow('Metode Pembayaran', detail.paymentMethod!),
              _infoRow(
                'Total Nominal',
                AppFormatters.rupiah(detail.totalAmount),
                bold: true,
              ),
              _infoRow(
                'Terbilang',
                detail.terbilang?.isNotEmpty == true
                    ? detail.terbilang!
                    : AppFormatters.rupiahTerbilang(detail.totalAmount),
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
                      color: AppColors.background,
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
                                item.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                item.isService
                                    ? 'Jasa / Pekerjaan'
                                    : '${AppFormatters.number(item.qty)} ${item.unit} × ${AppFormatters.rupiah(item.unitPrice)}',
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
              if (detail.customFields.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Informasi Tambahan',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final cf in detail.customFields)
                  _infoRow(cf.label, cf.value.isNotEmpty ? cf.value : '-'),
              ],
              if (detail.signatureUrl != null ||
                  detail.legalisirUrl != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Pengesahan (Tanda Tangan & Legalisir)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (detail.signatureUrl != null)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.draw_outlined,
                                size: 20,
                                color: AppColors.primary,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tanda Tangan Terlampir',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (detail.signatureUrl != null &&
                        detail.legalisirUrl != null)
                      const SizedBox(width: 8),
                    if (detail.legalisirUrl != null)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                size: 20,
                                color: AppColors.success,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Legalisir / Stempel',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ViewDocumentButton(
                    filled: true,
                    onPressed: () {
                      Navigator.pop(context);
                      onDownloadPdf();
                    },
                  ),
                  FilledButton.icon(
                    key: const Key('invoice_detail_save_pdf_button'),
                    onPressed: () {
                      Navigator.pop(context);
                      onSavePdf();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text(
                      'Unduh PDF',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (canManage && !detail.isRevoked && onEdit != null)
                    OutlinedButton.icon(
                      key: const Key('invoice_detail_edit_button'),
                      onPressed: () {
                        Navigator.pop(context);
                        onEdit!();
                      },
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit'),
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

InputDecoration _invoiceFieldDeco(String label, {bool isRequired = false}) {
  return InputDecoration(
    label: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: label,
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          if (isRequired)
            const TextSpan(
              text: ' *',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.danger,
              ),
            ),
        ],
      ),
    ),
    filled: true,
    fillColor: AppColors.background,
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
      backgroundColor: AppColors.surface,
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
  String itemType; // 'service' | 'material'
  final desc = TextEditingController();
  final qty = TextEditingController(text: '1');
  final unit = TextEditingController(text: 'Unit');
  final customUnit = TextEditingController();
  final price = TextEditingController();

  _InvoiceLineControllers({this.itemType = 'service'});

  void dispose() {
    desc.dispose();
    qty.dispose();
    unit.dispose();
    customUnit.dispose();
    price.dispose();
  }
}

class _CustomFieldControllers {
  String type; // 'text' | 'select' | 'textarea'
  final label = TextEditingController();
  final options = TextEditingController();
  final value = TextEditingController();

  _CustomFieldControllers({this.type = 'text'});

  void dispose() {
    label.dispose();
    options.dispose();
    value.dispose();
  }
}

class _CreateInvoiceSheetBody extends StatefulWidget {
  final CreateInvoiceUseCase createInvoiceUseCase;
  final ManageInvoiceUseCase? manageInvoiceUseCase;
  final Map<String, String> catalog;
  final List<ProjectModel> projects;
  final Map<int, ProjectAutofillEntry> autofillMap;
  final Map<String, String> suggestedNumbers;
  final List<UnpaidInvoiceRef> unpaidInvoices;
  final List<RecipientClientOption> clients;
  final int existingCount;
  final CompanyDocumentEntity? initialDoc;

  const _CreateInvoiceSheetBody({
    required this.createInvoiceUseCase,
    this.manageInvoiceUseCase,
    required this.catalog,
    required this.projects,
    required this.autofillMap,
    required this.suggestedNumbers,
    this.unpaidInvoices = const [],
    this.clients = const [],
    this.existingCount = 0,
    this.initialDoc,
  });

  @override
  State<_CreateInvoiceSheetBody> createState() =>
      _CreateInvoiceSheetBodyState();
}

class _CreateInvoiceSheetBodyState extends State<_CreateInvoiceSheetBody> {
  static const List<String> _unitOptions = [
    'Unit',
    'Pcs',
    'Sak',
    'Kg',
    'Batang',
    'Roll',
    'Meter',
    'Dus',
    'M2',
    'M3',
    'Set',
    'Lainnya',
  ];

  static const List<String> _invoiceCategories = [
    'DP / Uang Muka',
    'Termin 1',
    'Termin 2',
    'Termin 3',
    'Pelunasan',
    'Tagihan Penuh',
    'Lainnya',
  ];

  static const List<String> _receiptCategories = [
    'DP Proyek',
    'Cicilan / Termin',
    'Pelunasan',
    'Lainnya',
  ];

  static const List<String> _paymentMethods = [
    'Transfer Bank',
    'Tunai',
    'Cek / Giro',
    'Lainnya',
  ];

  late final Map<String, String> _effectiveCatalog;
  late String _docType;
  int? _projectId;
  int? _referenceInvoiceId;
  String _status = 'unpaid';
  String _billingCategory = 'Tagihan Penuh';
  String _paymentMethod = 'Transfer Bank';
  String _recipientSelect = '__manual__';
  bool _receiptCompactMode = true;
  bool _saving = false;
  bool _showAdvanced = false;
  String? _formError;
  String? _signatureFilePath;
  String? _legalisirFilePath;

  late final TextEditingController _numberCtrl;
  final _subjectCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _issuedCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _dueCtrl = TextEditingController();
  final _receiptAmountCtrl = TextEditingController();
  final _customCategoryCtrl = TextEditingController();
  final _customPaymentMethodCtrl = TextEditingController();
  final _discountPercentCtrl = TextEditingController(text: '0');
  final _taxPercentCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  final List<_InvoiceLineControllers> _itemRows = [];
  final List<_CustomFieldControllers> _customFieldRows = [];

  bool get _isEditing => widget.initialDoc != null;
  bool get _isReceipt => _docType == 'receipt';

  String _resolveAutoDocNumber(String type) {
    final prefix = type == 'receipt' ? 'KWT-' : 'INV-';
    final suggested = widget.suggestedNumbers[type]?.trim() ?? '';
    if (RegExp(r'^(INV|KWT)-\d{6,}$').hasMatch(suggested)) {
      return suggested;
    }
    final nextSeq = (widget.existingCount + 1).clamp(1, 999999);
    return '$prefix${nextSeq.toString().padLeft(6, '0')}';
  }

  @override
  void initState() {
    super.initState();
    final filteredCatalog = <String, String>{};
    for (final key in const ['invoice', 'receipt']) {
      filteredCatalog[key] =
          widget.catalog[key] ??
          InvoicesRepository.defaultTypeLabels[key] ??
          key;
    }
    _effectiveCatalog = filteredCatalog;

    final edit = widget.initialDoc;
    if (edit != null) {
      _docType = edit.documentType == 'receipt' ? 'receipt' : 'invoice';
      _projectId = edit.projectId;
      _referenceInvoiceId = edit.referenceInvoiceId;
      _status = edit.status;
      _numberCtrl = TextEditingController(text: edit.documentNumber);
      _subjectCtrl.text = edit.subject ?? '';
      _recipientCtrl.text = edit.recipientName;
      _addressCtrl.text = edit.recipientAddress ?? '';
      if (edit.issuedDate != null && edit.issuedDate!.isNotEmpty) {
        _issuedCtrl.text = edit.issuedDate!;
      }
      _dueCtrl.text = edit.dueDate ?? '';
      _discountPercentCtrl.text = edit.discountPercent > 0
          ? edit.discountPercent.toStringAsFixed(0)
          : '0';
      _taxPercentCtrl.text = edit.taxPercent > 0
          ? edit.taxPercent.toStringAsFixed(0)
          : '0';
      _notesCtrl.text = edit.notes ?? '';

      final cats = _isReceipt ? _receiptCategories : _invoiceCategories;
      final bc = edit.billingCategory?.trim() ?? '';
      if (bc.isNotEmpty && !cats.contains(bc)) {
        _billingCategory = 'Lainnya';
        _customCategoryCtrl.text = bc;
      } else {
        _billingCategory = bc.isNotEmpty ? bc : cats.first;
      }

      final pm = edit.paymentMethod?.trim() ?? '';
      if (pm.isNotEmpty && !_paymentMethods.contains(pm)) {
        _paymentMethod = 'Lainnya';
        _customPaymentMethodCtrl.text = pm;
      } else {
        _paymentMethod = pm.isNotEmpty ? pm : _paymentMethods.first;
      }

      for (final it in edit.items) {
        final row = _InvoiceLineControllers(
          itemType: it.isService ? 'service' : 'material',
        );
        row.desc.text = it.description;
        row.qty.text = '${it.qty.round()}';
        if (!it.isService && it.unit.trim().isNotEmpty) {
          if (_unitOptions.contains(it.unit)) {
            row.unit.text = it.unit;
          } else {
            row.unit.text = 'Lainnya';
            row.customUnit.text = it.unit;
          }
        }
        row.price.text = AppFormatters.number(it.unitPrice);
        _itemRows.add(row);
      }
      if (_itemRows.isEmpty) {
        _itemRows.add(_InvoiceLineControllers(itemType: 'service'));
      }
      _receiptCompactMode = _isReceipt && edit.items.length <= 1;
      if (edit.totalAmount > 0) {
        _receiptAmountCtrl.text = AppFormatters.number(edit.totalAmount);
      }
      for (final cf in edit.customFields) {
        final cRow = _CustomFieldControllers(type: cf.type);
        cRow.label.text = cf.label;
        cRow.options.text = cf.options;
        cRow.value.text = cf.value;
        _customFieldRows.add(cRow);
      }
    } else {
      _docType = 'invoice';
      _projectId = widget.projects.isNotEmpty ? widget.projects.first.id : null;
      _numberCtrl = TextEditingController(
        text: _resolveAutoDocNumber(_docType),
      );
      _itemRows.add(_InvoiceLineControllers(itemType: 'service'));
      _applyProjectAutofill(_projectId);
    }
    _syncRecipientDropdownFromName();
  }

  void _syncRecipientDropdownFromName() {
    final name = _recipientCtrl.text.trim().toLowerCase();
    if (name.isEmpty || widget.clients.isEmpty) {
      _recipientSelect = '__manual__';
      return;
    }
    final match = widget.clients.where((c) {
      return c.displayName.toLowerCase() == name ||
          c.name.trim().toLowerCase() == name;
    }).firstOrNull;
    _recipientSelect = match != null ? '${match.id}' : '__manual__';
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _subjectCtrl.dispose();
    _recipientCtrl.dispose();
    _addressCtrl.dispose();
    _issuedCtrl.dispose();
    _dueCtrl.dispose();
    _receiptAmountCtrl.dispose();
    _customCategoryCtrl.dispose();
    _customPaymentMethodCtrl.dispose();
    _discountPercentCtrl.dispose();
    _taxPercentCtrl.dispose();
    _notesCtrl.dispose();
    for (final row in _itemRows) {
      row.dispose();
    }
    for (final cf in _customFieldRows) {
      cf.dispose();
    }
    super.dispose();
  }

  double get _subtotal {
    if (_isReceipt && _receiptCompactMode) {
      return _parseFlexibleAmount(_receiptAmountCtrl.text);
    }
    var total = 0.0;
    for (final r in _itemRows) {
      final qty = r.itemType == 'service'
          ? 1.0
          : _parseFlexibleAmount(r.qty.text);
      final price = _parseFlexibleAmount(r.price.text);
      total += qty * price;
    }
    return total;
  }

  double get _discountPercent => !_isReceipt
      ? _parseFlexibleAmount(_discountPercentCtrl.text).clamp(0.0, 100.0)
      : 0.0;

  double get _discountAmount => _subtotal * (_discountPercent / 100.0);

  double get _dppAfterDiscount =>
      (_subtotal - _discountAmount).clamp(0.0, double.infinity);

  double get _taxPercent => !_isReceipt
      ? _parseFlexibleAmount(_taxPercentCtrl.text).clamp(0.0, 100.0)
      : 0.0;

  double get _computedTaxAmount =>
      !_isReceipt ? _dppAfterDiscount * (_taxPercent / 100.0) : 0.0;

  double get _computedTotal => _dppAfterDiscount + _computedTaxAmount;

  void _applyProjectAutofill(int? pid) {
    if (pid == null) return;
    final entry = widget.autofillMap[pid];
    final proj = widget.projects.where((p) => p.id == pid).firstOrNull;
    if (entry != null) {
      if (entry.recipientName.isNotEmpty) {
        _recipientCtrl.text = entry.recipientName;
      }
      if (entry.recipientAddress.isNotEmpty) {
        _addressCtrl.text = entry.recipientAddress;
      }
    } else if (proj != null) {
      if (proj.clientName != '-' && proj.clientName.trim().isNotEmpty) {
        _recipientCtrl.text = proj.clientName;
      }
      if (proj.location != '-' && proj.location.trim().isNotEmpty) {
        _addressCtrl.text = proj.location;
      }
    }
    if (proj != null && _subjectCtrl.text.trim().isEmpty) {
      final typeName = _effectiveCatalog[_docType] ?? 'Tagihan';
      _subjectCtrl.text = '$typeName - ${proj.name}';
    }
    _syncRecipientDropdownFromName();
  }

  void _applyInvoiceRef(int? invoiceId) {
    _referenceInvoiceId = invoiceId;
    if (invoiceId == null) return;
    final inv = widget.unpaidInvoices
        .where((i) => i.id == invoiceId)
        .firstOrNull;
    if (inv == null) return;
    if (inv.projectId != null) _projectId = inv.projectId;
    if (inv.recipientName.isNotEmpty) _recipientCtrl.text = inv.recipientName;
    if (inv.recipientAddress != null && inv.recipientAddress!.isNotEmpty) {
      _addressCtrl.text = inv.recipientAddress!;
    }
    _subjectCtrl.text = inv.subject != null && inv.subject!.isNotEmpty
        ? 'Pembayaran ${inv.subject} (${inv.documentNumber})'
        : 'Pembayaran Invoice ${inv.documentNumber}';
    _receiptAmountCtrl.text = AppFormatters.number(inv.totalAmount);
    _syncRecipientDropdownFromName();
  }

  void _applyQuickSuggestion({
    required String label,
    required String category,
    required double ratio,
  }) {
    final proj = widget.projects.where((p) => p.id == _projectId).firstOrNull;
    final refInv = widget.unpaidInvoices
        .where((i) => i.id == _referenceInvoiceId)
        .firstOrNull;
    final baseAmount = _isReceipt && refInv != null && refInv.totalAmount > 0
        ? refInv.totalAmount
        : ((proj?.contractValue ?? 0) > 0
              ? proj!.contractValue!
              : ((proj?.budget ?? 0) > 0 ? proj!.budget! : 0.0));
    final suggestedAmount = baseAmount > 0
        ? (baseAmount * ratio).roundToDouble()
        : 0.0;
    final projectSuffix = proj != null ? ' - ${proj.name}' : '';
    final prefix = _isReceipt ? 'Pembayaran' : 'Tagihan';

    setState(() {
      _billingCategory = category;
      _subjectCtrl.text = '$prefix $label$projectSuffix';

      if (_isReceipt && _receiptCompactMode) {
        if (suggestedAmount > 0) {
          _receiptAmountCtrl.text = AppFormatters.number(suggestedAmount);
        }
      } else {
        if (_itemRows.isEmpty) {
          _itemRows.add(_InvoiceLineControllers(itemType: 'service'));
        }
        final first = _itemRows.first;
        first.itemType = 'service';
        first.desc.text = '$prefix $label Pekerjaan$projectSuffix';
        if (suggestedAmount > 0) {
          first.price.text = AppFormatters.number(suggestedAmount);
        }
      }
    });
  }

  void _stepItemQty(_InvoiceLineControllers row, int delta) {
    final current = _parseFlexibleAmount(row.qty.text).round();
    final next = (current + delta).clamp(1, 99999);
    setState(() => row.qty.text = '$next');
  }

  Future<void> _pickAssetImage({required bool isSignature}) async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked != null && mounted) {
        setState(() {
          if (isSignature) {
            _signatureFilePath = picked.path;
          } else {
            _legalisirFilePath = picked.path;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (_numberCtrl.text.trim().isEmpty ||
        _issuedCtrl.text.trim().isEmpty ||
        _recipientCtrl.text.trim().isEmpty ||
        _recipientCtrl.text.trim().isEmpty) {
      setState(
        () => _formError =
            'Nomor dokumen, tanggal, dan nama penerima wajib diisi.',
      );
      return;
    }

    final resolvedCategory = _billingCategory == 'Lainnya'
        ? _customCategoryCtrl.text.trim()
        : _billingCategory;
    final resolvedPayment = _paymentMethod == 'Lainnya'
        ? _customPaymentMethodCtrl.text.trim()
        : _paymentMethod;

    final parsedItems = (_isReceipt && _receiptCompactMode)
        ? <CompanyDocumentItemEntity>[]
        : _itemRows.where((r) => r.desc.text.trim().isNotEmpty).map((r) {
            final isService = r.itemType == 'service';
            final resolvedUnit = r.unit.text == 'Lainnya'
                ? r.customUnit.text.trim()
                : r.unit.text.trim();
            return CompanyDocumentItemEntity(
              itemType: r.itemType,
              description: r.desc.text.trim(),
              qty: isService
                  ? 1
                  : (_parseFlexibleAmount(r.qty.text) > 0
                        ? _parseFlexibleAmount(r.qty.text)
                        : 1),
              unit: isService
                  ? ''
                  : (resolvedUnit.isEmpty ? 'Unit' : resolvedUnit),
              unitPrice: _parseFlexibleAmount(r.price.text),
            );
          }).toList();

    final receiptAmt = _isReceipt && _receiptCompactMode
        ? _parseFlexibleAmount(_receiptAmountCtrl.text)
        : null;

    if (_isReceipt &&
        _receiptCompactMode &&
        (receiptAmt == null || receiptAmt <= 0)) {
      setState(() => _formError = 'Nominal pembayaran kwitansi wajib diisi.');
      return;
    }

    final parsedCustomFields = _customFieldRows
        .where((cf) => cf.label.text.trim().isNotEmpty)
        .map(
          (cf) => CustomFieldEntry(
            label: cf.label.text.trim(),
            type: cf.type,
            options: cf.options.text.trim(),
            value: cf.value.text.trim(),
          ),
        )
        .toList();

    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      if (_isEditing && widget.manageInvoiceUseCase != null) {
        await widget.manageInvoiceUseCase!.update(
          widget.initialDoc!.id,
          documentType: _docType,
          projectId: _projectId,
          referenceInvoiceId: _isReceipt ? _referenceInvoiceId : null,
          documentNumber: _numberCtrl.text.trim(),
          subject: _subjectCtrl.text.trim(),
          issuedDate: toIsoDateOnly(_issuedCtrl.text),
          dueDate: _isReceipt ? null : toIsoDateOnly(_dueCtrl.text),
          recipientName: _recipientCtrl.text.trim(),
          recipientAddress: _addressCtrl.text.trim(),
          items: parsedItems,
          receiptAmount: receiptAmt,
          discountPercent: _discountPercent,
          taxPercent: _taxPercent,
          taxAmount: _computedTaxAmount,
          status: _isReceipt ? 'paid' : _status,
          paymentMethod: _isReceipt ? resolvedPayment : null,
          billingCategory: resolvedCategory,
          notes: _notesCtrl.text.trim(),
          customFields: parsedCustomFields,
          signatureFilePath: _signatureFilePath,
          legalisirFilePath: _legalisirFilePath,
        );
      } else {
        await widget.createInvoiceUseCase(
          documentType: _docType,
          projectId: _projectId,
          referenceInvoiceId: _isReceipt ? _referenceInvoiceId : null,
          documentNumber: _numberCtrl.text.trim(),
          subject: _subjectCtrl.text.trim(),
          issuedDate: toIsoDateOnly(_issuedCtrl.text),
          dueDate: _isReceipt ? null : toIsoDateOnly(_dueCtrl.text),
          recipientName: _recipientCtrl.text.trim(),
          recipientAddress: _addressCtrl.text.trim(),
          items: parsedItems,
          receiptAmount: receiptAmt,
          discountPercent: _discountPercent,
          taxPercent: _taxPercent,
          taxAmount: _computedTaxAmount,
          status: _isReceipt ? 'paid' : _status,
          paymentMethod: _isReceipt ? resolvedPayment : null,
          billingCategory: resolvedCategory,
          notes: _notesCtrl.text.trim(),
          customFields: parsedCustomFields,
          signatureFilePath: _signatureFilePath,
          legalisirFilePath: _legalisirFilePath,
        );
      }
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
    final categoryOptions = _isReceipt
        ? _receiptCategories
        : _invoiceCategories;
    final terbilangText = AppFormatters.rupiahTerbilang(_computedTotal);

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing
                              ? 'Edit ${_effectiveCatalog[_docType] ?? 'Dokumen'}'
                              : 'Buat Dokumen Baru',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        const Text(
                          'Pilih Invoice Tagihan atau Kwitansi Pembayaran',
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
                        color: AppColors.tileNeutral,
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
        const Divider(height: 1, color: AppColors.tileNeutral),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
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
              const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Jenis Dokumen',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    TextSpan(
                      text: ' *',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final entry in _effectiveCatalog.entries)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: entry.key == 'invoice' ? 6 : 0,
                          left: entry.key == 'receipt' ? 6 : 0,
                        ),
                        child: InkWell(
                          key: Key('create_invoice_type_card_${entry.key}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setState(() {
                              _docType = entry.key;
                              if (!_isEditing) {
                                _numberCtrl.text = _resolveAutoDocNumber(
                                  entry.key,
                                );
                              }
                              _billingCategory = _isReceipt
                                  ? _receiptCategories.first
                                  : 'Tagihan Penuh';
                              _status = _isReceipt ? 'paid' : 'unpaid';
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: _docType == entry.key
                                  ? AppColors.primarySoft
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _docType == entry.key
                                    ? AppColors.primary
                                    : AppColors.border,
                                width: _docType == entry.key ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  entry.key == 'receipt'
                                      ? Icons.payments_outlined
                                      : Icons.receipt_long_rounded,
                                  size: 16,
                                  color: _docType == entry.key
                                      ? AppColors.primary
                                      : AppColors.muted,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    entry.value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: _docType == entry.key
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: _docType == entry.key
                                          ? AppColors.primary
                                          : AppColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('create_invoice_number_input'),
                controller: _numberCtrl,
                decoration: _invoiceFieldDeco('Nomor Dokumen', isRequired: true)
                    .copyWith(
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: UnconstrainedBox(
                          child: Container(
                            key: const Key('create_invoice_auto_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Auto',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('create_invoice_issued_input'),
                      controller: _issuedCtrl,
                      decoration: _invoiceFieldDeco(
                        _isReceipt
                            ? 'Tanggal Bayar (YYYY-MM-DD)'
                            : 'Tanggal Terbit (YYYY-MM-DD)',
                        isRequired: true,
                      ),
                    ),
                  ),
                  if (!_isReceipt) ...[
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
              DropdownButtonFormField<String>(
                key: const Key('create_invoice_billing_category_dropdown'),
                isExpanded: true,
                initialValue: safeDropdownValue<String>(
                  _billingCategory,
                  categoryOptions,
                  fallback: categoryOptions.first,
                ),
                decoration: _invoiceFieldDeco(
                  _isReceipt
                      ? 'Kategori Pembayaran'
                      : 'Jenis Penagihan / Termin',
                ),
                items: categoryOptions
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(
                          c == 'Lainnya' ? 'Lainnya (Ketik Manual)' : c,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _billingCategory = v);
                },
              ),
              if (_billingCategory == 'Lainnya') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _customCategoryCtrl,
                  decoration: _invoiceFieldDeco(
                    _isReceipt
                        ? 'Ketik kategori pembayaran manual'
                        : 'Ketik termin penagihan manual',
                  ),
                ),
              ],
              if (_isReceipt) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('create_invoice_payment_method_dropdown'),
                  isExpanded: true,
                  initialValue: safeDropdownValue<String>(
                    _paymentMethod,
                    _paymentMethods,
                    fallback: _paymentMethods.first,
                  ),
                  decoration: _invoiceFieldDeco('Metode Pembayaran'),
                  items: _paymentMethods
                      .map(
                        (m) => DropdownMenuItem<String>(
                          value: m,
                          child: Text(
                            m == 'Lainnya' ? 'Lainnya (Ketik Manual)' : m,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _paymentMethod = v);
                  },
                ),
                if (_paymentMethod == 'Lainnya') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customPaymentMethodCtrl,
                    decoration: _invoiceFieldDeco(
                      'Ketik metode pembayaran manual',
                    ),
                  ),
                ],
                if (widget.unpaidInvoices.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    key: const Key('create_invoice_reference_dropdown'),
                    isExpanded: true,
                    initialValue: safeDropdownValue<int?>(
                      _referenceInvoiceId,
                      widget.unpaidInvoices.map((e) => e.id),
                    ),
                    decoration: _invoiceFieldDeco(
                      'Referensi Invoice (Autofill Opsional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text(
                          'Tanpa Referensi Invoice',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...widget.unpaidInvoices.map(
                        (inv) => DropdownMenuItem<int?>(
                          value: inv.id,
                          child: Text(
                            '${inv.documentNumber} • ${inv.recipientName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() => _applyInvoiceRef(v));
                    },
                  ),
                ],
              ],
              if (widget.projects.isNotEmpty) ...[
                const SizedBox(height: 10),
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
              ],
              const SizedBox(height: 12),
              Column(
                key: const Key('invoice_suggestions_bar'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Isi Cepat (Suggestion)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final preset
                            in (_isReceipt
                                ? const [
                                    (
                                      'receipt_suggest_dp30',
                                      'DP 30%',
                                      'DP Proyek',
                                      0.30,
                                    ),
                                    (
                                      'receipt_suggest_dp50',
                                      'DP 50%',
                                      'DP Proyek',
                                      0.50,
                                    ),
                                    (
                                      'receipt_suggest_termin',
                                      'Cicilan / Termin',
                                      'Cicilan / Termin',
                                      0.40,
                                    ),
                                    (
                                      'receipt_suggest_full',
                                      'Pelunasan 100%',
                                      'Pelunasan',
                                      1.00,
                                    ),
                                  ]
                                : const [
                                    (
                                      'invoice_suggest_dp30',
                                      'DP 30%',
                                      'DP / Uang Muka',
                                      0.30,
                                    ),
                                    (
                                      'invoice_suggest_dp50',
                                      'DP 50%',
                                      'DP / Uang Muka',
                                      0.50,
                                    ),
                                    (
                                      'invoice_suggest_termin1',
                                      'Termin 1 (40%)',
                                      'Termin 1',
                                      0.40,
                                    ),
                                    (
                                      'invoice_suggest_full',
                                      'Pelunasan 100%',
                                      'Pelunasan',
                                      1.00,
                                    ),
                                  ]))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              key: Key(preset.$1),
                              avatar: const Icon(
                                Icons.bolt_rounded,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              label: Text(
                                preset.$2,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              backgroundColor: AppColors.primarySoft,
                              side: const BorderSide(color: Color(0xFFBFDBFE)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _applyQuickSuggestion(
                                label: preset.$2,
                                category: preset.$3,
                                ratio: preset.$4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const Key('create_invoice_recipient_dropdown'),
                isExpanded: true,
                initialValue: safeDropdownValue<String>(_recipientSelect, [
                  ...widget.clients.map((c) => '${c.id}'),
                  '__manual__',
                ], fallback: '__manual__'),
                decoration: _invoiceFieldDeco(
                  _isReceipt ? 'Sudah Terima Dari' : 'Ditagih Kepada',
                  isRequired: true,
                ),
                items: [
                  ...widget.clients.map(
                    (c) => DropdownMenuItem<String>(
                      value: '${c.id}',
                      child: Text(
                        c.dropdownLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const DropdownMenuItem<String>(
                    value: '__manual__',
                    child: Text(
                      'Ketik Manual Sendiri',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _recipientSelect = v;
                    if (v == '__manual__') {
                      _recipientCtrl.clear();
                    } else {
                      final selected = widget.clients
                          .where((c) => '${c.id}' == v)
                          .firstOrNull;
                      if (selected != null) {
                        _recipientCtrl.text = selected.displayName;
                        if (selected.address.trim().isNotEmpty) {
                          _addressCtrl.text = selected.address;
                        }
                      }
                    }
                  });
                },
              ),
              if (_recipientSelect == '__manual__' ||
                  widget.clients.isEmpty) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('create_invoice_recipient_input'),
                  controller: _recipientCtrl,
                  decoration: _invoiceFieldDeco(
                    _isReceipt
                        ? 'Ketik Nama Pembayar (Perorangan / Klien / Vendor)'
                        : 'Ketik Nama Ditagih Kepada (Klien / Vendor / Subkon)',
                    isRequired: true,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const Key('create_invoice_subject_input'),
                controller: _subjectCtrl,
                decoration: _invoiceFieldDeco(
                  _isReceipt ? 'Untuk Pembayaran' : 'Perihal / Judul Tagihan',
                  isRequired: true,
                ),
              ),
              const SizedBox(height: 14),
              if (_isReceipt) ...[
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Nominal Pembayaran Kwitansi',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('create_invoice_receipt_items_toggle'),
                      onPressed: () => setState(
                        () => _receiptCompactMode = !_receiptCompactMode,
                      ),
                      child: Text(
                        _receiptCompactMode
                            ? '+ Tambah Rincian Item'
                            : 'Mode Ringkas (1 Nominal)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_receiptCompactMode) ...[
                  const SizedBox(height: 4),
                  TextField(
                    key: const Key('create_invoice_receipt_amount_input'),
                    controller: _receiptAmountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      const RupiahInputFormatter(),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: _invoiceFieldDeco(
                      'Nominal Diterima (Rp)',
                      isRequired: true,
                    ),
                  ),
                ],
              ],
              if (!_isReceipt || !_receiptCompactMode) ...[
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Rincian Jasa / Barang',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _itemRows.add(
                          _InvoiceLineControllers(itemType: 'service'),
                        ),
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
                        'Tambah Baris',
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
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: AppColors.tileNeutral,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        key: Key('item_type_service_$i'),
                                        onTap: () => setState(
                                          () =>
                                              _itemRows[i].itemType = 'service',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                _itemRows[i].itemType ==
                                                    'service'
                                                ? AppColors.primary
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'Jasa / Pekerjaan',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  _itemRows[i].itemType ==
                                                      'service'
                                                  ? Colors.white
                                                  : AppColors.muted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        key: Key('item_type_material_$i'),
                                        onTap: () => setState(
                                          () => _itemRows[i].itemType =
                                              'material',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                _itemRows[i].itemType ==
                                                    'material'
                                                ? AppColors.primary
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'Barang / Material',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  _itemRows[i].itemType ==
                                                      'material'
                                                  ? Colors.white
                                                  : AppColors.muted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_itemRows.length > 1) ...[
                              const SizedBox(width: 4),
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
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: Key('item_desc_$i'),
                          controller: _itemRows[i].desc,
                          decoration: _invoiceFieldDeco(
                            _itemRows[i].itemType == 'service'
                                ? 'Nama pekerjaan / jasa (tanpa satuan)'
                                : 'Nama barang / material',
                            isRequired: true,
                          ),
                        ),
                        if (_itemRows[i].itemType == 'material') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          _stepItemQty(_itemRows[i], -1),
                                      icon: const Icon(
                                        Icons.remove_rounded,
                                        size: 16,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 34,
                                      child: TextField(
                                        controller: _itemRows[i].qty,
                                        textAlign: TextAlign.center,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          _stepItemQty(_itemRows[i], 1),
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: Key('item_unit_dropdown_$i'),
                                  isExpanded: true,
                                  initialValue: safeDropdownValue<String>(
                                    _itemRows[i].unit.text.trim().isEmpty
                                        ? 'Unit'
                                        : _itemRows[i].unit.text.trim(),
                                    _unitOptions,
                                    fallback: 'Unit',
                                  ),
                                  decoration: _invoiceFieldDeco('Satuan'),
                                  items: _unitOptions
                                      .map(
                                        (u) => DropdownMenuItem<String>(
                                          value: u,
                                          child: Text(
                                            u == 'Lainnya'
                                                ? 'Lainnya (Ketik Manual)'
                                                : u,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() => _itemRows[i].unit.text = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (_itemRows[i].unit.text == 'Lainnya') ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _itemRows[i].customUnit,
                              decoration: _invoiceFieldDeco(
                                'Ketik satuan manual',
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 8),
                        TextField(
                          key: Key('item_price_$i'),
                          controller: _itemRows[i].price,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            const RupiahInputFormatter(),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: _invoiceFieldDeco(
                            _itemRows[i].itemType == 'service'
                                ? 'Nominal / Biaya Jasa (Rp)'
                                : 'Harga Satuan (Rp)',
                            isRequired: true,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              Container(
                key: const Key('create_invoice_terbilang_box'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Terbilang: ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        terbilangText,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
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
                              ? 'Sembunyikan Opsi Tambahan'
                              : '+ Opsi Tambahan (Diskon, Pajak, TTD & Legalisir, Kolom Custom)',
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          TextField(
                            controller: _addressCtrl,
                            decoration: _invoiceFieldDeco('Alamat Penerima'),
                          ),
                          if (!_isReceipt) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _dueCtrl,
                              decoration: _invoiceFieldDeco(
                                'Jatuh Tempo (YYYY-MM-DD)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const Key(
                                      'create_invoice_discount_percent_input',
                                    ),
                                    controller: _discountPercentCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    onChanged: (_) => setState(() {}),
                                    decoration: _invoiceFieldDeco(
                                      'Diskon (%)',
                                    ).copyWith(suffixText: '%'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    key: const Key(
                                      'create_invoice_tax_percent_input',
                                    ),
                                    controller: _taxPercentCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    onChanged: (_) => setState(() {}),
                                    decoration: _invoiceFieldDeco(
                                      'Pajak / PPN (%)',
                                    ).copyWith(suffixText: '%'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              key: const Key('create_invoice_discount_info'),
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFBFDBFE),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Diskon (%) dihitung dari Subtotal sebelum Pajak/PPN (DPP = Subtotal - Diskon). Digunakan pada kondisi kesepakatan kontrak/termin, potongan pelanggan tetap, atau koreksi harga proyek.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.ink,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_discountPercent > 0 || _taxPercent > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  children: [
                                    _PriceSummaryRow(
                                      label: 'Subtotal',
                                      value: AppFormatters.rupiah(_subtotal),
                                    ),
                                    if (_discountPercent > 0)
                                      _PriceSummaryRow(
                                        label:
                                            'Diskon (${_discountPercent.toStringAsFixed(0)}%)',
                                        value:
                                            '-${AppFormatters.rupiah(_discountAmount)}',
                                        valueColor: AppColors.success,
                                      ),
                                    if (_taxPercent > 0)
                                      _PriceSummaryRow(
                                        label:
                                            'Pajak/PPN (${_taxPercent.toStringAsFixed(0)}%)',
                                        value: AppFormatters.rupiah(
                                          _computedTaxAmount,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                          const SizedBox(height: 12),
                          const Text(
                            'Tanda Tangan & Legalisir / Stempel Resmi',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key(
                                    'create_invoice_pick_signature_button',
                                  ),
                                  onPressed: () =>
                                      _pickAssetImage(isSignature: true),
                                  icon: Icon(
                                    _signatureFilePath != null
                                        ? Icons.check_circle_rounded
                                        : Icons.draw_outlined,
                                    size: 16,
                                    color: _signatureFilePath != null
                                        ? AppColors.success
                                        : AppColors.primary,
                                  ),
                                  label: Text(
                                    _signatureFilePath != null
                                        ? 'TTD Dipilih'
                                        : 'Upload TTD',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key(
                                    'create_invoice_pick_legalisir_button',
                                  ),
                                  onPressed: () =>
                                      _pickAssetImage(isSignature: false),
                                  icon: Icon(
                                    _legalisirFilePath != null
                                        ? Icons.check_circle_rounded
                                        : Icons.verified_outlined,
                                    size: 16,
                                    color: _legalisirFilePath != null
                                        ? AppColors.success
                                        : AppColors.primary,
                                  ),
                                  label: Text(
                                    _legalisirFilePath != null
                                        ? 'Legalisir Dipilih'
                                        : 'Upload Legalisir',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Kolom Custom (Opsional)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                key: const Key(
                                  'create_invoice_add_custom_field_button',
                                ),
                                onPressed: () => setState(
                                  () => _customFieldRows.add(
                                    _CustomFieldControllers(),
                                  ),
                                ),
                                icon: const Icon(Icons.add_rounded, size: 15),
                                label: const Text(
                                  'Tambah Kolom Custom',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          for (var ci = 0; ci < _customFieldRows.length; ci++)
                            Container(
                              key: ObjectKey(_customFieldRows[ci]),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller:
                                              _customFieldRows[ci].label,
                                          decoration: _invoiceFieldDeco(
                                            'Label Kolom (mis. No. PO)',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          isExpanded: true,
                                          initialValue:
                                              safeDropdownValue<String>(
                                                _customFieldRows[ci].type,
                                                const [
                                                  'text',
                                                  'select',
                                                  'textarea',
                                                ],
                                                fallback: 'text',
                                              ),
                                          decoration: _invoiceFieldDeco('Tipe'),
                                          items: const [
                                            DropdownMenuItem(
                                              value: 'text',
                                              child: Text('Teks Singkat'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'select',
                                              child: Text('Dropdown'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'textarea',
                                              child: Text('Teks Panjang'),
                                            ),
                                          ],
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(
                                                () =>
                                                    _customFieldRows[ci].type =
                                                        v,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          final removed = _customFieldRows[ci];
                                          setState(
                                            () => _customFieldRows.removeAt(ci),
                                          );
                                          WidgetsBinding.instance
                                              .addPostFrameCallback(
                                                (_) => removed.dispose(),
                                              );
                                        },
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_customFieldRows[ci].type ==
                                      'select') ...[
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _customFieldRows[ci].options,
                                      decoration: _invoiceFieldDeco(
                                        'Opsi dropdown dipisah koma (A, B, C)',
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  if (_customFieldRows[ci].type == 'select')
                                    Builder(
                                      builder: (_) {
                                        final opts = _customFieldRows[ci]
                                            .options
                                            .text
                                            .split(',')
                                            .map((e) => e.trim())
                                            .where((e) => e.isNotEmpty)
                                            .toList();
                                        return DropdownButtonFormField<String?>(
                                          isExpanded: true,
                                          initialValue:
                                              safeDropdownValue<String?>(
                                                _customFieldRows[ci].value.text,
                                                opts,
                                              ),
                                          decoration: _invoiceFieldDeco(
                                            'Pilih Nilai',
                                          ),
                                          items: [
                                            const DropdownMenuItem<String?>(
                                              value: null,
                                              child: Text('-- Pilih --'),
                                            ),
                                            ...opts.map(
                                              (o) => DropdownMenuItem<String?>(
                                                value: o,
                                                child: Text(o),
                                              ),
                                            ),
                                          ],
                                          onChanged: (v) => setState(
                                            () =>
                                                _customFieldRows[ci]
                                                        .value
                                                        .text =
                                                    v ?? '',
                                          ),
                                        );
                                      },
                                    )
                                  else
                                    TextField(
                                      controller: _customFieldRows[ci].value,
                                      maxLines:
                                          _customFieldRows[ci].type ==
                                              'textarea'
                                          ? 2
                                          : 1,
                                      decoration: _invoiceFieldDeco(
                                        'Isi / Nilai',
                                      ),
                                    ),
                                ],
                              ),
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
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Akhir',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                    Text(
                      AppFormatters.rupiah(_computedTotal),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                key: const Key('create_invoice_submit_button'),
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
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
                    : Text(
                        _isEditing
                            ? 'Simpan Perubahan'
                            : 'Simpan & Buat Dokumen',
                        style: const TextStyle(
                          fontSize: 13,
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

class _PriceSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _PriceSummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../../core/ui/modern_select_field.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/material_requests_repository.dart';
import '../../domain/entities/material_request_entity.dart';
import '../../domain/use_cases/get_material_requests_use_case.dart';
import '../blocs/material_requests_bloc.dart';
import '../blocs/material_requests_state.dart';
import '../widgets/material_request_create_sheet.dart';

class MaterialRequestsPage extends StatefulWidget {
  const MaterialRequestsPage({super.key, this.approvalsMode = false});

  static const String routeName = '/material-requests';
  static const String approvalsRouteName = '/material-approvals';

  final bool approvalsMode;

  @override
  State<MaterialRequestsPage> createState() => _MaterialRequestsPageState();
}

class _MaterialRequestsPageState extends State<MaterialRequestsPage> {
  final _repo = MaterialRequestsRepository();
  final _searchCtrl = TextEditingController();
  late final MaterialRequestsBloc _bloc;
  final Set<int> _processingIds = <int>{};
  String _selectedStatus = 'all';
  int _tabDirection = 1;
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourAddKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourListKey = GlobalKey();

  static const _filters = [
    ('pending', 'Menunggu'),
    ('needs_nota', 'Butuh Nota'),
    ('all', 'Semua'),
    ('approved', 'Disetujui'),
    ('delivered', 'Diterima'),
    ('rejected', 'Ditolak'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.approvalsMode) {
      _selectedStatus = 'pending';
    }
    _bloc = MaterialRequestsBloc(GetMaterialRequestsUseCase(_repo));
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
  }

  void _onOutboxSynced() {
    if (mounted) unawaited(_load());
  }

  @override
  void dispose() {
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.removeListener(_onOutboxSynced);
    }
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _bloc.load(
      status: _selectedStatus,
      search: _searchCtrl.text,
      approvalsMode: widget.approvalsMode,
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
    final hasItems = _bloc.state.requests.isNotEmpty;
    final isApproval = widget.approvalsMode;
    final canCreate =
        !isApproval &&
        AccessControl.canPermission(AppPermissions.materialRequestsCreate);

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: isApproval ? 'material_approvals' : 'material_requests',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: isApproval
              ? 'Ringkasan Persetujuan'
              : 'Ringkasan Pengajuan Material',
          description: isApproval
              ? 'Pantau jumlah pengajuan yang menunggu validasi, butuh nota, dan sudah diterima.'
              : 'Pantau jumlah pengajuan Anda yang sedang menunggu, butuh nota pembelian, atau sudah diterima.',
          borderRadius: 18,
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.add_box_outlined,
            title: 'Buat Pengajuan Baru',
            description:
                'Ketuk tombol + Ajukan untuk meminta pembelian material atau peminjaman alat proyek.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Saring Status Pengajuan',
          description:
              'Status yang paling perlu tindakan (Menunggu & Butuh Nota) ditaruh paling depan agar mudah dicek.',
          borderRadius: 20,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.receipt_long_outlined,
          title: hasItems
              ? (isApproval ? 'Setujui / Tolak Pengajuan' : 'Kartu & Upload Nota')
              : 'Daftar Masih Kosong',
          description: hasItems
              ? (isApproval
                    ? 'Ketuk Setujui atau Tolak langsung di kartu. Bila ditolak, alasan akan tampil jelas dengan highlight merah.'
                    : 'Bila uang/barang sudah diterima, segera ketuk Upload Nota untuk melampirkan nota & bukti pembayaran.')
              : 'Belum ada pengajuan pada filter ini. Nanti seluruh daftar dan tombol aksi akan tampil rapi di sini.',
          borderRadius: 16,
        ),
      ],
    );
  }

  Future<void> _openCreateSheet() async {
    CatalogOptionsData options;
    try {
      options = await _repo.fetchCatalogOptions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat opsi proyek/material: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (!mounted) return;
    final hasValidProject = options.projects.any(
      (p) =>
          (p['id'] as num?)?.toInt() != null ||
          int.tryParse('${p['id'] ?? ''}') != null,
    );
    if (!hasValidProject) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada proyek aktif atau dalam perencanaan.'),
        ),
      );
      return;
    }

    final outcome = await showModalBottomSheet<EnqueueOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => MaterialRequestCreateSheet(
        repo: _repo,
        options: options,
        decoBuilder: _deco,
        onSubmittedReload: _load,
      ),
    );
    if (outcome != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor: outcome.status == EnqueueStatus.syncedImmediately
              ? AppColors.success
              : AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      // Saat online, syncTickNotifier sudah memicu _load(); reload manual hanya saat testing offline/non-init.
      if (!AppServices.isInitialized ||
          outcome.status != EnqueueStatus.syncedImmediately) {
        unawaited(_load());
      }
    }
  }

  bool _canUploadNota(MaterialRequestEntity r) {
    if (_isEquipmentBorrow(r)) return false;
    if (r.status != 'approved' && r.status != 'delivered') return false;
    return AccessControl.isOwner ||
        AccessControl.canPermission(AppPermissions.materialsCreate) ||
        AccessControl.canPermission(AppPermissions.financeView) ||
        AccessControl.canPermission(AppPermissions.materialRequestsCreate);
  }

  Future<void> _uploadNota(MaterialRequestEntity req) async {
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) =>
          _UploadNotaSheet(req: req, repo: _repo, decoBuilder: _deco),
    );
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      unawaited(_load());
    }
  }

  Future<void> _showNotaPreview(String url, String title) async {
    if (!AppServices.isInitialized) return;
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0xCC0F172A),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.62,
              ),
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: AuthenticatedImage(
                  url: url,
                  mediaService: AppServices.instance.media,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  bool _isEquipmentBorrow(MaterialRequestEntity r) =>
      r.equipmentId != null || r.paymentMethod == 'equipment';

  bool _isRentalRequest(MaterialRequestEntity r) =>
      !_isEquipmentBorrow(r) &&
      ((r.notes ?? '').toLowerCase().contains('[sewa') ||
          r.materialName.toLowerCase().endsWith('(sewa)'));

  String _resolvedDestinationLabel(MaterialRequestEntity r) {
    if (_isEquipmentBorrow(r)) {
      return switch (r.status) {
        'delivered' => 'Dipinjam ke Proyek',
        'approved' => 'Siap Ditugaskan',
        'rejected' => 'Pinjam Ditolak',
        _ => 'Pinjam ke Proyek',
      };
    }
    if (r.destinationLabel.isNotEmpty) return r.destinationLabel;
    return switch (r.destinationType) {
      'warehouse' => 'Masuk Stok Gudang',
      'equipment' => 'Inventaris Alat',
      _ => 'Langsung di Proyek',
    };
  }

  Future<void> _ownerProcessStatus(
    MaterialRequestEntity req,
    String targetStatus,
  ) async {
    if (_processingIds.contains(req.id)) return;
    final isEquipmentBorrow = _isEquipmentBorrow(req);

    String? rejectReason;
    if (targetStatus == 'rejected') {
      rejectReason = await showDialog<String>(
        context: context,
        builder: (_) => const _RejectReasonDialog(),
      );
      if (rejectReason == null || rejectReason.isEmpty || !mounted) return;
    } else if (targetStatus == 'approved' || targetStatus == 'delivered') {
      final isApprove = targetStatus == 'approved';
      final dialogTitle = isEquipmentBorrow
          ? (isApprove
                ? 'Setujui Peminjaman Alat?'
                : 'Tugaskan Alat ke Proyek?')
          : (isApprove ? 'Setujui Pengajuan?' : 'Tandai Dikirim / Realisasi?');
      final dialogContent = isEquipmentBorrow
          ? '${req.materialName} (${req.quantity.toInt()} ${req.unit}) untuk ${req.projectName}.\n\nPeminjaman alat internal tidak memerlukan pembayaran pembelian. Status alat akan berubah menjadi Dipinjam untuk proyek ini.'
          : '${req.materialName} (${req.quantity.toInt()} ${req.unit}) untuk ${req.projectName} · Estimasi ${AppFormatters.rupiah(req.estimatedCost)}.';
      final confirmLabel = isEquipmentBorrow
          ? (isApprove ? 'Ya, Setujui' : 'Ya, Tugaskan Alat')
          : (isApprove ? 'Ya, Setujui' : 'Ya, Realisasi');

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            dialogTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          content: Text(
            dialogContent,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.muted,
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: isApprove
                    ? const Color(0xFF1D4ED8)
                    : AppColors.success,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _processingIds.add(req.id));
    try {
      final msg = await _repo.updateStatus(
        id: req.id,
        status: targetStatus,
        rejectionReason: rejectReason,
        paymentMethod: isEquipmentBorrow && targetStatus == 'delivered'
            ? 'equipment'
            : null,
        allowWithoutDp: isEquipmentBorrow,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    } on ApiException catch (e) {
      if (!mounted) return;
      final lower = e.message.toLowerCase();
      final needsOwnerDecision =
          !isEquipmentBorrow &&
          e.statusCode == 422 &&
          (targetStatus == 'approved' || targetStatus == 'delivered') &&
          (lower.contains('dp') ||
              lower.contains('pemasukan') ||
              lower.contains('uang') ||
              lower.contains('harga') ||
              lower.contains('price'));
      if (needsOwnerDecision) {
        final choice =
            await showDialog<
              ({
                double? pricePerUnit,
                String paymentMethod,
                String paymentReference,
                bool allowWithoutDp,
              })
            >(
              context: context,
              builder: (_) => _OwnerRealizeOptionsDialog(
                req: req,
                serverWarning: e.message,
                decoBuilder: _deco,
              ),
            );
        if (choice == null || !mounted) return;
        try {
          final retryMsg = await _repo.updateStatus(
            id: req.id,
            status: targetStatus,
            pricePerUnit: choice.pricePerUnit,
            paymentMethod: choice.paymentMethod,
            paymentReference: choice.paymentReference,
            allowWithoutDp: choice.allowWithoutDp,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(retryMsg),
              backgroundColor: AppColors.success,
            ),
          );
          unawaited(_load());
        } catch (retryErr) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(retryErr.toString()),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(req.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.materialRequestsCreate,
    );
    final canApprove =
        AccessControl.isOwner ||
        AccessControl.canPermission(AppPermissions.materialRequestsApprove);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: widget.approvalsMode
                  ? 'Validasi Material'
                  : 'Pengajuan Material',
              backButtonKey: const Key('material_requests_back_button'),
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
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Icon(
                        Icons.help_outline_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (canCreate && !widget.approvalsMode) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: _tourAddKey,
                      child: SpringPressButton(
                        key: const Key('material_requests_create_button'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: _openCreateSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Ajukan',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: BlocBuilder<MaterialRequestsBloc, MaterialRequestsState>(
                bloc: _bloc,
                builder: (context, state) => Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        color: const Color(0xFF1D4ED8),
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: ClampingScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            12,
                            20,
                            MediaQuery.paddingOf(context).bottom + 28,
                          ),
                          children: [
                            _buildMonitorStrip(state.requests),
                            const SizedBox(height: 10),
                            // Pengingat unggah nota & bukti pembayaran
                            if (!widget.approvalsMode &&
                                state.requests.any(
                                  (r) =>
                                      (r.status == 'approved' ||
                                          r.status == 'delivered') &&
                                      !r.hasPurchaseNota &&
                                      r.paymentMethod != 'warehouse',
                                ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: SpringPressButton(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    setState(
                                      () => _selectedStatus = 'needs_nota',
                                    );
                                    _load();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.warningSoft,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFFFCD34D),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.notifications_active_outlined,
                                          size: 18,
                                          color: Color(0xFFB45309),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'Pengingat: Ada ${state.requests.where((r) => (r.status == 'approved' || r.status == 'delivered') && !r.hasPurchaseNota && r.paymentMethod != 'warehouse').length} pengajuan yang sudah disetujui/dibayar. Mohon segera unggah nota & bukti pembayaran.',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              height: 1.35,
                                              color: Color(0xFF92400E),
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: Color(0xFFB45309),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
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
                                          Text(
                                            widget.approvalsMode
                                                ? 'Periksa pengajuan material yang masuk. Ketuk Setujui untuk meneruskan ke pembelian atau Tolak disertai alasan.'
                                                : 'Gunakan + Ajukan untuk meminta material/alat proyek. Setelah disetujui & dana diterima, segera unggah nota di filter Butuh Nota.',
                                            style: const TextStyle(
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
                            TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _load(),
                              decoration:
                                  _deco(
                                    'Cari nama material atau proyek...',
                                  ).copyWith(
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 18,
                                      color: AppColors.muted,
                                    ),
                                    suffixIcon: _searchCtrl.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.close,
                                              size: 16,
                                            ),
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              setState(() {});
                                              _load();
                                            },
                                          )
                                        : null,
                                  ),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              key: _tourFilterKey,
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _filters.map((f) {
                                  final selected = _selectedStatus == f.$1;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: SpringPressButton(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: () {
                                        if (_selectedStatus == f.$1) return;
                                        final oldIdx = _filters.indexWhere(
                                          (e) => e.$1 == _selectedStatus,
                                        );
                                        final newIdx = _filters.indexWhere(
                                          (e) => e.$1 == f.$1,
                                        );
                                        setState(() {
                                          _tabDirection = newIdx >= oldIdx
                                              ? 1
                                              : -1;
                                          _selectedStatus = f.$1;
                                        });
                                        _load();
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        curve: AppMotion.easeOut,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 7.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? AppColors.primary
                                              : const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          border: Border.all(
                                            color: selected
                                                ? AppColors.primary
                                                : const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Text(
                                          f.$2,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: selected
                                                ? Colors.white
                                                : AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            if (state.fromCache)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Menampilkan daftar tersimpan (offline)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.warning,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            _buildOutboxBanner(),
                            Container(
                              key: _tourListKey,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                layoutBuilder: (currentChild, previousChildren) =>
                                    Stack(
                                      alignment: Alignment.topCenter,
                                      children: [
                                        ...previousChildren,
                                        ?currentChild,
                                      ],
                                    ),
                                transitionBuilder: (child, animation) {
                                  final isIncoming =
                                      child.key ==
                                      ValueKey('mr_tab_$_selectedStatus');
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: Offset(
                                          isIncoming
                                              ? 0.14 * _tabDirection
                                              : -0.14 * _tabDirection,
                                          0,
                                        ),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  );
                                },
                                child: KeyedSubtree(
                                  key: ValueKey('mr_tab_$_selectedStatus'),
                                  child: _buildListState(state, canApprove),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonitorStrip(List<MaterialRequestEntity> requests) {
    int count(String st) => requests.where((r) => r.status == st).length;
    final pending = count('pending');
    final needsNota = requests
        .where(
          (r) =>
              (r.status == 'approved' || r.status == 'delivered') &&
              !r.hasPurchaseNota &&
              r.paymentMethod != 'warehouse',
        )
        .length;
    final delivered = count('delivered');

    return StaggeredEntrance(
      index: 0,
      child: Container(
        key: _tourSummaryKey,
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
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Pengajuan',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFDCE7FF),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${requests.length} Item',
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
                          'Menunggu',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFFDCE7FF),
                          ),
                        ),
                        Text(
                          '$pending',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFDE68A),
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
                          'Butuh Nota / Diterima',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFFDCE7FF),
                          ),
                        ),
                        Text(
                          '$needsNota / $delivered',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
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
    );
  }

  Widget _buildListState(MaterialRequestsState state, bool isOwner) {
    if (state.loading && state.requests.isEmpty) {
      return const AppShimmerSkeleton(itemCount: 4);
    }
    if (state.error != null && state.requests.isEmpty) {
      return AppErrorCard(message: state.error!, onRetry: _load);
    }
    if (state.requests.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 38),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                size: 25,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada pengajuan material',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedStatus == 'all' && _searchCtrl.text.trim().isEmpty
                  ? 'Pengajuan material dan alat proyek akan tampil di sini.'
                  : 'Tidak ada data yang cocok dengan filter atau pencarian saat ini.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            if (_selectedStatus != 'all' ||
                _searchCtrl.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              SpringPressButton(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  _searchCtrl.clear();
                  setState(() => _selectedStatus = 'all');
                  _load();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.primary),
                  ),
                  child: const Text(
                    'Reset Filter',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      children: state.requests.asMap().entries.map((entry) {
        return StaggeredEntrance(
          index: entry.key < 6 ? entry.key : 5,
          child: _buildCard(entry.value, isOwner),
        );
      }).toList(),
    );
  }

  void _openDetailSheet(MaterialRequestEntity r, bool isOwner) {
    final isBusy = _processingIds.contains(r.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              Text(
                r.materialName,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              _detailRow('Proyek', r.projectName),
              _detailRow('Kuantitas', '${r.quantity.toInt()} ${r.unit}'),
              _detailRow(
                'Estimasi Biaya',
                AppFormatters.rupiah(r.estimatedCost),
              ),
              _detailRow('Pemohon', r.requestedBy),
              _detailRow(
                'Status',
                r.statusLabel.isNotEmpty ? r.statusLabel : r.status,
              ),
              if ((r.rejectionReason ?? '').isNotEmpty)
                _detailRow('Alasan Tolak', r.rejectionReason!),
              if ((r.status == 'approved' || r.status == 'delivered') &&
                  !r.hasPurchaseNota) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _uploadNota(r);
                    },
                    icon: const Icon(Icons.upload_file_outlined, size: 17),
                    label: const Text(
                      'Unggah Foto Nota',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4ED8),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
              if (r.hasPaymentProof &&
                  (r.paymentProofUrl ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showNotaPreview(
                        r.paymentProofUrl!,
                        'Bukti Transfer — ${r.materialName}',
                      );
                    },
                    icon: const Icon(Icons.account_balance_outlined, size: 17),
                    label: const Text(
                      'Lihat Bukti Transfer',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
              if (_canUploadNota(r)) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _uploadNota(r);
                    },
                    icon: const Icon(Icons.upload_file_outlined, size: 17),
                    label: Text(
                      r.hasPurchaseNota ? 'Ganti Nota' : 'Upload Nota',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF047857),
                      side: const BorderSide(color: Color(0xFFA7F3D0)),
                      backgroundColor: const Color(0xFFECFDF5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.approvalsMode && isOwner && r.status == 'pending') ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isBusy
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _ownerProcessStatus(r, 'rejected');
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Tolak',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isBusy
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _ownerProcessStatus(r, 'approved');
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Setujui',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (widget.approvalsMode &&
                  isOwner &&
                  r.status == 'approved') ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isBusy
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            _ownerProcessStatus(r, 'delivered');
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isEquipmentBorrow(r)
                          ? 'Tugaskan Alat'
                          : 'Realisasi & Catat Kas',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
        const Text(
          ': ',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildOutboxBanner() {
    if (!AppServices.isInitialized) return const SizedBox.shrink();
    return StreamBuilder<List<OutboxItem>>(
      stream: AppServices.instance.outbox.watchItems(),
      builder: (context, snap) {
        final items = (snap.data ?? const <OutboxItem>[])
            .where((i) => i.kind == 'material_request.create')
            .toList();
        if (items.isEmpty) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${items.length} Pengajuan Material tersimpan offline menunggu dikirim',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => OutboxQueueSheet.show(context),
                child: const Text('Lihat', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniTagBadge({
    required IconData icon,
    required String label,
    required Color textColor,
    required Color bgColor,
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(7),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(MaterialRequestEntity r, bool isOwner) {
    final isBusy = _processingIds.contains(r.id);
    final isEquipmentBorrow = _isEquipmentBorrow(r);
    final isRental = _isRentalRequest(r);
    final Color color = switch (r.status) {
      'delivered' => AppColors.success,
      'approved' => AppColors.primary,
      'rejected' => AppColors.danger,
      _ => AppColors.warning,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _openDetailSheet(r, isOwner),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.materialName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        fit: FlexFit.loose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            r.statusLabel.isNotEmpty
                                ? r.statusLabel
                                : r.status.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (isEquipmentBorrow)
                        _miniTagBadge(
                          icon: Icons.precision_manufacturing_rounded,
                          label: 'Pinjam Alat',
                          textColor: const Color(0xFF6D28D9),
                          bgColor: const Color(0xFFF5F3FF),
                          borderColor: const Color(0xFFDDD6FE),
                        )
                      else if (isRental)
                        _miniTagBadge(
                          icon: Icons.schedule_rounded,
                          label: 'Sewa',
                          textColor: const Color(0xFFB45309),
                          bgColor: const Color(0xFFFFFBEB),
                          borderColor: const Color(0xFFFDE68A),
                        )
                      else
                        _miniTagBadge(
                          icon: Icons.inventory_2_outlined,
                          label: 'Barang / Material',
                          textColor: const Color(0xFF1D4ED8),
                          bgColor: const Color(0xFFEFF6FF),
                          borderColor: const Color(0xFFBFDBFE),
                        ),
                      _miniTagBadge(
                        icon: isEquipmentBorrow
                            ? Icons.swap_horiz_rounded
                            : Icons.local_shipping_outlined,
                        label: _resolvedDestinationLabel(r),
                        textColor: isEquipmentBorrow
                            ? const Color(0xFF0F766E)
                            : AppColors.muted,
                        bgColor: isEquipmentBorrow
                            ? const Color(0xFFF0FDFA)
                            : const Color(0xFFF8FAFC),
                        borderColor: isEquipmentBorrow
                            ? const Color(0xFF99F6E4)
                            : const Color(0xFFE2E8F0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${r.projectName} · ${r.quantity.toInt()} ${r.unit}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pemohon: ${r.requestedBy}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.subtle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        fit: FlexFit.loose,
                        child: Text(
                          isEquipmentBorrow
                              ? (r.pricePerUnit > 0
                                    ? '${AppFormatters.rupiah(r.pricePerUnit)}/hr'
                                    : 'Pinjam Internal')
                              : AppFormatters.rupiah(r.estimatedCost),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isEquipmentBorrow
                                ? const Color(0xFF6D28D9)
                                : const Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (r.hasPurchaseNota &&
                      (r.purchaseNotaUrl ?? '').isNotEmpty &&
                      AppServices.isInitialized) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _showNotaPreview(
                        r.purchaseNotaUrl!,
                        'Nota — ${r.materialName}',
                      ),
                      child: Stack(
                        children: [
                          AuthenticatedImage(
                            url: r.purchaseNotaUrl!,
                            mediaService: AppServices.instance.media,
                            height: 76,
                            width: 116,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.zoom_in_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if ((r.rejectionReason ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Alasan ditolak: ${r.rejectionReason}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                  if (_canUploadNota(r) ||
                      (widget.approvalsMode &&
                          isOwner &&
                          (r.status == 'pending' ||
                              r.status == 'approved'))) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_canUploadNota(r))
                          OutlinedButton.icon(
                            onPressed: () => _uploadNota(r),
                            icon: const Icon(
                              Icons.upload_file_outlined,
                              size: 15,
                            ),
                            label: Text(
                              r.hasPurchaseNota ? 'Ganti Nota' : 'Upload Nota',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1D4ED8),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        if (widget.approvalsMode &&
                            isOwner &&
                            r.status == 'pending') ...[
                          OutlinedButton(
                            onPressed: isBusy
                                ? null
                                : () => _ownerProcessStatus(r, 'rejected'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: const Text(
                              'Tolak',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: isBusy
                                ? null
                                : () => _ownerProcessStatus(r, 'approved'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1D4ED8),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: const Text(
                              'Setujui',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        if (widget.approvalsMode &&
                            isOwner &&
                            r.status == 'approved')
                          ElevatedButton(
                            onPressed: isBusy
                                ? null
                                : () => _ownerProcessStatus(r, 'delivered'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: Text(
                              isEquipmentBorrow
                                  ? 'Tugaskan Alat'
                                  : 'Realisasi & Catat Kas',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }

  InputDecoration _deco(String label, {Widget? labelWidget}) {
    if (labelWidget == null) return appCleanInputDecoration(label);
    OutlineInputBorder border(Color color, [double width = 1.1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      label: labelWidget,
      labelStyle: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: AppColors.muted,
      ),
      floatingLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(const Color(0xFFE2E8F0)),
      enabledBorder: border(const Color(0xFFDDE3EC)),
      focusedBorder: border(AppColors.primary, 1.6),
      errorBorder: border(AppColors.danger, 1.2),
      focusedErrorBorder: border(AppColors.danger, 1.6),
      errorStyle: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.danger,
      ),
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  static const List<String> _quickReasons = [
    'Anggaran melebihi batas',
    'Stok gudang masih mencukupi',
    'Spesifikasi belum jelas',
  ];

  final _ctrl = TextEditingController();
  bool _emptyError = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Alasan Penolakan',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _quickReasons.length; i++)
                ActionChip(
                  label: Text(
                    _quickReasons[i],
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  onPressed: () {
                    _ctrl.text = _quickReasons[i];
                    _ctrl.selection = TextSelection.collapsed(
                      offset: _ctrl.text.length,
                    );
                    if (_emptyError) setState(() => _emptyError = false);
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            maxLines: 2,
            onChanged: (_) {
              if (_emptyError && _ctrl.text.trim().isNotEmpty) {
                setState(() => _emptyError = false);
              }
            },
            decoration: InputDecoration(
              hintText: 'Tulis alasan penolakan...',
              errorText: _emptyError ? 'Alasan wajib diisi' : null,
              filled: true,
              fillColor: Colors.white,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF1D4ED8),
                  width: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.muted,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final val = _ctrl.text.trim();
            if (val.isEmpty) {
              setState(() => _emptyError = true);
              return;
            }
            Navigator.pop(context, val);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text(
            'Tolak',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _OwnerRealizeOptionsDialog extends StatefulWidget {
  final MaterialRequestEntity req;
  final String serverWarning;
  final InputDecoration Function(String) decoBuilder;

  const _OwnerRealizeOptionsDialog({
    required this.req,
    required this.serverWarning,
    required this.decoBuilder,
  });

  @override
  State<_OwnerRealizeOptionsDialog> createState() =>
      _OwnerRealizeOptionsDialogState();
}

class _OwnerRealizeOptionsDialogState
    extends State<_OwnerRealizeOptionsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceCtrl;
  final _refCtrl = TextEditingController();
  String _paymentMethod = 'transfer';
  bool _allowWithoutDp = true;

  @override
  void initState() {
    super.initState();
    _priceCtrl = TextEditingController(
      text: widget.req.pricePerUnit > 0
          ? widget.req.pricePerUnit.toInt().toString()
          : '',
    );
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              size: 20,
              color: Color(0xFF1D4ED8),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Konfirmasi Realisasi Pengadaan',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  widget.serverWarning,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  RupiahInputFormatter(),
                ],
                decoration: widget.decoBuilder(
                  'Harga Realisasi / Satuan (Rp) *',
                ),
                validator: (v) {
                  final val = parseFlexibleAmount(v ?? '');
                  if (val <= 0 && widget.req.pricePerUnit <= 0) {
                    return 'Masukkan harga satuan > 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Metode Pembayaran',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    _methodTab('transfer', 'Transfer Bank'),
                    const SizedBox(width: 4),
                    _methodTab('cash', 'Tunai / Kas'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _refCtrl,
                decoration: widget.decoBuilder(
                  'Nomor Bukti / Referensi (opsional)',
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  activeColor: const Color(0xFF1D4ED8),
                  title: const Text(
                    'Izinkan realisasi tanpa DP proyek',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Tetap proses pengadaan meski pemasukan/DP proyek belum masuk',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  value: _allowWithoutDp,
                  onChanged: (v) => setState(() => _allowWithoutDp = v ?? true),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: _allowWithoutDp
                    ? Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: Color(0xFF1D4ED8),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Informasi Penting: Biaya pembelian material tetap akan disetujui dan langsung dicatat ke kas proyek meskipun proyek belum memiliki DP (saldo kas proyek dapat tercatat minus sementara).',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.4,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.muted,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Periksa kembali data yang wajib diisi.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            Navigator.pop(context, (
              pricePerUnit: parseFlexibleAmount(_priceCtrl.text),
              paymentMethod: _paymentMethod,
              paymentReference: _refCtrl.text.trim(),
              allowWithoutDp: _allowWithoutDp,
            ));
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1D4ED8),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text(
            'Konfirmasi & Realisasikan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _methodTab(String value, String label) {
    final selected = _paymentMethod == value;
    return Expanded(
      child: Material(
        color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => setState(() => _paymentMethod = value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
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
}

class _UploadNotaSheet extends StatefulWidget {
  final MaterialRequestEntity req;
  final MaterialRequestsRepository repo;
  final InputDecoration Function(String, {Widget? labelWidget}) decoBuilder;

  const _UploadNotaSheet({
    required this.req,
    required this.repo,
    required this.decoBuilder,
  });

  @override
  State<_UploadNotaSheet> createState() => _UploadNotaSheetState();
}

class _UploadNotaSheetState extends State<_UploadNotaSheet> {
  final _refCtrl = TextEditingController();
  XFile? _pickedFile;
  bool _uploading = false;
  int _progressPercent = 0;
  String? _errorText;
  Timer? _smoothTimer;

  @override
  void initState() {
    super.initState();
    _refCtrl.text = widget.req.paymentReference ?? '';
  }

  @override
  void dispose() {
    _smoothTimer?.cancel();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile(bool fromCamera) async {
    if (_uploading) return;
    setState(() => _errorText = null);
    try {
      XFile? picked;
      if (fromCamera) {
        picked = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1600,
        );
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
          withData: kIsWeb,
        );
        final file = result?.files.firstOrNull;
        if (file != null && (file.path != null || file.bytes != null)) {
          picked = XFile(file.path ?? '', name: file.name, bytes: file.bytes);
        }
      }
      if (picked == null || !mounted) return;
      final accepted = await filterPickedImagesWithinLimit(context, [
        picked,
      ], remainingSlots: 1);
      if (accepted.isEmpty || !mounted) return;
      setState(() => _pickedFile = accepted.first);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    }
  }

  Future<void> _submit() async {
    if (_uploading) return;
    if (_pickedFile == null) {
      setState(() => _errorText = 'Pilih foto atau PDF nota terlebih dahulu.');
      return;
    }

    setState(() {
      _uploading = true;
      _progressPercent = 1;
      _errorText = null;
    });

    _smoothTimer?.cancel();
    _smoothTimer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted || !_uploading) {
        t.cancel();
        return;
      }
      if (_progressPercent < 90) {
        setState(() => _progressPercent += 3);
      }
    });

    try {
      final img = _pickedFile!;
      final proofFile = ApiFile(
        field: 'proof',
        path: img.path,
        filename: img.name,
        bytes: kIsWeb ? await img.readAsBytes() : null,
      );
      final msg = await widget.repo.uploadProof(
        id: widget.req.id,
        proofFile: proofFile,
        paymentReference: _refCtrl.text.trim(),
        onProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          final pct = ((sent / total) * 95).round().clamp(1, 95);
          if (pct > _progressPercent) {
            setState(() => _progressPercent = pct);
          }
        },
      );
      _smoothTimer?.cancel();
      if (!mounted) return;
      setState(() => _progressPercent = 100);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.pop(context, msg);
    } catch (e) {
      _smoothTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _progressPercent = 0;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fileName = _pickedFile?.name ?? '';
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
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
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                widget.req.hasPurchaseNota
                    ? 'Ganti Nota Pembelian'
                    : 'Unggah Nota Pembelian',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${widget.req.materialName} (${widget.req.quantity.toInt()} ${widget.req.unit}) · Maks 1 file aktif (JPG/PNG/WEBP/PDF)',
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading ? null : () => _pickFile(true),
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text(
                        'Kamera',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading ? null : () => _pickFile(false),
                      icon: const Icon(Icons.attach_file_rounded, size: 17),
                      label: const Text(
                        'Galeri / File',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (fileName.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.insert_drive_file_outlined,
                        size: 16,
                        color: Color(0xFF15803D),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextFormField(
                controller: _refCtrl,
                enabled: !_uploading,
                decoration: widget
                    .decoBuilder('No. Nota / Nama Toko (opsional)')
                    .copyWith(hintText: 'Contoh: TB Maju Jaya - Nota #102'),
              ),
              if (_uploading) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(11),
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
                          Text(
                            _progressPercent >= 100
                                ? 'Nota berhasil diunggah!'
                                : 'Mengunggah nota ke server...',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                          Text(
                            '$_progressPercent%',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: 0,
                            end: _progressPercent / 100.0,
                          ),
                          duration: const Duration(milliseconds: 180),
                          builder: (context, value, _) =>
                              LinearProgressIndicator(
                                value: value,
                                minHeight: 7,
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
              if ((_errorText ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _uploading ? null : _submit,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                  label: Text(
                    _uploading
                        ? 'Mengunggah ($_progressPercent%)...'
                        : 'Kirim & Upload Nota',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF047857),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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

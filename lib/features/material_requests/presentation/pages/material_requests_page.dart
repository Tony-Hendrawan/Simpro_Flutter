import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../data/models/material_request_model.dart';
import '../../data/repositories/material_requests_repository.dart';

class MaterialRequestsPage extends StatefulWidget {
  const MaterialRequestsPage({
    super.key,
    this.approvalsMode = false,
  });

  static const String routeName = '/material-requests';
  static const String approvalsRouteName = '/material-approvals';

  final bool approvalsMode;

  @override
  State<MaterialRequestsPage> createState() => _MaterialRequestsPageState();
}

class _MaterialRequestsPageState extends State<MaterialRequestsPage> {
  final _repo = MaterialRequestsRepository();
  final _searchCtrl = TextEditingController();

  List<MaterialRequestModel> _requests = const [];
  final Set<int> _processingIds = <int>{};
  String _selectedStatus = 'all';
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  static const _filters = [
    ('all', 'Semua'),
    ('pending', 'Menunggu'),
    ('approved', 'Disetujui'),
    ('delivered', 'Diterima'),
    ('needs_nota', 'Butuh Nota'),
    ('rejected', 'Ditolak'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.approvalsMode) {
      _selectedStatus = 'pending';
    }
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
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _repo.fetchRequests(
        status: _selectedStatus,
        search: _searchCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _requests = res.requests;
        _fromCache = res.fromCache;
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
      (p) => (p['id'] as num?)?.toInt() != null || int.tryParse('${p['id'] ?? ''}') != null,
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MaterialRequestCreateSheet(
        repo: _repo,
        options: options,
        decoBuilder: _deco,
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

  Future<void> _uploadNota(MaterialRequestModel req) async {
    try {
      final img = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (img == null || !mounted) return;
      final proofFile = ApiFile(
        field: 'proof',
        path: img.path,
        filename: img.name,
        bytes: kIsWeb ? await img.readAsBytes() : null,
      );
      final msg = await _repo.uploadProof(
        id: req.id,
        proofFile: proofFile,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _ownerProcessStatus(
    MaterialRequestModel req,
    String targetStatus,
  ) async {
    if (_processingIds.contains(req.id)) return;

    String? rejectReason;
    if (targetStatus == 'rejected') {
      rejectReason = await showDialog<String>(
        context: context,
        builder: (_) => const _RejectReasonDialog(),
      );
      if (rejectReason == null || !mounted) return;
    }

    setState(() => _processingIds.add(req.id));
    try {
      final msg = await _repo.updateStatus(
        id: req.id,
        status: targetStatus,
        rejectionReason: rejectReason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    } on ApiException catch (e) {
      if (!mounted) return;
      final lower = e.message.toLowerCase();
      final needsOwnerDecision = e.statusCode == 422 &&
          (targetStatus == 'approved' || targetStatus == 'delivered') &&
          (lower.contains('dp') ||
              lower.contains('pemasukan') ||
              lower.contains('uang') ||
              lower.contains('harga') ||
              lower.contains('price'));
      if (needsOwnerDecision) {
        final choice = await showDialog<
            ({
              double? pricePerUnit,
              String paymentMethod,
              String paymentReference,
              bool allowWithoutDp,
            })>(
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
            SnackBar(content: Text(retryMsg), backgroundColor: AppColors.success),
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
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(req.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate =
        AccessControl.canPermission(AppPermissions.materialRequestsCreate);
    final isOwner = AccessControl.isOwner;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.approvalsMode ? 'Validasi Material' : 'Pengajuan Material',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (canCreate && !widget.approvalsMode)
            IconButton(
              icon: const Icon(Icons.add_shopping_cart_outlined,
                  color: AppColors.primary),
              tooltip: 'Buat Pengajuan',
              onPressed: _openCreateSheet,
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: Column(
        children: [
          const OfflineSyncBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _load(),
                    decoration: _deco('Cari nama material atau proyek...').copyWith(
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 16),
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
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _filters.map((f) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              f.$2,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: _selectedStatus == f.$1,
                            onSelected: (_) {
                              setState(() => _selectedStatus = f.$1);
                              _load();
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (_fromCache)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Menampilkan daftar tersimpan (offline)',
                        style: TextStyle(fontSize: 11, color: AppColors.warning),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _buildOutboxBanner(),
                  if (_loading && _requests.isEmpty)
                    const AppLoadingSkeleton(itemCount: 4)
                  else if (_error != null && _requests.isEmpty)
                    AppErrorCard(message: _error!, onRetry: _load)
                  else if (_requests.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Belum ada pengajuan material.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ),
                    )
                  else
                    ..._requests.map((r) => _buildCard(r, isOwner)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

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
              const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${items.length} pengajuan tersimpan offline menunggu dikirim',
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

  Widget _buildCard(MaterialRequestModel r, bool isOwner) {
    final isBusy = _processingIds.contains(r.id);
    final Color color = switch (r.status) {
      'delivered' => AppColors.success,
      'approved' => AppColors.primary,
      'rejected' => AppColors.danger,
      _ => AppColors.warning,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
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
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                fit: FlexFit.loose,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    r.statusLabel.isNotEmpty
                        ? r.statusLabel
                        : r.status.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${r.projectName} · ${r.quantity.toInt()} ${r.unit}',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pemohon: ${r.requestedBy}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppColors.subtle),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                fit: FlexFit.loose,
                child: Text(
                  AppFormatters.rupiah(r.estimatedCost),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (r.hasPurchaseNota &&
              (r.purchaseNotaUrl ?? '').isNotEmpty &&
              AppServices.isInitialized) ...[
            const SizedBox(height: 8),
            AuthenticatedImage(
              url: r.purchaseNotaUrl!,
              mediaService: AppServices.instance.media,
              height: 76,
              width: 110,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
          if ((r.rejectionReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Alasan ditolak: ${r.rejectionReason}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if ((r.status == 'approved' || r.status == 'delivered') &&
                  !r.hasPurchaseNota)
                OutlinedButton.icon(
                  onPressed: () => _uploadNota(r),
                  icon: const Icon(Icons.upload_file_outlined, size: 15),
                  label: const Text('Foto Nota', style: TextStyle(fontSize: 11.5)),
                ),
              if (isOwner && r.status == 'pending') ...[
                TextButton(
                  onPressed: isBusy ? null : () => _ownerProcessStatus(r, 'rejected'),
                  child: const Text(
                    'Tolak',
                    style: TextStyle(fontSize: 12, color: AppColors.danger),
                  ),
                ),
                ElevatedButton(
                  onPressed: isBusy ? null : () => _ownerProcessStatus(r, 'approved'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: const Text('ACC', style: TextStyle(fontSize: 12)),
                ),
              ],
              if (isOwner && r.status == 'approved')
                ElevatedButton(
                  onPressed: isBusy ? null : () => _ownerProcessStatus(r, 'delivered'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: const Text(
                    'Realisasi & Catat Kas',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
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

int? _safeInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}');
}

class _MaterialRequestCreateSheet extends StatefulWidget {
  final MaterialRequestsRepository repo;
  final CatalogOptionsData options;
  final InputDecoration Function(String) decoBuilder;

  const _MaterialRequestCreateSheet({
    required this.repo,
    required this.options,
    required this.decoBuilder,
  });

  @override
  State<_MaterialRequestCreateSheet> createState() =>
      _MaterialRequestCreateSheetState();
}

class _MaterialRequestCreateSheetState extends State<_MaterialRequestCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  late final TextEditingController _unitCtrl;
  final _qtyCtrl = TextEditingController(text: '1');
  late final TextEditingController _priceCtrl;
  final _notesCtrl = TextEditingController();

  late int _projectId;
  String _source = 'warehouse';
  int? _materialId;
  int? _equipmentId;
  String _destinationType = 'project';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _projectId = _safeInt(widget.options.projects.first['id']) ?? 0;
    _materialId = widget.options.warehouseMaterials.isNotEmpty
        ? _safeInt(widget.options.warehouseMaterials.first['id'])
        : null;
    _equipmentId = widget.options.availableEquipments.isNotEmpty
        ? _safeInt(widget.options.availableEquipments.first['id'])
        : null;
    _unitCtrl = TextEditingController(
      text: widget.options.knownUnits.isNotEmpty
          ? widget.options.knownUnits.first
          : 'Sak',
    );
    _priceCtrl = TextEditingController(
      text: widget.options.warehouseMaterials.isNotEmpty
          ? '${(widget.options.warehouseMaterials.first['effective_price'] as num?)?.toInt() ?? 0}'
          : '0',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _unitCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _syncPriceForSelection() {
    if (_source == 'warehouse') {
      final found = widget.options.warehouseMaterials
          .where((m) => _safeInt(m['id']) == _materialId)
          .firstOrNull;
      _priceCtrl.text =
          '${(found?['effective_price'] as num?)?.toInt() ?? 0}';
    } else if (_source == 'equipment') {
      final found = widget.options.availableEquipments
          .where((eq) => _safeInt(eq['id']) == _equipmentId)
          .firstOrNull;
      _priceCtrl.text = '${(found?['daily_cost'] as num?)?.toInt() ?? 0}';
    } else {
      _priceCtrl.text = '0';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_source == 'warehouse' && _materialId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih item dari katalog gudang terlebih dahulu.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    if (_source == 'equipment' && _equipmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada alat berat yang tersedia untuk disewa.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final proj = widget.options.projects
        .where((p) => _safeInt(p['id']) == _projectId)
        .firstOrNull;
    final labelItem = _source == 'custom'
        ? _nameCtrl.text.trim()
        : (_source == 'warehouse'
            ? '${widget.options.warehouseMaterials.where((m) => _safeInt(m['id']) == _materialId).firstOrNull?['name'] ?? 'Material'}'
            : '${widget.options.availableEquipments.where((eq) => _safeInt(eq['id']) == _equipmentId).firstOrNull?['name'] ?? 'Sewa Alat'}');

    final payload = <String, dynamic>{
      'project_id': _projectId,
      'material_source': _source,
      if (_source == 'warehouse') 'material_id': _materialId,
      if (_source == 'equipment') ...{
        'equipment_id': _equipmentId,
        'procurement_type': 'sewa',
      },
      if (_source == 'custom') ...{
        'material_name': _nameCtrl.text.trim(),
        'unit': _unitCtrl.text.trim(),
      },
      'quantity': num.tryParse(_qtyCtrl.text.trim()) ?? 1,
      'price_per_unit': num.tryParse(_priceCtrl.text.trim()) ?? 0,
      'destination_type': _destinationType,
      if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
    };

    final outcome = await widget.repo.createRequest(
      label: 'Pengajuan $labelItem — ${proj?['name'] ?? ''}',
      payload: payload,
    );
    if (!mounted) return;

    if (outcome.status == EnqueueStatus.rejectedByServer) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    Navigator.pop(context, outcome);
  }

  @override
  Widget build(BuildContext context) {
    final projectIds =
        widget.options.projects.map((p) => _safeInt(p['id'])).whereType<int>().toList();
    final safeProject = safeDropdownValue<int>(
      _projectId,
      projectIds,
      fallback: projectIds.first,
    )!;
    final warehouseIds = widget.options.warehouseMaterials
        .map((m) => _safeInt(m['id']))
        .whereType<int>()
        .toList();
    final safeMaterialId = safeDropdownValue<int?>(_materialId, warehouseIds);
    final equipmentIds = widget.options.availableEquipments
        .map((e) => _safeInt(e['id']))
        .whereType<int>()
        .toList();
    final safeEquipmentId = safeDropdownValue<int?>(_equipmentId, equipmentIds);

    final missingWarehouse = _source == 'warehouse' && warehouseIds.isEmpty;
    final missingEquipment = _source == 'equipment' && equipmentIds.isEmpty;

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
                'Buat Pengajuan Material (Bisa Offline)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: safeProject,
                isExpanded: true,
                decoration: widget.decoBuilder('Proyek Tujuan'),
                items: widget.options.projects
                    .where((p) => _safeInt(p['id']) != null)
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: _safeInt(p['id'])!,
                        child: Text(
                          '${p['project_code']} — ${p['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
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
                isExpanded: true,
                initialValue: _source,
                decoration: widget.decoBuilder('Sumber Item'),
                items: const [
                  DropdownMenuItem(
                    value: 'warehouse',
                    child: Text(
                      'Katalog Gudang',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'custom',
                    child: Text(
                      'Belanja Langsung / Custom',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'equipment',
                    child: Text(
                      'Sewa Alat Berat',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _source = v;
                    if (_source == 'equipment') {
                      _destinationType = 'equipment';
                    } else if (_destinationType == 'equipment') {
                      _destinationType = 'project';
                    }
                    _syncPriceForSelection();
                  });
                },
              ),
              const SizedBox(height: 10),
              if (_source == 'warehouse')
                missingWarehouse
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'Katalog gudang kosong. Pilih "Belanja Langsung / Custom".',
                          style: TextStyle(fontSize: 12, color: AppColors.danger),
                        ),
                      )
                    : DropdownButtonFormField<int?>(
                        initialValue: safeMaterialId,
                        isExpanded: true,
                        decoration: widget.decoBuilder('Pilih Material Gudang'),
                        items: widget.options.warehouseMaterials
                            .where((m) => _safeInt(m['id']) != null)
                            .map(
                              (m) => DropdownMenuItem<int?>(
                                value: _safeInt(m['id']),
                                child: Text(
                                  '${m['name']} (${m['stock']} ${m['unit']})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() {
                            _materialId = v;
                            _syncPriceForSelection();
                          });
                        },
                      )
              else if (_source == 'equipment')
                missingEquipment
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'Belum ada alat berat berstatus tersedia.',
                          style: TextStyle(fontSize: 12, color: AppColors.danger),
                        ),
                      )
                    : DropdownButtonFormField<int?>(
                        initialValue: safeEquipmentId,
                        isExpanded: true,
                        decoration: widget.decoBuilder('Pilih Alat Berat'),
                        items: widget.options.availableEquipments
                            .where((eq) => _safeInt(eq['id']) != null)
                            .map(
                              (eq) => DropdownMenuItem<int?>(
                                value: _safeInt(eq['id']),
                                child: Text(
                                  '${eq['code']} — ${eq['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() {
                            _equipmentId = v;
                            _syncPriceForSelection();
                          });
                        },
                      )
              else ...[
                TextFormField(
                  controller: _nameCtrl,
                  decoration: widget.decoBuilder('Nama Material'),
                  validator: (v) => _source == 'custom' &&
                          (v == null || v.trim().isEmpty)
                      ? 'Wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _unitCtrl,
                  decoration: widget.decoBuilder('Satuan'),
                  validator: (v) => _source == 'custom' &&
                          (v == null || v.trim().isEmpty)
                      ? 'Wajib diisi'
                      : null,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Jumlah'),
                      validator: (v) {
                        final q = num.tryParse((v ?? '').trim()) ?? 0;
                        return q < 1 ? 'Minimal 1' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Estimasi Harga/Satuan'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_source != 'equipment') ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: safeDropdownValue<String>(
                    _destinationType,
                    const ['project', 'warehouse'],
                    fallback: 'project',
                  ),
                  decoration: widget.decoBuilder('Tujuan Pengiriman'),
                  items: const [
                    DropdownMenuItem(
                      value: 'project',
                      child: Text(
                        'Langsung ke Proyek',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'warehouse',
                      child: Text(
                        'Masuk Stok Gudang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _destinationType = v);
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: widget.decoBuilder('Catatan Kebutuhan (opsional)'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                      (_saving || missingWarehouse || missingEquipment)
                          ? null
                          : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text(_saving ? 'Mengirim...' : 'Ajukan Material'),
                ),
              ),
            ],
          ),
        ),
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
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alasan Penolakan'),
      content: TextField(
        controller: _ctrl,
        decoration: const InputDecoration(hintText: 'Tulis alasan...'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Tolak'),
        ),
      ],
    );
  }
}

class _OwnerRealizeOptionsDialog extends StatefulWidget {
  final MaterialRequestModel req;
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

class _OwnerRealizeOptionsDialogState extends State<_OwnerRealizeOptionsDialog> {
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
      title: const Text('Konfirmasi Realisasi Owner'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.serverWarning,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: widget.decoBuilder('Harga Realisasi / Satuan (Rp)'),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if ((val == null || val <= 0) && widget.req.pricePerUnit <= 0) {
                    return 'Masukkan harga satuan > 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _paymentMethod,
                decoration: widget.decoBuilder('Metode Pembayaran'),
                items: const [
                  DropdownMenuItem(value: 'transfer', child: Text('Transfer Bank')),
                  DropdownMenuItem(value: 'cash', child: Text('Tunai / Kas')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _refCtrl,
                decoration: widget.decoBuilder('Referensi / No. Bukti (opsional)'),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Izinkan realisasi tanpa DP proyek',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: _allowWithoutDp,
                onChanged: (v) => setState(() => _allowWithoutDp = v ?? true),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, (
              pricePerUnit: double.tryParse(_priceCtrl.text.trim()),
              paymentMethod: _paymentMethod,
              paymentReference: _refCtrl.text.trim(),
              allowWithoutDp: _allowWithoutDp,
            ));
          },
          child: const Text('Lanjutkan ACC / Realisasi'),
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/materials_repository.dart';
import '../../domain/entities/material_attachment.dart';
import '../../domain/entities/material_entity.dart';
import '../../domain/entities/material_transaction_entity.dart';
import '../../domain/use_cases/get_materials_dashboard_use_case.dart';
import '../../domain/use_cases/save_material_catalog_use_case.dart';
import '../../domain/use_cases/return_material_leftover_use_case.dart';
import '../../domain/use_cases/record_material_transaction_use_case.dart';
import '../blocs/materials_bloc.dart';

class MaterialsPage extends StatefulWidget {
  const MaterialsPage({super.key, this.initialTabIndex = 0});

  static const String routeName = '/materials';
  static const String projectItemsRouteName = '/material-projects';

  final int initialTabIndex;

  @override
  State<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends State<MaterialsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _repo = MaterialsRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final MaterialsBloc _bloc;

  List<MaterialEntity> _materials = const [];
  List<MaterialRequestEntity> _projectItems = const [];
  List<MaterialTransactionEntity> _transactions = const [];
  List<String> _knownUnits = const ['Sak', 'Kg', 'Batang', 'Pcs', 'M3'];
  Map<String, dynamic> _stats = const {};

  String _stockStatus = '';
  bool _loading = true;
  bool _fromCache = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _bloc = MaterialsBloc(
      getDashboardUseCase: GetMaterialsDashboardUseCase(_repo),
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _bloc.load(
      search: _searchCtrl.text,
      stockStatus: _stockStatus,
    );
    if (!mounted) return;
    setState(() {
      final data = result.data;
      if (data?.catalog != null) {
        _materials = data!.catalog!.materials;
        if (data.catalog!.knownUnits.isNotEmpty) {
          _knownUnits = data.catalog!.knownUnits;
        }
        _stats = data.catalog!.stats;
        _fromCache = data.catalog!.fromCache;
      }
      if (data?.projectItems != null) _projectItems = data!.projectItems!;
      if (data?.transactions != null) _transactions = data!.transactions!;
      _error = result.error;
      _loading = result.loading;
    });
  }

  Future<void> _openCatalogForm([MaterialEntity? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MaterialCatalogSheet(
        saveCatalogUseCase: SaveMaterialCatalogUseCase(_repo),
        knownUnits: _knownUnits,
        decoBuilder: _deco,
        existing: existing,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _openStockMovementSheet() async {
    if (_materials.isEmpty) return;
    List<ProjectModel> projects = const [];
    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (_) {
      projects = (await _projectsRepo.readCached())?.projects ?? const [];
    }
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _StockMovementSheet(
        recordTransactionUseCase: RecordMaterialTransactionUseCase(_repo),
        materials: _materials,
        projects: projects,
        decoBuilder: _deco,
      ),
    );
    if (ok == true && mounted) unawaited(_loadAll());
  }

  Future<void> _returnLeftover(MaterialRequestEntity item) async {
    final res = await showDialog<({int quantity, String notes})>(
      context: context,
      builder: (_) => _ReturnLeftoverDialog(item: item, decoBuilder: _deco),
    );
    if (res == null || !mounted) return;
    try {
      final msg = await ReturnMaterialLeftoverUseCase(_repo)(
        materialRequestId: item.id,
        quantity: res.quantity,
        notes: res.notes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_loadAll());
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

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.materialsCreate,
    );
    final canEdit = AccessControl.canPermission(AppPermissions.materialsEdit);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.initialTabIndex == 1 ? 'Material Proyek' : 'Material & Gudang',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (canCreate) ...[
            IconButton(
              icon: const Icon(
                Icons.swap_vert_rounded,
                color: AppColors.primary,
              ),
              tooltip: 'Catat Mutasi Stok',
              onPressed: _openStockMovementSheet,
            ),
            IconButton(
              icon: const Icon(Icons.add_rounded, color: AppColors.primary),
              tooltip: 'Tambah Katalog',
              onPressed: () => _openCatalogForm(),
            ),
          ],
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.muted,
          indicatorColor: AppColors.primary,
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
          tabs: const [
            Tab(text: 'Stok Gudang'),
            Tab(text: 'Material Proyek'),
            Tab(text: 'Mutasi Stok'),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineSyncBanner(),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildCatalogTab(canEdit),
                _buildProjectItemsTab(canCreate),
                _buildTransactionsTab(canCreate),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogTab(bool canEdit) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _loadAll(),
            decoration: _deco('Cari nama material gudang...').copyWith(
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                        _loadAll();
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  [
                    (
                      '',
                      'Semua (${_stats['total_items'] ?? _materials.length})',
                    ),
                    ('low', 'Menipis (${_stats['low_stock_count'] ?? 0})'),
                    ('out', 'Habis (${_stats['out_of_stock_count'] ?? 0})'),
                    ('safe', 'Aman'),
                  ].map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        selected: _stockStatus == f.$1,
                        onSelected: (_) {
                          setState(() => _stockStatus = f.$1);
                          _loadAll();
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
                'Menampilkan katalog tersimpan (offline)',
                style: TextStyle(fontSize: 11, color: AppColors.warning),
              ),
            ),
          const SizedBox(height: 12),
          if (_loading && _materials.isEmpty)
            const AppLoadingSkeleton(itemCount: 4)
          else if (_error != null && _materials.isEmpty)
            AppErrorCard(message: _error!, onRetry: _loadAll)
          else if (_materials.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Tidak ada item material.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._materials.map((m) {
              final Color badgeColor = m.isOutOfStock
                  ? AppColors.danger
                  : (m.isCritical ? AppColors.warning : AppColors.success);
              final String badgeText = m.isOutOfStock
                  ? 'Habis'
                  : (m.isCritical ? 'Menipis' : 'Aman');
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
                            m.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Stok: ${m.stock.toInt()} ${m.unit} (Min: ${m.minimumStock.toInt()})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          fit: FlexFit.loose,
                          child: Text(
                            '${AppFormatters.rupiah(m.effectivePrice)}/${m.unit}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((m.supplier ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Supplier: ${m.supplier}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                    if (canEdit)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _openCatalogForm(m),
                          child: const Text(
                            'Edit',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildProjectItemsTab(bool canReturn) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_projectItems.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada material belanja langsung proyek.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._projectItems.map(
              (item) => Container(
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
                    Text(
                      item.materialName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.projectName} · ${item.quantity.toInt()} ${item.unit}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    if (canReturn &&
                        (item.remainingReturnableQty ?? 0) > 0) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: () => _returnLeftover(item),
                          child: Text(
                            'Retur Sisa ke Gudang (${item.remainingReturnableQty} ${item.unit})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTransactionsTab(bool canCreate) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_transactions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada riwayat mutasi stok.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._transactions.map(
              (tx) => Container(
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
                            tx.materialName,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tx.type == 'in'
                                ? AppColors.successSoft
                                : AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            tx.type == 'in'
                                ? '+${tx.quantity} ${tx.materialUnit}'
                                : '-${tx.quantity} ${tx.materialUnit}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: tx.type == 'in'
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tx.transactionDate} · ${tx.type == 'in' ? 'Supplier: ${tx.supplier ?? '-'}' : 'Proyek: ${tx.projectName ?? '-'}'}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                    if (tx.hasDeliveryOrder &&
                        (tx.deliveryOrderUrl ?? '').isNotEmpty &&
                        AppServices.isInitialized) ...[
                      const SizedBox(height: 8),
                      AuthenticatedImage(
                        url: tx.deliveryOrderUrl!,
                        mediaService: AppServices.instance.media,
                        height: 84,
                        width: 120,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ],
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

class _MaterialCatalogSheet extends StatefulWidget {
  final SaveMaterialCatalogUseCase saveCatalogUseCase;
  final List<String> knownUnits;
  final InputDecoration Function(String) decoBuilder;
  final MaterialEntity? existing;

  const _MaterialCatalogSheet({
    required this.saveCatalogUseCase,
    required this.knownUnits,
    required this.decoBuilder,
    this.existing,
  });

  @override
  State<_MaterialCatalogSheet> createState() => _MaterialCatalogSheetState();
}

class _MaterialCatalogSheetState extends State<_MaterialCatalogSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _specCtrl;
  late final TextEditingController _supCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _unitCtrl = TextEditingController(
      text:
          e?.unit ??
          (widget.knownUnits.isNotEmpty ? widget.knownUnits.first : 'Pcs'),
    );
    _stockCtrl = TextEditingController(
      text: e?.stock.toInt().toString() ?? '0',
    );
    _minStockCtrl = TextEditingController(
      text: e?.minimumStock.toInt().toString() ?? '10',
    );
    _priceCtrl = TextEditingController(
      text: e?.pricePerUnit.toInt().toString() ?? '0',
    );
    _specCtrl = TextEditingController(text: e?.specification ?? '');
    _supCtrl = TextEditingController(text: e?.supplier ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _unitCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _priceCtrl.dispose();
    _specCtrl.dispose();
    _supCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final existing = widget.existing;
    final payload = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'unit': _unitCtrl.text.trim(),
      if (existing == null) 'stock': int.tryParse(_stockCtrl.text.trim()) ?? 0,
      'minimum_stock': int.tryParse(_minStockCtrl.text.trim()) ?? 0,
      'price_per_unit': num.tryParse(_priceCtrl.text.trim()) ?? 0,
      if (_supCtrl.text.trim().isNotEmpty) 'supplier': _supCtrl.text.trim(),
      if (_specCtrl.text.trim().isNotEmpty)
        'specification': _specCtrl.text.trim(),
    };
    try {
      if (existing == null) {
        await widget.saveCatalogUseCase.create(payload);
      } else {
        await widget.saveCatalogUseCase.update(existing.id, payload);
      }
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
    final existing = widget.existing;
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
              Text(
                existing == null ? 'Tambah Material Gudang' : 'Edit Material',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder('Nama Material'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _unitCtrl,
                      decoration: widget.decoBuilder('Satuan (Sak/Batang/Kg)'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Wajib diisi'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (existing == null)
                    Expanded(
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration: widget.decoBuilder('Stok Awal'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minStockCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Minimum Stok'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Harga Satuan (Rp)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _supCtrl,
                decoration: widget.decoBuilder('Supplier (opsional)'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _specCtrl,
                decoration: widget.decoBuilder('Spesifikasi (opsional)'),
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
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockMovementSheet extends StatefulWidget {
  final RecordMaterialTransactionUseCase recordTransactionUseCase;
  final List<MaterialEntity> materials;
  final List<ProjectModel> projects;
  final InputDecoration Function(String) decoBuilder;

  const _StockMovementSheet({
    required this.recordTransactionUseCase,
    required this.materials,
    required this.projects,
    required this.decoBuilder,
  });

  @override
  State<_StockMovementSheet> createState() => _StockMovementSheetState();
}

class _StockMovementSheetState extends State<_StockMovementSheet> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController(text: '1');
  final _supplierCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );

  late int _selectedMaterialId;
  String _txType = 'in';
  int?
  _selectedProjectId; // Default null pada Barang Masuk agar tidak memicu Auto-Forward.
  XFile? _deliveryPhoto;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedMaterialId = widget.materials.first.id;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _supplierCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDeliveryPhoto() async {
    try {
      final img = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (!mounted) return;
      if (img != null) setState(() => _deliveryPhoto = img);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto surat jalan: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (_txType == 'out' && _selectedProjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih proyek tujuan untuk Barang Keluar.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      MaterialAttachment? photoFile;
      if (_deliveryPhoto != null) {
        photoFile = MaterialAttachment(
          path: _deliveryPhoto!.path,
          filename: _deliveryPhoto!.name,
          bytes: kIsWeb ? await _deliveryPhoto!.readAsBytes() : null,
        );
      }
      await widget.recordTransactionUseCase(
        materialId: _selectedMaterialId,
        type: _txType,
        quantity: qty,
        transactionDate: toIsoDateOnly(_dateCtrl.text),
        supplier: _txType == 'in' ? _supplierCtrl.text.trim() : null,
        projectId: _selectedProjectId,
        deliveryOrderFile: photoFile,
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
    final safeMatId = safeDropdownValue<int>(
      _selectedMaterialId,
      widget.materials.map((m) => m.id),
      fallback: widget.materials.first.id,
    )!;
    final selectedMat = widget.materials
        .where((m) => m.id == safeMatId)
        .firstOrNull;
    final safeProjectId = safeDropdownValue<int?>(
      _selectedProjectId,
      widget.projects.map((p) => p.id),
    );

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
                'Catat Mutasi Stok Gudang',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _txType,
                decoration: widget.decoBuilder('Jenis Mutasi'),
                items: const [
                  DropdownMenuItem(
                    value: 'in',
                    child: Text(
                      'Barang Masuk (+)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'out',
                    child: Text(
                      'Barang Keluar ke Proyek (-)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _txType = v;
                    if (_txType == 'out') {
                      _selectedProjectId ??= widget.projects.firstOrNull?.id;
                    } else {
                      _selectedProjectId = null;
                    }
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: safeMatId,
                isExpanded: true,
                decoration: widget.decoBuilder('Material'),
                items: widget.materials
                    .map(
                      (m) => DropdownMenuItem<int>(
                        value: m.id,
                        child: Text(
                          '${m.name} (Stok: ${m.stock.toInt()} ${m.unit})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedMaterialId = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Kuantitas'),
                      validator: (v) {
                        final q = int.tryParse((v ?? '').trim()) ?? 0;
                        if (q <= 0) return 'Minimal 1';
                        if (_txType == 'out' &&
                            selectedMat != null &&
                            q > selectedMat.stock.toInt()) {
                          return 'Melebihi stok (${selectedMat.stock.toInt()})';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _dateCtrl,
                      decoration: widget.decoBuilder('Tanggal (YYYY-MM-DD)'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Wajib diisi'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_txType == 'in') ...[
                TextFormField(
                  controller: _supplierCtrl,
                  decoration: widget.decoBuilder('Nama Supplier (wajib)'),
                  validator: (v) =>
                      (_txType == 'in' && (v == null || v.trim().isEmpty))
                      ? 'Supplier wajib diisi untuk Barang Masuk'
                      : null,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDeliveryPhoto,
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: Text(
                    _deliveryPhoto == null
                        ? 'Foto Surat Jalan (opsional)'
                        : 'Surat Jalan Terlampir',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
              if (_txType == 'out' || widget.projects.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: safeProjectId,
                  isExpanded: true,
                  decoration: widget.decoBuilder(
                    _txType == 'out'
                        ? 'Proyek Tujuan (wajib)'
                        : 'Masuk ke Gudang / Auto-Forward Proyek',
                  ),
                  items: [
                    if (_txType == 'in')
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text(
                          'Masuk ke Stok Gudang (Tanpa Proyek)',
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
                  validator: (v) => (_txType == 'out' && v == null)
                      ? 'Proyek tujuan wajib dipilih'
                      : null,
                  onChanged: (v) => setState(() => _selectedProjectId = v),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan Mutasi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReturnLeftoverDialog extends StatefulWidget {
  final MaterialRequestEntity item;
  final InputDecoration Function(String) decoBuilder;

  const _ReturnLeftoverDialog({required this.item, required this.decoBuilder});

  @override
  State<_ReturnLeftoverDialog> createState() => _ReturnLeftoverDialogState();
}

class _ReturnLeftoverDialogState extends State<_ReturnLeftoverDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyCtrl;
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(
      text: '${widget.item.remainingReturnableQty ?? 1}',
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxQty = widget.item.remainingReturnableQty ?? 1;
    return AlertDialog(
      title: const Text('Kembalikan Sisa ke Gudang'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.item.materialName} (Maks: $maxQty ${widget.item.unit})',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: widget.decoBuilder('Jumlah Retur'),
              validator: (v) {
                final q = int.tryParse((v ?? '').trim()) ?? 0;
                if (q <= 0) return 'Minimal 1';
                if (q > maxQty) return 'Maksimal $maxQty';
                return null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _notesCtrl,
              decoration: widget.decoBuilder('Catatan (opsional)'),
            ),
          ],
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
              quantity: int.tryParse(_qtyCtrl.text.trim()) ?? 1,
              notes: _notesCtrl.text.trim(),
            ));
          },
          child: const Text('Simpan ke Gudang'),
        ),
      ],
    );
  }
}

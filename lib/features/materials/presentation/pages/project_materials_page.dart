import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/materials_repository.dart';
import '../../domain/use_cases/return_material_leftover_use_case.dart';

/// Halaman mandiri fokus pada rekap pembelian material & sewa alat proyek.
class ProjectMaterialsPage extends StatefulWidget {
  const ProjectMaterialsPage({super.key});

  static const String routeName = '/material-projects';

  @override
  State<ProjectMaterialsPage> createState() => _ProjectMaterialsPageState();
}

class _ProjectMaterialsPageState extends State<ProjectMaterialsPage> {
  final _repo = MaterialsRepository();
  final _searchCtrl = TextEditingController();

  List<MaterialRequestEntity> _items = const [];
  bool _loading = true;
  String? _error;
  int? _selectedProjectId;
  String _categoryFilter = ''; // '', 'material', 'equipment', 'returnable'
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourSearchProjectKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourContentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await _repo.fetchProjectItems();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }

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
    final hasItems = _items.isNotEmpty;

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'project_materials',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Belanja Proyek',
          description:
              'Pantau jumlah pembelian, jumlah proyek penerima, dan total nilai belanja secara otomatis sesuai filter yang aktif.',
          borderRadius: 16,
        ),
        SpotlightStep(
          targetKey: _tourSearchProjectKey,
          icon: Icons.search_rounded,
          title: 'Cari & Pilih Proyek',
          description:
              'Ketik nama barang atau pilih proyek tujuan dari daftar untuk melihat rekap belanja satu proyek tertentu.',
          borderRadius: 14,
        ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Saring Jenis Pembelian',
          description:
              'Pisahkan antara Material, Alat / Sewa, atau barang yang masih punya sisa untuk disimpan ke gudang.',
          borderRadius: 20,
        ),
        SpotlightStep(
          targetKey: _tourContentKey,
          icon: Icons.inventory_outlined,
          title: hasItems
              ? 'Rekap Harga & Simpan ke Gudang'
              : 'Rekap Pembelian Proyek',
          description: hasItems
              ? 'Lihat jumlah beli, harga satuan, total biaya, dan nota di kartu ini. Jika ada sisa, ketuk Simpan ke Gudang.'
              : 'Belum ada pembelian proyek. Nanti rekap harga, nota, dan tombol Simpan ke Gudang akan tampil rapi di area ini.',
          borderRadius: 16,
        ),
      ],
    );
  }

  String _formatQty(double v) {
    if (v == v.roundToDouble()) return '${v.toInt()}';
    return v.toStringAsFixed(1);
  }

  List<ModernSelectOption<int?>> _projectOptions() {
    final map = <int, String>{};
    for (final item in _items) {
      if (item.projectId > 0 && item.projectName.trim().isNotEmpty) {
        map[item.projectId] = item.projectName;
      }
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return [
      const ModernSelectOption<int?>(
        value: null,
        label: 'Semua Proyek',
        subtitle: 'Tampilkan seluruh proyek penerima',
        icon: Icons.apps_rounded,
      ),
      ...sorted.map(
        (e) => ModernSelectOption<int?>(
          value: e.key,
          label: e.value,
          icon: Icons.apartment_rounded,
        ),
      ),
    ];
  }

  List<MaterialRequestEntity> _filteredBaseBySearchAndProject() {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _items.where((item) {
      if (_selectedProjectId != null && item.projectId != _selectedProjectId) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.materialName.toLowerCase().contains(q) ||
          item.projectName.toLowerCase().contains(q) ||
          item.requestCode.toLowerCase().contains(q);
    }).toList();
  }

  List<MaterialRequestEntity> _applyCategory(
    List<MaterialRequestEntity> source,
    String category,
  ) {
    if (category == 'material') {
      return source.where((i) => i.equipmentId == null).toList();
    }
    if (category == 'equipment') {
      return source.where((i) => i.equipmentId != null).toList();
    }
    if (category == 'returnable') {
      return source.where((i) => (i.remainingReturnableQty ?? 0) > 0).toList();
    }
    return source;
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedProjectId = null;
      _categoryFilter = '';
    });
  }

  Future<void> _openImagePreview(String url, String title) async {
    if (!AppServices.isInitialized) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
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
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: AuthenticatedImage(
                    url: url,
                    mediaService: AppServices.instance.media,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSaveToWarehouseSheet(MaterialRequestEntity item) async {
    final maxQty = item.remainingReturnableQty ?? 0;
    if (maxQty <= 0) return;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SaveToWarehouseSheet(
        item: item,
        maxQty: maxQty,
        useCase: ReturnMaterialLeftoverUseCase(_repo),
      ),
    );

    if (saved == true && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.materialsCreate,
    );
    final baseList = _filteredBaseBySearchAndProject();
    final filtered = _applyCategory(baseList, _categoryFilter);
    final materialCount = _applyCategory(baseList, 'material').length;
    final equipmentCount = _applyCategory(baseList, 'equipment').length;
    final returnableCount = _applyCategory(baseList, 'returnable').length;

    final uniqueProjects = filtered
        .map((e) => e.projectId > 0 ? '${e.projectId}' : e.projectName)
        .where((s) => s.trim().isNotEmpty)
        .toSet()
        .length;
    final totalSpend = filtered.fold<double>(
      0,
      (sum, item) => sum + item.estimatedCost,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          ProgressModernHeader(
            eyebrow: '',
            title: 'Material Proyek',
            backButtonKey: const Key('project_materials_back_button'),
            onBack: () => Navigator.maybePop(context),
            solidCard: true,
            trailing: SpringPressButton(
              key: const Key('project_materials_tour_button'),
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
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _load,
              child: ListView(
                key: const Key('project_materials_list'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  MediaQuery.paddingOf(context).bottom + 28,
                ),
                children: [
                  // Ringkasan atas: Total Pembelian, Proyek Penerima, Total Nilai Belanja (hanya finance.view) / Total Unit Barang
                  Builder(
                    builder: (_) {
                      final canViewFinance = AccessControl.canPermission(
                        AppPermissions.financeView,
                      );
                      final totalQty = filtered.fold<num>(
                        0,
                        (sum, item) => sum + item.quantity,
                      );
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
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                canViewFinance
                                    ? 'Total Nilai Belanja Proyek'
                                    : 'Total Unit Barang',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFDCE7FF),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                canViewFinance
                                    ? AppFormatters.rupiah(totalSpend)
                                    : '${AppFormatters.number(totalQty)} Unit',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _SummaryMiniTile(
                                      icon: Icons.shopping_bag_outlined,
                                      label: 'Total Pembelian',
                                      value: '${filtered.length} transaksi',
                                    ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _SummaryMiniTile(
                                  icon: Icons.apartment_rounded,
                                  label: 'Proyek Penerima',
                                  value: '$uniqueProjects proyek',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                    },
                  ),
                  const SizedBox(height: 10),
                  // Panduan singkat collapsible untuk user non-IT
                  StaggeredEntrance(
                    index: 1,
                    child: Column(
                      children: [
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
                                        'Halaman ini menampilkan rekap seluruh pembelian material dan sewa alat untuk proyek. Jika ada sisa barang yang tidak terpakai, ketuk tombol Simpan ke Gudang agar masuk ke stok gudang.',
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Pencarian + Dropdown Proyek Tujuan
                  StaggeredEntrance(
                    index: 2,
                    child: Column(
                      key: _tourSearchProjectKey,
                      children: [
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration:
                              appCleanInputDecoration(
                                'Cari nama barang, kode, atau proyek...',
                                icon: Icons.search_rounded,
                              ).copyWith(
                                suffixIcon: _searchCtrl.text.isNotEmpty
                                    ? SpringPressButton(
                                        borderRadius: BorderRadius.circular(99),
                                        onTap: () {
                                          _searchCtrl.clear();
                                          setState(() {});
                                        },
                                        child: const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: Icon(
                                            Icons.close_rounded,
                                            size: 17,
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                        ),
                        const SizedBox(height: 8),
                        ModernSelectField<int?>(
                          label: 'Proyek Tujuan',
                          hint: 'Semua Proyek',
                          icon: Icons.apartment_rounded,
                          value: _selectedProjectId,
                          options: _projectOptions(),
                          onChanged: (v) =>
                              setState(() => _selectedProjectId = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Filter Pill Kategori
                  StaggeredEntrance(
                    index: 3,
                    child: SingleChildScrollView(
                      key: _tourFilterKey,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <(String, String, int)>[
                          ('', 'Semua', baseList.length),
                          ('material', 'Material', materialCount),
                          ('equipment', 'Alat / Sewa', equipmentCount),
                          ('returnable', 'Ada Sisa', returnableCount),
                        ].map((f) {
                          final selected = _categoryFilter == f.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SpringPressButton(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                if (_categoryFilter == f.$1) return;
                                setState(() => _categoryFilter = f.$1);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                curve: AppMotion.easeOut,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 7.5,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.primary
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.primary
                                        : const Color(0xFFE2E8F0),
                                    width: 1.1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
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
                                    if (f.$3 > 0) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? Colors.white.withValues(
                                                  alpha: 0.22,
                                                )
                                              : AppColors.primarySoft,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          '${f.$3}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: selected
                                                ? Colors.white
                                                : AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Konten Daftar / Loading / Error / Kosong
                  if (_loading && _items.isEmpty)
                    const AppShimmerSkeleton(itemCount: 4)
                  else if (_error != null && _items.isEmpty)
                    AppErrorCard(message: _error!, onRetry: _load)
                  else if (filtered.isEmpty)
                    Container(
                      key: _tourContentKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 40,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 26,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _items.isEmpty
                                ? 'Belum ada pembelian proyek'
                                : 'Data tidak ditemukan',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _items.isEmpty
                                ? 'Rekap belanja material dan sewa alat proyek akan tampil otomatis di sini.'
                                : 'Tidak ada pembelian yang sesuai dengan pencarian atau filter.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: AppColors.muted,
                            ),
                          ),
                          if (_items.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SpringPressButton(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _resetFilters,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.primary,
                                  ),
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
                    )
                  else
                    ...filtered.asMap().entries.map((entry) {
                      final i = entry.key;
                      final item = entry.value;
                      return StaggeredEntrance(
                        index: i < 8 ? i + 4 : 8,
                        child: _ProjectPurchaseCard(
                          item: item,
                          qtyText: '${_formatQty(item.quantity)} ${item.unit}',
                          canSaveToWarehouse: canCreate,
                          onSaveToWarehouse: () =>
                              _openSaveToWarehouseSheet(item),
                          onPreviewNota:
                              item.hasPurchaseNota &&
                                  (item.purchaseNotaUrl ?? '').isNotEmpty
                              ? () => _openImagePreview(
                                  item.purchaseNotaUrl!,
                                  'Nota Pembelian — ${item.materialName}',
                                )
                              : null,
                          onPreviewPaymentProof:
                              item.hasPaymentProof &&
                                  (item.paymentProofUrl ?? '').isNotEmpty
                              ? () => _openImagePreview(
                                  item.paymentProofUrl!,
                                  'Bukti Bayar — ${item.materialName}',
                                )
                              : null,
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMiniTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryMiniTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFDCE7FF),
                  ),
                ),
                Text(
                  value,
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
        ],
      ),
    );
  }
}

class _ProjectPurchaseCard extends StatelessWidget {
  final MaterialRequestEntity item;
  final String qtyText;
  final bool canSaveToWarehouse;
  final VoidCallback onSaveToWarehouse;
  final VoidCallback? onPreviewNota;
  final VoidCallback? onPreviewPaymentProof;

  const _ProjectPurchaseCard({
    required this.item,
    required this.qtyText,
    required this.canSaveToWarehouse,
    required this.onSaveToWarehouse,
    this.onPreviewNota,
    this.onPreviewPaymentProof,
  });

  @override
  Widget build(BuildContext context) {
    final isEquipment = item.equipmentId != null;
    final returnable = item.remainingReturnableQty ?? 0;
    final hasLeftover = returnable > 0;
    final typeColor = isEquipment
        ? const Color(0xFF7C3AED)
        : AppColors.primary;
    final typeBg = isEquipment
        ? const Color(0xFFF3E8FF)
        : AppColors.primarySoft;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasLeftover
              ? const Color(0xFF86EFAC)
              : const Color(0xFFE2E8F0),
          width: hasLeftover ? 1.3 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris atas: badge jenis, kode, tanggal, status sisa
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: typeBg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  isEquipment ? 'Alat / Sewa' : 'Material',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: typeColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${item.requestCode} · ${item.date}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: hasLeftover
                      ? AppColors.successSoft
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  hasLeftover ? 'Ada Sisa' : 'Selesai',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: hasLeftover ? AppColors.success : AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.materialName,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.apartment_rounded,
                size: 14,
                color: AppColors.muted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  item.projectName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Kotak rincian pembelian & total biaya
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      const Text(
                        'Jumlah Beli',
                        style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                      ),
                      Text(
                        qtyText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                if (AccessControl.canPermission(AppPermissions.financeView) &&
                    item.pricePerUnit > 0)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Harga Satuan',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(item.pricePerUnit),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (AccessControl.canPermission(AppPermissions.financeView))
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Total Biaya',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(item.estimatedCost),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (onPreviewNota != null ||
              onPreviewPaymentProof != null ||
              (canSaveToWarehouse && hasLeftover)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (onPreviewNota != null)
                  _MiniAttachmentPill(
                    icon: Icons.receipt_outlined,
                    label: 'Lihat Nota',
                    onTap: onPreviewNota!,
                  ),
                if (onPreviewPaymentProof != null)
                  _MiniAttachmentPill(
                    icon: Icons.verified_outlined,
                    label: 'Bukti Bayar',
                    onTap: onPreviewPaymentProof!,
                  ),
              ],
            ),
            if (canSaveToWarehouse && hasLeftover) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SpringPressButton(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onSaveToWarehouse,
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.warehouse_outlined,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Simpan ke Gudang (Sisa $returnable ${item.unit})',
                          style: const TextStyle(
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
        ],
      ),
    );
  }
}

class _MiniAttachmentPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MiniAttachmentPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveToWarehouseSheet extends StatefulWidget {
  final MaterialRequestEntity item;
  final int maxQty;
  final ReturnMaterialLeftoverUseCase useCase;

  const _SaveToWarehouseSheet({
    required this.item,
    required this.maxQty,
    required this.useCase,
  });

  @override
  State<_SaveToWarehouseSheet> createState() => _SaveToWarehouseSheetState();
}

class _SaveToWarehouseSheetState extends State<_SaveToWarehouseSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyCtrl;
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: '${widget.maxQty}');
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _setQty(int value) {
    _qtyCtrl.text = '${value.clamp(1, widget.maxQty)}';
    setState(() {});
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final qty = int.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jumlah harus berupa angka bulat lebih dari 0.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final msg = await widget.useCase(
        materialRequestId: widget.item.id,
        quantity: qty,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan ke gudang: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final halfQty = (widget.maxQty / 2).ceil();
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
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
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.warehouse_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Simpan Sisa ke Gudang',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          '${widget.item.materialName} · Sisa maks. ${widget.maxQty} ${widget.item.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SpringPressButton(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: appCleanInputDecoration(
                  'Jumlah yang Disimpan (${widget.item.unit})',
                  icon: Icons.numbers_rounded,
                ),
                validator: (v) {
                  final q = int.tryParse((v ?? '').trim()) ?? 0;
                  if (q <= 0) return 'Minimal 1 ${widget.item.unit}';
                  if (q > widget.maxQty) {
                    return 'Maksimal ${widget.maxQty} ${widget.item.unit}';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _QuickQtyChip(
                    label: 'Simpan Semua (${widget.maxQty})',
                    onTap: () => _setQty(widget.maxQty),
                  ),
                  if (widget.maxQty > 1)
                    _QuickQtyChip(
                      label: 'Setengah ($halfQty)',
                      onTap: () => _setQty(halfQty),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration: appCleanInputDecoration(
                  'Catatan (opsional)',
                  icon: Icons.notes_rounded,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Barang yang disimpan akan otomatis menambah jumlah stok di halaman Stok Gudang.',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SpringPressButton(
                      enabled: !_saving,
                      borderRadius: BorderRadius.circular(14),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 46,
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
                    flex: 3,
                    child: SpringPressButton(
                      enabled: !_saving,
                      borderRadius: BorderRadius.circular(14),
                      onTap: _saving ? null : _submit,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _saving
                              ? AppColors.primary.withValues(alpha: 0.72)
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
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
                                'Simpan ke Gudang',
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
    );
  }
}

class _QuickQtyChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickQtyChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

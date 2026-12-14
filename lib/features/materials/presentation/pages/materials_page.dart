import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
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
  final _projectSearchCtrl = TextEditingController();
  final _txSearchCtrl = TextEditingController();
  late final MaterialsBloc _bloc;

  String _stockStatus = '';
  String _txTypeFilter = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl =
        TabController(
          length: 3,
          vsync: this,
          initialIndex: widget.initialTabIndex.clamp(0, 2),
        )..addListener(() {
          if (mounted) setState(() {});
        });
    _bloc = MaterialsBloc(
      getDashboardUseCase: GetMaterialsDashboardUseCase(_repo),
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _projectSearchCtrl.dispose();
    _txSearchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _loadAll() {
    return _bloc.load(
      search: _searchCtrl.text,
      stockStatus: _stockStatus,
    );
  }

  Future<void> _openCatalogForm([MaterialEntity? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _MaterialCatalogSheet(
        saveCatalogUseCase: SaveMaterialCatalogUseCase(_repo),
        knownUnits: _bloc.state.knownUnits,
        decoBuilder: _deco,
        existing: existing,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _openStockMovementSheet({int? initialMaterialId}) async {
    final materials = _bloc.state.materials;
    if (materials.isEmpty) return;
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _StockMovementSheet(
        recordTransactionUseCase: RecordMaterialTransactionUseCase(_repo),
        materials: materials,
        projects: projects,
        decoBuilder: _deco,
        initialMaterialId: initialMaterialId,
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

  void _openMaterialDetailSheet(
    MaterialEntity m, {
    required bool canCreate,
    required bool canEdit,
  }) {
    final badgeColor = m.isOutOfStock
        ? AppColors.danger
        : (m.isCritical ? AppColors.warning : AppColors.success);
    final badgeText = m.isOutOfStock
        ? 'Habis'
        : (m.isCritical ? 'Menipis' : 'Aman');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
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
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m.name,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow('Stok Saat Ini', '${m.stock.toInt()} ${m.unit}'),
              _detailRow(
                'Batas Minimum',
                '${m.minimumStock.toInt()} ${m.unit}',
              ),
              _detailRow(
                'Harga Satuan',
                '${AppFormatters.rupiah(m.effectivePrice)} / ${m.unit}',
              ),
              if ((m.supplier ?? '').isNotEmpty)
                _detailRow('Supplier', m.supplier!),
              if ((m.specification ?? '').isNotEmpty)
                _detailRow('Spesifikasi', m.specification!),
              if (canCreate || canEdit) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (canEdit)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openCatalogForm(m);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text(
                            'Edit Material',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1D4ED8),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    if (canEdit && canCreate) const SizedBox(width: 10),
                    if (canCreate)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _openStockMovementSheet(initialMaterialId: m.id);
                          },
                          icon: const Icon(Icons.swap_vert_rounded, size: 17),
                          label: const Text(
                            'Catat Mutasi',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1D4ED8),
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
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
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
            value,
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

  Future<void> _showTransactionPhotoPreview(String url, String title) async {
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

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.materialsCreate,
    );
    final canEdit = AccessControl.canPermission(AppPermissions.materialsEdit);

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<MaterialsBloc, MaterialsState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              bottom: false,
              child: AnimatedBuilder(
                animation: _tabCtrl.animation ?? _tabCtrl,
                builder: (context, _) {
                  final activeIndex =
                      (_tabCtrl.animation?.value ?? _tabCtrl.index.toDouble())
                          .round()
                          .clamp(0, 2);
                  final isTxTab = activeIndex == 2;

                  return Column(
                    children: [
                      ProgressModernHeader(
                        eyebrow: '',
                        title: widget.initialTabIndex == 1
                            ? 'Material Proyek'
                            : 'Material & Gudang',
                        backButtonKey: const Key('materials_back_button'),
                        onBack: () => Navigator.maybePop(context),
                        solidCard: true,
                        trailing: canCreate
                            ? Material(
                                color: const Color(0xFF1D4ED8),
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  key: Key(
                                    isTxTab
                                        ? 'materials_create_tx_button'
                                        : 'materials_create_catalog_button',
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: isTxTab
                                      ? () => _openStockMovementSheet()
                                      : () => _openCatalogForm(),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.add_rounded,
                                          color: Colors.white,
                                          size: 17,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isTxTab ? 'Mutasi' : 'Material',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const OfflineSyncBanner(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                        child: Container(
                          key: const Key('materials_segmented_tabs'),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              _buildSegmentTab(0, 'Stok Gudang', activeIndex),
                              const SizedBox(width: 4),
                              _buildSegmentTab(
                                1,
                                'Material Proyek',
                                activeIndex,
                              ),
                              const SizedBox(width: 4),
                              _buildSegmentTab(2, 'Mutasi Stok', activeIndex),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabCtrl,
                          physics: const BouncingScrollPhysics(),
                          children: [
                            _buildCatalogTab(
                              state,
                              canCreate: canCreate,
                              canEdit: canEdit,
                            ),
                            _buildProjectItemsTab(state, canCreate),
                            _buildTransactionsTab(state),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSegmentTab(int index, String label, int activeIndex) {
    final selected = activeIndex == index;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('materials_tab_$index'),
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            if (_tabCtrl.index == index) return;
            _tabCtrl.animateTo(
              index,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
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

  Widget _buildStockMonitorStrip(MaterialsState state) {
    final materials = state.materials;
    final stats = state.stats;
    final total = stats['total_items'] ?? materials.length;
    final low = stats['low_stock_count'] ?? 0;
    final out = stats['out_of_stock_count'] ?? 0;
    final safe = materials
        .where((m) => !m.isCritical && !m.isOutOfStock)
        .length;

    Widget stat(String label, Object value, Color color) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          stat('Total', total, const Color(0xFF1D4ED8)),
          stat('Menipis', low, AppColors.warning),
          stat('Habis', out, AppColors.danger),
          stat('Aman', safe, AppColors.success),
        ],
      ),
    );
  }

  Widget _buildCatalogTab(
    MaterialsState state, {
    required bool canCreate,
    required bool canEdit,
  }) {
    final materials = state.materials;
    final stats = state.stats;
    return RefreshIndicator(
      color: const Color(0xFF1D4ED8),
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          _buildStockMonitorStrip(state),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _loadAll(),
            decoration: _deco('Cari nama material gudang...').copyWith(
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 18,
                color: AppColors.muted,
              ),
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
                      'Semua (${stats['total_items'] ?? materials.length})',
                    ),
                    ('low', 'Menipis (${stats['low_stock_count'] ?? 0})'),
                    ('out', 'Habis (${stats['out_of_stock_count'] ?? 0})'),
                    ('safe', 'Aman'),
                  ].map((f) {
                    final selected = _stockStatus == f.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : AppColors.ink,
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _stockStatus = f.$1);
                          _loadAll();
                        },
                      ),
                    );
                  }).toList(),
            ),
          ),
          if (state.fromCache)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Menampilkan katalog tersimpan (offline)',
                style: TextStyle(fontSize: 11, color: AppColors.warning),
              ),
            ),
          const SizedBox(height: 12),
          if (state.loading && materials.isEmpty)
            const AppLoadingSkeleton(itemCount: 4)
          else if (state.error != null && materials.isEmpty)
            AppErrorCard(message: state.error!, onRetry: _loadAll)
          else if (materials.isEmpty)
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
            ...materials.map((m) {
              final Color badgeColor = m.isOutOfStock
                  ? AppColors.danger
                  : (m.isCritical ? AppColors.warning : AppColors.success);
              final String badgeText = m.isOutOfStock
                  ? 'Habis'
                  : (m.isCritical ? 'Menipis' : 'Aman');
              final double minTarget = m.minimumStock > 0
                  ? m.minimumStock * 2
                  : (m.stock > 0 ? m.stock : 1);
              final double ratio = (m.stock / minTarget).clamp(0.0, 1.0);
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
                      onTap: () => _openMaterialDetailSheet(
                        m,
                        canCreate: canCreate,
                        canEdit: canEdit,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    m.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: badgeColor,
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
                                    'Stok: ${m.stock.toInt()} ${m.unit} · Min: ${m.minimumStock.toInt()} ${m.unit}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${AppFormatters.rupiah(m.effectivePrice)}/${m.unit}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 5,
                                backgroundColor: const Color(0xFFF1F5F9),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  badgeColor,
                                ),
                              ),
                            ),
                            if ((m.supplier ?? '').isNotEmpty || canEdit) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      (m.supplier ?? '').isNotEmpty
                                          ? 'Supplier: ${m.supplier}'
                                          : 'Ketuk untuk detail & mutasi',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  if (canEdit)
                                    TextButton(
                                      onPressed: () => _openCatalogForm(m),
                                      style: TextButton.styleFrom(
                                        foregroundColor: const Color(
                                          0xFF1D4ED8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Edit',
                                        style: TextStyle(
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
            }),
        ],
      ),
    );
  }

  Widget _buildProjectItemsTab(MaterialsState state, bool canReturn) {
    final q = _projectSearchCtrl.text.trim().toLowerCase();
    final filtered = state.projectItems.where((item) {
      if (q.isEmpty) return true;
      return item.materialName.toLowerCase().contains(q) ||
          item.projectName.toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      color: const Color(0xFF1D4ED8),
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TextField(
            controller: _projectSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: _deco('Cari material atau nama proyek...').copyWith(
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 18,
                color: AppColors.muted,
              ),
              suffixIcon: _projectSearchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        _projectSearchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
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
            ...filtered.map(
              (item) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.materialName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.projectName} · ${item.quantity.toInt()} ${item.unit}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    if (canReturn &&
                        (item.remainingReturnableQty ?? 0) > 0) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: () => _returnLeftover(item),
                          icon: const Icon(
                            Icons.assignment_return_outlined,
                            size: 15,
                          ),
                          label: Text(
                            'Kembalikan Sisa (${item.remainingReturnableQty} ${item.unit})',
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

  Widget _buildTransactionsTab(MaterialsState state) {
    final q = _txSearchCtrl.text.trim().toLowerCase();
    final filtered = state.transactions.where((tx) {
      if (_txTypeFilter.isNotEmpty && tx.type != _txTypeFilter) return false;
      if (q.isEmpty) return true;
      return tx.materialName.toLowerCase().contains(q) ||
          (tx.projectName ?? '').toLowerCase().contains(q) ||
          (tx.supplier ?? '').toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      color: const Color(0xFF1D4ED8),
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TextField(
            controller: _txSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: _deco('Cari mutasi material, proyek, atau supplier...')
                .copyWith(
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  suffixIcon: _txSearchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () {
                            _txSearchCtrl.clear();
                            setState(() {});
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
                    ('', 'Semua'),
                    ('in', 'Masuk'),
                    ('out', 'Keluar'),
                    ('return', 'Retur'),
                  ].map((f) {
                    final selected = _txTypeFilter == f.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : AppColors.ink,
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _txTypeFilter = f.$1),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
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
            ...filtered.map((tx) {
              final isIn = tx.type == 'in';
              final isReturn = tx.type == 'return';
              final badgeColor = isIn
                  ? AppColors.success
                  : (isReturn ? const Color(0xFF1D4ED8) : AppColors.warning);
              final typeLabel = isIn
                  ? 'MASUK'
                  : (isReturn ? 'RETUR' : 'KELUAR');
              final signedQty = isIn || isReturn
                  ? '+${tx.quantity} ${tx.materialUnit}'
                  : '-${tx.quantity} ${tx.materialUnit}';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            typeLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tx.materialName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        Text(
                          signedQty,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${tx.transactionDate} · ${isIn ? 'Supplier: ${tx.supplier ?? '-'}' : 'Proyek: ${tx.projectName ?? '-'}'}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                    if (tx.hasDeliveryOrder &&
                        (tx.deliveryOrderUrl ?? '').isNotEmpty &&
                        AppServices.isInitialized) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showTransactionPhotoPreview(
                          tx.deliveryOrderUrl!,
                          'Surat Jalan — ${tx.materialName}',
                        ),
                        child: Stack(
                          children: [
                            AuthenticatedImage(
                              url: tx.deliveryOrderUrl!,
                              mediaService: AppServices.instance.media,
                              height: 84,
                              width: 128,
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
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.muted),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1D4ED8), width: 1.5),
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
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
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
                existing == null ? 'Tambah Material Gudang' : 'Edit Material',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder('Nama Material *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.knownUnits.map((u) {
                  final selected =
                      _unitCtrl.text.trim().toLowerCase() == u.toLowerCase();
                  return ChoiceChip(
                    label: Text(
                      u,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AppColors.ink,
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _unitCtrl.text = u),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _unitCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: widget.decoBuilder('Satuan *'),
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
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Menyimpan...' : 'Simpan',
                    style: const TextStyle(fontWeight: FontWeight.w700),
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

class _StockMovementSheet extends StatefulWidget {
  final RecordMaterialTransactionUseCase recordTransactionUseCase;
  final List<MaterialEntity> materials;
  final List<ProjectModel> projects;
  final InputDecoration Function(String) decoBuilder;
  final int? initialMaterialId;

  const _StockMovementSheet({
    required this.recordTransactionUseCase,
    required this.materials,
    required this.projects,
    required this.decoBuilder,
    this.initialMaterialId,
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
  bool _skipFinanceCharge = false;
  int?
  _selectedProjectId; // Default null pada Barang Masuk agar tidak memicu Auto-Forward.
  XFile? _deliveryPhoto;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedMaterialId = widget.initialMaterialId ?? widget.materials.first.id;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _supplierCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDeliveryPhoto({required bool fromCamera}) async {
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
        if (file != null && file.path != null) {
          picked = XFile(file.path!, name: file.name, bytes: file.bytes);
        }
      }
      if (!mounted || picked == null) return;
      final accepted = await filterPickedImagesWithinLimit(context, [
        picked,
      ], remainingSlots: 1);
      if (!mounted || accepted.isEmpty) return;
      setState(() => _deliveryPhoto = accepted.first);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil lampiran surat jalan: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final parsedDate = DateTime.tryParse(_dateCtrl.text.trim());
    final today = DateTime.now();
    final minDate = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 30));
    final maxDate = DateTime(today.year, today.month, today.day);
    if (parsedDate == null ||
        parsedDate.isBefore(minDate) ||
        parsedDate.isAfter(maxDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tanggal transaksi harus antara hari ini dan maksimal 30 hari sebelumnya.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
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
        skipFinanceCharge: _skipFinanceCharge,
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
                  decoration: widget.decoBuilder('Nama Supplier *'),
                  validator: (v) =>
                      (_txType == 'in' && (v == null || v.trim().isEmpty))
                      ? 'Supplier wajib diisi untuk Barang Masuk'
                      : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _pickDeliveryPhoto(fromCamera: true),
                        icon: const Icon(Icons.camera_alt_outlined, size: 16),
                        label: const Text(
                          'Kamera',
                          style: TextStyle(
                            fontSize: 12,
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
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _pickDeliveryPhoto(fromCamera: false),
                        icon: const Icon(Icons.attach_file_rounded, size: 16),
                        label: Text(
                          _deliveryPhoto == null ? 'File / PDF' : 'Terlampir',
                          style: const TextStyle(
                            fontSize: 12,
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
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Surat jalan maks. 20 MB (JPG, JPEG, PNG, WEBP, PDF).',
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                if (_deliveryPhoto != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _deliveryPhoto!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _deliveryPhoto = null),
                        icon: const Icon(Icons.close_rounded, size: 16),
                      ),
                    ],
                  ),
                ],
              ],
              if (_txType == 'out') ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Jangan catat sebagai biaya keuangan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Gunakan untuk pemindahan stok internal tanpa beban proyek.',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                  ),
                  value: _skipFinanceCharge,
                  onChanged: (value) =>
                      setState(() => _skipFinanceCharge = value),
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
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Kembalikan Sisa ke Gudang',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.item.materialName} (Maks: $maxQty ${widget.item.unit})',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: widget.decoBuilder('Jumlah Retur *'),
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
              quantity: int.tryParse(_qtyCtrl.text.trim()) ?? 1,
              notes: _notesCtrl.text.trim(),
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
            'Simpan ke Gudang',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

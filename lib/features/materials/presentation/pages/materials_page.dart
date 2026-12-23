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
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/materials_repository.dart';
import '../../domain/entities/material_attachment.dart';
import '../../domain/entities/material_entity.dart';
import '../../domain/use_cases/get_materials_dashboard_use_case.dart';
import '../../domain/use_cases/save_material_catalog_use_case.dart';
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
  final _txSearchCtrl = TextEditingController();
  late final MaterialsBloc _bloc;

  String _stockStatus = '';
  String _txTypeFilter = '';
  bool _guideExpanded = false;
  bool _tourChecked = false;
  final _tourTabsKey = GlobalKey();
  final _tourAddKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourQuickActionsKey = GlobalKey();
  final _tourCatalogEmptyKey = GlobalKey();
  final _tourTxFilterKey = GlobalKey();
  final _tourTxContentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabCtrl =
        TabController(
          length: 2,
          vsync: this,
          initialIndex: widget.initialTabIndex.clamp(0, 1),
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
    _txSearchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _loadAll() async {
    await _bloc.load(
      search: _searchCtrl.text,
      stockStatus: _stockStatus,
    );
    if (mounted && !_tourChecked && _tabCtrl.index == 0) {
      _tourChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_startSpotlightTour(force: false));
      });
    }
  }

  Future<void> _switchTabForTour(int index) async {
    if (!mounted) return;
    if (_tabCtrl.index == index) return;
    _tabCtrl.animateTo(
      index,
      duration: const Duration(milliseconds: 220),
      curve: AppMotion.easeOut,
    );
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final startTab = _tabCtrl.index;
    final hasMaterials = _bloc.state.materials.isNotEmpty;
    final hasTransactions = _bloc.state.transactions.isNotEmpty;
    final canCreate = AccessControl.canPermission(
      AppPermissions.materialsCreate,
    );

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'materials_warehouse',
      userId: userId,
      force: force,
      onDone: () {
        if (mounted && _tabCtrl.index != startTab) {
          _tabCtrl.animateTo(
            startTab,
            duration: const Duration(milliseconds: 220),
            curve: AppMotion.easeOut,
          );
        }
      },
      steps: [
        SpotlightStep(
          targetKey: _tourTabsKey,
          icon: Icons.tab_rounded,
          title: 'Pindah Tampilan Gudang',
          description:
              'Gunakan 2 tab ini untuk melihat Stok Gudang yang tersimpan dan riwayat Keluar/Masuk barang gudang.',
          borderRadius: 20,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.add_box_outlined,
            title: 'Tambah Barang Baru',
            description:
                'Ketuk tombol + Barang untuk mendaftarkan barang baru ke gudang, lengkap dengan satuan dan batas peringatan stok.',
            borderRadius: 20,
            onBeforeShow: () => _switchTabForTour(0),
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Cek Barang Habis & Menipis',
          description:
              'Ketuk filter ini untuk langsung melihat barang yang habis, hampir habis, atau masih aman.',
          borderRadius: 20,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        if (hasMaterials)
          SpotlightStep(
            targetKey: _tourQuickActionsKey,
            icon: Icons.swap_vert_rounded,
            title: 'Catat Cepat Masuk / Keluar',
            description:
                'Gunakan tombol + Masuk saat barang datang dari toko, atau − Keluar saat barang dikirim ke proyek.',
            borderRadius: 12,
            onBeforeShow: () => _switchTabForTour(0),
          )
        else
          SpotlightStep(
            targetKey: _tourCatalogEmptyKey,
            icon: Icons.inventory_2_outlined,
            title: 'Mulai dari Barang Pertama',
            description:
                'Belum ada barang di gudang. Nanti setelah barang ditambahkan, tombol + Masuk / − Keluar akan muncul di setiap kartu.',
            borderRadius: 16,
            onBeforeShow: () => _switchTabForTour(0),
          ),
        SpotlightStep(
          targetKey: _tourTxFilterKey,
          icon: Icons.history_rounded,
          title: 'Kategori Keluar/Masuk',
          description:
              'Saring riwayat berdasarkan Barang Masuk, Keluar, atau Retur supaya catatan mutasi lebih mudah dicek.',
          borderRadius: 12,
          onBeforeShow: () => _switchTabForTour(1),
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.edit_note_rounded,
            title: 'Catat Barang Masuk / Keluar',
            description:
                'Di tab Keluar/Masuk, tombol kanan atas berubah menjadi + Catat untuk menyimpan transaksi stok dan foto surat jalan.',
            borderRadius: 20,
            onBeforeShow: () => _switchTabForTour(1),
          ),
        SpotlightStep(
          targetKey: _tourTxContentKey,
          icon: Icons.receipt_long_outlined,
          title: hasTransactions
              ? 'Detail Riwayat & Surat Jalan'
              : 'Riwayat Masih Kosong',
          description: hasTransactions
              ? 'Setiap kartu menampilkan jenis transaksi, tanggal, tujuan proyek atau supplier, serta foto surat jalan jika tersedia.'
              : 'Belum ada riwayat keluar atau masuk. Nanti semua transaksi stok akan tersimpan rapi di sini untuk memudahkan pengecekan.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(1),
        ),
      ],
    );
  }

  Future<void> _openCatalogForm([MaterialEntity? existing]) async {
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
      builder: (_) => _MaterialCatalogSheet(
        saveCatalogUseCase: SaveMaterialCatalogUseCase(_repo),
        knownUnits: _bloc.state.knownUnits,
        decoBuilder: _deco,
        existing: existing,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _openStockMovementSheet({
    int? initialMaterialId,
    String initialType = 'in',
  }) async {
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
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _StockMovementSheet(
        recordTransactionUseCase: RecordMaterialTransactionUseCase(_repo),
        materials: materials,
        projects: projects,
        decoBuilder: _deco,
        initialMaterialId: initialMaterialId,
        initialType: initialType,
      ),
    );
    if (ok == true && mounted) unawaited(_loadAll());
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
                        child: SpringPressButton(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _openCatalogForm(m);
                          },
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Ubah Barang',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (canEdit && canCreate) const SizedBox(width: 10),
                    if (canCreate)
                      Expanded(
                        child: SpringPressButton(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _openStockMovementSheet(initialMaterialId: m.id);
                          },
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.swap_vert_rounded,
                                  size: 17,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Catat Stok',
                                  style: TextStyle(
                                    fontSize: 13,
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
                          .clamp(0, 1);
                  final isTxTab = activeIndex == 1;

                  return Column(
                    children: [
                      ProgressModernHeader(
                        eyebrow: '',
                        title: 'Stok Gudang',
                        backButtonKey: const Key('materials_back_button'),
                        onBack: () => Navigator.maybePop(context),
                        solidCard: true,
                        trailing: canCreate
                            ? Container(
                                key: _tourAddKey,
                                child: SpringPressButton(
                                  key: Key(
                                    isTxTab
                                        ? 'materials_create_tx_button'
                                        : 'materials_create_catalog_button',
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: isTxTab
                                      ? () => _openStockMovementSheet()
                                      : () => _openCatalogForm(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.add_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isTxTab ? 'Catat' : 'Barang',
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
                              )
                            : null,
                      ),
                      Container(
                        key: _tourTabsKey,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                        child: Row(
                          key: const Key('materials_segmented_tabs'),
                          children: [
                            _buildSegmentTab(0, 'Stok Gudang', activeIndex),
                            const SizedBox(width: 8),
                            _buildSegmentTab(1, 'Keluar/Masuk', activeIndex),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabCtrl,
                          physics: const ClampingScrollPhysics(),
                          children: [
                            _buildCatalogTab(
                              state,
                              canCreate: canCreate,
                              canEdit: canEdit,
                            ),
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
      child: SpringPressButton(
        key: Key('materials_tab_$index'),
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          if (_tabCtrl.index == index) return;
          _tabCtrl.animateTo(
            index,
            duration: const Duration(milliseconds: 220),
            curve: AppMotion.easeOut,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: AppMotion.easeOut,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
              width: 1.1,
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 6),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? Colors.white : AppColors.ink,
              ),
            ),
          ),
        ),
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
    final totalCount = (stats['total_items'] as num?)?.toInt() ?? materials.length;
    final lowCount = (stats['low_stock_count'] as num?)?.toInt() ?? 0;
    final outCount = (stats['out_of_stock_count'] as num?)?.toInt() ?? 0;
    final alertCount = lowCount + outCount;
    final safeCount = materials
        .where((m) => !m.isCritical && !m.isOutOfStock)
        .length;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          6,
          20,
          MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          // Panduan singkat collapsible untuk user non-IT
          SpringPressButton(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _guideExpanded = !_guideExpanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cara pakai: ketuk barang untuk lihat detail, atau gunakan tombol + Masuk / − Keluar di kartu untuk langsung mencatat stok gudang.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SpringPressButton(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _startSpotlightTour(force: true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.play_circle_outline_rounded,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Mulai Tur Panduan',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (alertCount > 0) ...[
            const SizedBox(height: 10),
            SpringPressButton(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                setState(() => _stockStatus = outCount > 0 ? 'out' : 'low');
                _loadAll();
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: outCount > 0
                      ? const Color(0xFFFFF1F2)
                      : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: outCount > 0
                        ? const Color(0xFFFECDD3)
                        : const Color(0xFFFDE68A),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: outCount > 0
                          ? AppColors.danger
                          : AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        outCount > 0
                            ? '$outCount barang habis & $lowCount menipis — segera restock'
                            : '$lowCount barang hampir habis — ketuk untuk lihat',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: outCount > 0
                              ? const Color(0xFF9F1239)
                              : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: outCount > 0
                          ? AppColors.danger
                          : AppColors.warning,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _loadAll(),
            decoration: _deco('Cari nama barang gudang...').copyWith(
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: AppColors.muted,
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? SpringPressButton(
                      borderRadius: BorderRadius.circular(99),
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() {});
                        _loadAll();
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(Icons.close_rounded, size: 17),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            key: _tourFilterKey,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <(String, String, int, Color)>[
                ('', 'Semua', totalCount, AppColors.primary),
                ('out', 'Habis', outCount, AppColors.danger),
                ('low', 'Menipis', lowCount, AppColors.warning),
                ('safe', 'Aman', safeCount, AppColors.success),
              ].map((f) {
                final selected = _stockStatus == f.$1;
                final showBadge = f.$3 > 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SpringPressButton(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      if (_stockStatus == f.$1) return;
                      setState(() => _stockStatus = f.$1);
                      _loadAll();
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
                              color: selected ? Colors.white : AppColors.ink,
                            ),
                          ),
                          if (showBadge) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.24)
                                    : f.$4.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${f.$3}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : f.$4,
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
          if (state.fromCache)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Menampilkan daftar tersimpan (offline)',
                style: TextStyle(fontSize: 11, color: AppColors.warning),
              ),
            ),
          const SizedBox(height: 12),
          if (state.loading && materials.isEmpty)
            const AppShimmerSkeleton(itemCount: 4)
          else if (state.error != null && materials.isEmpty)
            AppErrorCard(message: state.error!, onRetry: _loadAll)
          else if (materials.isEmpty)
            Container(
              key: _tourCatalogEmptyKey,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      size: 28,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada barang di gudang',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _stockStatus.isEmpty && _searchCtrl.text.trim().isEmpty
                        ? 'Tambahkan barang pertama untuk mulai mencatat stok.'
                        : 'Tidak ada barang pada filter ini.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_stockStatus.isNotEmpty ||
                      _searchCtrl.text.trim().isNotEmpty)
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _stockStatus = '');
                        _loadAll();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Reset Filter',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    )
                  else if (canCreate)
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _openCatalogForm(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Tambah Barang',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          else
            for (var i = 0; i < materials.length; i++)
              StaggeredEntrance(
                index: i,
                child: Builder(
                  builder: (_) {
                    final m = materials[i];
                    final Color badgeColor = m.isOutOfStock
                        ? AppColors.danger
                        : (m.isCritical
                              ? AppColors.warning
                              : AppColors.success);
                    final Color badgeBg = m.isOutOfStock
                        ? const Color(0xFFFFF1F2)
                        : (m.isCritical
                              ? const Color(0xFFFFFBEB)
                              : const Color(0xFFECFDF5));
                    final Color cardBorder = m.isOutOfStock
                        ? const Color(0xFFFECDD3)
                        : (m.isCritical
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFFE2E8F0));
                    final String badgeText = m.isOutOfStock
                        ? 'Habis'
                        : (m.isCritical ? 'Menipis' : 'Aman');
                    final double minTarget = m.minimumStock > 0
                        ? m.minimumStock * 2
                        : (m.stock > 0 ? m.stock : 1);
                    final double ratio = (m.stock / minTarget).clamp(0.0, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openMaterialDetailSheet(
                          m,
                          canCreate: canCreate,
                          canEdit: canEdit,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cardBorder),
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
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(99),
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
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${m.stock.toInt()} ${m.unit}',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            color: badgeColor,
                                          ),
                                        ),
                                        Text(
                                          'Batas aman: ${m.minimumStock.toInt()} ${m.unit}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${AppFormatters.rupiah(m.effectivePrice)}/${m.unit}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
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
                              if (canCreate || canEdit) ...[
                                const SizedBox(height: 10),
                                Row(
                                  key: i == 0 ? _tourQuickActionsKey : null,
                                  children: [
                                    if (canCreate) ...[
                                      SpringPressButton(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () => _openStockMovementSheet(
                                          initialMaterialId: m.id,
                                          initialType: 'in',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFECFDF5),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFA7F3D0),
                                            ),
                                          ),
                                          child: const Text(
                                            '+ Masuk',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF059669),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      SpringPressButton(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () => _openStockMovementSheet(
                                          initialMaterialId: m.id,
                                          initialType: 'out',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFF1F2),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFFECDD3),
                                            ),
                                          ),
                                          child: const Text(
                                            '− Keluar',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.danger,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    if (canEdit)
                                      SpringPressButton(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () => _openCatalogForm(m),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.primarySoft,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: const Text(
                                            'Ubah',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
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
                  },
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
          parent: ClampingScrollPhysics(),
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
            key: _tourTxFilterKey,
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
            Container(
              key: _tourTxContentKey,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'Belum ada riwayat mutasi stok.',
                style: TextStyle(color: AppColors.muted),
              ),
            )
          else
            ...filtered.asMap().entries.map((entry) {
              final tx = entry.value;
              final isIn = tx.type == 'in';
              final isReturn = tx.type == 'return';
              final badgeColor = isIn
                  ? AppColors.success
                  : (isReturn ? const Color(0xFF1D4ED8) : AppColors.warning);
              final typeLabel = isIn
                  ? 'Barang Masuk'
                  : (isReturn ? 'Barang Kembali' : 'Barang Keluar');
              final signedQty = isIn || isReturn
                  ? '+${tx.quantity} ${tx.materialUnit}'
                  : '−${tx.quantity} ${tx.materialUnit}';

              return Container(
                key: entry.key == 0 ? _tourTxContentKey : null,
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

  InputDecoration _deco(String label) => appCleanInputDecoration(label);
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
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              StaggeredEntrance(
                index: 0,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            existing == null
                                ? 'Tambah Barang Baru'
                                : 'Ubah Data Barang',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 1),
                          const Text(
                            'Isi nama barang, satuan, dan batas peringatan stok',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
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
              ),
              const SizedBox(height: 16),
              StaggeredEntrance(
                index: 1,
                child: TextFormField(
                  controller: _nameCtrl,
                  decoration: widget.decoBuilder('Nama Barang *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
              ),
              const SizedBox(height: 12),
              StaggeredEntrance(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pilih Satuan Cepat',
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
                      children: widget.knownUnits.map((u) {
                        final selected =
                            _unitCtrl.text.trim().toLowerCase() ==
                            u.toLowerCase();
                        return SpringPressButton(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => _unitCtrl.text = u),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: AppMotion.easeOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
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
                              ),
                            ),
                            child: Text(
                              u,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : AppColors.ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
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
                              decoration: widget.decoBuilder('Jumlah Awal'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _minStockCtrl,
                            keyboardType: TextInputType.number,
                            decoration: widget.decoBuilder(
                              'Batas Peringatan Stok',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: widget.decoBuilder('Harga / Satuan'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Muncul tanda kuning "Menipis" jika stok kurang dari Batas Peringatan.',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              StaggeredEntrance(
                index: 4,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _supCtrl,
                      decoration: widget.decoBuilder(
                        'Nama Toko / Supplier (opsional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _specCtrl,
                      decoration: widget.decoBuilder('Catatan / Merk (opsional)'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              StaggeredEntrance(
                index: 5,
                child: Row(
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
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Menyimpan...',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Simpan Barang',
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
  final String initialType;

  const _StockMovementSheet({
    required this.recordTransactionUseCase,
    required this.materials,
    required this.projects,
    required this.decoBuilder,
    this.initialMaterialId,
    this.initialType = 'in',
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

  int? _selectedMaterialId;
  late String _txType;
  bool _skipFinanceCharge = false;
  int?
  _selectedProjectId; // Default null pada Barang Masuk agar tidak memicu Auto-Forward.
  XFile? _deliveryPhoto;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedMaterialId =
        widget.initialMaterialId ??
        (widget.materials.isNotEmpty ? widget.materials.first.id : null);
    _txType = widget.initialType;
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

    final materialId = _selectedMaterialId;
    if (materialId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih material terlebih dahulu.'),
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
        materialId: materialId,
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
      fallback: widget.materials.isNotEmpty ? widget.materials.first.id : null,
    );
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
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              StaggeredEntrance(
                index: 0,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.swap_vert_rounded,
                        color: AppColors.primary,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Catat Barang Masuk / Keluar',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Pilih masuk atau keluar lalu isi jumlahnya',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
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
              ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() {
                          _txType = 'in';
                          _selectedProjectId = null;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: AppMotion.easeOut,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _txType == 'in'
                                ? const Color(0xFF059669)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _txType == 'in'
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            '+ Barang Masuk',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _txType == 'in'
                                  ? Colors.white
                                  : AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() {
                          _txType = 'out';
                          _selectedProjectId ??=
                              widget.projects.firstOrNull?.id;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: AppMotion.easeOut,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _txType == 'out'
                                ? AppColors.danger
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _txType == 'out'
                                  ? AppColors.danger
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            '− Barang Keluar',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _txType == 'out'
                                  ? Colors.white
                                  : AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              StaggeredEntrance(
                index: 2,
                child: Column(
                  children: [
                    ModernSelectField<int>(
                      label: 'Pilih Barang',
                      hint: 'Pilih barang gudang',
                      icon: Icons.inventory_2_outlined,
                      value: safeMatId,
                      options: widget.materials
                          .map(
                            (m) => ModernSelectOption<int>(
                              value: m.id,
                              label: m.name,
                              subtitle: 'Sisa: ${m.stock.toInt()} ${m.unit}',
                              icon: Icons.inventory_2_outlined,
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
                            decoration: widget.decoBuilder('Jumlah Barang'),
                            validator: (v) {
                              final q = int.tryParse((v ?? '').trim()) ?? 0;
                              if (q <= 0) return 'Minimal 1';
                              if (_txType == 'out' &&
                                  selectedMat != null &&
                                  q > selectedMat.stock.toInt()) {
                                return 'Sisa hanya ${selectedMat.stock.toInt()}';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _dateCtrl,
                            decoration: widget.decoBuilder('Tanggal'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (_txType == 'in') ...[
                TextFormField(
                  controller: _supplierCtrl,
                  decoration: widget.decoBuilder('Dari Toko / Supplier *'),
                  validator: (v) =>
                      (_txType == 'in' && (v == null || v.trim().isEmpty))
                      ? 'Nama toko / supplier wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SpringPressButton(
                        enabled: !_saving,
                        borderRadius: BorderRadius.circular(20),
                        onTap: _saving
                            ? null
                            : () => _pickDeliveryPhoto(fromCamera: true),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.camera_alt_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Kamera',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SpringPressButton(
                        enabled: !_saving,
                        borderRadius: BorderRadius.circular(20),
                        onTap: _saving
                            ? null
                            : () => _pickDeliveryPhoto(fromCamera: false),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.attach_file_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _deliveryPhoto == null
                                    ? 'Pilih File'
                                    : 'Terlampir',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Foto nota / surat jalan (opsional, maks. 20 MB).',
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
                      SpringPressButton(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => setState(() => _deliveryPhoto = null),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(Icons.close_rounded, size: 16),
                        ),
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
                    'Tidak masuk hitungan biaya',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Aktifkan jika hanya pindah stok antar tempat.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  value: _skipFinanceCharge,
                  onChanged: (value) =>
                      setState(() => _skipFinanceCharge = value),
                ),
              ],
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: AppMotion.easeOut,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: AppMotion.easeOut,
                  switchOutCurve: Curves.easeInCubic,
                  child: (_txType == 'out' || widget.projects.isNotEmpty)
                      ? Padding(
                          key: ValueKey('project_picker_$_txType'),
                          padding: const EdgeInsets.only(top: 10),
                          child: ModernSelectField<int?>(
                            label: _txType == 'out'
                                ? 'Untuk Proyek Mana *'
                                : 'Langsung ke Proyek (opsional)',
                            hint: _txType == 'out'
                                ? 'Pilih tujuan proyek'
                                : 'Simpan di Gudang Saja',
                            icon: Icons.apartment_rounded,
                            value: safeProjectId,
                            options: [
                              if (_txType == 'in')
                                const ModernSelectOption<int?>(
                                  value: null,
                                  label: 'Simpan di Gudang Saja',
                                  subtitle: 'Tidak langsung dikirim ke proyek',
                                  icon: Icons.warehouse_outlined,
                                ),
                              ...widget.projects.map(
                                (p) => ModernSelectOption<int?>(
                                  value: p.id,
                                  label: p.name,
                                  subtitle: p.code,
                                  icon: Icons.apartment_rounded,
                                ),
                              ),
                            ],
                            validator: (v) => (_txType == 'out' && v == null)
                                ? 'Pilih proyek terlebih dahulu'
                                : null,
                            onChanged: (v) =>
                                setState(() => _selectedProjectId = v),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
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
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Menyimpan...',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Simpan Catatan',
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


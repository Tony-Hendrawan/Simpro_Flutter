import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/equipments_repository.dart';
import '../../domain/entities/equipment_entity.dart';
import '../../domain/entities/equipment_rental_entity.dart';
import '../../domain/use_cases/create_equipment_use_case.dart';
import '../../domain/use_cases/get_equipment_rentals_use_case.dart';
import '../../domain/use_cases/get_equipments_use_case.dart';
import '../../domain/use_cases/update_equipment_details_use_case.dart';
import '../../domain/use_cases/update_equipment_status_use_case.dart';
import '../blocs/equipments_bloc.dart';
import '../blocs/equipments_state.dart';

class EquipmentsPage extends StatefulWidget {
  const EquipmentsPage({super.key});

  static const String routeName = '/equipments';

  @override
  State<EquipmentsPage> createState() => _EquipmentsPageState();
}

class _EquipmentsPageState extends State<EquipmentsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _repo = EquipmentsRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final EquipmentsBloc _bloc;

  Timer? _searchDebounce;
  List<EquipmentEntity> _allEquipmentsSnapshot = const [];
  String _statusFilter = '';
  String _rentalStatusFilter = '';
  int? _selectedProjectId;
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourKpiKey = GlobalKey();
  final _tourTabsKey = GlobalKey();
  final _tourAddKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourContentKey = GlobalKey();
  final _tourRentalFilterKey = GlobalKey();
  final _tourRentalContentKey = GlobalKey();

  List<EquipmentEntity> get _equipments => _bloc.state.equipments;
  List<EquipmentRentalEntity> get _rentals => _bloc.state.rentals;
  bool get _loading => _bloc.state.loading;
  bool get _fromCache => _bloc.state.fromCache;
  String? get _error => _bloc.state.error;
  String? get _rentalsError => _bloc.state.rentalsError;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _bloc = EquipmentsBloc(
      getEquipmentsUseCase: GetEquipmentsUseCase(_repo),
      getRentalsUseCase: GetEquipmentRentalsUseCase(_repo),
    );
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    final result = await _bloc.load(
      status: _statusFilter,
      search: _searchCtrl.text,
    );
    if (!mounted) return;
    if (_statusFilter.isEmpty && _searchCtrl.text.trim().isEmpty) {
      _allEquipmentsSnapshot = result.equipments;
    } else if (_allEquipmentsSnapshot.isEmpty &&
        result.equipments.isNotEmpty) {
      _allEquipmentsSnapshot = result.equipments;
    }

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
    final hasEquipments = _visibleEquipments.isNotEmpty;
    final hasRentals = _visibleRentals.isNotEmpty;
    final canCreate = AccessControl.canPermission(
      AppPermissions.equipmentsCreate,
    );

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'equipments_page',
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
          targetKey: _tourKpiKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Alat Berat',
          description:
              'Pantau jumlah total alat, berapa unit yang sedang dipakai di proyek, dan yang tersedia atau sedang diservis.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        SpotlightStep(
          targetKey: _tourTabsKey,
          icon: Icons.tab_rounded,
          title: 'Pindah Tampilan Alat',
          description:
              'Gunakan tab ini untuk berpindah antara Daftar Alat yang aktif dan Riwayat Sewa proyek.',
          borderRadius: 14,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.add_box_outlined,
            title: 'Tambah Alat Baru',
            description:
                'Ketuk tombol + Alat untuk mendaftarkan alat berat atau aset baru dengan kode otomatis.',
            borderRadius: 20,
            onBeforeShow: () => _switchTabForTour(0),
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Filter Proyek & Status',
          description:
              'Pilih proyek tujuan atau saring alat berdasarkan status Dipinjam, Tersedia, atau Semua.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        SpotlightStep(
          targetKey: _tourContentKey,
          icon: Icons.construction_rounded,
          title: hasEquipments
              ? 'Kirim / Kembalikan Alat'
              : 'Daftar Alat Kosong',
          description: hasEquipments
              ? 'Ketuk tombol Kirim ke Proyek atau Kembalikan untuk langsung memperbarui lokasi dan status alat.'
              : 'Belum ada alat yang terdaftar. Nanti daftar alat dan tombol Kirim / Kembalikan akan tampil di sini.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(0),
        ),
        SpotlightStep(
          targetKey: _tourRentalFilterKey,
          icon: Icons.history_rounded,
          title: 'Riwayat Sewa Proyek',
          description:
              'Saring riwayat pemakaian alat berdasarkan Sedang Berjalan atau Sudah Kembali.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(1),
        ),
        SpotlightStep(
          targetKey: _tourRentalContentKey,
          icon: Icons.receipt_long_outlined,
          title: hasRentals
              ? 'Detail Lama Sewa & Biaya'
              : 'Riwayat Masih Kosong',
          description: hasRentals
              ? 'Ketuk kartu riwayat untuk melihat lama sewa, proyek tujuan, dan total biaya pemakaian.'
              : 'Belum ada riwayat sewa alat. Catatan pemakaian proyek akan tampil otomatis di sini.',
          borderRadius: 16,
          onBeforeShow: () => _switchTabForTour(1),
        ),
      ],
    );
  }

  List<ModernSelectOption<int?>> _projectFilterOptions() {
    final source = _allEquipmentsSnapshot.isNotEmpty
        ? _allEquipmentsSnapshot
        : _equipments;
    final map = <int, String>{};
    for (final eq in source) {
      final pid = eq.currentProjectId;
      final pname = eq.projectName?.trim() ?? '';
      if (pid != null && pid > 0 && pname.isNotEmpty) {
        map[pid] = pname;
      }
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return [
      const ModernSelectOption<int?>(
        value: null,
        label: 'Semua Proyek',
        subtitle: 'Tampilkan alat di semua lokasi',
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

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        unawaited(_load());
      }
    });
  }

  String _computeNextEquipmentCode() {
    final source = _allEquipmentsSnapshot.isNotEmpty
        ? _allEquipmentsSnapshot
        : _equipments;
    var maxSeq = 0;
    final pattern = RegExp(r'^EQ-(\d+)$', caseSensitive: false);
    for (final eq in source) {
      final m = pattern.firstMatch(eq.code.trim());
      if (m != null) {
        final numVal = int.tryParse(m.group(1)!) ?? 0;
        if (numVal > maxSeq) maxSeq = numVal;
      }
    }
    final nextNum = maxSeq + 1;
    return 'EQ-${nextNum.toString().padLeft(4, '0')}';
  }

  Future<void> _openCreateModal() async {
    final nextCode = _computeNextEquipmentCode();
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EquipmentCreateSheet(
        createUseCase: CreateEquipmentUseCase(_repo),
        suggestedCode: nextCode,
        decoBuilder: _deco,
      ),
    );
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    }
  }

  Future<void> _changeStatus(EquipmentEntity eq) async {
    List<ProjectModel> projects = const [];
    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (_) {
      projects = (await _projectsRepo.readCached())?.projects ?? const [];
    }
    if (!mounted) return;

    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EquipmentStatusSheet(
        updateStatusUseCase: UpdateEquipmentStatusUseCase(_repo),
        equipment: eq,
        projects: projects,
        decoBuilder: _deco,
      ),
    );
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    }
  }

  Future<void> _editEquipmentDetails(EquipmentEntity eq) async {
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EquipmentEditSheet(
        updateDetailsUseCase: UpdateEquipmentDetailsUseCase(_repo),
        equipment: eq,
        decoBuilder: _deco,
      ),
    );
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    }
  }

  List<EquipmentEntity> get _visibleEquipments {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _equipments.where((eq) {
      if (_statusFilter.isNotEmpty &&
          eq.status.toLowerCase() != _statusFilter) {
        return false;
      }
      if (_selectedProjectId != null &&
          eq.currentProjectId != _selectedProjectId) {
        return false;
      }
      if (query.isEmpty) return true;
      return eq.name.toLowerCase().contains(query) ||
          (eq.brand ?? '').toLowerCase().contains(query) ||
          eq.code.toLowerCase().contains(query) ||
          (eq.projectName ?? '').toLowerCase().contains(query);
    }).toList();
  }

  List<EquipmentRentalEntity> get _visibleRentals {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _rentals.where((r) {
      final isReturned = _isRentalReturned(r);
      if (_rentalStatusFilter == 'active' && isReturned) return false;
      if (_rentalStatusFilter == 'returned' && !isReturned) return false;
      if (query.isEmpty) return true;
      return r.equipmentName.toLowerCase().contains(query) ||
          r.equipmentCode.toLowerCase().contains(query) ||
          r.projectName.toLowerCase().contains(query);
    }).toList();
  }

  bool _isRentalReturned(EquipmentRentalEntity r) {
    final status = r.returnStatus.trim().toLowerCase();
    return status.contains('kembali') ||
        status.contains('return') ||
        status.contains('selesai') ||
        (r.returnedAt ?? '').trim().isNotEmpty;
  }

  _EquipmentStatusStyle _statusStyle(String rawStatus) {
    switch (rawStatus.trim().toLowerCase()) {
      case 'tersedia':
        return const _EquipmentStatusStyle(
          label: 'Tersedia',
          textColor: Color(0xFF059669),
          bgColor: Color(0xFFECFDF5),
          borderColor: Color(0xFFA7F3D0),
        );
      case 'dipinjam':
        return const _EquipmentStatusStyle(
          label: 'Dipinjam',
          textColor: Color(0xFF1D4ED8),
          bgColor: Color(0xFFEFF6FF),
          borderColor: Color(0xFFBFDBFE),
        );
      default:
        return const _EquipmentStatusStyle(
          label: 'Dalam Servis',
          textColor: Color(0xFFD97706),
          bgColor: Color(0xFFFFFBEB),
          borderColor: Color(0xFFFDE68A),
        );
    }
  }

  Future<void> _openEquipmentDetailSheet(
    EquipmentEntity eq,
    bool canEdit,
  ) async {
    final st = _statusStyle(eq.status);
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        eq.code,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                    const Spacer(),
                    _StatusPill(style: st),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  eq.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      if ((eq.brand ?? '').trim().isNotEmpty) ...[
                        _DetailInfoRow(label: 'Merk / Tipe', value: eq.brand!),
                        const SizedBox(height: 8),
                      ],
                      _DetailInfoRow(
                        label: 'Kondisi Fisik',
                        value: eq.condition,
                      ),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Tarif Harian',
                        value: eq.dailyCost > 0
                            ? '${AppFormatters.rupiah(eq.dailyCost)} / hari'
                            : 'Aset Internal (Tanpa Tarif Sewa)',
                      ),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Proyek Saat Ini',
                        value: (eq.projectName ?? '').isNotEmpty
                            ? eq.projectName!
                            : 'Tidak sedang dipinjam proyek',
                      ),
                      if ((eq.projectLocation ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _DetailInfoRow(
                          label: 'Lokasi Proyek',
                          value: eq.projectLocation!,
                        ),
                      ],
                    ],
                  ),
                ),
                if (canEdit) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(sheetCtx, 'edit_status'),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: const Text(
                        'Ubah Status / Lokasi Proyek',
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
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('equipment_detail_edit_info_button'),
                      onPressed: () => Navigator.pop(sheetCtx, 'edit_info'),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text(
                        'Edit Info Alat',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (action == 'edit_status' && mounted) {
      await _changeStatus(eq);
    } else if (action == 'edit_info' && mounted) {
      await _editEquipmentDetails(eq);
    }
  }

  Future<void> _openRentalDetailSheet(EquipmentRentalEntity r) async {
    final returned = _isRentalReturned(r);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        r.equipmentCode,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                    const Spacer(),
                    _StatusPill(
                      style: returned
                          ? const _EquipmentStatusStyle(
                              label: 'Sudah Dikembalikan',
                              textColor: Color(0xFF059669),
                              bgColor: Color(0xFFECFDF5),
                              borderColor: Color(0xFFA7F3D0),
                            )
                          : const _EquipmentStatusStyle(
                              label: 'Sedang Dipakai',
                              textColor: Color(0xFF1D4ED8),
                              bgColor: Color(0xFFEFF6FF),
                              borderColor: Color(0xFFBFDBFE),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  r.equipmentName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _DetailInfoRow(label: 'Proyek', value: r.projectName),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Mulai Dipinjam',
                        value: AppFormatters.dateTimeIso(r.borrowedAt),
                      ),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Tanggal Kembali',
                        value: (r.returnedAt ?? '').trim().isNotEmpty
                            ? AppFormatters.dateTimeIso(r.returnedAt)
                            : 'Masih aktif digunakan',
                      ),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Durasi Ditagih',
                        value: '${r.daysBilled} hari',
                      ),
                      const SizedBox(height: 8),
                      _DetailInfoRow(
                        label: 'Tarif Harian',
                        value:
                            '${AppFormatters.rupiah(r.dailyCostSnapshot)} / hari',
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                      ),
                      _DetailInfoRow(
                        label: 'Total Biaya Sewa',
                        value: AppFormatters.rupiah(r.totalCost),
                        boldValue: true,
                      ),
                      if ((r.notes ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _DetailInfoRow(
                          label: 'Catatan',
                          value: r.notes!.trim(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.equipmentsCreate,
    );
    final canEdit = AccessControl.canPermission(AppPermissions.equipmentsEdit);

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<EquipmentsBloc, EquipmentsState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressModernHeader(
                    eyebrow: '',
                    title: 'Alat Berat & Aset',
                    backButtonKey: const Key('equipments_back_button'),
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
                        if (canCreate) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: _tourAddKey,
                            child: SpringPressButton(
                              onTap: _openCreateModal,
                              borderRadius: BorderRadius.circular(999),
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
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Alat',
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
                  _buildKpiStrip(),
                  _buildSegmentedTabs(),
                  Expanded(
                    child: TabBarView(
                      controller: _tabCtrl,
                      children: [_buildListTab(canEdit), _buildRentalsTab()],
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

  Widget _buildKpiStrip() {
    final source = _allEquipmentsSnapshot.isNotEmpty
        ? _allEquipmentsSnapshot
        : _equipments;
    final total = source.length;
    final available = source
        .where((e) => e.status.toLowerCase() == 'tersedia')
        .length;
    final borrowed = source
        .where((e) => e.status.toLowerCase() == 'dipinjam')
        .length;
    final serviced = source
        .where((e) => e.status.toLowerCase() == 'diservis')
        .length;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: StaggeredEntrance(
        index: 0,
        child: Container(
          key: _tourKpiKey,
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
                      'Total Alat',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDCE7FF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$total Unit',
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
                            'Dipakai di Proyek',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFDCE7FF),
                            ),
                          ),
                          Text(
                            '$borrowed',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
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
                            'Tersedia / Servis',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFDCE7FF),
                            ),
                          ),
                          Text(
                            '$available / $serviced',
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
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    return Container(
      key: _tourTabsKey,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: AnimatedBuilder(
          animation: _tabCtrl.animation ?? _tabCtrl,
          builder: (context, _) {
            final current =
                (_tabCtrl.animation?.value ?? _tabCtrl.index.toDouble())
                    .round();
            return Row(
              children: [
                _SegmentedTabItem(
                  label: 'Daftar Alat',
                  selected: current == 0,
                  onTap: () => _tabCtrl.animateTo(
                    0,
                    duration: const Duration(milliseconds: 220),
                    curve: AppMotion.easeOut,
                  ),
                ),
                _SegmentedTabItem(
                  label: 'Riwayat Sewa',
                  selected: current == 1,
                  onTap: () => _tabCtrl.animateTo(
                    1,
                    duration: const Duration(milliseconds: 220),
                    curve: AppMotion.easeOut,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchField({required String hint}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: _onSearchChanged,
        onSubmitted: (_) => _load(),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: AppColors.muted),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 19,
            color: Color(0xFF64748B),
          ),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 17),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() {});
                    _load();
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildListTab(bool canEdit) {
    final items = _visibleEquipments;
    final source = _allEquipmentsSnapshot.isNotEmpty
        ? _allEquipmentsSnapshot
        : _equipments;
    final counts = <String, int>{
      '': source.length,
      'tersedia': source
          .where((e) => e.status.toLowerCase() == 'tersedia')
          .length,
      'dipinjam': source
          .where((e) => e.status.toLowerCase() == 'dipinjam')
          .length,
      'diservis': source
          .where((e) => e.status.toLowerCase() == 'diservis')
          .length,
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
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
                          'Pantau lokasi alat berat proyek dari sini. Gunakan tombol Kirim ke Proyek saat alat dipakai, atau Kembalikan saat pemakaian selesai.',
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
          Column(
            key: _tourFilterKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSearchField(hint: 'Cari nama, kode alat, atau proyek...'),
              const SizedBox(height: 8),
              ModernSelectField<int?>(
                label: 'Proyek Tujuan',
                hint: 'Semua Proyek',
                icon: Icons.apartment_rounded,
                value: _selectedProjectId,
                options: _projectFilterOptions(),
                onChanged: (v) => setState(() => _selectedProjectId = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      const [
                        ('dipinjam', 'Dipinjam'),
                        ('tersedia', 'Tersedia'),
                        ('', 'Semua'),
                      ].map((f) {
                        final selected = _statusFilter == f.$1;
                        final count = counts[f.$1] ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPillButton(
                            label: '${f.$2} ($count)',
                            selected: selected,
                            onTap: () {
                              setState(() => _statusFilter = f.$1);
                              unawaited(_load());
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),
            ],
          ),
          if (_fromCache)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 14,
                      color: Color(0xFFD97706),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Menampilkan daftar tersimpan (offline)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (_loading && items.isEmpty)
            const AppShimmerSkeleton(itemCount: 4)
          else if (_error != null && items.isEmpty)
            AppErrorCard(message: _error!, onRetry: _load)
          else if (items.isEmpty)
            Container(
              key: _tourContentKey,
              child: _EquipmentsEmptyState(
                icon: Icons.construction_rounded,
                title:
                    _statusFilter.isNotEmpty ||
                        _searchCtrl.text.isNotEmpty ||
                        _selectedProjectId != null
                    ? 'Tidak ada alat yang cocok'
                    : 'Belum ada data alat berat & aset',
                subtitle:
                    _statusFilter.isNotEmpty ||
                        _searchCtrl.text.isNotEmpty ||
                        _selectedProjectId != null
                    ? 'Coba ubah kata kunci pencarian atau reset filter.'
                    : 'Tambahkan inventaris alat baru untuk mulai memantau pemakaian di proyek.',
                onReset:
                    (_statusFilter.isNotEmpty ||
                        _searchCtrl.text.isNotEmpty ||
                        _selectedProjectId != null)
                    ? () {
                        _searchCtrl.clear();
                        setState(() {
                          _statusFilter = '';
                          _selectedProjectId = null;
                        });
                        unawaited(_load());
                      }
                    : null,
              ),
            )
          else
            ...items.asMap().entries.map((entry) {
              final eq = entry.value;
              final st = _statusStyle(eq.status);
              return Container(
                key: entry.key == 0 ? _tourContentKey : null,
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
                    onTap: () => _openEquipmentDetailSheet(eq, canEdit),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  eq.code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              _StatusPill(style: st),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            eq.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if ((eq.brand ?? '').trim().isNotEmpty)
                                _MetaChip(
                                  icon: Icons.sell_outlined,
                                  label: 'Merk: ${eq.brand}',
                                ),
                              _MetaChip(
                                icon: Icons.verified_outlined,
                                label: 'Kondisi: ${eq.condition}',
                              ),
                              _MetaChip(
                                icon: eq.dailyCost > 0
                                    ? Icons.payments_outlined
                                    : Icons.inventory_2_outlined,
                                label: eq.dailyCost > 0
                                    ? '${AppFormatters.rupiah(eq.dailyCost)}/hari'
                                    : 'Aset Internal',
                              ),
                            ],
                          ),
                          if ((eq.projectName ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFBFDBFE),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.apartment_rounded,
                                    size: 14,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      (eq.projectLocation ?? '').isNotEmpty
                                          ? '${eq.projectName} · ${eq.projectLocation}'
                                          : 'Dipakai proyek: ${eq.projectName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E40AF),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (canEdit) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: () => _changeStatus(eq),
                                icon: const Icon(
                                  Icons.swap_horiz_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  eq.status.toLowerCase() == 'tersedia'
                                      ? 'Kirim ke Proyek'
                                      : (eq.status.toLowerCase() == 'dipinjam'
                                            ? 'Kembalikan'
                                            : 'Ubah Status / Lokasi'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1D4ED8),
                                  side: const BorderSide(
                                    color: Color(0xFFBFDBFE),
                                  ),
                                  backgroundColor: const Color(0xFFF8FAFC),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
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

  Widget _buildRentalsTab() {
    final rentals = _visibleRentals;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSearchField(hint: 'Cari riwayat alat atau proyek...'),
          const SizedBox(height: 10),
          SingleChildScrollView(
            key: _tourRentalFilterKey,
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  const [
                    ('', 'Semua'),
                    ('active', 'Sedang Berjalan'),
                    ('returned', 'Sudah Kembali'),
                  ].map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _FilterPillButton(
                        label: f.$2,
                        selected: _rentalStatusFilter == f.$1,
                        onTap: () => setState(() => _rentalStatusFilter = f.$1),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading && _rentals.isEmpty)
            const AppShimmerSkeleton(itemCount: 3)
          else if (_rentalsError != null && _rentals.isEmpty)
            AppErrorCard(message: _rentalsError!, onRetry: _load)
          else if (rentals.isEmpty)
            Container(
              key: _tourRentalContentKey,
              child: _EquipmentsEmptyState(
                icon: Icons.history_rounded,
                title: 'Belum ada riwayat sewa/pemakaian alat',
                subtitle:
                    (_rentalStatusFilter.isNotEmpty ||
                        _searchCtrl.text.isNotEmpty)
                    ? 'Tidak ditemukan riwayat yang sesuai filter saat ini.'
                    : 'Riwayat pemakaian alat proyek akan tercatat otomatis di sini.',
                onReset:
                    (_rentalStatusFilter.isNotEmpty ||
                        _searchCtrl.text.isNotEmpty)
                    ? () {
                        _searchCtrl.clear();
                        setState(() => _rentalStatusFilter = '');
                      }
                    : null,
              ),
            )
          else
            ...rentals.asMap().entries.map((entry) {
              final r = entry.value;
              final returned = _isRentalReturned(r);
              final badge = returned
                  ? const _EquipmentStatusStyle(
                      label: 'Dikembalikan',
                      textColor: Color(0xFF059669),
                      bgColor: Color(0xFFECFDF5),
                      borderColor: Color(0xFFA7F3D0),
                    )
                  : const _EquipmentStatusStyle(
                      label: 'Sedang Dipakai',
                      textColor: Color(0xFF1D4ED8),
                      bgColor: Color(0xFFEFF6FF),
                      borderColor: Color(0xFFBFDBFE),
                    );
              return Container(
                key: entry.key == 0 ? _tourRentalContentKey : null,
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
                    onTap: () => _openRentalDetailSheet(r),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  r.equipmentCode,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              _StatusPill(style: badge),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            r.equipmentName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Proyek: ${r.projectName}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _MetaChip(
                                icon: Icons.date_range_rounded,
                                label:
                                    '${AppFormatters.dateTimeIso(r.borrowedAt)} – ${(r.returnedAt ?? '').trim().isNotEmpty ? AppFormatters.dateTimeIso(r.returnedAt) : 'Aktif'}',
                              ),
                              _MetaChip(
                                icon: Icons.schedule_rounded,
                                label: '${r.daysBilled} hari',
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.dailyCostSnapshot > 0
                                      ? 'Tarif: ${AppFormatters.rupiah(r.dailyCostSnapshot)}/hari'
                                      : 'Aset Internal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.subtle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                r.totalCost > 0
                                    ? AppFormatters.rupiah(r.totalCost)
                                    : 'Pemakaian Internal',
                                style: TextStyle(
                                  fontSize: r.totalCost > 0 ? 13.5 : 12,
                                  fontWeight: FontWeight.w800,
                                  color: r.totalCost > 0
                                      ? const Color(0xFF1D4ED8)
                                      : AppColors.muted,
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
            }),
        ],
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

class _EquipmentStatusStyle {
  final String label;
  final Color textColor;
  final Color bgColor;
  final Color borderColor;

  const _EquipmentStatusStyle({
    required this.label,
    required this.textColor,
    required this.bgColor,
    required this.borderColor,
  });
}

class _StatusPill extends StatelessWidget {
  final _EquipmentStatusStyle style;

  const _StatusPill({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: style.bgColor,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: style.borderColor),
      ),
      child: Text(
        style.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: style.textColor,
        ),
      ),
    );
  }
}

class _SegmentedTabItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentedTabItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF1D4ED8) : Colors.white,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected
                  ? const Color(0xFF1D4ED8)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool boldValue;

  const _DetailInfoRow({
    required this.label,
    required this.value,
    this.boldValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
        const Text(
          ':  ',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: boldValue ? 13.5 : 12.5,
              fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
              color: boldValue ? const Color(0xFF1D4ED8) : AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _EquipmentsEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onReset;

  const _EquipmentsEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 26, color: const Color(0xFF1D4ED8)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          if (onReset != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onReset,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1D4ED8),
                side: const BorderSide(color: Color(0xFFBFDBFE)),
              ),
              child: const Text('Reset Filter'),
            ),
          ],
        ],
      ),
    );
  }
}

class _EquipmentCreateSheet extends StatefulWidget {
  final CreateEquipmentUseCase createUseCase;
  final String suggestedCode;
  final InputDecoration Function(String, {Widget? labelWidget}) decoBuilder;

  const _EquipmentCreateSheet({
    required this.createUseCase,
    required this.suggestedCode,
    required this.decoBuilder,
  });

  @override
  State<_EquipmentCreateSheet> createState() => _EquipmentCreateSheetState();
}

class _EquipmentCreateSheetState extends State<_EquipmentCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  String _initialStatus = 'tersedia';
  String _condition = 'Baik';
  bool _saving = false;
  String? _errorText;

  static const _initialStatusOptions = <(String, String)>[
    ('tersedia', 'Tersedia di Gudang'),
    ('diservis', 'Dalam Perbaikan (Servis)'),
  ];
  static const _conditionOptions = ['Baik', 'Perlu Perhatian', 'Rusak Ringan'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _qtyCtrl.dispose();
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
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;
    final brand = _brandCtrl.text.trim();
    final payload = <String, dynamic>{
      'code': widget.suggestedCode,
      'name': _nameCtrl.text.trim(),
      if (brand.isNotEmpty) 'brand': brand,
      'quantity': qty < 1 ? 1 : (qty > 50 ? 50 : qty),
      'status': _initialStatus,
      'condition': _condition,
      'daily_cost': 0,
    };
    try {
      final msg = await widget.createUseCase(payload);
      if (!mounted) return;
      Navigator.pop(
        context,
        msg.isNotEmpty ? msg : 'Alat berat berhasil didaftarkan.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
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
                  width: 40,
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
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.construction_rounded,
                      size: 18,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Daftarkan Alat Berat Baru',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('equipment_create_code_field'),
                initialValue: widget.suggestedCode,
                enabled: false,
                readOnly: true,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF475569),
                  letterSpacing: 0.6,
                ),
                decoration: widget
                    .decoBuilder('Kode Inventaris (Otomatis)')
                    .copyWith(
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        size: 17,
                        color: Color(0xFF64748B),
                      ),
                      helperText:
                          'Kode dibuat otomatis berurutan (EQ-0001, dst.) dan tidak dapat diubah.',
                      helperMaxLines: 2,
                    ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder(
                  'Nama Alat / Aset',
                  labelWidget: const _RequiredLabel('Nama Alat / Aset'),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      key: const Key('equipment_create_brand_field'),
                      controller: _brandCtrl,
                      decoration: widget
                          .decoBuilder('Merk (opsional)')
                          .copyWith(hintText: 'Mis. Komatsu, Honda'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: const Key('equipment_create_qty_field'),
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: widget
                          .decoBuilder(
                            'Jumlah Unit',
                            labelWidget: const _RequiredLabel('Jumlah Unit'),
                          )
                          .copyWith(hintText: '1 - 50'),
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null || n < 1) return 'Min. 1';
                        if (n > 50) return 'Maks. 50';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const _RequiredLabel('Status Awal'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _initialStatusOptions.map((opt) {
                  return _FilterPillButton(
                    label: opt.$2,
                    selected: _initialStatus == opt.$1,
                    onTap: () => setState(() => _initialStatus = opt.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const _RequiredLabel('Kondisi Fisik'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _conditionOptions.map((c) {
                  return _FilterPillButton(
                    label: c,
                    selected: _condition == c,
                    onTap: () => setState(() => _condition = c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Alat baru didaftarkan sebagai Aset Internal (tanpa tarif sewa). Tarif sewa harian dapat diatur saat alat dipinjam ke proyek.',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorText!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Menyimpan...' : 'Simpan Alat',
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

class _RequiredLabel extends StatelessWidget {
  final String text;

  const _RequiredLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        children: const [
          TextSpan(
            text: ' *',
            style: TextStyle(color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}

class _EquipmentStatusSheet extends StatefulWidget {
  final UpdateEquipmentStatusUseCase updateStatusUseCase;
  final EquipmentEntity equipment;
  final List<ProjectModel> projects;
  final InputDecoration Function(String, {Widget? labelWidget}) decoBuilder;

  const _EquipmentStatusSheet({
    required this.updateStatusUseCase,
    required this.equipment,
    required this.projects,
    required this.decoBuilder,
  });

  @override
  State<_EquipmentStatusSheet> createState() => _EquipmentStatusSheetState();
}

class _EquipmentStatusSheetState extends State<_EquipmentStatusSheet> {
  final _notesCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  late final List<ProjectModel> _effectiveProjects;
  late String _status;
  late String _condition;
  int? _projectId;
  bool _hasRate = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final eq = widget.equipment;
    _hasRate = eq.dailyCost > 0;
    if (_hasRate) {
      _rateCtrl.text = RupiahInputFormatter.formatDigits(
        '${eq.dailyCost.round()}',
      );
    }
    final list = List<ProjectModel>.from(widget.projects);
    if (eq.currentProjectId != null &&
        !list.any((p) => p.id == eq.currentProjectId)) {
      list.insert(
        0,
        ProjectModel(
          id: eq.currentProjectId!,
          code: (eq.projectLocation ?? '').isNotEmpty
              ? eq.projectLocation!
              : '#${eq.currentProjectId}',
          name: (eq.projectName ?? '').isNotEmpty
              ? eq.projectName!
              : 'Proyek Terkait',
          location: '',
          clientName: '-',
          progress: 0,
          status: 'aktif',
          manager: '-',
        ),
      );
    }
    _effectiveProjects = list;
    final allowedStatuses = [
      'tersedia',
      if (AccessControl.isOwner || eq.status == 'dipinjam') 'dipinjam',
      'diservis',
    ];
    _condition =
        const ['Baik', 'Perlu Perhatian', 'Rusak Ringan'].contains(eq.condition)
        ? eq.condition
        : 'Baik';
    _status = safeDropdownValue<String>(
      eq.status,
      allowedStatuses,
      fallback: 'tersedia',
    )!;
    _projectId = safeDropdownValue<int?>(
      eq.currentProjectId,
      _effectiveProjects.map((p) => p.id),
      fallback: _effectiveProjects.firstOrNull?.id,
    );
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({bool allowWithoutDp = false}) async {
    if (_status == 'dipinjam' && _projectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih proyek peminjam terlebih dahulu.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final double? borrowRate = _status == 'dipinjam'
        ? (_hasRate ? parseFlexibleAmount(_rateCtrl.text) : 0.0)
        : null;
    try {
      final msg = await widget.updateStatusUseCase(
        id: widget.equipment.id,
        status: _status,
        currentProjectId: _status == 'dipinjam' ? _projectId : null,
        dailyCost: borrowRate,
        condition: _condition,
        notes: _notesCtrl.text,
        allowWithoutDp: allowWithoutDp,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        msg.isNotEmpty ? msg : 'Status alat berhasil diperbarui.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final lower = e.message.toLowerCase();
      if (!allowWithoutDp &&
          e.statusCode == 422 &&
          AccessControl.isOwner &&
          (lower.contains('dp') ||
              lower.contains('pemasukan') ||
              lower.contains('uang'))) {
        setState(() => _saving = false);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dCtx) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Konfirmasi Peminjaman Tanpa DP',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: Text(
              '${e.message}\n\nLanjutkan peminjaman alat tanpa DP proyek?',
              style: const TextStyle(fontSize: 13, color: AppColors.ink),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dCtx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        );
        if (proceed == true && mounted) {
          await _submit(allowWithoutDp: true);
        }
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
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
    final eq = widget.equipment;
    final canBorrow = AccessControl.isOwner || eq.status == 'dipinjam';
    final statusOptions = <(String, String)>[
      ('tersedia', 'Tersedia'),
      if (canBorrow) ('dipinjam', 'Dipinjam Proyek'),
      ('diservis', 'Dalam Servis'),
    ];
    final safeStatus = safeDropdownValue<String>(
      _status,
      statusOptions.map((e) => e.$1),
      fallback: 'tersedia',
    )!;
    final safeProject = safeDropdownValue<int?>(
      _projectId,
      _effectiveProjects.map((p) => p.id),
      fallback: _effectiveProjects.firstOrNull?.id,
    );
    final closingActiveRental =
        eq.status.toLowerCase() == 'dipinjam' && safeStatus != 'dipinjam';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Ubah Status — ${eq.name}',
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${eq.code} · Tarif ${AppFormatters.rupiah(eq.dailyCost)}/hari',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            const Text(
              'Pilih Status Alat',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: statusOptions.map((opt) {
                return _FilterPillButton(
                  label: opt.$2,
                  selected: safeStatus == opt.$1,
                  onTap: () => setState(() => _status = opt.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: safeStatus == 'dipinjam'
                    ? AppColors.primarySoft
                    : (safeStatus == 'tersedia'
                          ? AppColors.successSoft
                          : AppColors.warningSoft),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                safeStatus == 'dipinjam'
                    ? 'Alat akan tercatat aktif di proyek yang dipilih.'
                    : (safeStatus == 'tersedia'
                          ? 'Alat kembali tersedia dan siap dikirim ke proyek lain.'
                          : 'Alat ditandai sedang diservis / dalam perbaikan.'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: safeStatus == 'dipinjam'
                      ? AppColors.primary
                      : (safeStatus == 'tersedia'
                            ? AppColors.success
                            : const Color(0xFF92400E)),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (safeStatus == 'dipinjam') ...[
                    const SizedBox(height: 12),
                    if (_effectiveProjects.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Text(
                          'Belum ada proyek aktif yang tersedia untuk peminjaman alat.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      )
                    else ...[
                      ModernSelectField<int?>(
                        label: 'Proyek Peminjam *',
                        hint: 'Pilih proyek tujuan',
                        icon: Icons.apartment_rounded,
                        value: safeProject,
                        options: _effectiveProjects
                            .map(
                              (p) => ModernSelectOption<int?>(
                                value: p.id,
                                label: p.name,
                                subtitle: p.code,
                                icon: Icons.apartment_rounded,
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _projectId = v),
                      ),
                      const SizedBox(height: 10),
                      Material(
                        color: const Color(0xFFF8FAFC),
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        child: SwitchListTile(
                          key: const Key('equipment_status_rate_toggle'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          activeTrackColor: const Color(0xFF1D4ED8),
                          title: const Text(
                            'Kenakan Tarif Sewa Harian?',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          subtitle: const Text(
                            'Matikan jika pemakaian aset internal tanpa biaya sewa',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                          value: _hasRate,
                          onChanged: (v) => setState(() => _hasRate = v),
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: _hasRate
                            ? Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: TextFormField(
                                  key: const Key('equipment_status_rate_field'),
                                  controller: _rateCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    RupiahInputFormatter(),
                                  ],
                                  decoration: widget
                                      .decoBuilder('Tarif Sewa / Hari (Rp)')
                                      .copyWith(
                                        prefixText: 'Rp ',
                                        helperText:
                                            'Otomatis dibebankan ke kas proyek saat alat dipinjam & dikembalikan.',
                                        helperMaxLines: 2,
                                      ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                  if (closingActiveRental) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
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
                              'Mengubah status ini akan menutup peminjaman proyek aktif dan mencatat tanggal kembali alat.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Kondisi Fisik Terkini',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: const ['Baik', 'Perlu Perhatian', 'Rusak Ringan']
                  .map(
                    (condition) => ChoiceChip(
                      label: Text(condition, style: TextStyle(fontSize: 11.5)),
                      selected: _condition == condition,
                      onSelected: (_) => setState(() => _condition = condition),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration: widget.decoBuilder('Catatan (opsional)'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : () => _submit(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _saving ? 'Memperbarui...' : 'Perbarui Status',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentEditSheet extends StatefulWidget {
  final UpdateEquipmentDetailsUseCase updateDetailsUseCase;
  final EquipmentEntity equipment;
  final InputDecoration Function(String, {Widget? labelWidget}) decoBuilder;

  const _EquipmentEditSheet({
    required this.updateDetailsUseCase,
    required this.equipment,
    required this.decoBuilder,
  });

  @override
  State<_EquipmentEditSheet> createState() => _EquipmentEditSheetState();
}

class _EquipmentEditSheetState extends State<_EquipmentEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _rateCtrl;
  late String _condition;
  late bool _hasRate;
  bool _saving = false;
  String? _errorText;

  static const _conditionOptions = ['Baik', 'Perlu Perhatian', 'Rusak Ringan'];

  @override
  void initState() {
    super.initState();
    final eq = widget.equipment;
    _nameCtrl = TextEditingController(text: eq.name);
    _brandCtrl = TextEditingController(text: eq.brand ?? '');
    _hasRate = eq.dailyCost > 0;
    _rateCtrl = TextEditingController(
      text: _hasRate
          ? RupiahInputFormatter.formatDigits('${eq.dailyCost.round()}')
          : '',
    );
    _condition = _conditionOptions.contains(eq.condition)
        ? eq.condition
        : 'Baik';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _rateCtrl.dispose();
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
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final brand = _brandCtrl.text.trim();
    final payload = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'brand': brand.isNotEmpty ? brand : null,
      'code': widget.equipment.code,
      'condition': _condition,
      'daily_cost': _hasRate ? parseFlexibleAmount(_rateCtrl.text) : 0,
    };
    try {
      final msg = await widget.updateDetailsUseCase(
        id: widget.equipment.id,
        payload: payload,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        msg.isNotEmpty ? msg : 'Detail alat berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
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
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Edit Info Alat — ${widget.equipment.code}',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder(
                  'Nama Alat / Aset',
                  labelWidget: const _RequiredLabel('Nama Alat / Aset'),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _brandCtrl,
                decoration: widget
                    .decoBuilder('Merk (opsional)')
                    .copyWith(hintText: 'Mis. Komatsu, Honda'),
              ),
              const SizedBox(height: 12),
              const _RequiredLabel('Kondisi Fisik'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _conditionOptions.map((c) {
                  return _FilterPillButton(
                    label: c,
                    selected: _condition == c,
                    onTap: () => setState(() => _condition = c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Material(
                color: const Color(0xFFF8FAFC),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  activeTrackColor: const Color(0xFF1D4ED8),
                  title: const Text(
                    'Kenakan Tarif Sewa Harian?',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  value: _hasRate,
                  onChanged: (v) => setState(() => _hasRate = v),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: _hasRate
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: TextFormField(
                          controller: _rateCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            RupiahInputFormatter(),
                          ],
                          decoration: widget
                              .decoBuilder('Tarif Sewa / Hari (Rp)')
                              .copyWith(prefixText: 'Rp '),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Menyimpan...' : 'Simpan Detail',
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

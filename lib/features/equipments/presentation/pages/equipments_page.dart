import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/equipment_entity.dart';
import '../../domain/entities/equipment_rental_entity.dart';
import '../../domain/use_cases/create_equipment_use_case.dart';
import '../../domain/use_cases/get_equipment_rentals_use_case.dart';
import '../../domain/use_cases/get_equipments_use_case.dart';
import '../../domain/use_cases/update_equipment_status_use_case.dart';
import '../blocs/equipments_bloc.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/equipments_repository.dart';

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

  List<EquipmentEntity> _equipments = const [];
  List<EquipmentRentalEntity> _rentals = const [];
  String _statusFilter = '';
  bool _loading = true;
  bool _fromCache = false;
  String? _error;
  String? _rentalsError;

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
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _rentalsError = null;
    });
    final result = await _bloc.load(
      status: _statusFilter,
      search: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _equipments = result.equipments;
      _rentals = result.rentals;
      _fromCache = result.fromCache;
      _error = result.error;
      _rentalsError = result.rentalsError;
      _loading = result.loading;
    });
  }

  Future<void> _openCreateModal() async {
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EquipmentCreateSheet(
        createUseCase: CreateEquipmentUseCase(_repo),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(
      AppPermissions.equipmentsCreate,
    );
    final canEdit = AccessControl.canPermission(AppPermissions.equipmentsEdit);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Alat Berat & Aset',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (canCreate)
            IconButton(
              icon: const Icon(Icons.add_rounded, color: AppColors.primary),
              tooltip: 'Tambah Alat',
              onPressed: () => _openCreateModal(),
            ),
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
            Tab(text: 'Inventaris Alat'),
            Tab(text: 'Riwayat Sewa'),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineSyncBanner(),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [_buildListTab(canEdit), _buildRentalsTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTab(bool canEdit) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _load(),
            decoration: _deco('Cari nama atau kode alat...').copyWith(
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
              children:
                  [
                    ('', 'Semua'),
                    ('tersedia', 'Tersedia'),
                    ('dipinjam', 'Dipinjam'),
                    ('diservis', 'Diservis'),
                  ].map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        selected: _statusFilter == f.$1,
                        onSelected: (_) {
                          setState(() => _statusFilter = f.$1);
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
          if (_loading && _equipments.isEmpty)
            const AppLoadingSkeleton(itemCount: 4)
          else if (_error != null && _equipments.isEmpty)
            AppErrorCard(message: _error!, onRetry: _load)
          else
            ..._equipments.map((eq) {
              final Color color = switch (eq.status) {
                'tersedia' => AppColors.success,
                'dipinjam' => AppColors.primary,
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
                            eq.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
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
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              eq.status.toUpperCase(),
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
                      eq.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kondisi: ${eq.condition} · Tarif: ${AppFormatters.rupiah(eq.dailyCost)}/hari',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    if ((eq.projectName ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Dipakai proyek: ${eq.projectName}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                    if (canEdit)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _changeStatus(eq),
                          child: const Text(
                            'Ubah Status / Lokasi',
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

  Widget _buildRentalsTab() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_rentalsError != null && _rentals.isEmpty)
            AppErrorCard(message: _rentalsError!, onRetry: _load)
          else if (_rentals.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada riwayat sewa/pemakaian alat.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._rentals.map(
              (r) => Container(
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
                      '${r.equipmentName} (${r.equipmentCode})',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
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
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r.daysBilled} hari · ${r.returnStatus.isNotEmpty ? r.returnStatus : 'Aktif'}',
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
                            AppFormatters.rupiah(r.totalCost),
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

class _EquipmentCreateSheet extends StatefulWidget {
  final CreateEquipmentUseCase createUseCase;
  final InputDecoration Function(String) decoBuilder;

  const _EquipmentCreateSheet({
    required this.createUseCase,
    required this.decoBuilder,
  });

  @override
  State<_EquipmentCreateSheet> createState() => _EquipmentCreateSheetState();
}

class _EquipmentCreateSheetState extends State<_EquipmentCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _condCtrl = TextEditingController(text: 'Baik');
  final _costCtrl = TextEditingController(text: '0');
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _condCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final payload = {
      'code': _codeCtrl.text.trim().toUpperCase(),
      'name': _nameCtrl.text.trim(),
      'condition': _condCtrl.text.trim(),
      'daily_cost': num.tryParse(_costCtrl.text.trim()) ?? 0,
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
                'Daftarkan Alat Berat',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _codeCtrl,
                decoration: widget.decoBuilder(
                  'Kode Inventaris (mis. EXC-010)',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decoBuilder('Nama Alat / Aset'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _condCtrl,
                      decoration: widget.decoBuilder('Kondisi Fisik'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _costCtrl,
                      keyboardType: TextInputType.number,
                      decoration: widget.decoBuilder('Biaya Sewa / Hari (Rp)'),
                    ),
                  ),
                ],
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
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan Alat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EquipmentStatusSheet extends StatefulWidget {
  final UpdateEquipmentStatusUseCase updateStatusUseCase;
  final EquipmentEntity equipment;
  final List<ProjectModel> projects;
  final InputDecoration Function(String) decoBuilder;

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
  late final List<ProjectModel> _effectiveProjects;
  late String _status;
  int? _projectId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final eq = widget.equipment;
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
    try {
      final msg = await widget.updateStatusUseCase(
        id: widget.equipment.id,
        status: _status,
        currentProjectId: _status == 'dipinjam' ? _projectId : null,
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
            title: const Text('Konfirmasi Owner'),
            content: Text(
              '${e.message}\n\nLanjutkan peminjaman alat tanpa DP proyek?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dCtx, true),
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
      ('diservis', 'Dalam Perawatan / Servis'),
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

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ubah Status — ${eq.name}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: safeStatus,
              decoration: widget.decoBuilder('Status'),
              items: statusOptions
                  .map(
                    (opt) => DropdownMenuItem(
                      value: opt.$1,
                      child: Text(
                        opt.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            if (_status == 'dipinjam' && _effectiveProjects.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: safeProject,
                isExpanded: true,
                decoration: widget.decoBuilder('Proyek Peminjam'),
                items: _effectiveProjects
                    .map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _projectId = v),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: widget.decoBuilder('Catatan (opsional)'),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : () => _submit(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                child: Text(_saving ? 'Memperbarui...' : 'Perbarui Status'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

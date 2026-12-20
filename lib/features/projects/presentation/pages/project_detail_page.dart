import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/projects_repository.dart';
import '../../domain/entities/project_entity.dart';

/// Halaman penuh Detail Proyek (4 tab fokus setara web: Ringkasan, Keuangan, Material & Alat, Dokumen).
/// Tab & angka keuangan otomatis disembunyikan bila pengguna tidak memiliki izin `finance.view`.
class ProjectDetailPage extends StatefulWidget {
  final ProjectEntity project;
  final ProjectsRepository? repository;

  const ProjectDetailPage({
    super.key,
    required this.project,
    this.repository,
  });

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  late final ProjectsRepository _repo;
  late Future<Map<String, dynamic>> _detailFuture;
  late String _currentStatus;
  bool _updatingStatus = false;
  int _selectedTabIndex = 0;
  int _tabDirection = 1;

  bool get _canViewFinance =>
      AccessControl.canPermission(AppPermissions.financeView);

  bool get _canEditProject =>
      AccessControl.canPermission(AppPermissions.projectsEdit);

  static const _statusOptions = <(String, String)>[
    ('perencanaan', 'Perencanaan'),
    ('aktif', 'Aktif'),
    ('tertunda', 'Tertunda'),
    ('selesai', 'Selesai'),
  ];

  String _statusLabelFor(String status) {
    for (final opt in _statusOptions) {
      if (opt.$1 == status.toLowerCase()) return opt.$2;
    }
    return status;
  }

  List<({String key, String label, IconData icon})> get _tabs => [
    (key: 'ringkasan', label: 'Ringkasan', icon: Icons.info_outline_rounded),
    if (_canViewFinance)
      (
        key: 'keuangan',
        label: 'Keuangan',
        icon: Icons.account_balance_wallet_outlined,
      ),
    (
      key: 'material',
      label: 'Material & Alat',
      icon: Icons.inventory_2_outlined,
    ),
    (key: 'dokumen', label: 'Dokumen', icon: Icons.folder_open_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? ProjectsRepository();
    _currentStatus = widget.project.status.toLowerCase();
    _detailFuture = _repo.fetchProjectDetail(widget.project.id);
  }

  Future<void> _changeStatus(String nextStatus) async {
    if (_updatingStatus || nextStatus == _currentStatus) return;
    final prevStatus = _currentStatus;
    setState(() {
      _currentStatus = nextStatus;
      _updatingStatus = true;
    });
    try {
      final saved = await _repo.updateProjectStatus(
        widget.project.id,
        nextStatus,
      );
      if (!mounted) return;
      setState(() => _currentStatus = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status proyek diubah menjadi ${_statusLabelFor(saved)}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _currentStatus = prevStatus);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengubah status proyek. Coba lagi nanti.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  Future<void> _reload() async {
    final next = _repo.fetchProjectDetail(widget.project.id);
    setState(() => _detailFuture = next);
    try {
      await next;
    } catch (_) {}
  }

  void _selectTab(int idx) {
    if (idx == _selectedTabIndex) return;
    setState(() {
      _tabDirection = idx >= _selectedTabIndex ? 1 : -1;
      _selectedTabIndex = idx;
    });
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'aktif':
        return AppColors.primary;
      case 'selesai':
        return const Color(0xFF059669);
      case 'tertunda':
        return const Color(0xFFD97706);
      default:
        return AppColors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final statusColor = _statusColor(_currentStatus);
    final tabs = _tabs;
    final safeIdx = _selectedTabIndex.clamp(0, tabs.length - 1);
    final activeKey = tabs[safeIdx].key;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: p.code,
              title: p.name,
              backButtonKey: const Key('project_detail_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
              trailing: SpringPressButton(
                borderRadius: BorderRadius.circular(12),
                onTap: _reload,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.primary,
                    size: 19,
                  ),
                ),
              ),
            ),
            // Tab Bar horizontal bergaya pill modern
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      SpringPressButton(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _selectTab(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: AppMotion.easeOut,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: safeIdx == i
                                ? AppColors.primary
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: safeIdx == i
                                  ? AppColors.primary
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                tabs[i].icon,
                                size: 15,
                                color: safeIdx == i
                                    ? Colors.white
                                    : AppColors.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                tabs[i].label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: safeIdx == i
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _reload,
                child: FutureBuilder<Map<String, dynamic>>(
                  future: _detailFuture,
                  builder: (ctx, snap) {
                    final data = snap.data;
                    final loading =
                        snap.connectionState == ConnectionState.waiting &&
                        data == null;
                    final errorMsg = snap.hasError
                        ? 'Gagal memuat detail proyek. Tarik ke bawah untuk mencoba lagi.'
                        : null;

                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        14,
                        16,
                        MediaQuery.paddingOf(context).bottom + 28,
                      ),
                      children: [
                        // Banner peringatan status proyek (Perencanaan / Tertunda)
                        if (_currentStatus == 'perencanaan') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFD97706),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Proyek Masih Perencanaan — Input progres, pengajuan material, dan sewa alat dikunci hingga status diubah ke Aktif.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (_currentStatus == 'tertunda') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFECDD3),
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.pause_circle_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFE11D48),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Proyek Sedang Tertunda — Input progres dan pengajuan dihentikan sementara. Disarankan menarik alat berat yang masih terpasang.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF9F1239),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Kartu Identitas & Progres (selalu terlihat di atas tab)
                        _ProjectHeaderCard(
                          project: p,
                          currentStatus: _currentStatus,
                          statusLabel: _statusLabelFor(_currentStatus),
                          statusColor: statusColor,
                          canEditStatus: _canEditProject && !_updatingStatus,
                          statusOptions: _statusOptions,
                          onStatusChanged: _changeStatus,
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: AppMotion.easeOut,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, anim) {
                            final isIncoming =
                                child.key == ValueKey('proj_detail_$activeKey');
                            final offsetTween = Tween<Offset>(
                              begin: Offset(
                                isIncoming
                                    ? 0.14 * _tabDirection
                                    : -0.14 * _tabDirection,
                                0,
                              ),
                              end: Offset.zero,
                            );
                            return FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: offsetTween.animate(anim),
                                child: child,
                              ),
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey('proj_detail_$activeKey'),
                            child: _buildTabBody(
                              activeKey: activeKey,
                              data: data,
                              loading: loading,
                              errorMsg: errorMsg,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBody({
    required String activeKey,
    required Map<String, dynamic>? data,
    required bool loading,
    required String? errorMsg,
  }) {
    if (errorMsg != null) {
      return _SimpleDetailCard(
        icon: Icons.error_outline_rounded,
        title: 'Gagal Memuat Data',
        child: Text(
          errorMsg,
          style: const TextStyle(fontSize: 12.5, color: AppColors.danger),
        ),
      );
    }

    switch (activeKey) {
      case 'keuangan':
        return _buildFinanceTab(data, loading);
      case 'material':
        return _buildMaterialAndEquipmentTab(data, loading);
      case 'dokumen':
        return _buildDocumentsTab(data, loading);
      default:
        return _buildSummaryTab(data);
    }
  }

  Widget _buildSummaryTab(Map<String, dynamic>? data) {
    final p = widget.project;
    final descriptionText = (data?['description'] ?? '').toString().trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canViewFinance && p.hasFinanceData) ...[
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              _MiniMetricTile(
                label: 'Nilai Kontrak',
                value: AppFormatters.rupiah(p.contractValue),
                color: AppColors.ink,
              ),
              _MiniMetricTile(
                label: 'Anggaran (RAB)',
                value: AppFormatters.rupiah(p.budget),
                color: AppColors.primary,
              ),
              _MiniMetricTile(
                label: 'Pengeluaran',
                value: AppFormatters.rupiah(p.spent),
                color: AppColors.danger,
              ),
              _MiniMetricTile(
                label: 'Sisa Anggaran',
                value: AppFormatters.rupiah(p.remainingBudget),
                color: const Color(0xFF059669),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _SimpleDetailCard(
          icon: Icons.business_outlined,
          title: 'Informasi Umum Proyek',
          child: Column(
            children: [
              _infoRow('Klien', p.clientName.isNotEmpty ? p.clientName : '-'),
              _infoRow('Penanggung Jawab', p.manager.isNotEmpty ? p.manager : '-'),
              _infoRow('Lokasi', p.location.isNotEmpty ? p.location : '-'),
              _infoRow('Tanggal Mulai', AppFormatters.dateShort(p.startDate)),
              _infoRow('Target Selesai', AppFormatters.dateShort(p.endDate)),
              _infoRow(
                'Status',
                p.statusLabel.isNotEmpty ? p.statusLabel : p.status,
              ),
            ],
          ),
        ),
        if (descriptionText.isNotEmpty) ...[
          const SizedBox(height: 12),
          _SimpleDetailCard(
            icon: Icons.notes_rounded,
            title: 'Catatan / Deskripsi Proyek',
            child: Text(
              descriptionText,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFinanceTab(Map<String, dynamic>? data, bool loading) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final transactions = (data?['transactions'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    return _SimpleDetailCard(
      icon: Icons.receipt_long_rounded,
      title: 'Riwayat Transaksi Proyek (${transactions.length})',
      child: transactions.isEmpty
          ? const _EmptyTabNotice(
              icon: Icons.receipt_long_outlined,
              text: 'Belum ada transaksi kas untuk proyek ini.',
            )
          : Column(
              children: transactions.map((t) {
                final isExpense = (t['type'] ?? '').toString() == 'expense';
                final amount = (t['amount'] is num)
                    ? (t['amount'] as num).toDouble()
                    : double.tryParse('${t['amount'] ?? 0}') ?? 0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${t['description'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${t['category'] ?? 'Umum'} · ${t['date'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isExpense ? '-' : '+'} ${AppFormatters.rupiah(amount)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isExpense
                              ? AppColors.danger
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildMaterialAndEquipmentTab(
    Map<String, dynamic>? data,
    bool loading,
  ) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final materials = (data?['materials'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final rentals = (data?['equipment_rentals'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final equipment = rentals.isNotEmpty
        ? rentals
        : (data?['equipment'] as List? ?? const [])
            .whereType<Map>()
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SimpleDetailCard(
          icon: Icons.inventory_2_outlined,
          title: 'Material Proyek (${materials.length})',
          child: materials.isEmpty
              ? const _EmptyTabNotice(
                  icon: Icons.inventory_2_outlined,
                  text: 'Belum ada catatan material untuk proyek ini.',
                )
              : Column(
                  children: materials.map((m) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${m['material_name'] ?? m['name'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${m['stock'] ?? m['quantity'] ?? 0} ${m['unit'] ?? m['material_unit'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 12),
        _SimpleDetailCard(
          icon: Icons.precision_manufacturing_outlined,
          title: 'Alat Berat Terpasang (${equipment.length})',
          child: equipment.isEmpty
              ? const _EmptyTabNotice(
                  icon: Icons.local_shipping_outlined,
                  text: 'Belum ada alat berat yang terpasang di proyek ini.',
                )
              : Column(
                  children: equipment.map((eq) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${eq['name'] ?? '-'} (${eq['code'] ?? ''})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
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
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${eq['status'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildDocumentsTab(Map<String, dynamic>? data, bool loading) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final documents = (data?['documents'] as List? ?? const [])
        .whereType<Map>()
        .toList();

    return _SimpleDetailCard(
      icon: Icons.folder_open_rounded,
      title: 'Dokumen & Berkas Proyek (${documents.length})',
      child: documents.isEmpty
          ? const _EmptyTabNotice(
              icon: Icons.folder_off_outlined,
              text: 'Belum ada dokumen yang diunggah untuk proyek ini.',
            )
          : Column(
              children: documents.map((d) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${d['name'] ?? d['title'] ?? '-'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              '${d['category'] ?? 'Umum'}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectHeaderCard extends StatelessWidget {
  final ProjectEntity project;
  final String currentStatus;
  final String statusLabel;
  final Color statusColor;
  final bool canEditStatus;
  final List<(String, String)> statusOptions;
  final ValueChanged<String> onStatusChanged;

  const _ProjectHeaderCard({
    required this.project,
    required this.currentStatus,
    required this.statusLabel,
    required this.statusColor,
    required this.canEditStatus,
    required this.statusOptions,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final progressVal = (project.progress / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  project.code,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (canEditStatus)
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: statusOptions.any((o) => o.$1 == currentStatus)
                          ? currentStatus
                          : 'aktif',
                      isDense: true,
                      borderRadius: BorderRadius.circular(12),
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: statusColor,
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                      onChanged: (v) {
                        if (v != null) onStatusChanged(v);
                      },
                      items: statusOptions
                          .map(
                            (o) => DropdownMenuItem<String>(
                              value: o.$1,
                              child: Text(o.$2),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              const Spacer(),
              Text(
                '${project.progress.toInt()}%',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progressVal,
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimpleDetailCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SimpleDetailCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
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
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MiniMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTabNotice extends StatelessWidget {
  final IconData icon;
  final String text;

  const _EmptyTabNotice({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: const Color(0xFFCBD5E1)),
            const SizedBox(height: 6),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

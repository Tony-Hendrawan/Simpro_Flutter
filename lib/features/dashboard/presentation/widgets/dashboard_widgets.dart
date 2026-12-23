import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../clients/presentation/pages/clients_page.dart';
import '../../../documents/presentation/pages/documents_page.dart';
import '../../../equipments/presentation/pages/equipments_page.dart';
import '../../../finance/presentation/pages/finance_page.dart';
import '../../../invoices/presentation/pages/invoices_page.dart';
import '../../../material_requests/presentation/pages/material_requests_page.dart';
import '../../../materials/presentation/pages/materials_page.dart';
import '../../../progress/presentation/pages/progress_report_page.dart';
import '../../../projects/presentation/pages/projects_page.dart';
import '../../../reports/presentation/pages/reports_export_page.dart';
import '../../../settings/presentation/pages/database_backup_page.dart';
import '../../../settings/presentation/pages/system_settings_page.dart';
import '../../../surveys/presentation/pages/survey_approvals_page.dart';
import '../../../surveys/presentation/pages/survey_submission_page.dart';
import '../../../surveys/presentation/pages/surveys_page.dart';
import '../../../users/presentation/pages/users_management_page.dart';
import '../../data/data_sources/dashboard_remote_data_source.dart';
import '../../domain/entities/dashboard_summary.dart';

import 'dashboard_bottom_nav.dart';

/// Menampilkan sheet filter & pencarian aktivitas dashboard dengan animasi halus.
void showDashboardActivitiesFilterSheet(
  BuildContext context,
  List<DashboardActivityItem> initialItems,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 380),
      reverseDuration: Duration(milliseconds: 280),
      curve: Curves.easeOutQuart,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ActivitiesFilterSheet(initialItems: initialItems),
  );
}

class _ActivitiesFilterSheet extends StatefulWidget {
  final List<DashboardActivityItem> initialItems;

  const _ActivitiesFilterSheet({required this.initialItems});

  @override
  State<_ActivitiesFilterSheet> createState() => _ActivitiesFilterSheetState();
}

class _ActivitiesFilterSheetState extends State<_ActivitiesFilterSheet> {
  final _ds = const DashboardRemoteDataSource();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  late List<DashboardActivityItem> _items;
  String _selectedCategory = 'all';
  String _selectedSort = 'latest';
  String _selectedPeriod = 'all';
  int _page = 1;
  bool _hasMore = false;
  bool _loading = false;
  String? _errorMsg;

  static const List<({String id, String label})> _sortOptions = [
    (id: 'latest', label: 'Terbaru'),
    (id: 'oldest', label: 'Terlama'),
  ];

  static const List<({String id, String label})> _periodOptions = [
    (id: 'all', label: 'Semua Waktu'),
    (id: 'today', label: 'Hari Ini'),
    (id: '7d', label: '7 Hari'),
    (id: '30d', label: '30 Hari'),
  ];

  static const List<({String id, String label})> _categoryOptions = [
    (id: 'all', label: 'Semua'),
    (id: 'operasional', label: 'Operasional'),
    (id: 'akses', label: 'Akses & Sistem'),
  ];

  bool get _isSystemAdmin {
    if (!AppServices.isInitialized) return false;
    final role =
        AppServices.instance.currentUserNotifier.value?.role
            .trim()
            .toLowerCase() ??
        '';
    return role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    _items = _filterLocalItems();
    _fetch(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<DashboardActivityItem> _filterLocalItems() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final now = DateTime.now();
    final filtered = widget.initialItems.where((act) {
      if (_selectedCategory != 'all' &&
          act.simpleCategory != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        final display = act.displayAction(showIpAddress: _isSystemAdmin);
        final hay = '${act.user} $display ${act.target}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (_selectedPeriod != 'all' && act.createdAt != null) {
        final dt = DateTime.tryParse(act.createdAt!)?.toLocal();
        if (dt != null) {
          if (_selectedPeriod == 'today') {
            final startOfDay = DateTime(now.year, now.month, now.day);
            if (dt.isBefore(startOfDay)) return false;
          } else if (_selectedPeriod == '7d') {
            if (dt.isBefore(now.subtract(const Duration(days: 7)))) {
              return false;
            }
          } else if (_selectedPeriod == '30d') {
            if (dt.isBefore(now.subtract(const Duration(days: 30)))) {
              return false;
            }
          }
        }
      }
      return true;
    }).toList();

    if (_selectedSort == 'oldest') {
      filtered.sort((a, b) => a.id.compareTo(b.id));
    }
    return filtered;
  }

  bool get _hasActiveFilters =>
      _searchCtrl.text.trim().isNotEmpty ||
      _selectedCategory != 'all' ||
      _selectedSort != 'latest' ||
      _selectedPeriod != 'all';

  void _resetFilters() {
    _debounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _selectedCategory = 'all';
      _selectedSort = 'latest';
      _selectedPeriod = 'all';
      _items = _filterLocalItems();
    });
    _fetch(reset: true);
  }

  void _onSearchChanged(String _) {
    setState(() => _items = _filterLocalItems());
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _fetch(reset: true);
    });
  }

  Future<void> _fetch({bool reset = false}) async {
    final targetPage = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final res = await _ds.fetchActivities(
        search: _searchCtrl.text,
        target: 'all',
        sort: _selectedSort,
        period: _selectedPeriod,
        page: targetPage,
      );
      if (!mounted) return;
      final fetched = _selectedCategory == 'all'
          ? res.items
          : res.items
                .where((a) => a.simpleCategory == _selectedCategory)
                .toList();
      setState(() {
        _page = targetPage;
        _items = reset ? fetched : [..._items, ...fetched];
        _hasMore = res.hasMore;
        _loading = false;
        _errorMsg = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (reset) {
          _page = 1;
          _items = _filterLocalItems();
          _hasMore = false;
        }
        _errorMsg = 'Gagal memuat aktivitas server.';
        _loading = false;
      });
    }
  }

  List<Widget> _buildHeaderAndFilters() {
    return [
      Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          const Expanded(
            child: Text(
              'Filter Aktivitas Sistem',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
          if (_hasActiveFilters)
            TextButton(
              onPressed: _resetFilters,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Reset',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          if (_loading) ...[
            const SizedBox(width: 8),
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _searchCtrl,
        onChanged: _onSearchChanged,
        onSubmitted: (_) => _fetch(reset: true),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Cari user, proyek, atau aktivitas...',
          hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.subtle),
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () {
                    _debounce?.cancel();
                    _searchCtrl.clear();
                    setState(() => _items = _filterLocalItems());
                    _fetch(reset: true);
                  },
                )
              : null,
          isDense: true,
          filled: true,
          fillColor: AppColors.background,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
      const SizedBox(height: 12),
      // Baris 1: Kategori Sederhana (Semua / Operasional / Akses & Sistem)
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _categoryOptions.map((cat) {
            final selected = _selectedCategory == cat.id;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.background,
                side: BorderSide(
                  color: selected ? AppColors.primary : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                label: Text(
                  cat.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                ),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _selectedCategory = cat.id;
                    _items = _filterLocalItems();
                  });
                  _fetch(reset: true);
                },
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 8),
      // Baris 2: Urutan & Periode ringkas
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final opt in _sortOptions)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppColors.primarySoft,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color: _selectedSort == opt.id
                        ? const Color(0xFFBFDBFE)
                        : AppColors.border,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  label: Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: _selectedSort == opt.id
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedSort == opt.id
                          ? AppColors.primary
                          : AppColors.muted,
                    ),
                  ),
                  selected: _selectedSort == opt.id,
                  onSelected: (_) {
                    setState(() {
                      _selectedSort = opt.id;
                      _items = _filterLocalItems();
                    });
                    _fetch(reset: true);
                  },
                ),
              ),
            const SizedBox(width: 4),
            for (final per in _periodOptions)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppColors.primarySoft,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color: _selectedPeriod == per.id
                        ? const Color(0xFFBFDBFE)
                        : AppColors.border,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  label: Text(
                    per.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: _selectedPeriod == per.id
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedPeriod == per.id
                          ? AppColors.primary
                          : AppColors.muted,
                    ),
                  ),
                  selected: _selectedPeriod == per.id,
                  onSelected: (_) {
                    setState(() {
                      _selectedPeriod = per.id;
                      _items = _filterLocalItems();
                    });
                    _fetch(reset: true);
                  },
                ),
              ),
          ],
        ),
      ),
      if (_errorMsg != null) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECDD3)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 16,
                color: AppColors.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _errorMsg!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.ink),
                ),
              ),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => _fetch(reset: _items.isEmpty),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Coba Lagi',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _buildActivityTile(DashboardActivityItem act) {
    final isAkses = act.simpleCategory == 'akses';
    final accentColor = isAkses ? const Color(0xFF4F46E5) : AppColors.primary;
    final cleanUser = act.user.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
    final formattedAction = act.displayAction(showIpAddress: _isSystemAdmin);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isAkses
                  ? Icons.verified_user_outlined
                  : Icons.work_outline_rounded,
              size: 17,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        cleanUser.isEmpty ? act.user : cleanUser,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      act.timeAgo,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.subtle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  formattedAction,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    isAkses ? 'Akses & Sistem' : 'Operasional',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollCtrl) {
        final bottomInset = MediaQuery.of(context).viewInsets.bottom;
        final headerControls = _buildHeaderAndFilters();
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Bila layar pendek atau keyboard terbuka, gabungkan header dan daftar agar bebas overflow.
              if (constraints.maxHeight < 420) {
                return ListView(
                  controller: scrollCtrl,
                  children: [
                    ...headerControls,
                    const SizedBox(height: 12),
                    if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'Belum ada aktivitas yang cocok dengan filter ini.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      )
                    else ...[
                      for (var i = 0; i < _items.length; i++) ...[
                        _buildActivityTile(_items[i]),
                        if (i < _items.length - 1 || _hasMore)
                          const Divider(height: 16, color: AppColors.border),
                      ],
                      if (_hasMore)
                        Center(
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => _fetch(reset: false),
                            child: const Text(
                              'Tampilkan Lebih Banyak',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...headerControls,
                  const SizedBox(height: 12),
                  Expanded(
                    child: _items.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada aktivitas yang cocok dengan filter ini.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: _items.length + (_hasMore ? 1 : 0),
                            separatorBuilder: (context, index) => const Divider(
                              height: 16,
                              color: AppColors.border,
                            ),
                            itemBuilder: (context, index) {
                              if (index == _items.length) {
                                return Center(
                                  child: TextButton(
                                    onPressed: _loading
                                        ? null
                                        : () => _fetch(reset: false),
                                    child: const Text(
                                      'Tampilkan Lebih Banyak',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                );
                              }
                              return _buildActivityTile(_items[index]);
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// Ikon vektor modern (Solar Bold Duotone SVG) dengan fallback Material Icon.
class AppModuleIcon extends StatelessWidget {
  final String svgAsset;
  final IconData fallbackIcon;
  final Color color;
  final double size;

  const AppModuleIcon({
    super.key,
    required this.svgAsset,
    required this.fallbackIcon,
    required this.color,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      svgAsset,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      placeholderBuilder: (_) => Icon(fallbackIcon, size: size, color: color),
    );
  }
}

/// Model satu item navigasi modul berbasis permission RBAC SIMPRO.
class AppModuleDestination {
  final String label;
  final String shortLabel;
  final String subtitle;
  final IconData icon;
  final String svgAsset;
  final Color accentColor;
  final String? permission;
  final String? alternatePermission;
  final bool ownerOnly;
  final bool settingsAccess;
  final String route;

  const AppModuleDestination({
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.icon,
    required this.svgAsset,
    this.accentColor = AppColors.primary,
    this.permission,
    this.alternatePermission,
    this.ownerOnly = false,
    this.settingsAccess = false,
    required this.route,
  });

  bool isAccessibleBy(Object? roleOrUser) {
    return AccessControl.canAccessModule(
          roleOrUser,
          permission,
          ownerOnly: ownerOnly,
          settingsAccess: settingsAccess,
        ) ||
        (alternatePermission != null &&
            AccessControl.canAccessModule(
              roleOrUser,
              alternatePermission,
              ownerOnly: ownerOnly,
              settingsAccess: settingsAccess,
            ));
  }
}

/// Kelompok modul layanan SIMPRO pada Dashboard & Tab Modul.
class AppModuleSection {
  final String title;
  final List<AppModuleDestination> items;

  const AppModuleSection({required this.title, required this.items});
}

/// Katalog tunggal seluruh halaman layanan yang disaring oleh [AccessControl].
const List<AppModuleSection> appModuleCatalog = [
  AppModuleSection(
    title: 'Operasional Proyek',
    items: [
      AppModuleDestination(
        label: 'Daftar Proyek',
        shortLabel: 'Proyek',
        subtitle: 'Progres, jadwal & detail pekerjaan',
        icon: Icons.apartment_rounded,
        svgAsset: 'assets/icons/projects.svg',
        accentColor: Color(0xFF1D4ED8),
        permission: AppPermissions.projectsView,
        route: ProjectsPage.routeName,
      ),
      AppModuleDestination(
        label: 'Laporan Progres Lapangan',
        shortLabel: 'Progres',
        subtitle: 'Catat progres fisik & foto (Offline-ready)',
        icon: Icons.trending_up_rounded,
        svgAsset: 'assets/icons/progress.svg',
        accentColor: Color(0xFF0284C7),
        permission: AppPermissions.progressView,
        route: ProgressReportPage.routeName,
      ),
      AppModuleDestination(
        label: 'Survei Lokasi',
        shortLabel: 'Survei',
        subtitle: 'Daftar, revisi & pengajuan survei lokasi',
        icon: Icons.location_on_rounded,
        svgAsset: 'assets/icons/surveys.svg',
        accentColor: Color(0xFF0EA5E9),
        permission: AppPermissions.siteSurveysView,
        route: SurveysPage.routeName,
      ),
      AppModuleDestination(
        label: 'Pengajuan Survei',
        shortLabel: 'Pengajuan Survei',
        subtitle: 'Ajukan laporan survei lahan & proyek baru',
        icon: Icons.add_location_alt_rounded,
        svgAsset: 'assets/icons/surveys.svg',
        accentColor: Color(0xFF0284C7),
        permission: AppPermissions.siteSurveysRequestsCreate,
        alternatePermission: AppPermissions.siteSurveysCreate,
        route: SurveySubmissionPage.routeName,
      ),

      AppModuleDestination(
        label: 'Validasi Survei',
        shortLabel: 'Validasi Survei',
        subtitle: 'Tinjau, ACC atau revisi survei',
        icon: Icons.fact_check_rounded,
        svgAsset: 'assets/icons/approvals.svg',
        accentColor: Color(0xFF059669),
        permission: AppPermissions.siteSurveysApprove,
        route: SurveyApprovalsPage.routeName,
      ),
      AppModuleDestination(
        label: 'Klien & Vendor',
        shortLabel: 'Klien',
        subtitle: 'Kontak mitra & rekanan proyek',
        icon: Icons.groups_rounded,
        svgAsset: 'assets/icons/clients.svg',
        accentColor: Color(0xFF7C3AED),
        permission: AppPermissions.clientsView,
        route: ClientsPage.routeName,
      ),
    ],
  ),

  AppModuleSection(
    title: 'Logistik & Aset',
    items: [
      AppModuleDestination(
        label: 'Stok Khusus Gudang',
        shortLabel: 'Stok Gudang',
        subtitle: 'Katalog stok gudang & mutasi stok',
        icon: Icons.inventory_2_rounded,
        svgAsset: 'assets/icons/materials.svg',
        accentColor: Color(0xFFD97706),
        permission: AppPermissions.materialsView,
        route: MaterialsPage.routeName,
      ),
      AppModuleDestination(
        label: 'Material Proyek',
        shortLabel: 'Material Proyek',
        subtitle: 'Alokasi & sisa material proyek aktif',
        icon: Icons.layers_rounded,
        svgAsset: 'assets/icons/materials.svg',
        accentColor: Color(0xFF0EA5E9),
        permission: AppPermissions.materialsView,
        route: MaterialsPage.projectItemsRouteName,
      ),
      AppModuleDestination(
        label: 'Pengajuan Material',
        shortLabel: 'Pengajuan Material',
        subtitle: 'Ajukan kebutuhan material & nota',
        icon: Icons.local_mall_rounded,
        svgAsset: 'assets/icons/material_requests.svg',
        accentColor: Color(0xFFEA580C),
        permission: AppPermissions.materialRequestsView,
        route: MaterialRequestsPage.routeName,
      ),

      AppModuleDestination(
        label: 'Validasi Material',
        shortLabel: 'Validasi Material',
        subtitle: 'ACC, tolak & realisasi pengajuan material',
        icon: Icons.assignment_turned_in_rounded,
        svgAsset: 'assets/icons/approvals.svg',
        accentColor: Color(0xFF10B981),
        permission: AppPermissions.materialRequestsApprove,
        route: MaterialRequestsPage.approvalsRouteName,
      ),
      AppModuleDestination(
        label: 'Alat Berat & Aset',
        shortLabel: 'Alat Berat',
        subtitle: 'Status alat, lokasi & sewa harian',
        icon: Icons.construction_rounded,
        svgAsset: 'assets/icons/equipments.svg',
        accentColor: Color(0xFFB45309),
        permission: AppPermissions.equipmentsView,
        route: EquipmentsPage.routeName,
      ),
    ],
  ),
  AppModuleSection(
    title: 'Keuangan, Dokumen & Laporan',
    items: [
      AppModuleDestination(
        label: 'Keuangan Proyek',
        shortLabel: 'Keuangan',
        subtitle: 'Arus kas, kategori biaya & ringkasan',
        icon: Icons.account_balance_wallet_rounded,
        svgAsset: 'assets/icons/finance.svg',
        accentColor: Color(0xFF047857),
        permission: AppPermissions.financeView,
        route: FinancePage.routeName,
      ),
      AppModuleDestination(
        label: 'Invoice & Dokumen',
        shortLabel: 'Invoice',
        subtitle: 'Invoice, kwitansi, SPK, BA & cetak PDF',
        icon: Icons.receipt_long_rounded,
        svgAsset: 'assets/icons/invoices.svg',
        accentColor: Color(0xFF0F766E),
        permission: AppPermissions.financeView,
        route: InvoicesPage.routeName,
      ),
      AppModuleDestination(
        label: 'Dokumen Proyek',
        shortLabel: 'Dokumen',
        subtitle: 'SPK, DED, RAB & arsip berkas',
        icon: Icons.folder_copy_rounded,
        svgAsset: 'assets/icons/documents.svg',
        accentColor: Color(0xFF2563EB),
        permission: AppPermissions.documentsView,
        route: DocumentsPage.routeName,
      ),
      AppModuleDestination(
        label: 'Generate Laporan',
        shortLabel: 'Laporan',
        subtitle: 'Pratinjau & ekspor PDF / Excel sesuai izin',
        icon: Icons.assessment_rounded,
        svgAsset: 'assets/icons/reports.svg',
        accentColor: Color(0xFF4F46E5),
        permission: AppPermissions.reportsView,
        route: ReportsExportPage.routeName,
      ),
    ],
  ),
  AppModuleSection(
    title: 'Administrasi Sistem',
    items: [
      AppModuleDestination(
        label: 'Kelola Pengguna & Izin',
        shortLabel: 'Pengguna',
        subtitle: 'Akun, role & komponen dashboard',
        icon: Icons.manage_accounts_rounded,
        svgAsset: 'assets/icons/users.svg',
        accentColor: Color(0xFF0F172A),
        permission: AppPermissions.usersView,
        route: UsersManagementPage.routeName,
      ),
      AppModuleDestination(
        label: 'Info Perusahaan & Web',
        shortLabel: 'Pengaturan',
        subtitle: 'Nama web, logo & kop dokumen',
        icon: Icons.settings_rounded,
        svgAsset: 'assets/icons/settings.svg',
        accentColor: Color(0xFF475569),
        permission: AppPermissions.settingsView,
        settingsAccess: true,
        route: SystemSettingsPage.routeName,
      ),
      AppModuleDestination(
        label: 'Backup Database',
        shortLabel: 'Backup DB',
        subtitle: 'Jadwal & unggah ke Google Drive',
        icon: Icons.backup_rounded,
        svgAsset: 'assets/icons/settings.svg',
        accentColor: Color(0xFFB45309),
        permission: AppPermissions.settingsBackupDatabase,
        route: DatabaseBackupPage.routeName,
      ),
    ],
  ),
];

/// Membuka popup pencarian modul dari tombol cari di AppBar (250ms dari origin).
Future<void> showModulesSearchPopup(
  BuildContext anchorContext, {
  required Authentication? user,
}) {
  return showOriginPopup<void>(
    anchorContext: anchorContext,
    width: 380,
    maxHeight: MediaQuery.sizeOf(anchorContext).height * 0.68,
    builder: (_) => _ModulesSearchPopup(user: user),
  );
}

class _ModulesSearchPopup extends StatefulWidget {
  final Authentication? user;

  const _ModulesSearchPopup({required this.user});

  @override
  State<_ModulesSearchPopup> createState() => _ModulesSearchPopupState();
}

class _ModulesSearchPopupState extends State<_ModulesSearchPopup> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _reset() {
    _searchCtrl.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = <AppModuleDestination>[];
    for (final section in appModuleCatalog) {
      for (final item in section.items) {
        if (!item.isAccessibleBy(widget.user)) continue;
        if (q.isEmpty ||
            item.label.toLowerCase().contains(q) ||
            item.shortLabel.toLowerCase().contains(q) ||
            item.subtitle.toLowerCase().contains(q)) {
          items.add(item);
        }
      }
    }

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('modules_search_input'),
            controller: _searchCtrl,
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            style: const TextStyle(fontSize: 13.5, color: AppColors.ink),
            decoration: InputDecoration(
              hintText: 'Cari modul layanan...',
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.subtle),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: _reset,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ),
              filled: true,
              fillColor: AppColors.tileNeutral,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Modul tidak ditemukan',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SpringPressButton(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _reset,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Reset Pencarian',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 1,
                      color: AppColors.border,
                    ),
                    itemBuilder: (context, i) {
                      final item = items[i];
                      return SpringPressButton(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(context, item.route);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: AppModuleIcon(
                                  svgAsset: item.svgAsset,
                                  fallbackIcon: item.icon,
                                  color: AppColors.primary,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.shortLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    Text(
                                      item.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
}

/// Daftar Modul 3 kolom sederhana dengan grup Lainnya / Sistem di bawah.
class ModulesDirectoryBody extends StatelessWidget {
  final Authentication? user;
  final int staggerEpoch;
  final GlobalKey? mainGridTourKey;
  final GlobalKey? systemGridTourKey;
  final GlobalKey Function(String route)? itemTourKeyBuilder;

  const ModulesDirectoryBody({
    super.key,
    this.user,
    this.staggerEpoch = 0,
    this.mainGridTourKey,
    this.systemGridTourKey,
    this.itemTourKeyBuilder,
  });

  bool _isSystemModule(AppModuleDestination item) {
    return item.ownerOnly ||
        item.settingsAccess ||
        item.route == UsersManagementPage.routeName ||
        item.route == SystemSettingsPage.routeName ||
        item.route == DatabaseBackupPage.routeName;
  }

  @override
  Widget build(BuildContext context) {
    final mainItems = <AppModuleDestination>[];
    final systemItems = <AppModuleDestination>[];

    for (final section in appModuleCatalog) {
      for (final item in section.items) {
        if (!item.isAccessibleBy(user)) continue;
        if (_isSystemModule(item)) {
          systemItems.add(item);
        } else {
          mainItems.add(item);
        }
      }
    }

    Widget buildGrid(List<AppModuleDestination> items, int indexOffset) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: 122,
        ),
        itemBuilder: (context, i) {
          final item = items[i];
          return KeyedSubtree(
            key: itemTourKeyBuilder?.call(item.route),
            child: StaggeredEntrance(
              key: ValueKey('mod_grid_${item.route}'),
              index: indexOffset + i,
              triggerKey: staggerEpoch,
              child: _SimpleModuleGridCard(
                item: item,
                onTap: () => Navigator.pushNamed(context, item.route),
              ),
            ),
          );
        },
      );
    }

    return ColoredBox(
      color: AppColors.background,
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          DashboardBottomNavBar.reservedScrollBottomPadding(context),
        ),
        children: [
          if (mainItems.isNotEmpty)
            Container(
              key: mainGridTourKey,
              child: buildGrid(mainItems, 0),
            ),
          if (systemItems.isNotEmpty) ...[
            const SizedBox(height: 22),
            Container(
              key: systemGridTourKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StaggeredEntrance(
                    index: mainItems.length,
                    triggerKey: staggerEpoch,
                    child: const Padding(
                      padding: EdgeInsets.only(bottom: 10, left: 2),
                      child: Text(
                        'Lainnya / Sistem',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  buildGrid(systemItems, mainItems.length + 1),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SimpleModuleGridCard extends StatelessWidget {
  final AppModuleDestination item;
  final VoidCallback onTap;

  const _SimpleModuleGridCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: AppModuleIcon(
                svgAsset: item.svgAsset,
                fallbackIcon: item.icon,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              item.shortLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris daftar layanan/modul bersih dengan ikon pastel konsisten Beranda.
class AppModuleListRow extends StatelessWidget {
  final AppModuleDestination item;
  final VoidCallback onTap;
  final int index;
  final int staggerEpoch;
  final bool useShortLabel;

  const AppModuleListRow({
    super.key,
    required this.item,
    required this.onTap,
    this.index = 0,
    this.staggerEpoch = 0,
    this.useShortLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    return StaggeredEntrance(
      index: index,
      triggerKey: staggerEpoch,
      child: SpringPressButton(
        borderRadius: BorderRadius.zero,
        onTap: onTap,
        child: ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: item.accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: AppModuleIcon(
                    svgAsset: item.svgAsset,
                    fallbackIcon: item.icon,
                    color: item.accentColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    useShortLabel ? item.shortLabel : item.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Membuka popup pencarian langsung dari tombol search asal (durasi 250ms).
Future<void> showDashboardHomeSearchSheet(
  BuildContext context, {
  required Authentication? user,
  required DashboardSummary? summary,
}) {
  return showOriginPopup<void>(
    anchorContext: context,
    width: 420,
    maxHeight: MediaQuery.sizeOf(context).height * 0.72,
    builder: (_) => _DashboardHomeSearchSheet(user: user, summary: summary),
  );
}

class _DashboardHomeSearchSheet extends StatefulWidget {
  final Authentication? user;
  final DashboardSummary? summary;

  const _DashboardHomeSearchSheet({required this.user, required this.summary});

  @override
  State<_DashboardHomeSearchSheet> createState() =>
      _DashboardHomeSearchSheetState();
}

class _DashboardHomeSearchSheetState extends State<_DashboardHomeSearchSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _category = 'all';

  bool get _isSystemAdmin {
    final role = widget.user?.role.trim().toLowerCase() ?? '';
    if (role == 'admin') return true;
    if (!AppServices.isInitialized) return false;
    final liveRole =
        AppServices.instance.currentUserNotifier.value?.role
            .trim()
            .toLowerCase() ??
        '';
    return liveRole == 'admin';
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AppModuleDestination> get _accessibleModules => [
    for (final section in appModuleCatalog)
      for (final item in section.items)
        if (item.isAccessibleBy(widget.user)) item,
  ];

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final canProjects =
        widget.summary != null && widget.summary!.cap('can_view_projects');
    final allProjects = canProjects
        ? widget.summary!.projectProgress
        : const <ProjectProgressItem>[];
    final allActivities =
        widget.summary?.recentActivities ?? const <DashboardActivityItem>[];

    final filteredModules = (_category == 'all' || _category == 'layanan')
        ? _accessibleModules.where((m) {
            if (q.isEmpty) return true;
            return m.label.toLowerCase().contains(q) ||
                m.shortLabel.toLowerCase().contains(q) ||
                m.subtitle.toLowerCase().contains(q);
          }).toList()
        : const <AppModuleDestination>[];

    final filteredProjects = (_category == 'all' || _category == 'proyek')
        ? allProjects.where((p) {
            if (q.isEmpty) return true;
            return p.projectName.toLowerCase().contains(q) ||
                p.location.toLowerCase().contains(q) ||
                p.projectCode.toLowerCase().contains(q);
          }).toList()
        : const <ProjectProgressItem>[];

    final filteredActivities = (_category == 'all' || _category == 'aktivitas')
        ? allActivities.where((a) {
            if (q.isEmpty) return true;
            final display = a.displayAction(showIpAddress: _isSystemAdmin);
            return '${a.user} $display ${a.target}'.toLowerCase().contains(q);
          }).toList()
        : const <DashboardActivityItem>[];

    final hasResults =
        filteredModules.isNotEmpty ||
        filteredProjects.isNotEmpty ||
        filteredActivities.isNotEmpty;

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.84;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('dashboard_home_search_input'),
                        controller: _searchCtrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _query = v),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari layanan, proyek, aktivitas...',
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: AppColors.subtle,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: AppColors.iconDefault,
                          ),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Hapus pencarian',
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.muted,
                                  ),
                                ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      key: const Key('dashboard_home_search_close'),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    AppFilterChip(
                      label: 'Semua',
                      selected: _category == 'all',
                      onTap: () => setState(() => _category = 'all'),
                    ),
                    const SizedBox(width: 8),
                    AppFilterChip(
                      label: 'Layanan',
                      selected: _category == 'layanan',
                      onTap: () => setState(() => _category = 'layanan'),
                    ),
                    if (allProjects.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      AppFilterChip(
                        label: 'Proyek',
                        selected: _category == 'proyek',
                        onTap: () => setState(() => _category = 'proyek'),
                      ),
                    ],
                    if (allActivities.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      AppFilterChip(
                        label: 'Aktivitas',
                        selected: _category == 'aktivitas',
                        onTap: () => setState(() => _category = 'aktivitas'),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Flexible(
                child: !hasResults
                    ? const AppEmptyState(
                        icon: Icons.search_off_rounded,
                        message:
                            'Tidak ada hasil yang cocok untuk pencarian Anda.',
                      )
                    : Material(
                        type: MaterialType.transparency,
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        children: [
                          if (filteredModules.isNotEmpty) ...[
                            const Text(
                              'Layanan & Halaman',
                              style: AppTextStyles.sectionTitle,
                            ),
                            const SizedBox(height: 8),
                            for (final m in filteredModules)
                              ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: m.accentColor.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    m.icon,
                                    color: m.accentColor,
                                    size: 19,
                                  ),
                                ),
                                title: Text(
                                  m.label,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                                subtitle: Text(
                                  m.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.metadata,
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  Navigator.pushNamed(context, m.route);
                                },
                              ),
                            const SizedBox(height: 12),
                          ],
                          if (filteredProjects.isNotEmpty) ...[
                            const Text(
                              'Proyek Sedang Berjalan',
                              style: AppTextStyles.sectionTitle,
                            ),
                            const SizedBox(height: 8),
                            for (final p in filteredProjects)
                              ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.apartment_rounded,
                                    color: AppColors.primary,
                                    size: 19,
                                  ),
                                ),
                                title: Text(
                                  p.projectName,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                                subtitle: Text(
                                  p.location.isNotEmpty
                                      ? p.location
                                      : 'Proyek aktif',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.metadata,
                                ),
                                trailing: Text(
                                  '${p.progressFisik.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  Navigator.pushNamed(
                                    context,
                                    ProjectsPage.routeName,
                                  );
                                },
                              ),
                            const SizedBox(height: 12),
                          ],
                          if (filteredActivities.isNotEmpty) ...[
                            const Text(
                              'Aktivitas Terbaru',
                              style: AppTextStyles.sectionTitle,
                            ),
                            const SizedBox(height: 8),
                            for (final a in filteredActivities.take(6))
                              ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppColors.tileNeutral,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.history_rounded,
                                    color: AppColors.iconDefault,
                                    size: 19,
                                  ),
                                ),
                                title: Text(
                                  a.user,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                                subtitle: Text(
                                  a.displayAction(
                                    showIpAddress: _isSystemAdmin,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.metadata,
                                ),
                                trailing: Text(
                                  a.timeAgo,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.subtle,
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
        ),
      ),
    );
  }
}

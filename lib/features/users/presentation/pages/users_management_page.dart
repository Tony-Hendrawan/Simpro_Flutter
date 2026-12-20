import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/modern_select_field.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/users_repository.dart';
import '../../domain/entities/user_account_entity.dart';
import '../../domain/entities/user_permission_config.dart';
import '../../domain/use_cases/get_roles_use_case.dart';
import '../../domain/use_cases/get_user_permissions_use_case.dart';
import '../../domain/use_cases/get_users_use_case.dart';
import '../../domain/use_cases/save_role_use_case.dart';
import '../../domain/use_cases/save_user_permissions_use_case.dart';
import '../../domain/use_cases/save_user_use_case.dart';
import '../blocs/users_bloc.dart';

class UsersManagementPage extends StatefulWidget {
  const UsersManagementPage({super.key});

  static const String routeName = '/users';

  @override
  State<UsersManagementPage> createState() => _UsersManagementPageState();
}

class _UsersManagementPageState extends State<UsersManagementPage>
    with SingleTickerProviderStateMixin {
  TabController? _tabCtrl;
  final _repo = UsersRepository();
  final _searchCtrl = TextEditingController();
  late final UsersBloc _bloc;
  String _selectedRoleFilter = '';
  bool _guideExpanded = false;
  bool _tourChecked = false;

  final _tourSummaryKey = GlobalKey();
  final _tourAddKey = GlobalKey();
  final _tourFilterKey = GlobalKey();
  final _tourListKey = GlobalKey();

  List<UserAccountEntity> get _users => _bloc.state.usersResult.users;
  Map<String, String> get _roleLabels => _bloc.state.usersResult.roleLabels;
  List<String> get _availableRoles => _bloc.state.usersResult.availableRoles;
  List<Map<String, dynamic>> get _rolesList => _bloc.state.roles;
  List<String> get _allPermissions => _bloc.state.allPermissions;
  bool get _loading => _bloc.state.loading;
  String? get _error => _bloc.state.error;
  String? get _rolesError => _bloc.state.rolesError;

  bool get _isOwner => AccessControl.isOwner;

  @override
  void initState() {
    super.initState();
    if (_isOwner) {
      _tabCtrl = TabController(length: 2, vsync: this);
    }
    _bloc = UsersBloc(
      getUsersUseCase: GetUsersUseCase(_repo),
      getRolesUseCase: GetRolesUseCase(_repo),
    );
    _load();
  }

  @override
  void dispose() {
    _tabCtrl?.dispose();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    await _bloc.load(
      isOwner: _isOwner,
      search: _searchCtrl.text,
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
    final hasUsers = _users.isNotEmpty;
    final canCreate = AccessControl.canPermission(AppPermissions.usersCreate);

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'users_management',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourSummaryKey,
          icon: Icons.summarize_outlined,
          title: 'Ringkasan Tim & Jabatan',
          description:
              'Pantau jumlah seluruh pengguna, berapa akun yang aktif, dan jumlah jabatan yang terdaftar.',
          borderRadius: 18,
        ),
        if (canCreate)
          SpotlightStep(
            targetKey: _tourAddKey,
            icon: Icons.person_add_alt_1_outlined,
            title: 'Tambah Pengguna Baru',
            description:
                'Ketuk tombol mengambang + Tambah di kanan bawah untuk membuat akun tim baru.',
            borderRadius: 24,
          ),
        SpotlightStep(
          targetKey: _tourFilterKey,
          icon: Icons.filter_alt_outlined,
          title: 'Cari & Filter Jabatan',
          description:
              'Ketik nama atau username, atau pilih jabatan tertentu untuk menemukan akun dengan cepat.',
          borderRadius: 16,
        ),
        SpotlightStep(
          targetKey: _tourListKey,
          icon: Icons.manage_accounts_outlined,
          title: hasUsers ? 'Kartu Pengguna & Hak Akses' : 'Daftar Pengguna',
          description: hasUsers
              ? 'Gunakan ikon pada kartu untuk mengubah data akun atau mengatur hak akses per pengguna.'
              : 'Belum ada pengguna yang cocok. Nanti daftar akun tim akan tampil rapi di sini.',
          borderRadius: 16,
        ),
      ],
    );
  }

  Future<void> _openUserForm([UserAccountEntity? existing]) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UserFormSheet(
        saveUserUseCase: SaveUserUseCase(_repo),
        existing: existing,
        availableRoles: _availableRoles,
        roleLabels: _roleLabels,
        decorationBuilder: _deco,
      ),
    );
    if (ok == true && mounted) unawaited(_load());
  }

  Future<void> _openPermissionsModal(UserAccountEntity user) async {
    UserPermissionConfigData cfg;
    try {
      cfg = await GetUserPermissionsUseCase(_repo)(user.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    if (!mounted) return;

    final savedMsg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UserPermissionsSheet(
        savePermissionsUseCase: SaveUserPermissionsUseCase(_repo),
        userId: user.id,
        config: cfg,
      ),
    );
    if (savedMsg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(savedMsg), backgroundColor: AppColors.success),
      );
      unawaited(_load());
    }
  }

  Future<void> _openRoleForm([Map<String, dynamic>? role]) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      sheetAnimationStyle: AnimationStyle(
        duration: AppMotion.popupDuration,
        reverseDuration: const Duration(milliseconds: 200),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _RoleFormSheet(
        saveRoleUseCase: SaveRoleUseCase(_repo),
        role: role,
        allPermissions: _allPermissions,
        decorationBuilder: _deco,
      ),
    );
    if (ok == true && mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(AppPermissions.usersCreate);
    final canEdit = AccessControl.canPermission(AppPermissions.usersEdit);

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<UsersBloc, UsersState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: AppColors.background,
            floatingActionButton: canCreate
                ? Container(
                    key: _tourAddKey,
                    child: SpringPressButton(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _openUserForm(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000080),
                              blurRadius: 14,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_add_alt_1_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Tambah',
                              style: TextStyle(
                                fontSize: 13.5,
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
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressModernHeader(
                    eyebrow: '',
                    title: 'Manajemen Pengguna',
                    backButtonKey: const Key('users_back_button'),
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
                        if (_isOwner)
                          IconButton(
                            icon: const Icon(
                              Icons.add_moderator_outlined,
                              color: AppColors.primary,
                            ),
                            tooltip: 'Tambah Jabatan',
                            onPressed: () => _openRoleForm(),
                          ),
                      ],
                    ),
                  ),
                  if (_isOwner && _tabCtrl != null)
                    ColoredBox(
                      color: Colors.white,
                      child: TabBar(
                        controller: _tabCtrl,
                        labelColor: AppColors.primary,
                        unselectedLabelColor: AppColors.muted,
                        indicatorColor: AppColors.primary,
                        tabs: const [
                          Tab(text: 'Daftar Pengguna'),
                          Tab(text: 'Jabatan'),
                        ],
                      ),
                    ),
                  Expanded(
                    child: _isOwner && _tabCtrl != null
                        ? TabBarView(
                            controller: _tabCtrl,
                            children: [
                              _buildUsersList(canEdit),
                              _buildRolesList(),
                            ],
                          )
                        : _buildUsersList(canEdit),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  (Color color, IconData icon, String label) _roleVisual(
    String role,
    String? customLabel,
  ) {
    final normalized = role.trim().toLowerCase();
    final base = switch (normalized) {
      'owner' => (
        const Color(0xFF1D4ED8),
        Icons.verified_user_rounded,
        'Owner / Direktur',
      ),
      'admin' => (
        const Color(0xFF4338CA),
        Icons.admin_panel_settings_rounded,
        'Administrator Sistem',
      ),
      'administrasi' => (
        const Color(0xFF0369A1),
        Icons.folder_shared_rounded,
        'Administrasi Proyek',
      ),
      'konsultan' => (
        const Color(0xFF7C3AED),
        Icons.engineering_rounded,
        'Konsultan Teknik',
      ),
      'survei' => (
        const Color(0xFF0F766E),
        Icons.fact_check_rounded,
        'Tim Survei Lapangan',
      ),
      'pengawas' => (
        const Color(0xFF0E7490),
        Icons.construction_rounded,
        'Pengawas Lapangan',
      ),
      'logistik' => (
        const Color(0xFFD97706),
        Icons.inventory_2_rounded,
        'Logistik & Gudang',
      ),
      'keuangan' => (
        const Color(0xFF047857),
        Icons.account_balance_wallet_rounded,
        'Keuangan & Kas',
      ),
      'marketing' => (
        const Color(0xFF475569),
        Icons.campaign_rounded,
        'Pemasaran / Klien',
      ),
      _ => (
        const Color(0xFF1D4ED8),
        Icons.person_outline_rounded,
        normalized.isEmpty ? 'Pengguna' : normalized,
      ),
    };
    final displayLabel =
        (customLabel != null && customLabel.trim().isNotEmpty)
            ? customLabel.trim()
            : base.$3;
    return (base.$1, base.$2, displayLabel);
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Widget _buildUsersList(bool canEdit) {
    final visibleUsers = _users.where((u) {
      if (_selectedRoleFilter.isNotEmpty && u.role != _selectedRoleFilter) {
        return false;
      }
      return true;
    }).toList();
    final shownCount = visibleUsers.length;
    final roleCount = _availableRoles.isNotEmpty
        ? _availableRoles.length
        : _users.map((u) => u.role).toSet().length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          StaggeredEntrance(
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
                          'Total Pengguna',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFDCE7FF),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_users.length} Akun',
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
                                'Ditampilkan',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFFDCE7FF),
                                ),
                              ),
                              Text(
                                '$shownCount',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF86EFAC),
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
                                'Jumlah Jabatan',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFFDCE7FF),
                                ),
                              ),
                              Text(
                                '$roleCount',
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
          const SizedBox(height: 10),
          // Panduan singkat collapsible
          SpringPressButton(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _guideExpanded = !_guideExpanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white,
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
                          'Tambahkan anggota tim lewat tombol + Tambah di kanan bawah. Gunakan ikon pada kartu untuk mengubah data atau mengatur hak akses per pengguna.',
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
            children: [
              TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _load(),
                decoration:
                    appCleanInputDecoration(
                      'Cari nama atau username...',
                      icon: Icons.search_rounded,
                    ).copyWith(
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                                _load();
                              },
                            ),
                    ),
              ),
              if (_availableRoles.isNotEmpty) ...[
                const SizedBox(height: 8),
                ModernSelectField<String>(
                  label: 'Filter Jabatan',
                  hint: 'Semua Jabatan',
                  icon: Icons.badge_outlined,
                  value: _selectedRoleFilter,
                  options: [
                    const ModernSelectOption<String>(
                      value: '',
                      label: 'Semua Jabatan',
                      subtitle: 'Tampilkan seluruh tim',
                      icon: Icons.apps_rounded,
                    ),
                    ..._availableRoles.map(
                      (r) => ModernSelectOption<String>(
                        value: r,
                        label: _roleLabels[r] ?? r,
                        icon: Icons.person_outline_rounded,
                      ),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _selectedRoleFilter = v ?? ''),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (_loading && _users.isEmpty)
            const AppShimmerSkeleton(itemCount: 4)
          else if (_error != null && _users.isEmpty)
            AppErrorCard(message: _error!, onRetry: _load)
          else if (visibleUsers.isEmpty)
            Container(
              key: _tourListKey,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 38),
              decoration: BoxDecoration(
                color: Colors.white,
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
                      Icons.group_outlined,
                      size: 26,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tidak ada pengguna ditemukan',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Coba ubah kata kunci pencarian atau filter jabatan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  if (_searchCtrl.text.trim().isNotEmpty ||
                      _selectedRoleFilter.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _selectedRoleFilter = '');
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
                          'Reset Pencarian',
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
            ...visibleUsers.asMap().entries.map((entry) {
              final u = entry.value;
              final roleInfo = _roleVisual(u.role, u.roleLabel);
              final roleColor = roleInfo.$1;
              final roleIcon = roleInfo.$2;
              final roleLabel = roleInfo.$3;

              return Container(
                key: entry.key == 0 ? _tourListKey : Key('user_card_${u.id}'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x080F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: roleColor.withValues(alpha: 0.28),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _initials(u.name),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: roleColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                u.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '@${u.username} · Bergabung ${u.joinDate}',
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
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: roleColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(roleIcon, size: 13.5, color: roleColor),
                              const SizedBox(width: 5),
                              Text(
                                roleLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: roleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 7,
                                color: Color(0xFF047857),
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Aktif',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (canEdit || (u.canManagePermissions && !u.isOwner)) ...[
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      Row(
                        children: [
                          if (u.canManagePermissions && !u.isOwner)
                            Expanded(
                              child: OutlinedButton.icon(
                                key: Key('user_perms_btn_${u.id}'),
                                onPressed: () => _openPermissionsModal(u),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1D4ED8),
                                  side: const BorderSide(
                                    color: Color(0xFFBFDBFE),
                                  ),
                                  backgroundColor: const Color(0xFFEFF6FF),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.shield_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Izin & Dashboard',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          if (canEdit &&
                              u.canManagePermissions &&
                              !u.isOwner)
                            const SizedBox(width: 8),
                          if (canEdit)
                            Expanded(
                              child: ElevatedButton.icon(
                                key: Key('user_edit_btn_${u.id}'),
                                onPressed: () => _openUserForm(u),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF047857),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Edit Akun',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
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

  Widget _buildRolesList() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_rolesError != null && _rolesList.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Gagal menyegarkan role: $_rolesError',
                style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
              ),
            ),
          if (_loading && _rolesList.isEmpty)
            const AppShimmerSkeleton(itemCount: 3)
          else if (_rolesError != null && _rolesList.isEmpty)
            AppErrorCard(message: _rolesError!, onRetry: _load)
          else if (_rolesList.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada role dinamis tersedia.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._rolesList.map((r) {
              final roleName = '${r['name'] ?? ''}';
              final roleInfo = _roleVisual(roleName, r['label']?.toString());
              final roleColor = roleInfo.$1;
              final roleIcon = roleInfo.$2;
              final roleLabel = roleInfo.$3;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(roleIcon, size: 19, color: roleColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            roleLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${(r['permissions'] as List? ?? const []).length} izin aktif · ${r['users_count'] ?? 0} akun',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (roleName != 'owner')
                      OutlinedButton.icon(
                        onPressed: () => _openRoleForm(r),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1D4ED8),
                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        icon: const Icon(Icons.tune_rounded, size: 14),
                        label: const Text(
                          'Atur Role',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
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

  InputDecoration _deco(String label) => appCleanInputDecoration(label);
}

class _UserFormSheet extends StatefulWidget {
  final SaveUserUseCase saveUserUseCase;
  final UserAccountEntity? existing;
  final List<String> availableRoles;
  final Map<String, String> roleLabels;
  final InputDecoration Function(String label) decorationBuilder;

  const _UserFormSheet({
    required this.saveUserUseCase,
    required this.existing,
    required this.availableRoles,
    required this.roleLabels,
    required this.decorationBuilder,
  });

  @override
  State<_UserFormSheet> createState() => _UserFormSheetState();
}

class _UserFormSheetState extends State<_UserFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _passCtrl;
  late String _selectedRole;
  bool _saving = false;

  List<String> get _roles => widget.availableRoles.isNotEmpty
      ? widget.availableRoles
      : const [
          'admin',
          'administrasi',
          'konsultan',
          'survei',
          'pengawas',
          'logistik',
          'keuangan',
          'marketing',
        ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _usernameCtrl = TextEditingController(
      text: widget.existing?.username ?? '',
    );
    _passCtrl = TextEditingController();
    _selectedRole =
        safeDropdownValue<String>(widget.existing?.role, _roles) ??
        _roles.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final payload = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'username': _usernameCtrl.text.trim(),
      'role': _selectedRole,
      if (_passCtrl.text.isNotEmpty) 'password': _passCtrl.text,
    };
    try {
      if (widget.existing == null) {
        await widget.saveUserUseCase.create(payload);
      } else {
        await widget.saveUserUseCase.update(widget.existing!.id, payload);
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
    final selectedRole =
        safeDropdownValue<String>(_selectedRole, _roles) ?? _roles.first;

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
                existing == null ? 'Daftarkan Pengguna Baru' : 'Edit Pengguna',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: widget.decorationBuilder('Nama Lengkap'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _usernameCtrl,
                decoration: widget.decorationBuilder('Username'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              ModernSelectField<String>(
                label: 'Jabatan *',
                hint: 'Pilih jabatan pengguna',
                icon: Icons.badge_outlined,
                value: selectedRole,
                options: _roles
                    .map(
                      (r) => ModernSelectOption<String>(
                        value: r,
                        label: widget.roleLabels[r] ?? r,
                        icon: Icons.person_outline_rounded,
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedRole = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _passCtrl,
                obscureText: true,
                decoration: widget.decorationBuilder(
                  existing == null
                      ? 'Kata Sandi (min. 8 karakter)'
                      : 'Kata Sandi Baru (kosongkan jika tetap)',
                ),
                validator: (v) {
                  if (existing == null && (v == null || v.length < 8)) {
                    return 'Minimal 8 karakter';
                  }
                  if (existing != null &&
                      v != null &&
                      v.isNotEmpty &&
                      v.length < 8) {
                    return 'Minimal 8 karakter';
                  }
                  return null;
                },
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
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan Akun'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserPermissionsSheet extends StatefulWidget {
  final SaveUserPermissionsUseCase savePermissionsUseCase;
  final int userId;
  final UserPermissionConfigData config;

  const _UserPermissionsSheet({
    required this.savePermissionsUseCase,
    required this.userId,
    required this.config,
  });

  @override
  State<_UserPermissionsSheet> createState() => _UserPermissionsSheetState();
}

class _UserPermissionsSheetState extends State<_UserPermissionsSheet> {
  late final Set<String> _selectedPerms;
  late final Map<String, bool> _widgetVisible;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPerms = Set<String>.from(widget.config.effectivePermissions);
    _widgetVisible = {
      for (final w in widget.config.dashboardWidgets) w.key: w.visible,
    };
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    final visibleWidgets = _widgetVisible.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    try {
      final msg = await widget.savePermissionsUseCase(
        id: widget.userId,
        permissions: _selectedPerms.toList(),
        visibleDashboardWidgets: visibleWidgets,
      );
      if (!mounted) return;
      Navigator.pop(context, msg);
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
    final cfg = widget.config;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      builder: (context, scrollCtrl) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Izin & Komponen Dashboard',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        '${cfg.user.name} (${cfg.user.roleLabel})',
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
                ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(16),
              children: [
                if (cfg.dashboardWidgets.isNotEmpty) ...[
                  const Text(
                    'Komponen Dashboard Per User',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tentukan kartu yang tampil saat pengguna membuka halaman Dashboard.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  ...cfg.dashboardWidgets.map(
                    (w) => SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        w.label,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      subtitle: Text(
                        w.description,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                      value: _widgetVisible[w.key] ?? true,
                      onChanged: (v) =>
                          setState(() => _widgetVisible[w.key] = v),
                    ),
                  ),
                  const Divider(height: 24),
                ],
                const Text(
                  'Hak Akses Modul',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                ...cfg.groups.entries.map(
                  (entry) => ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      UserPermissionConfigData.moduleLabel(entry.key),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                    children: entry.value
                        .map(
                          (perm) => CheckboxListTile(
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              UserPermissionConfigData.describe(perm),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.ink,
                              ),
                            ),
                            value: _selectedPerms.contains(perm),
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedPerms.add(perm);
                                } else {
                                  _selectedPerms.remove(perm);
                                }
                              });
                            },
                          ),
                        )
                        .toList(),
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

class _RoleFormSheet extends StatefulWidget {
  final SaveRoleUseCase saveRoleUseCase;
  final Map<String, dynamic>? role;
  final List<String> allPermissions;
  final InputDecoration Function(String label) decorationBuilder;

  const _RoleFormSheet({
    required this.saveRoleUseCase,
    required this.role,
    required this.allPermissions,
    required this.decorationBuilder,
  });

  @override
  State<_RoleFormSheet> createState() => _RoleFormSheetState();
}

class _RoleFormSheetState extends State<_RoleFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final Set<String> _perms;
  bool _saving = false;

  bool get _isProtectedSystemRole =>
      '${widget.role?['name'] ?? ''}'.trim().toLowerCase() == 'admin';

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: widget.role?['name'] as String? ?? '',
    );
    _perms = Set<String>.from(
      (widget.role?['permissions'] as List? ?? const []).map((e) => '$e'),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.saveRoleUseCase(
        id: (widget.role?['id'] as num?)?.toInt(),
        name: _nameCtrl.text.trim().toLowerCase(),
        permissions: _perms.toList(),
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
    final role = widget.role;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.94,
      builder: (context, scrollCtrl) => Form(
        key: _formKey,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      role == null
                          ? 'Buat Role Baru'
                          : 'Edit Role ${role['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    enabled: !_isProtectedSystemRole,
                    readOnly: _isProtectedSystemRole,
                    decoration: widget
                        .decorationBuilder(
                          'Nama Role (huruf kecil, tanpa spasi)',
                        )
                        .copyWith(
                          helperText: _isProtectedSystemRole
                              ? 'Nama role sistem tidak dapat diubah.'
                              : null,
                        ),
                    validator: (v) {
                      final val = (v ?? '').trim();
                      if (val.isEmpty) return 'Nama role wajib diisi';
                      if (RegExp(r'\s').hasMatch(val)) {
                        return 'Gunakan huruf kecil tanpa spasi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  ...(() {
                    final grouped = <String, List<String>>{};
                    for (final p in widget.allPermissions) {
                      final mod = p.contains('.') ? p.split('.').first : 'umum';
                      grouped.putIfAbsent(mod, () => []).add(p);
                    }
                    return grouped.entries.map(
                      (entry) => ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          UserPermissionConfigData.moduleLabel(entry.key),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                        children: entry.value
                            .map(
                              (p) => CheckboxListTile(
                                dense: true,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(
                                  UserPermissionConfigData.describe(p),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.ink,
                                  ),
                                ),
                                value: _perms.contains(p),
                                onChanged: (v) => setState(() {
                                  if (v == true) {
                                    _perms.add(p);
                                  } else {
                                    _perms.remove(p);
                                  }
                                }),
                              ),
                            )
                            .toList(),
                      ),
                    );
                  })(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

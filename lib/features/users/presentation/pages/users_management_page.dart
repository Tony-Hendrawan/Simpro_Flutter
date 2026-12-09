import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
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

  List<UserAccountEntity> _users = const [];
  Map<String, String> _roleLabels = const {};
  List<String> _availableRoles = const [];
  List<Map<String, dynamic>> _rolesList = const [];
  List<String> _allPermissions = const [];
  bool _loading = true;
  String? _error;
  String? _rolesError;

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
    setState(() => _loading = true);
    final result = await _bloc.load(
      isOwner: _isOwner,
      search: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _users = result.usersResult.users;
      _roleLabels = result.usersResult.roleLabels;
      _availableRoles = result.usersResult.availableRoles;
      _rolesList = result.roles;
      _allPermissions = result.allPermissions;
      _error = result.error;
      _rolesError = result.rolesError;
      _loading = result.loading;
    });
  }

  Future<void> _openUserForm([UserAccountEntity? existing]) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: 'Kelola Pengguna & Akses',
              backButtonKey: const Key('users_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canCreate)
                    IconButton(
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        color: Color(0xFF1D4ED8),
                      ),
                      tooltip: 'Tambah Pengguna',
                      onPressed: () => _openUserForm(),
                    ),
                  if (_isOwner)
                    IconButton(
                      icon: const Icon(
                        Icons.add_moderator_outlined,
                        color: Color(0xFF1D4ED8),
                      ),
                      tooltip: 'Tambah Role',
                      onPressed: () => _openRoleForm(),
                    ),
                ],
              ),
            ),
            const OfflineSyncBanner(),
            if (_isOwner && _tabCtrl != null)
              ColoredBox(
                color: Colors.white,
                child: TabBar(
                  controller: _tabCtrl,
                  labelColor: const Color(0xFF1D4ED8),
                  unselectedLabelColor: AppColors.muted,
                  indicatorColor: const Color(0xFF1D4ED8),
                  tabs: const [
                    Tab(text: 'Pengguna'),
                    Tab(text: 'Role Dinamis'),
                  ],
                ),
              ),
            Expanded(
              child: _isOwner && _tabCtrl != null
                  ? TabBarView(
                      controller: _tabCtrl,
                      children: [_buildUsersList(canEdit), _buildRolesList()],
                    )
                  : _buildUsersList(canEdit),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsersList(bool canEdit) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _load(),
            decoration: _deco('Cari nama atau username...').copyWith(
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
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
          const SizedBox(height: 12),
          if (_loading && _users.isEmpty)
            const AppLoadingSkeleton(itemCount: 4)
          else if (_error != null && _users.isEmpty)
            AppErrorCard(message: _error!, onRetry: _load)
          else if (_users.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Tidak ada pengguna ditemukan.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._users.map(
              (u) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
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
                            u.name,
                            maxLines: 1,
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
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              u.roleLabel.isNotEmpty ? u.roleLabel : u.role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '@${u.username} · Bergabung ${u.joinDate}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                    if (canEdit || (u.canManagePermissions && !u.isOwner)) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          spacing: 4,
                          alignment: WrapAlignment.end,
                          children: [
                            if (u.canManagePermissions && !u.isOwner)
                              TextButton.icon(
                                onPressed: () => _openPermissionsModal(u),
                                icon: const Icon(Icons.tune_rounded, size: 15),
                                label: const Text(
                                  'Izin & Dashboard',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            if (canEdit)
                              TextButton(
                                onPressed: () => _openUserForm(u),
                                child: const Text(
                                  'Edit',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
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
            const AppLoadingSkeleton(itemCount: 3)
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
            ..._rolesList.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${r['label'] ?? r['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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
                    if (r['name'] != 'owner')
                      TextButton(
                        onPressed: () => _openRoleForm(r),
                        child: const Text('Atur'),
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
      : const ['admin', 'pengawas', 'logistik', 'keuangan'];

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
    if (!(_formKey.currentState?.validate() ?? false)) return;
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
              DropdownButtonFormField<String>(
                initialValue: selectedRole,
                isExpanded: true,
                decoration: widget.decorationBuilder('Role'),
                items: _roles
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(
                          widget.roleLabels[r] ?? r,
                          overflow: TextOverflow.ellipsis,
                        ),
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
                      entry.key.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    children: entry.value
                        .map(
                          (perm) => CheckboxListTile(
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              perm,
                              style: const TextStyle(fontSize: 12),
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
    if (!(_formKey.currentState?.validate() ?? false)) return;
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
                  ...widget.allPermissions.map(
                    (p) => CheckboxListTile(
                      dense: true,
                      title: Text(p, style: const TextStyle(fontSize: 12)),
                      value: _perms.contains(p),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _perms.add(p);
                        } else {
                          _perms.remove(p);
                        }
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

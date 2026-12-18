import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/clients_repository.dart';
import '../../domain/entities/client_entity.dart';
import '../../domain/use_cases/get_clients_use_case.dart';
import '../blocs/clients_bloc.dart';
import '../blocs/clients_state.dart';

/// Halaman manajemen Klien, Vendor & Subkontraktor bergaya kartu solid modern.
class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  static const String routeName = '/clients';

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final _repo = ClientsRepository();
  final _searchCtrl = TextEditingController();
  late final ClientsBloc _bloc;
  String _selectedCategory = '';

  List<ClientEntity> get _clients => _bloc.state.clients;
  List<String> get _categories => _bloc.state.categories;
  bool get _loading => _bloc.state.loading;
  bool get _fromCache => _bloc.state.fromCache;
  String? get _error => _bloc.state.error;

  @override
  void initState() {
    super.initState();
    _bloc = ClientsBloc(GetClientsUseCase(_repo));
    _load();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    }
  }

  void _onOutboxSynced() {
    if (mounted) unawaited(_load());
  }

  @override
  void dispose() {
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.removeListener(_onOutboxSynced);
    }
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() =>
      _bloc.load(search: _searchCtrl.text, category: _selectedCategory);

  Future<void> _openFormSheet([ClientEntity? existing]) async {
    final saved = await showModalBottomSheet<ClientEntity?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66091020),
      builder: (_) => _ClientFormSheet(
        repo: _repo,
        categories: _categories,
        existing: existing,
      ),
    );

    if (saved != null && mounted) {
      unawaited(_load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved.isPendingSync
                ? 'Data ${saved.category.toLowerCase()} ditampilkan di kartu dan masuk antrean sinkronisasi.'
                : 'Data ${saved.category.toLowerCase()} berhasil disimpan.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: saved.isPendingSync
              ? AppColors.warning
              : AppColors.success,
        ),
      );
    }
  }

  Future<void> _delete(ClientEntity client) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x66091020),
      builder: (ctx) => _ClientDeleteDialog(client: client),
    );
    if (ok != true || !mounted) return;

    try {
      final msg = await _repo.deleteClient(client.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetailSheet(
    ClientEntity c, {
    required bool canEdit,
    required bool canDelete,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66091020),
      builder: (sheetCtx) => _ClientDetailSheet(
        client: c,
        canEdit: canEdit,
        canDelete: canDelete,
        onEdit: () {
          Navigator.pop(sheetCtx);
          _openFormSheet(c);
        },
        onDelete: () {
          Navigator.pop(sheetCtx);
          _delete(c);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(AppPermissions.clientsCreate);
    final canEdit = AccessControl.canPermission(AppPermissions.clientsEdit);
    final canDelete = AccessControl.canPermission(AppPermissions.clientsDelete);
    final filters = <(String, String)>[
      ('', 'Semua'),
      for (final cat in _categories) (cat, cat),
    ];

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<ClientsBloc, ClientsState>(
        builder: (context, state) => Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                ProgressModernHeader(
                  eyebrow: '',
                  title: 'Klien & Vendor',
                  backButtonKey: const Key('clients_back_button'),
                  onBack: () => Navigator.maybePop(context),
                  solidCard: true,
                  trailing: canCreate ? _buildCreateButton() : null,
                ),
                const OfflineSyncBanner(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Column(
                    children: [
                      _buildSummaryStrip(),
                      const SizedBox(height: 10),
                      AppModernFilterPanel(
                        revealIndex: 2,
                        controller: _searchCtrl,
                        hint: 'Cari nama, perusahaan, atau email...',
                        filters: filters,
                        selected: _selectedCategory,
                        onTextChanged: () => setState(() {}),
                        onSubmit: _load,
                        onClear: () {
                          _searchCtrl.clear();
                          setState(() {});
                          _load();
                        },
                        onSelect: (cat) {
                          setState(() => _selectedCategory = cat);
                          _load();
                        },
                        footer: _fromCache
                            ? const Text(
                                'Menampilkan daftar tersimpan (offline)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.warning,
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: RefreshIndicator(
                    color: const Color(0xFF1D4ED8),
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        0,
                        4,
                        0,
                        MediaQuery.paddingOf(context).bottom + 28,
                      ),
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: _buildBody(
                            canEdit: canEdit,
                            canDelete: canDelete,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateButton() {
    return AppTapScale(
      child: Material(
        key: const Key('clients_create_button'),
        color: const Color(0xFF1D4ED8),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openFormSheet(),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 17),
                SizedBox(width: 4),
                Text(
                  'Tambah',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryStrip() {
    int countCat(String target) => _clients
        .where((c) => c.category.toLowerCase() == target.toLowerCase())
        .length;
    final totalProjects = _clients.fold<int>(
      0,
      (sum, c) => sum + c.projectsCount,
    );

    Widget stat(
      String label,
      int value,
      Color color, {
      String? filterCategory,
    }) {
      final selected =
          filterCategory != null &&
          _selectedCategory.toLowerCase() == filterCategory.toLowerCase();
      return Expanded(
        child: Material(
          color: selected ? color.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: filterCategory == null
                ? null
                : () {
                    final next = selected ? '' : filterCategory;
                    setState(() => _selectedCategory = next);
                    _load();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                children: [
                  Text(
                    '$value',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.ink : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AppRevealItem(
      index: 1,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            stat(
              'Klien',
              countCat('Klien'),
              AppColors.primary,
              filterCategory: 'Klien',
            ),
            const SizedBox(width: 4),
            stat(
              'Vendor',
              countCat('Vendor'),
              AppColors.success,
              filterCategory: 'Vendor',
            ),
            const SizedBox(width: 4),
            stat(
              'Subkon',
              countCat('Subkontraktor'),
              AppColors.warning,
              filterCategory: 'Subkontraktor',
            ),
            const SizedBox(width: 4),
            stat('Proyek', totalProjects, const Color(0xFF1D4ED8)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({required bool canEdit, required bool canDelete}) {
    if (_loading && _clients.isEmpty) {
      return const Padding(
        key: ValueKey('clients_skeleton'),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: AppShimmerSkeleton(itemCount: 4),
      );
    }
    if (_error != null && _clients.isEmpty) {
      return Padding(
        key: const ValueKey('clients_error'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: AppErrorCard(message: _error!, onRetry: _load),
      );
    }
    if (_clients.isEmpty) {
      return Padding(
        key: const ValueKey('clients_empty'),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Icon(
                Icons.handshake_outlined,
                color: Color(0xFF1D4ED8),
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Belum ada data klien atau vendor.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ],
        ),
      );
    }
    return Column(
      key: ValueKey('clients_list_${_clients.length}_$_selectedCategory'),
      children: [
        for (var i = 0; i < _clients.length; i++) ...[
          AppRevealItem(
            index: i,
            child: _ClientCardTile(
              client: _clients[i],
              canEdit: canEdit,
              canDelete: canDelete,
              onTap: () => _openDetailSheet(
                _clients[i],
                canEdit: canEdit,
                canDelete: canDelete,
              ),
              onEdit: () => _openFormSheet(_clients[i]),
              onDelete: () => _delete(_clients[i]),
            ),
          ),
          if (i < _clients.length - 1)
            const Divider(
              height: 1,
              thickness: 1,
              indent: 20,
              endIndent: 20,
              color: Color(0xFFE2E8F0),
            ),
        ],
      ],
    );
  }
}

Color _categoryAccent(String category) => switch (category.toLowerCase()) {
  'vendor' => AppColors.success,
  'subkontraktor' => AppColors.warning,
  'klien' => AppColors.primary,
  _ => AppColors.primary,
};

String _normalizeClientPhone(String input) {
  var digits = input.trim().replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('08')) {
    digits = '62${digits.substring(1)}';
  }
  return digits;
}

String _clientInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
}

/// Kartu modern solid putih untuk setiap mitra Klien/Vendor/Subkontraktor.
class _ClientCardTile extends StatelessWidget {
  final ClientEntity client;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ClientCardTile({
    required this.client,
    required this.canEdit,
    required this.canDelete,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _categoryAccent(client.category);
    final initials = _clientInitials(client.name);

    return Material(
      color: Colors.white,
      child: InkWell(
        key: Key('client_card_${client.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initials,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          client.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (client.company.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.business_outlined,
                                size: 13,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  client.company,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      client.category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  if (client.isPendingSync) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Text(
                        'ANTREAN',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AppInfoPill(
                    icon: Icons.phone_outlined,
                    label: client.phone.isNotEmpty ? client.phone : '-',
                  ),
                  if (client.email.isNotEmpty)
                    AppInfoPill(
                      icon: Icons.mail_outline_rounded,
                      label: client.email,
                    ),
                  AppInfoPill(
                    icon: Icons.apartment_rounded,
                    label: '${client.projectsCount} proyek',
                  ),
                ],
              ),
              if (client.address.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: AppColors.subtle,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        client.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (canEdit || canDelete) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (canDelete)
                      AppTapScale(
                        child: TextButton.icon(
                          key: Key('client_delete_${client.id}'),
                          onPressed: onDelete,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                        ),
                      ),
                    if (canEdit && canDelete) const SizedBox(width: 8),
                    if (canEdit)
                      AppTapScale(
                        child: OutlinedButton.icon(
                          key: Key('client_edit_${client.id}'),
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text(
                            'Edit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1D4ED8),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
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
}

/// Bottom sheet ringkas detail kontak & informasi mitra.
class _ClientDetailSheet extends StatelessWidget {
  final ClientEntity client;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ClientDetailSheet({
    required this.client,
    required this.canEdit,
    required this.canDelete,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _categoryAccent(client.category);
    Widget row(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.of(context).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: accent.withValues(alpha: 0.12),
                  child: Text(
                    _clientInitials(client.name),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        client.company.isNotEmpty
                            ? '${client.category} · ${client.company}'
                            : client.category,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: const Color(0xFFF1F5FB),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(context),
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            row(
              Icons.phone_outlined,
              'Telepon / WhatsApp',
              client.phone.isNotEmpty ? client.phone : '-',
            ),
            row(
              Icons.mail_outline_rounded,
              'Email',
              client.email.isNotEmpty ? client.email : '-',
            ),
            row(
              Icons.location_on_outlined,
              'Alamat',
              client.address.isNotEmpty ? client.address : '-',
            ),
            row(
              Icons.apartment_rounded,
              'Proyek Terkait',
              '${client.projectsCount} proyek',
            ),
            if (client.notes.isNotEmpty)
              row(Icons.notes_rounded, 'Catatan', client.notes),
            if (canEdit || canDelete) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (canDelete)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                        ),
                        label: const Text('Hapus'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: Color(0xFFFECDD3)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  if (canEdit && canDelete) const SizedBox(width: 10),
                  if (canEdit)
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Edit Mitra'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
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
    );
  }
}

/// Pop-up konfirmasi hapus mitra yang modern dan sederhana.
class _ClientDeleteDialog extends StatelessWidget {
  final ClientEntity client;

  const _ClientDeleteDialog({required this.client});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Hapus Mitra?',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F8FF),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '${client.name} · ${client.category}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Data mitra akan dihapus dari daftar kemitraan.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.muted,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Batal',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('client_delete_confirm_button'),
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Hapus',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ClientFormSheet extends StatefulWidget {
  final ClientsRepository repo;
  final List<String> categories;
  final ClientEntity? existing;

  const _ClientFormSheet({
    required this.repo,
    required this.categories,
    this.existing,
  });

  @override
  State<_ClientFormSheet> createState() => _ClientFormSheetState();
}

class _ClientFormSheetState extends State<_ClientFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _companyCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;
  late final List<String> _options;
  late String _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _companyCtrl = TextEditingController(text: existing?.company ?? '');
    _phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    _emailCtrl = TextEditingController(text: existing?.email ?? '');
    _addressCtrl = TextEditingController(text: existing?.address ?? '');
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    _options = widget.categories.isNotEmpty
        ? widget.categories
        : const ['Klien', 'Vendor', 'Subkontraktor'];
    final initialCat = existing?.category.isNotEmpty == true
        ? existing!.category
        : _options.first;
    _category = safeDropdownValue<String>(
      initialCat,
      _options,
      fallback: _options.first,
    )!;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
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
    final isEdit = widget.existing != null;
    final company = _companyCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    final payload = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'category': _category,
      'phone': _normalizeClientPhone(_phoneCtrl.text),
      if (isEdit) ...{
        'company': company.isEmpty ? null : company,
        'email': email.isEmpty ? null : email,
        'address': address.isEmpty ? null : address,
        'notes': notes.isEmpty ? null : notes,
      } else ...{
        if (company.isNotEmpty) 'company': company,
        if (email.isNotEmpty) 'email': email,
        if (address.isNotEmpty) 'address': address,
        if (notes.isNotEmpty) 'notes': notes,
      },
    };
    try {
      final savedClient = !isEdit
          ? await widget.repo.createClient(payload)
          : await widget.repo.updateClient(widget.existing!.id, payload);
      if (!mounted) return;
      Navigator.pop(context, savedClient);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _section(int index, Widget child) =>
      AppRevealItem(index: index, child: child);

  Widget _buildHeader(ClientEntity? existing, String selectedCat) {
    final accent = _categoryAccent(selectedCat);
    final headerTitle = existing != null
        ? 'Edit ${existing.name}'
        : switch (selectedCat.toLowerCase()) {
            'vendor' => 'Tambah Vendor',
            'subkontraktor' => 'Tambah Subkontraktor',
            _ => 'Tambah Klien',
          };
    final headerSubtitle = switch (selectedCat.toLowerCase()) {
      'vendor' => 'Kelola data supplier material & pengadaan barang',
      'subkontraktor' => 'Kelola data mitra pelaksana / borongan lapangan',
      _ => 'Kelola data klien pemilik proyek & kontak utama',
    };
    final headerIcon = existing != null
        ? Icons.edit_note_rounded
        : switch (selectedCat.toLowerCase()) {
            'vendor' => Icons.local_shipping_outlined,
            'subkontraktor' => Icons.engineering_outlined,
            _ => Icons.person_add_alt_1_rounded,
          };

    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(headerIcon, size: 20, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                headerSubtitle,
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
        Material(
          color: const Color(0xFFF1F5FB),
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('client_sheet_close_button'),
            customBorder: const CircleBorder(),
            onTap: _saving ? null : () => Navigator.pop(context),
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.muted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final selectedCat =
        safeDropdownValue<String>(
          _category,
          _options,
          fallback: _options.first,
        ) ??
        _options.first;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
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
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                _section(0, _buildHeader(existing, selectedCat)),
                const SizedBox(height: 16),
                _section(
                  1,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kategori Kemitraan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        key: const Key('client_category_dropdown'),
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final cat in _options)
                            ChoiceChip(
                              key: Key('client_category_chip_$cat'),
                              label: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: selectedCat == cat
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                              ),
                              selected: selectedCat == cat,
                              selectedColor: _categoryAccent(cat),
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: selectedCat == cat
                                    ? _categoryAccent(cat)
                                    : const Color(0xFFE2E8F0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _category = cat),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('client_fields_$selectedCat'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          key: const Key('client_name_field'),
                          controller: _nameCtrl,
                          decoration: appModernInputDecoration(
                            switch (selectedCat.toLowerCase()) {
                              'vendor' => 'Nama PIC / Sales Vendor *',
                              'subkontraktor' => 'Nama Mandor / PIC Subkon *',
                              _ => 'Nama Klien / PIC *',
                            },
                            icon: Icons.person_outline_rounded,
                          ),
                          validator: (v) {
                            final val = (v ?? '').trim();
                            if (val.length < 2) return 'Minimal 2 karakter';
                            return null;
                          },
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          key: const Key('client_company_field'),
                          controller: _companyCtrl,
                          decoration: appModernInputDecoration(
                            switch (selectedCat.toLowerCase()) {
                              'vendor' => 'Nama Toko / Perusahaan Supplier',
                              'subkontraktor' => 'Nama Tim / Badan Usaha',
                              _ => 'Perusahaan / Instansi (opsional)',
                            },
                            icon: Icons.business_rounded,
                          ),
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          key: const Key('client_phone_field'),
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: appModernInputDecoration(
                            'Telepon / WhatsApp * (awalan 62 / 08)',
                            icon: Icons.phone_outlined,
                          ),
                          validator: (v) {
                            final val = (v ?? '').trim();
                            final normalized = _normalizeClientPhone(val);
                            if (!RegExp(
                              r'^62[0-9]{7,18}$',
                            ).hasMatch(normalized)) {
                              return 'Nomor telepon harus diawali 08 atau 62 dan berisi 9-20 digit';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          key: const Key('client_email_field'),
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: appModernInputDecoration(
                            'Email (opsional)',
                            icon: Icons.mail_outline_rounded,
                          ),
                          validator: (v) {
                            final val = (v ?? '').trim();
                            if (val.isNotEmpty &&
                                !RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(val)) {
                              return 'Format email tidak valid';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          controller: _addressCtrl,
                          maxLines: 2,
                          decoration: appModernInputDecoration(
                            switch (selectedCat.toLowerCase()) {
                              'vendor' => 'Alamat Gudang / Toko (opsional)',
                              'subkontraktor' =>
                                'Alamat Domisili / Workshop (opsional)',
                              _ => 'Alamat Klien (opsional)',
                            },
                            icon: Icons.location_on_outlined,
                          ),
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          controller: _notesCtrl,
                          maxLines: 2,
                          decoration: appModernInputDecoration(
                            switch (selectedCat.toLowerCase()) {
                              'vendor' =>
                                'Catatan Material / Supply (opsional)',
                              'subkontraktor' =>
                                'Catatan Spesialisasi Pekerjaan (opsional)',
                              _ => 'Catatan Kebutuhan Proyek (opsional)',
                            },
                            icon: Icons.notes_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _section(
                  6,
                  AppTapScale(
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        key: const Key('client_form_submit_button'),
                        onPressed: _saving ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _categoryAccent(selectedCat),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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
                            : Text(
                                existing == null
                                    ? 'Simpan $selectedCat'
                                    : 'Perbarui $selectedCat',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart' show Either;

import '../../../../core/ui/app_components.dart';
import '../../../authentication/domain/entities/authentication.dart';

typedef UpdateProfileAction =
    Future<Either<String, Authentication>> Function({
      required String name,
      String? email,
    });

(Color color, IconData icon) profileRoleVisual(String role) {
  switch (role.trim().toLowerCase()) {
    case 'owner':
      return (const Color(0xFF1D4ED8), Icons.verified_user_rounded);
    case 'admin':
      return (const Color(0xFF4338CA), Icons.admin_panel_settings_rounded);
    case 'administrasi':
      return (const Color(0xFF0369A1), Icons.folder_shared_rounded);
    case 'konsultan':
      return (const Color(0xFF7C3AED), Icons.engineering_rounded);
    case 'survei':
      return (const Color(0xFF0F766E), Icons.fact_check_rounded);
    case 'pengawas':
      return (const Color(0xFF0E7490), Icons.construction_rounded);
    case 'logistik':
      return (const Color(0xFFD97706), Icons.inventory_2_rounded);
    case 'keuangan':
      return (const Color(0xFF047857), Icons.account_balance_wallet_rounded);
    case 'marketing':
      return (const Color(0xFF475569), Icons.campaign_rounded);
    default:
      return (const Color(0xFF1D4ED8), Icons.person_outline_rounded);
  }
}

Future<void> showEditProfileSheet(
  BuildContext context, {
  required Authentication? user,
  required UpdateProfileAction onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: _EditProfileSheet(user: user, onSave: onSave),
    ),
  );
}

class ProfileInfoCard extends StatelessWidget {
  final Authentication? user;
  final bool isOffline;
  final UpdateProfileAction onSave;

  const ProfileInfoCard({
    super.key,
    required this.user,
    required this.onSave,
    this.isOffline = false,
  });

  @override
  Widget build(BuildContext context) {
    final name = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : 'Pengguna SIMPRO';
    final username = (user?.username.trim().isNotEmpty ?? false)
        ? user!.username.trim()
        : 'pengguna';
    final email = user?.email.trim() ?? '';
    final roleText = user?.displayRole ?? '-';
    final roleInfo = profileRoleVisual(user?.role ?? '');
    final roleColor = roleInfo.$1;
    final roleIcon = roleInfo.$2;

    final parts = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? 'S'
        : (parts.length == 1
              ? parts.first
                    .substring(0, parts.first.length >= 2 ? 2 : 1)
                    .toUpperCase()
              : '${parts.first[0]}${parts[1][0]}'.toUpperCase());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: roleColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: roleColor.withValues(alpha: 0.3)),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: roleColor,
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  email.isNotEmpty ? '@$username • $email' : '@$username',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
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
                            roleText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: roleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('profile_edit_button'),
                      onPressed: isOffline
                          ? null
                          : () => showEditProfileSheet(
                              context,
                              user: user,
                              onSave: onSave,
                            ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1D4ED8),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: const Color(0xFFEFF6FF),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 13.5),
                      label: const Text(
                        'Edit Profil',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final Authentication? user;
  final UpdateProfileAction onSave;

  const _EditProfileSheet({required this.user, required this.onSave});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _emailCtrl = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Widget _requiredLabel(String text) {
    return Text.rich(
      TextSpan(
        text: '$text ',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        children: const [
          TextSpan(
            text: '*',
            style: TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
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
    final res = await widget.onSave(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);

    res.fold(
      (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.danger),
        );
      },
      (_) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil akun berhasil diperbarui.'),
            backgroundColor: AppColors.success,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const Text(
                'Edit Profil Akun',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _requiredLabel('Nama Lengkap'),
              const SizedBox(height: 5),
              TextFormField(
                key: const Key('edit_profile_name_field'),
                controller: _nameCtrl,
                decoration: InputDecoration(
                  hintText: 'Masukkan nama lengkap...',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama lengkap wajib diisi'
                    : null,
              ),
              const SizedBox(height: 10),
              const Text(
                'Alamat Email (Opsional)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 5),
              TextFormField(
                key: const Key('edit_profile_email_field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'nama@perusahaan.com',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                validator: (v) {
                  final val = (v ?? '').trim();
                  if (val.isNotEmpty && !val.contains('@')) {
                    return 'Format email tidak valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: user?.username ?? '-',
                      enabled: false,
                      decoration: InputDecoration(
                        labelText: 'Username (Read-Only)',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: user?.displayRole ?? '-',
                      enabled: false,
                      decoration: InputDecoration(
                        labelText: 'Role (Read-Only)',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('edit_profile_submit_button'),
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
                    _saving ? 'Menyimpan...' : 'Simpan Perubahan',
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

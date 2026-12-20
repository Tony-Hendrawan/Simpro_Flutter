import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart' show Either;

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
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
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.popupDuration,
      reverseDuration: const Duration(milliseconds: 200),
    ),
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
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _emailCtrl = TextEditingController(text: user?.email ?? '');
    _nameFocus.addListener(_onFocusChanged);
    _emailFocus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameFocus.removeListener(_onFocusChanged);
    _emailFocus.removeListener(_onFocusChanged);
    _nameFocus.dispose();
    _emailFocus.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Widget _fieldLabel(String text, {bool required = false}) {
    return Text.rich(
      TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Color(0xFF475569),
        ),
        children: required
            ? const [
                TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ]
            : const [],
      ),
    );
  }

  Future<void> _showSuccessPopup(BuildContext hostContext) {
    return showDialog<void>(
      context: hostContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.success,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Profil Diperbarui',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Perubahan profil akun Anda berhasil disimpan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: SpringPressButton(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(dialogCtx).pop(),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Selesai',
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
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final newName = _nameCtrl.text.trim();
    final newEmail = _emailCtrl.text.trim();
    final oldName = (widget.user?.name ?? '').trim();
    final oldEmail = (widget.user?.email ?? '').trim();

    if (newName == oldName && newEmail == oldEmail) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada perubahan data.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final res = await widget.onSave(
      name: newName,
      email: newEmail,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    res.fold(
      (err) {
        messenger.showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.danger),
        );
      },
      (_) {
        final hostContext = navigator.context;
        navigator.pop();
        if (hostContext.mounted) {
          _showSuccessPopup(hostContext);
        }
      },
    );
  }

  Widget _buildInput({
    required Key fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required IconData prefixIcon,
    required String hint,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    String? Function(String?)? validator,
  }) {
    final focused = focusNode.hasFocus;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (_, value, _) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: AppMotion.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: TextFormField(
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.ink,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF64748B),
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                prefixIcon,
                size: 19,
                color: focused ? AppColors.primary : AppColors.muted,
              ),
              suffixIcon: value.text.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: SpringPressButton(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => controller.clear(),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.cancel_rounded,
                            size: 17,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    )
                  : null,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.border,
                  width: 1.2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.6,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.danger,
                  width: 1.3,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.danger,
                  width: 1.6,
                ),
              ),
              errorStyle: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.danger,
              ),
            ),
            validator: validator,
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
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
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
                        Icons.manage_accounts_rounded,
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
                            'Edit Profil Akun',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Perbarui nama tampilan dan email akun Anda',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SpringPressButton(
                      key: const Key('edit_profile_close_button'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: _saving ? null : () => Navigator.of(context).pop(),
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
              const SizedBox(height: 18),
              StaggeredEntrance(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('NAMA LENGKAP', required: true),
                    const SizedBox(height: 7),
                    _buildInput(
                      fieldKey: const Key('edit_profile_name_field'),
                      controller: _nameCtrl,
                      focusNode: _nameFocus,
                      prefixIcon: Icons.person_outline_rounded,
                      hint: 'Masukkan nama lengkap...',
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama lengkap wajib diisi'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel('ALAMAT EMAIL (OPSIONAL)'),
                    const SizedBox(height: 7),
                    _buildInput(
                      fieldKey: const Key('edit_profile_email_field'),
                      controller: _emailCtrl,
                      focusNode: _emailFocus,
                      prefixIcon: Icons.mail_outline_rounded,
                      hint: 'nama@perusahaan.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      validator: (v) {
                        final val = (v ?? '').trim();
                        if (val.isNotEmpty && !val.contains('@')) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 3,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Username: @${user?.username ?? '-'}  ·  ${user?.displayRole ?? '-'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              StaggeredEntrance(
                index: 4,
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SpringPressButton(
                        key: const Key('edit_profile_cancel_button'),
                        enabled: !_saving,
                        borderRadius: BorderRadius.circular(14),
                        onTap: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: Container(
                          height: 48,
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
                        key: const Key('edit_profile_submit_button'),
                        enabled: !_saving,
                        borderRadius: BorderRadius.circular(14),
                        onTap: _saving ? null : _submit,
                        child: Container(
                          height: 48,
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
                                  'Simpan Perubahan',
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

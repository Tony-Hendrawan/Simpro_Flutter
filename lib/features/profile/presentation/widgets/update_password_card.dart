import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart' show Either;

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';

typedef UpdatePasswordAction =
    Future<Either<String, String>> Function({
      required String currentPassword,
      required String newPassword,
      required String newPasswordConfirmation,
    });

Future<void> showUpdatePasswordSheet(
  BuildContext context, {
  required UpdatePasswordAction onSave,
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
      child: _UpdatePasswordSheetContent(onSave: onSave),
    ),
  );
}

class _UpdatePasswordSheetContent extends StatefulWidget {
  final UpdatePasswordAction onSave;

  const _UpdatePasswordSheetContent({required this.onSave});

  @override
  State<_UpdatePasswordSheetContent> createState() =>
      _UpdatePasswordSheetContentState();
}

class _UpdatePasswordSheetContentState
    extends State<_UpdatePasswordSheetContent> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _currentFocus = FocusNode();
  final _newFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _saving = false;
  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;

  @override
  void initState() {
    super.initState();
    _currentFocus.addListener(_onFocusChanged);
    _newFocus.addListener(_onFocusChanged);
    _confirmFocus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _currentFocus.removeListener(_onFocusChanged);
    _newFocus.removeListener(_onFocusChanged);
    _confirmFocus.removeListener(_onFocusChanged);
    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Widget _requiredLabel(String text) {
    return Text.rich(
      TextSpan(
        text: '$text ',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Color(0xFF475569),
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

  (String label, Color color, double progress) _strengthFor(String pwd) {
    if (pwd.isEmpty) return ('', AppColors.muted, 0);
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pwd);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pwd);
    if (pwd.length >= 10 && hasUpper && hasDigit) {
      return ('Kuat', const Color(0xFF047857), 1.0);
    }
    if (pwd.length >= 8) {
      return ('Sedang', const Color(0xFFD97706), 0.65);
    }
    return ('Lemah', const Color(0xFFDC2626), 0.3);
  }

  Future<void> _showSuccessPopup(BuildContext hostContext, String message) {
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
              'Kata Sandi Diperbarui',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message.trim().isNotEmpty
                  ? message
                  : 'Kata sandi akun Anda berhasil diperbarui.',
              textAlign: TextAlign.center,
              style: const TextStyle(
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Periksa kembali data yang wajib diisi.'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final res = await widget.onSave(
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
      newPasswordConfirmation: _confirmCtrl.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    res.fold(
      (err) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(err),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
      },
      (msg) {
        final hostContext = navigator.context;
        navigator.pop();
        if (hostContext.mounted) {
          _showSuccessPopup(hostContext, msg);
        }
      },
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool visible,
    required VoidCallback onToggleVisible,
    required String hint,
    TextInputAction? textInputAction,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    final focused = focusNode.hasFocus;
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
        controller: controller,
        focusNode: focusNode,
        obscureText: !visible,
        textInputAction: textInputAction,
        onChanged: onChanged,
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
            Icons.lock_outline_rounded,
            size: 19,
            color: focused ? AppColors.primary : AppColors.muted,
          ),
          suffixIcon: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: SpringPressButton(
              borderRadius: BorderRadius.circular(10),
              onTap: onToggleVisible,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                  color: focused ? AppColors.primary : AppColors.muted,
                ),
              ),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.danger, width: 1.3),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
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
  }

  @override
  Widget build(BuildContext context) {
    final strength = _strengthFor(_newCtrl.text);
    final hasConfirmText = _confirmCtrl.text.isNotEmpty;
    final confirmMatches =
        hasConfirmText && _confirmCtrl.text == _newCtrl.text;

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
                        Icons.lock_reset_rounded,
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
                            'Ubah Kata Sandi',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Gunakan minimal 8 karakter untuk keamanan akun',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SpringPressButton(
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
                    _requiredLabel('KATA SANDI SAAT INI'),
                    const SizedBox(height: 7),
                    _buildPasswordField(
                      controller: _currentCtrl,
                      focusNode: _currentFocus,
                      visible: _showCurrent,
                      onToggleVisible: () =>
                          setState(() => _showCurrent = !_showCurrent),
                      hint: 'Masukkan kata sandi saat ini',
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Kata sandi saat ini wajib diisi'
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
                    _requiredLabel('KATA SANDI BARU'),
                    const SizedBox(height: 7),
                    _buildPasswordField(
                      controller: _newCtrl,
                      focusNode: _newFocus,
                      visible: _showNew,
                      onToggleVisible: () =>
                          setState(() => _showNew = !_showNew),
                      hint: 'Minimal 8 karakter',
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      validator: (v) => (v == null || v.length < 8)
                          ? 'Kata sandi baru minimal 8 karakter'
                          : null,
                    ),
                    if (_newCtrl.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: strength.$3,
                                minHeight: 5,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  strength.$2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            strength.$1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: strength.$2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tips: kombinasikan minimal 8 karakter, huruf besar & angka.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _requiredLabel('KONFIRMASI KATA SANDI BARU'),
                    const SizedBox(height: 7),
                    _buildPasswordField(
                      controller: _confirmCtrl,
                      focusNode: _confirmFocus,
                      visible: _showConfirm,
                      onToggleVisible: () =>
                          setState(() => _showConfirm = !_showConfirm),
                      hint: 'Ulangi kata sandi baru',
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      validator: (v) => (v != _newCtrl.text)
                          ? 'Konfirmasi kata sandi tidak cocok'
                          : null,
                    ),
                    if (hasConfirmText) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            confirmMatches
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 14,
                            color: confirmMatches
                                ? const Color(0xFF047857)
                                : AppColors.danger,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            confirmMatches
                                ? 'Kata sandi cocok'
                                : 'Belum cocok dengan kata sandi baru',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: confirmMatches
                                  ? const Color(0xFF047857)
                                  : AppColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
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
                                  'Simpan Sandi',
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

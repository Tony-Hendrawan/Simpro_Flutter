import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_components.dart';

/// Batas ukuran maksimal unggahan gambar per file (20 MB).
const int kMaxImageUploadBytes = 20 * 1024 * 1024;

/// Dekorasi input modern (isian biru muda, sudut membulat, fokus navy) untuk formulir & dropdown aplikasi.
InputDecoration appModernInputDecoration(String label, {IconData? icon}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.muted),
    prefixIcon: icon == null
        ? null
        : Icon(icon, size: 18, color: const Color(0xFF1E3A8A)),
    filled: true,
    fillColor: const Color(0xFFF4F8FF),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: border(const Color(0xFFD6E3F4)),
    enabledBorder: border(const Color(0xFFD6E3F4)),
    focusedBorder: border(const Color(0xFF1E3A8A), 1.4),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 1.4),
    errorStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
  );
}

/// Dropdown modern bergaya kartu untuk memilih satu nilai dari daftar opsi.
class AppModernDropdownField<T> extends StatelessWidget {
  final String label;
  final IconData icon;
  final T? value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;

  const AppModernDropdownField({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: options.contains(value) ? value : null,
      isExpanded: true,
      borderRadius: BorderRadius.circular(16),
      dropdownColor: Colors.white,
      elevation: 6,
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: Color(0xFF1E3A8A),
      ),
      decoration: appModernInputDecoration(label, icon: icon),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      items: [
        for (final o in options)
          DropdownMenuItem<T>(
            value: o,
            child: Text(labelOf(o), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Efek skala tekan mikro berbasis GPU untuk interaksi tombol & chip agar responsif tanpa lag.
class AppTapScale extends StatefulWidget {
  final Widget child;

  const AppTapScale({super.key, required this.child});

  @override
  State<AppTapScale> createState() => _AppTapScaleState();
}

class _AppTapScaleState extends State<AppTapScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        if (!_pressed) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Animasi masuk halus (fade + slide ringan) yang dibatasi stagger-nya agar bebas lag.
class AppRevealItem extends StatelessWidget {
  final int index;
  final Widget child;

  const AppRevealItem({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final ms = 200 + (index.clamp(0, 6) * 35);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Panel pencarian & chip filter status/kategori berlatar putih solid yang dipakai bersama lintas halaman.
class AppModernFilterPanel extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final List<(String, String)> filters;
  final String selected;
  final VoidCallback onTextChanged;
  final VoidCallback onSubmit;
  final VoidCallback onClear;
  final ValueChanged<String> onSelect;
  final Widget? footer;
  final int revealIndex;

  const AppModernFilterPanel({
    super.key,
    required this.controller,
    required this.hint,
    required this.filters,
    required this.selected,
    required this.onTextChanged,
    required this.onSubmit,
    required this.onClear,
    required this.onSelect,
    this.footer,
    this.revealIndex = 1,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: c, width: w),
        );
    return AppRevealItem(
      index: revealIndex,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD6E3F4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B1E3A8A),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            TextField(
              controller: controller,
              onChanged: (_) => onTextChanged(),
              onSubmitted: (_) => onSubmit(),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle:
                    const TextStyle(fontSize: 12.5, color: AppColors.muted),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 19,
                  color: Color(0xFF1E3A8A),
                ),
                suffixIcon: controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 17),
                        onPressed: onClear,
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF4F8FF),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                border: border(const Color(0xFFD6E3F4)),
                enabledBorder: border(const Color(0xFFD6E3F4)),
                focusedBorder: border(const Color(0xFF1E3A8A), 1.3),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: AppTapScale(
                        child: ChoiceChip(
                          showCheckmark: false,
                          label: Text(
                            f.$2,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: selected == f.$1
                                  ? Colors.white
                                  : const Color(0xFF1E3A8A),
                            ),
                          ),
                          selected: selected == f.$1,
                          selectedColor: const Color(0xFF1E3A8A),
                          backgroundColor: const Color(0xFFF1F5FB),
                          side: BorderSide(
                            color: selected == f.$1
                                ? const Color(0xFF1E3A8A)
                                : const Color(0xFFD6E3F4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (_) => onSelect(f.$1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(alignment: Alignment.centerLeft, child: footer),
              ),
          ],
        ),
      ),
    );
  }
}

/// Chip informasi kecil (ikon + label) bernuansa biru lembut untuk kartu modern.
class AppInfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const AppInfoPill({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD6E3F4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF1E3A8A)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E3A8A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Menyaring daftar file hasil picker agar hanya menerima berkas <= [maxBytes] (bawaan 20 MB),
/// sambil menampilkan pop-up [showImageTooLargePopup] jika ada file yang melampaui batas.
Future<List<XFile>> filterPickedImagesWithinLimit(
  BuildContext context,
  List<XFile> candidates, {
  required int remainingSlots,
  int maxBytes = kMaxImageUploadBytes,
}) async {
  final accepted = <XFile>[];
  String? oversizedName;
  int? oversizedBytes;

  for (final file in candidates) {
    if (accepted.length >= remainingSlots) break;
    var len = 0;
    try {
      len = await file.length();
    } catch (_) {}

    if (len > maxBytes) {
      oversizedName ??= file.name;
      oversizedBytes ??= len;
      continue;
    }
    accepted.add(file);
  }

  if (oversizedName != null && context.mounted) {
    await showImageTooLargePopup(
      context,
      fileName: oversizedName,
      sizeBytes: oversizedBytes,
    );
  }

  return accepted;
}

/// Pop-up modern dan sederhana untuk memberi tahu pengguna bila ukuran gambar/lampiran terlalu besar.
Future<void> showImageTooLargePopup(
  BuildContext context, {
  String? fileName,
  int? sizeBytes,
  String? serverMessage,
}) {
  final sizeMb = sizeBytes != null && sizeBytes > 0
      ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : null;
  final showServerDiag = serverMessage != null &&
      (serverMessage.contains('post_max_size') ||
          serverMessage.contains('upload_max_filesize') ||
          serverMessage.contains('server API'));

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Ukuran Gambar Terlalu Besar',
    barrierColor: const Color(0x88091020),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogCtx, _, _) {
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Material(
                color: Colors.white,
                elevation: 16,
                shadowColor: const Color(0x220F172A),
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFFFE4E6)),
                        ),
                        child: const Icon(
                          Icons.photo_size_select_large_rounded,
                          color: AppColors.danger,
                          size: 27,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Ukuran Gambar Terlalu Besar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (fileName != null && fileName.isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            sizeMb != null ? '$fileName ($sizeMb)' : fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                      const Text(
                        'Maksimal ukuran gambar adalah 20 MB per file. Pilih foto dengan ukuran lebih kecil atau perkecil resolusi gambar, lalu coba lagi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.8,
                          height: 1.45,
                          color: AppColors.muted,
                        ),
                      ),
                      if (showServerDiag) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Text(
                            serverMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          key: const Key('image_too_large_ok_button'),
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Mengerti',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, animation, _, child) {
      final scale = Tween<double>(begin: 0.88, end: 1.0).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
      );
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: scale, child: child),
      );
    },
  );
}

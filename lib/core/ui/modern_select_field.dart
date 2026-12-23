import 'package:flutter/material.dart';

import 'app_components.dart';
import 'app_motion.dart';

/// Dekorasi text input modern bergaya putih bersih dengan border halus dan fokus navy (#000080).
InputDecoration appCleanInputDecoration(String label, {IconData? icon}) {
  OutlineInputBorder border(Color color, [double width = 1.1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: AppColors.muted,
    ),
    floatingLabelStyle: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.primary,
    ),
    prefixIcon: icon == null
        ? null
        : Icon(icon, size: 18, color: AppColors.muted),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(const Color(0xFFE2E8F0)),
    enabledBorder: border(const Color(0xFFDDE3EC)),
    focusedBorder: border(AppColors.primary, 1.6),
    errorBorder: border(AppColors.danger, 1.2),
    focusedErrorBorder: border(AppColors.danger, 1.6),
    errorStyle: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: AppColors.danger,
    ),
  );
}

/// Model opsi untuk [ModernSelectField].
class ModernSelectOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  const ModernSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
  });
}

/// Dropdown modern berbasis bottom sheet dengan ikon, animasi chevron, pencarian otomatis,
/// dan validasi [FormField] yang mulus.
class ModernSelectField<T> extends StatefulWidget {
  final String label;
  final String hint;
  final IconData icon;
  final T? value;
  final List<ModernSelectOption<T>> options;
  final ValueChanged<T?> onChanged;
  final FormFieldValidator<T>? validator;

  const ModernSelectField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.validator,
  });

  @override
  State<ModernSelectField<T>> createState() => _ModernSelectFieldState<T>();
}

class _ModernSelectFieldState<T> extends State<ModernSelectField<T>> {
  bool _open = false;

  ModernSelectOption<T>? _findSelected(T? current) {
    for (final o in widget.options) {
      if (o.value == current) return o;
    }
    return null;
  }

  Future<void> _openPicker(FormFieldState<T> field) async {
    FocusScope.of(context).unfocus();
    setState(() => _open = true);
    final result = await showModalBottomSheet<ModernSelectOption<T>>(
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
      builder: (_) => _ModernSelectPickerSheet<T>(
        title: widget.label.replaceAll(' *', ''),
        options: widget.options,
        selectedValue: field.value,
      ),
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (result != null) {
      field.didChange(result.value);
      widget.onChanged(result.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      initialValue: widget.value,
      validator: widget.validator,
      builder: (field) {
        final effectiveValue = widget.value;
        if (field.value != effectiveValue) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && field.value != widget.value) {
              field.didChange(widget.value);
            }
          });
        }
        final selected = _findSelected(effectiveValue);
        final hasError = field.hasError;
        final borderColor = hasError
            ? AppColors.danger
            : (_open ? AppColors.primary : const Color(0xFFDDE3EC));
        final borderWidth = (_open || hasError) ? 1.5 : 1.1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpringPressButton(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openPicker(field),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: AppMotion.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _open ? const Color(0xFFF8FAFF) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: borderWidth),
                  boxShadow: _open
                      ? const [
                          BoxShadow(
                            color: Color(0x14000080),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: hasError
                            ? AppColors.dangerSoft
                            : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        widget.icon,
                        size: 17,
                        color: hasError ? AppColors.danger : AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: hasError
                                  ? AppColors.danger
                                  : (_open
                                        ? AppColors.primary
                                        : AppColors.muted),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            selected?.label ?? widget.hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected != null
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected != null
                                  ? AppColors.ink
                                  : AppColors.muted,
                            ),
                          ),
                          if (selected?.subtitle != null &&
                              selected!.subtitle!.isNotEmpty)
                            Text(
                              selected.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: AppMotion.easeOut,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: _open ? AppColors.primary : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: AppMotion.easeOut,
              alignment: Alignment.topLeft,
              child: hasError
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 5, 12, 0),
                      child: Text(
                        field.errorText!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}

class _ModernSelectPickerSheet<T> extends StatefulWidget {
  final String title;
  final List<ModernSelectOption<T>> options;
  final T? selectedValue;

  const _ModernSelectPickerSheet({
    required this.title,
    required this.options,
    required this.selectedValue,
  });

  @override
  State<_ModernSelectPickerSheet<T>> createState() =>
      _ModernSelectPickerSheetState<T>();
}

class _ModernSelectPickerSheetState<T>
    extends State<_ModernSelectPickerSheet<T>> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showSearch = widget.options.length > 5;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = widget.options.where((o) {
      if (q.isEmpty) return true;
      return o.label.toLowerCase().contains(q) ||
          (o.subtitle ?? '').toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            10,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  SpringPressButton(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(99),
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
              if (showSearch) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: appCleanInputDecoration('Cari...').copyWith(
                    hintText: 'Cari...',
                    labelText: null,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'Tidak ada pilihan yang cocok.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final opt = filtered[i];
                      final selected = opt.value == widget.selectedValue;
                      return StaggeredEntrance(
                        index: i < 8 ? i : 7,
                        child: SpringPressButton(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(context, opt),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primarySoft
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? AppColors.primary
                                    : const Color(0xFFE2E8F0),
                                width: selected ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                if (opt.icon != null) ...[
                                  Icon(
                                    opt.icon,
                                    size: 18,
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.muted,
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        opt.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.ink,
                                        ),
                                      ),
                                      if (opt.subtitle != null &&
                                          opt.subtitle!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          opt.subtitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (selected)
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

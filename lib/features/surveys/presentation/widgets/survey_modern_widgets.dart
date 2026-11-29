import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/models/survey_model.dart';
import '../../domain/entities/survey_entity.dart';

/// Warna status survei yang dipakai bersama halaman Survei Lokasi & Validasi Survei.
Color surveyStatusColor(String status) => switch (status) {
      'approved' => AppColors.success,
      'rejected' => AppColors.danger,
      'pending' || 'review' => AppColors.warning,
      _ => AppColors.muted,
    };

/// Dekorasi input modern untuk form & dropdown survei.
InputDecoration surveyInputDecoration(String label, {IconData? icon}) =>
    appModernInputDecoration(label, icon: icon);

/// Dropdown modern bergaya kartu untuk memilih satu nilai dari daftar tetap.
class SurveyDropdownField<T> extends StatelessWidget {
  final String label;
  final IconData icon;
  final T? value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;

  const SurveyDropdownField({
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
    return AppModernDropdownField<T>(
      label: label,
      icon: icon,
      value: value,
      options: options,
      labelOf: labelOf,
      onChanged: onChanged,
    );
  }
}

/// Wadah kartu survei bergaya minimalis modern.
class SurveyCardShell extends StatelessWidget {
  final Widget child;

  const SurveyCardShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD6E3F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A1E3A8A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Lencana status survei (Draft, Diajukan, Disetujui, dst.).
class SurveyStatusBadge extends StatelessWidget {
  final String status;

  const SurveyStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = surveyStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        status.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// Panel kaca berisi pencarian + chip filter status, dipakai bersama oleh halaman Survei & Validasi.
class SurveyFilterPanel extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final List<(String, String)> filters;
  final String selected;
  final VoidCallback onTextChanged;
  final VoidCallback onSubmit;
  final VoidCallback onClear;
  final ValueChanged<String> onSelect;
  final Widget? footer;

  const SurveyFilterPanel({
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
  });

  @override
  Widget build(BuildContext context) {
    return AppModernFilterPanel(
      controller: controller,
      hint: hint,
      filters: filters,
      selected: selected,
      onTextChanged: onTextChanged,
      onSubmit: onSubmit,
      onClear: onClear,
      onSelect: onSelect,
      footer: footer,
    );
  }
}

/// Deretan lampiran survei: foto dapat diketuk (pratinjau zoom), dokumen non-foto dapat diunduh bila [onOpenDocument] diberikan.
class SurveyDocumentsStrip extends StatelessWidget {
  final SurveyModel survey;
  final ValueChanged<SurveyDocumentItem>? onOpenDocument;

  const SurveyDocumentsStrip({
    super.key,
    required this.survey,
    this.onOpenDocument,
  });

  @override
  Widget build(BuildContext context) {
    if (survey.documents.isEmpty || !AppServices.isInitialized) {
      return const SizedBox.shrink();
    }
    final photoUrls = [
      for (final d in survey.documents)
        if (d.fileType == 'photo') d.fileUrl,
    ];
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: survey.documents.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final d = survey.documents[i];
          if (d.fileType != 'photo') return _documentChip(d);
          final photoIndex = photoUrls.indexOf(d.fileUrl);
          return ProgressTapScale(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('survey_photo_${survey.id}_$i'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => showPhotoPreviewDialog(
                  ctx,
                  photos: photoUrls,
                  initialIndex: photoIndex < 0 ? 0 : photoIndex,
                  title: survey.projectName,
                ),
                child: Stack(
                  children: [
                    AuthenticatedImage(
                      url: d.fileUrl,
                      mediaService: AppServices.instance.media,
                      width: 96,
                      height: 72,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xAA0F172A),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.zoom_in_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _documentChip(SurveyDocumentItem d) {
    final tappable = onOpenDocument != null;
    return Material(
      color: const Color(0xFFF4F8FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFD6E3F4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tappable ? () => onOpenDocument!(d) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tappable
                    ? Icons.picture_as_pdf_outlined
                    : Icons.insert_drive_file_outlined,
                size: 16,
                color: const Color(0xFF1E3A8A),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  d.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E3A8A),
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

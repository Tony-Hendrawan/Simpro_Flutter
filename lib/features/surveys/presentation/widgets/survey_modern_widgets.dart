import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/media/auth_media_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/modern_form_widgets.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/models/survey_model.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/survey_entity.dart';

/// Parse input angka survei (mendukung format Indonesia `1.500`, `12,5`, maupun unit seperti `m2` / `mdpl`).
double? parseSurveyMetric(String raw) {
  var cleaned = raw
      .trim()
      .toLowerCase()
      .replaceAll('m²', '')
      .replaceAll('m2', '')
      .replaceAll('mdpl', '')
      .replaceAll(RegExp(r'\s+'), '');
  if (cleaned.isEmpty) return null;

  if (cleaned.contains('.') && cleaned.contains(',')) {
    cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(cleaned)) {
    cleaned = cleaned.replaceAll('.', '');
  } else {
    cleaned = cleaned.replaceAll(',', '.');
  }

  return double.tryParse(cleaned);
}

/// Format angka luas/elevasi dengan pemisah ribuan Indonesia yang rapi (tanpa `.0` berlebih).
String formatSurveyMetric(
  double? value, {
  String unit = '',
  String empty = '-',
}) {
  if (value == null) return empty;
  final whole = value.truncate();
  final fraction = (value - whole).abs();
  final formattedWhole = whole == 0
      ? '0'
      : '${value < 0 ? '-' : ''}${AppFormatters.formatThousandDots(whole.abs())}';
  final fractionDigits = fraction
      .toStringAsFixed(2)
      .substring(2)
      .replaceFirst(RegExp(r'0+$'), '');
  final numText =
      fractionDigits.isEmpty ? formattedWhole : '$formattedWhole,$fractionDigits';
  return unit.isEmpty ? numText : '$numText $unit';
}

/// Kartu ringkas spesifikasi fisik lahan (Luas Lahan, Elevasi, Jenis Tanah, Kontur).
class SurveyLandSpecsBox extends StatelessWidget {
  final SurveyModel survey;

  const SurveyLandSpecsBox({super.key, required this.survey});

  @override
  Widget build(BuildContext context) {
    Widget cell(IconData icon, String label, String value) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: const Color(0xFFD6E3F4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 13, color: const Color(0xFF1E3A8A)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE6F4)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: cell(
                  Icons.square_foot_rounded,
                  'Luas Lahan',
                  formatSurveyMetric(
                    survey.areaSize,
                    unit: 'm²',
                    empty: 'Belum diisi',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: cell(
                  Icons.terrain_rounded,
                  'Elevasi',
                  formatSurveyMetric(
                    survey.elevation,
                    unit: 'mdpl',
                    empty: 'Belum diisi',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: cell(
                  Icons.layers_rounded,
                  'Jenis Tanah',
                  (survey.soilType ?? '').isNotEmpty ? survey.soilType! : '-',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: cell(
                  Icons.landscape_rounded,
                  'Kontur',
                  (survey.contour ?? '').isNotEmpty ? survey.contour! : '-',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Warna status survei yang dipakai bersama halaman Survei Lokasi & Validasi Survei.
Color surveyStatusColor(String status) => switch (status.trim().toLowerCase()) {
      'approved' || 'accepted' => AppColors.success,
      'rejected' => AppColors.danger,
      'review' => const Color(0xFF1D4ED8),
      'pending' => AppColors.warning,
      _ => AppColors.muted,
    };

/// Label status survei dalam Bahasa Indonesia untuk lencana & ringkasan status.
String surveyStatusLabel(String status) => switch (status.trim().toLowerCase()) {
      'draft' => 'Draf',
      'pending' => 'Menunggu',
      'review' => 'Sedang Ditinjau',
      'approved' || 'accepted' => 'Diterima',
      'rejected' => 'Ditolak',
      final other => other.isEmpty
          ? '-'
          : '${other[0].toUpperCase()}${other.substring(1)}',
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

/// Lencana status survei berbahasa Indonesia (Draf, Menunggu, Sedang Ditinjau, Diterima, Ditolak).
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
        surveyStatusLabel(status),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10.5,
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

/// Sheet detail survei yang otomatis memuat `GET /site-surveys/{id}` agar data & status baca notifikasi terbaru.
Future<void> showSurveyDetailSheet(
  BuildContext context, {
  required SurveyModel survey,
  required SurveysRepository repo,
  ValueChanged<SurveyDocumentItem>? onOpenDocument,
  List<Widget> Function(BuildContext sheetContext, SurveyModel current)?
      actionsBuilder,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x66091020),
    builder: (ctx) => _SurveyDetailSheet(
      initialSurvey: survey,
      repo: repo,
      onOpenDocument: onOpenDocument,
      actionsBuilder: actionsBuilder,
    ),
  );
}

class _SurveyDetailSheet extends StatefulWidget {
  final SurveyModel initialSurvey;
  final SurveysRepository repo;
  final ValueChanged<SurveyDocumentItem>? onOpenDocument;
  final List<Widget> Function(BuildContext sheetContext, SurveyModel current)?
      actionsBuilder;

  const _SurveyDetailSheet({
    required this.initialSurvey,
    required this.repo,
    this.onOpenDocument,
    this.actionsBuilder,
  });

  @override
  State<_SurveyDetailSheet> createState() => _SurveyDetailSheetState();
}

class _SurveyDetailSheetState extends State<_SurveyDetailSheet> {
  late SurveyModel _survey = widget.initialSurvey;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _loadLatest();
  }

  Future<void> _loadLatest() async {
    if (!AppServices.isInitialized || _survey.id <= 0) return;
    setState(() => _refreshing = true);
    try {
      final latest = await widget.repo.fetchSurveyDetail(_survey.id);
      if (!mounted) return;
      setState(() {
        _survey = latest;
        _refreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _survey;
    final actions = widget.actionsBuilder?.call(context, s) ?? const <Widget>[];

    Widget row(String label, String val) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 112,
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
              Expanded(
                child: Text(
                  val,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        color: Colors.white,
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.of(context).padding.bottom + 20,
        ),
        child: SingleChildScrollView(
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
                    color: const Color(0xFFD6E3F4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (s.projectCode.isNotEmpty)
                          Text(
                            s.projectCode,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        Text(
                          s.projectName,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${s.surveyorName} · ${s.surveyDate}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SurveyStatusBadge(status: s.status),
                ],
              ),
              if (_refreshing) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(minHeight: 2),
              ],
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDCE6F4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (s.projectLocation.isNotEmpty)
                      row('Lokasi', s.projectLocation),
                    row(
                      'Luas Lahan',
                      formatSurveyMetric(s.areaSize, unit: 'm²'),
                    ),
                    row(
                      'Elevasi',
                      formatSurveyMetric(s.elevation, unit: 'mdpl'),
                    ),
                    row(
                      'Jenis Tanah',
                      (s.soilType ?? '').isNotEmpty ? s.soilType! : '-',
                    ),
                    row(
                      'Kontur',
                      (s.contour ?? '').isNotEmpty ? s.contour! : '-',
                    ),
                    row(
                      'Keterangan',
                      (s.accessibility ?? '').isNotEmpty
                          ? s.accessibility!
                          : '-',
                    ),
                  ],
                ),
              ),
              if (s.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Text(
                    'Catatan Revisi: ${s.notes}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (s.documents.isNotEmpty && AppServices.isInitialized) ...[
                const SizedBox(height: 12),
                const Text(
                  'Lampiran Survei',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                SurveyDocumentsStrip(
                  survey: s,
                  onOpenDocument: widget.onOpenDocument,
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

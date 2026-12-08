import 'dart:typed_data';

import 'package:equatable/equatable.dart';

class ReportExportResult extends Equatable {
  final String reportType;
  final String format;
  final Map<String, dynamic>? preview;
  final Uint8List? bytes;

  const ReportExportResult({
    required this.reportType,
    required this.format,
    this.preview,
    this.bytes,
  });

  @override
  List<Object?> get props => [reportType, format, preview, bytes];
}

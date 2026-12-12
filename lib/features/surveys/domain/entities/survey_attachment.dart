import 'dart:typed_data';

class SurveyAttachment {
  final String field;
  final String path;
  final String? filename;
  final Uint8List? bytes;

  const SurveyAttachment({
    required this.field,
    required this.path,
    this.filename,
    this.bytes,
  });
}

import 'dart:typed_data';

class MaterialAttachment {
  final String path;
  final String? filename;
  final Uint8List? bytes;

  const MaterialAttachment({required this.path, this.filename, this.bytes});
}

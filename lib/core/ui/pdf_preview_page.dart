import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app_components.dart';

/// Tombol modern & minimalis "Lihat" dengan ikon mata untuk pratinjau dokumen/PDF.
class ViewDocumentButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final bool filled;

  const ViewDocumentButton({
    super.key,
    required this.onPressed,
    this.label = 'Lihat',
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.visibility_outlined, size: 17),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.primarySoft,
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: Color(0xFFDBEAFE)),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      icon: const Icon(Icons.visibility_outlined, size: 15),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Halaman pratinjau PDF in-app berbasis `pdfrx` (open-source, ringan, Android 9-15).
class PdfPreviewPage extends StatefulWidget {
  final String title;
  final String? filePath;
  final Uint8List? bytes;
  final String? savedLocationHint;

  const PdfPreviewPage({
    super.key,
    required this.title,
    this.filePath,
    this.bytes,
    this.savedLocationHint,
  });

  static Future<void> openFile(
    BuildContext context, {
    required String filePath,
    required String title,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewPage(
          title: title,
          filePath: filePath,
          savedLocationHint: filePath,
        ),
      ),
    );
  }

  static Future<void> openBytes(
    BuildContext context, {
    required Uint8List bytes,
    required String title,
    String? savedLocationHint,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewPage(
          title: title,
          bytes: bytes,
          savedLocationHint: savedLocationHint,
        ),
      ),
    );
  }

  @override
  State<PdfPreviewPage> createState() => _PdfPreviewPageState();
}

class _PdfPreviewPageState extends State<PdfPreviewPage> {
  final PdfViewerController _controller = PdfViewerController();
  int _currentPage = 1;
  int _totalPages = 0;

  bool get _hasValidSource {
    if (widget.bytes != null && widget.bytes!.isNotEmpty) return true;
    final path = widget.filePath?.trim();
    if (path == null || path.isEmpty) return false;
    return File(path).existsSync();
  }

  Future<void> _saveCurrentPdf() async {
    try {
      Uint8List? data = widget.bytes;
      if ((data == null || data.isEmpty) && widget.filePath != null) {
        final f = File(widget.filePath!);
        if (await f.exists()) {
          data = await f.readAsBytes();
        }
      }
      if (data == null || data.isEmpty) return;

      final safeName = widget.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final fileName = '${safeName.isEmpty ? 'dokumen' : safeName}.pdf';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan PDF',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: data,
      );

      if (savedPath == null || !mounted) return;
      final outFile = File(savedPath);
      if (!await outFile.exists() || await outFile.length() == 0) {
        await outFile.writeAsBytes(data, flush: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('PDF berhasil disimpan: $fileName'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan PDF: $e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _onViewerReady(PdfDocument document, PdfViewerController controller) {
    if (!mounted) return;
    setState(() {
      _totalPages = document.pages.length;
      _currentPage = controller.pageNumber ?? 1;
    });
  }

  void _onPageChanged(int? pageNumber) {
    if (!mounted || pageNumber == null) return;
    setState(() => _currentPage = pageNumber);
  }

  Widget _buildViewer() {
    final params = PdfViewerParams(
      backgroundColor: AppColors.border,
      onViewerReady: _onViewerReady,
      onPageChanged: _onPageChanged,
      loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      },
      errorBannerBuilder: (context, error, stackTrace, documentRef) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 48,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Dokumen PDF tidak dapat dibuka.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (widget.bytes != null && widget.bytes!.isNotEmpty) {
      return PdfViewer.data(
        widget.bytes!,
        sourceName: widget.title,
        controller: _controller,
        params: params,
      );
    }

    return PdfViewer.file(
      widget.filePath!,
      controller: _controller,
      params: params,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.border,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            if (_totalPages > 0)
              Text(
                'Halaman $_currentPage dari $_totalPages',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted,
                ),
              ),
          ],
        ),
        actions: [
          if (_hasValidSource) ...[
            IconButton(
              key: const Key('pdf_preview_download_button'),
              tooltip: 'Unduh / Simpan PDF',
              icon: const Icon(Icons.download_rounded, size: 22),
              onPressed: _saveCurrentPdf,
            ),
            IconButton(
              tooltip: 'Perkecil',
              icon: const Icon(Icons.zoom_out_rounded, size: 21),
              onPressed: () {
                if (_controller.isReady) {
                  _controller.zoomDown();
                }
              },
            ),
            IconButton(
              tooltip: 'Perbesar',
              icon: const Icon(Icons.zoom_in_rounded, size: 21),
              onPressed: () {
                if (_controller.isReady) {
                  _controller.zoomUp();
                }
              },
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (widget.savedLocationHint != null &&
              widget.savedLocationHint!.trim().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: AppColors.background,
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tersimpan lokal: ${widget.savedLocationHint}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _hasValidSource
                ? _buildViewer()
                : const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.insert_drive_file_outlined,
                            size: 48,
                            color: AppColors.muted,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Berkas PDF belum ditemukan di perangkat.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

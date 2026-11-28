import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:open_file/open_file.dart';

/// Dialog penampil berkas PDF internal.
class MultimediaPdfDialog extends StatefulWidget {
  final File file;

  const MultimediaPdfDialog({super.key, required this.file});

  static Future<void> show(BuildContext context, File file) {
    return showDialog(
      context: context,
      builder: (_) => MultimediaPdfDialog(file: file),
    );
  }

  @override
  State<MultimediaPdfDialog> createState() => _MultimediaPdfDialogState();
}

class _MultimediaPdfDialogState extends State<MultimediaPdfDialog> {
  int _totalPages = 0;
  int _currentPage = 0;
  bool _isReady = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final fileName = widget.file.uri.pathSegments.isNotEmpty
        ? widget.file.uri.pathSegments.last
        : 'Dokumen PDF';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            color: Colors.blueGrey[800],
            child: Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.redAccent,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_isReady && _totalPages > 0)
                        Text(
                          'Halaman ${_currentPage + 1} dari $_totalPages',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.open_in_new_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                  tooltip: 'Buka di Aplikasi Lain',
                  onPressed: () => OpenFile.open(widget.file.path),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                PDFView(
                  filePath: widget.file.path,
                  enableSwipe: true,
                  swipeHorizontal: false,
                  autoSpacing: true,
                  pageFling: true,
                  pageSnap: true,
                  fitPolicy: FitPolicy.WIDTH,
                  onRender: (pages) {
                    if (mounted) {
                      setState(() {
                        _totalPages = pages ?? 0;
                        _isReady = true;
                      });
                    }
                  },
                  onPageChanged: (page, total) {
                    if (mounted) {
                      setState(() {
                        _currentPage = page ?? 0;
                        _totalPages = total ?? _totalPages;
                      });
                    }
                  },
                  onError: (error) {
                    if (mounted) {
                      setState(() {
                        _errorMessage = error.toString();
                      });
                    }
                  },
                  onPageError: (page, error) {
                    if (mounted) {
                      setState(() {
                        _errorMessage = 'Halaman $page: $error';
                      });
                    }
                  },
                ),
                if (!_isReady && _errorMessage == null)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.blueGrey),
                  ),
                if (_errorMessage != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Colors.redAccent,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Gagal memuat PDF:\n$_errorMessage',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

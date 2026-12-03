import 'dart:io';
import 'package:flutter/material.dart';

/// Dialog untuk menampilkan pratinjau gambar secara cepat dengan dukungan zoom/pan.
class MultimediaImageDialog extends StatelessWidget {
  final File file;

  const MultimediaImageDialog({super.key, required this.file});

  static Future<void> show(BuildContext context, File file) {
    return showDialog(
      context: context,
      useSafeArea: false,
      builder: (_) => MultimediaImageDialog(file: file),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fileName = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : 'Gambar';

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: const Color(0xFF1E1E1E),
              child: Row(
                children: [
                  const Icon(
                    Icons.image_outlined,
                    color: Colors.white70,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: SizedBox.expand(
                  child: Image.file(
                    file,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Gagal memuat gambar',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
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
}

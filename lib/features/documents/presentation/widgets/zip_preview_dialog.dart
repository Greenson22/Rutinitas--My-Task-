import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import '../../../../core/presentation/widgets/base_popup_dialog.dart';
import '../../../../core/presentation/widgets/confirm_dialog.dart';

class ZipPreviewDialog extends StatefulWidget {
  final File zipFile;
  final String? extractTargetDirPath;
  final Future<void> Function(String folderName)? onEnsureFolder;
  final VoidCallback? onExtracted;

  const ZipPreviewDialog({
    super.key,
    required this.zipFile,
    this.extractTargetDirPath,
    this.onEnsureFolder,
    this.onExtracted,
  });

  static Future<void> show({
    required BuildContext context,
    required File zipFile,
    String? extractTargetDirPath,
    Future<void> Function(String folderName)? onEnsureFolder,
    VoidCallback? onExtracted,
  }) {
    return showDialog(
      context: context,
      builder: (_) => ZipPreviewDialog(
        zipFile: zipFile,
        extractTargetDirPath: extractTargetDirPath,
        onEnsureFolder: onEnsureFolder,
        onExtracted: onExtracted,
      ),
    );
  }

  @override
  State<ZipPreviewDialog> createState() => _ZipPreviewDialogState();
}

class _ZipPreviewDialogState extends State<ZipPreviewDialog> {
  bool _isLoading = true;
  bool _isExtracting = false;
  String? _error;
  List<ArchiveFile> _entries = [];
  int _totalUncompressedSize = 0;

  @override
  void initState() {
    super.initState();
    _loadZipContents();
  }

  Future<void> _loadZipContents() async {
    try {
      final bytes = await widget.zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      final entries = archive.files.toList()
        ..sort((a, b) {
          if (a.isFile != b.isFile) return a.isFile ? 1 : -1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      int total = 0;
      for (final f in entries) {
        if (f.isFile) total += f.size;
      }
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _totalUncompressedSize = total;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal membaca file ZIP: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _extractHere() async {
    final targetPath = widget.extractTargetDirPath;
    if (targetPath == null || _isExtracting) return;
    setState(() => _isExtracting = true);
    try {
      final zipName = widget.zipFile.uri.pathSegments.last
          .replaceAll(RegExp(r'\.zip$', caseSensitive: false), '');
      final outDir = Directory('$targetPath/$zipName');
      await outDir.create(recursive: true);

      final bytes = await widget.zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      // Deteksi file dengan nama yang sama di folder tujuan.
      final duplicates = <String>[];
      for (final file in archive) {
        if (!file.isFile) continue;
        final outFile = File('${outDir.path}/${file.name}');
        if (await outFile.exists()) {
          duplicates.add(file.name);
        }
      }

      if (duplicates.isNotEmpty) {
        if (!mounted) return;
        final preview = duplicates.take(5).join('\n• ');
        final more = duplicates.length > 5
            ? '\n...dan ${duplicates.length - 5} berkas lainnya'
            : '';
        final overwrite = await ConfirmDialog.show(
          context: context,
          title: 'Nama File Sama',
          message:
              '${duplicates.length} berkas sudah ada di folder "$zipName":\n• $preview$more\n\nTimpa berkas yang sama?',
          confirmText: 'Timpa',
          cancelText: 'Batal',
          themeColor: Colors.orange[800]!,
          icon: Icons.warning_amber_rounded,
        );
        if (!overwrite) {
          if (mounted) setState(() => _isExtracting = false);
          return;
        }
      }

      int extractedCount = 0;
      for (final file in archive) {
        final outPath = '${outDir.path}/${file.name}';
        if (file.isFile) {
          final outFile = File(outPath);
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
          extractedCount++;
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }
      if (widget.onEnsureFolder != null) {
        await widget.onEnsureFolder!(zipName);
      }
      if (!mounted) return;
      widget.onExtracted?.call();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil mengekstrak $extractedCount berkas ke folder "$zipName".'
            '${duplicates.isNotEmpty ? ' (${duplicates.length} ditimpa)' : ''}',
          ),
          backgroundColor: Colors.teal,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExtracting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekstrak ZIP: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final fileName = widget.zipFile.uri.pathSegments.last;
    final fileCount = _entries.where((e) => e.isFile).length;
    final folderCount = _entries.where((e) => !e.isFile).length;

    return BasePopupDialog(
      themeColor: Colors.indigo,
      titleColor: Colors.white,
      title: Row(
        children: [
          const Icon(Icons.folder_zip_rounded, color: Colors.white, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 400),
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.indigo),
                    SizedBox(height: 12),
                    Text('Membaca isi arsip ZIP...'),
                  ],
                ),
              )
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Text(
                          '$fileCount berkas${folderCount > 0 ? ' • $folderCount folder' : ''} • ${_formatSize(_totalUncompressedSize)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      if (_entries.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'Arsip ZIP ini kosong.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            itemCount: _entries.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final entry = _entries[idx];
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  entry.isFile
                                      ? Icons.insert_drive_file_outlined
                                      : Icons.folder_rounded,
                                  color: entry.isFile
                                      ? Colors.indigo
                                      : Colors.amber[700],
                                  size: 20,
                                ),
                                title: Text(
                                  entry.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                trailing: entry.isFile
                                    ? Text(
                                        _formatSize(entry.size),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.grey[600],
                                        ),
                                      )
                                    : null,
                              );
                            },
                          ),
                        ),
                    ],
                  ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            if (widget.extractTargetDirPath != null &&
                !_isLoading &&
                _error == null &&
                _entries.isNotEmpty)
              TextButton.icon(
                onPressed: _isExtracting ? null : _extractHere,
                icon: _isExtracting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.unarchive_outlined, size: 18),
                label: Text(_isExtracting ? 'Mengekstrak...' : 'Ekstrak'),
              ),
            const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }
}

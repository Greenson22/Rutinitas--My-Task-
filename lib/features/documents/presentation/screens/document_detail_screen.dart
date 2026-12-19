// lib/features/documents/presentation/screens/document_detail_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_progress_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import '../../../../core/services/assistive_ball_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:rutinitasku/features/multimedia/services/multimedia_opener_service.dart'; // MENGGUNAKAN open_file biasa untuk mengatasi konflik duplikasi class
import 'package:share_plus/share_plus.dart';
import 'package:rutinitasku/core/presentation/widgets/adaptive_banner_ad.dart'; // <--- IMPORT WIDGET ADMOB BARU DARI CORE[cite: 2]
import '../../../../core/presentation/widgets/universal_empty_state.dart';
import '../../../../core/presentation/widgets/base_detail_list_screen.dart';
import '../../data/models/document_model.dart';
import '../../data/services/document_checklist_link_service.dart';
import '../../data/services/document_file_service.dart';
import '../controllers/documents_controller.dart';
import '../widgets/zip_preview_dialog.dart';
import '../widgets/document_emoji_picker.dart';

class DocumentDetailScreen extends StatefulWidget {
  final DocumentGroup group;
  final String baseDir;
  final String? initialFolderId;

  const DocumentDetailScreen({
    super.key,
    required this.group,
    required this.baseDir,
    this.initialFolderId,
  });

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  late DocumentsController _documentsController;
  late DocumentFileService _fileService;
  final DocumentChecklistLinkService _linkService =
      DocumentChecklistLinkService();
  List<File> physicalFiles = [];
  List<DocumentFolder> _childFolders = [];
  Map<String, ({int folderCount, int fileCount})> _folderCounts = {};
  String? _currentFolderId;
  bool isLoading = false;

  String _currentSortType = 'manual';

  DocumentGroup get _currentGroup =>
      _documentsController.allGroupRaw
          .where((g) => g.id == widget.group.id)
          .firstOrNull ??
      widget.group;

  @override
  void initState() {
    super.initState();
    _currentSortType = widget.group.sortType;
    _currentFolderId = widget.initialFolderId;
    _documentsController = DocumentsController();
    _fileService = DocumentFileService(baseDir: widget.baseDir);
    _loadPhysicalFiles();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final folderName = _currentFolderId != null
          ? _currentGroup.folders
              .where((f) => f.id == _currentFolderId)
              .map((f) => f.name)
              .firstOrNull
          : null;
      final displayTitle = folderName != null
          ? '${widget.group.groupName} / $folderName'
          : widget.group.groupName;
      AssistiveBallService.instance.setCurrentPage(
        PinnedPageItem(
          id: 'doc_detail_${widget.group.id}_${_currentFolderId ?? 'root'}',
          title: displayTitle,
          subtitle: 'My Documents Detail',
          routeType: 'document_detail',
          payload: '${widget.group.id}|${_currentFolderId ?? ''}',
        ),
      );
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadPhysicalFiles() async {
    setState(() => isLoading = true);
    try {
      await _documentsController.loadGroupsData();
      final group = _currentGroup;
      final relPath = _documentsController.folderRelativePath(
        group,
        _currentFolderId,
      );
      final listing = await _fileService.listDirectory(
        group.id,
        relativePath: relPath,
      );
      final folders = _documentsController.getChildFolders(
        group,
        _currentFolderId,
      );
      final counts = <String, ({int folderCount, int fileCount})>{};
      for (final folder in folders) {
        final folderPath = _documentsController.folderRelativePath(
          group,
          folder.id,
        );
        counts[folder.id] = await _fileService.countDirectoryEntries(
          group.id,
          relativePath: folderPath,
        );
      }

      if (mounted) {
        setState(() {
          _childFolders = folders;
          _folderCounts = counts;
          physicalFiles = listing.files;
        });
        _handleSort(_currentSortType);
      }
    } catch (e) {
      debugPrint("Gagal memuat daftar file fisik: $e");
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  void _handleSort(String sortType, {bool persist = false}) {
    setState(() {
      _currentSortType = sortType;
      _currentGroup.sortType = sortType;
      if (sortType == 'az') {
        physicalFiles.sort((a, b) {
          final nameA = a.path.split('/').last.toLowerCase();
          final nameB = b.path.split('/').last.toLowerCase();
          return nameA.compareTo(nameB);
        });
      } else if (sortType == 'za') {
        physicalFiles.sort((a, b) {
          final nameA = a.path.split('/').last.toLowerCase();
          final nameB = b.path.split('/').last.toLowerCase();
          return nameB.compareTo(nameA);
        });
      } else {
        physicalFiles.sort((a, b) {
          return a.lastModifiedSync().compareTo(b.lastModifiedSync());
        });
      }
    });
    if (persist) {
      _documentsController.saveGroupDataToFile(_currentGroup);
    }
  }

  // =========================================================================
  // HELPER FUNCTION 1: SEBELAH KIRI - CONTAINER CIRCLE + ICON SESUAI EKSTENSI
  // =========================================================================
  Widget _getFileIconWidget(String filePath) {
    final File file = File(filePath);
    final String fileName = filePath.split('/').last.toLowerCase();
    final String extension = fileName.contains('.')
        ? fileName.split('.').last
        : '';

    // 1. CEK EKSTENSI GAMBAR UNTUK MEMBERIKAN THUMBNAIL NYATA
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
    if (imageExtensions.contains(extension)) {
      return Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFF5F5F5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.file(
            file,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              // Fallback ikon jika gambar gagal dimuat (misal korup atau permission)
              return const Icon(
                Icons.broken_image_rounded,
                color: Colors.grey,
                size: 20,
              );
            },
          ),
        ),
      );
    }

    // 2. DEFINE VALUE SEPERTI BIASA UNTUK NON-GAMBAR
    IconData iconData = Icons.insert_drive_file_rounded;
    Color iconColor = const Color(0xFF3F51B5);
    Color bgColor = const Color(0xFFE8EAF6);

    switch (extension) {
      // Documents & Text
      case 'pdf':
        iconData = Icons.picture_as_pdf_rounded;
        iconColor = Colors.red.shade700;
        bgColor = Colors.red.shade50;
        break;
      case 'doc':
      case 'docx':
      case 'odt':
      case 'rtf':
        iconData = Icons.description_rounded;
        iconColor = Colors.blue.shade700;
        bgColor = Colors.blue.shade50;
        break;
      case 'xls':
      case 'xlsx':
      case 'ods':
      case 'csv':
        iconData = Icons.table_view_rounded;
        iconColor = Colors.green.shade700;
        bgColor = Colors.green.shade50;
        break;
      case 'ppt':
      case 'pptx':
      case 'odp':
        iconData = Icons.slideshow_rounded;
        iconColor = Colors.orange.shade700;
        bgColor = Colors.orange.shade50;
        break;
      case 'txt':
      case 'log':
        iconData = Icons.article_rounded;
        iconColor = Colors.blueGrey.shade700;
        bgColor = Colors.blueGrey.shade50;
        break;

      // Audio
      case 'mp3':
      case 'wav':
      case 'm4a':
      case 'flac':
      case 'ogg':
      case 'aac':
      case 'wma':
        iconData = Icons.audiotrack_rounded;
        iconColor = Colors.teal.shade700;
        bgColor = Colors.teal.shade50;
        break;

      // Video
      case 'mp4':
      case 'mkv':
      case 'avi':
      case 'mov':
      case 'wmv':
      case 'flv':
      case 'webm':
      case '3gp':
        iconData = Icons.video_collection_rounded;
        iconColor = Colors.red.shade900;
        bgColor = Colors.red.shade100;
        break;

      // Archives / Compressed
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
        iconData = Icons.folder_zip_rounded;
        iconColor = Colors.amber.shade900;
        bgColor = Colors.amber.shade50;
        break;

      // Code / Programming
      case 'dart':
      case 'java':
      case 'py':
      case 'js':
      case 'ts':
      case 'html':
      case 'css':
      case 'cpp':
      case 'c':
      case 'kt':
      case 'swift':
      case 'php':
      case 'xml':
      case 'yaml':
      case 'json':
        iconData = Icons.code_rounded;
        iconColor = Colors.deepPurpleAccent;
        bgColor = Colors.deepPurple.shade50;
        break;

      // Database
      case 'db':
      case 'sqlite':
      case 'sql':
        iconData = Icons.storage_rounded;
        iconColor = Colors.blueGrey.shade900;
        bgColor = Colors.blueGrey.shade100;
        break;

      // Executables / System
      case 'apk':
        iconData = Icons.android_rounded;
        iconColor = Colors.lightGreen.shade800;
        bgColor = Colors.lightGreen.shade50;
        break;
      case 'exe':
      case 'msi':
        iconData = Icons.laptop_windows_rounded;
        iconColor = Colors.lightBlue.shade900;
        bgColor = Colors.lightBlue.shade100;
        break;

      default:
        iconData = Icons.insert_drive_file_rounded;
        iconColor = Colors.grey.shade700;
        bgColor = Colors.grey.shade200;
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      child: Icon(iconData, color: iconColor, size: 20),
    );
  }

  // =========================================================================
  // HELPER FUNCTION 2: FORMALISASI UKURAN FILE (B, KB, MB, GB)
  // =========================================================================
  String _getFileSizeString(File file) {
    try {
      final int bytes = file.lengthSync();
      if (bytes <= 0) return "0 B";
      const suffixes = ["B", "KB", "MB", "GB", "TB"];
      var i = (bytes.toString().length - 1) / 3;
      int floorIndex = i.floor();
      double num = bytes / (1024 * floorIndex * 1024);
      if (floorIndex == 0) num = bytes.toDouble();
      if (floorIndex == 1) num = bytes / 1024;
      if (floorIndex == 2) num = bytes / (1024 * 1024);
      if (floorIndex == 3) num = bytes / (1024 * 1024 * 1024);

      return "${num.toStringAsFixed(1)} ${suffixes[floorIndex]}";
    } catch (_) {
      return "0 B";
    }
  }

  // =========================================================================
  // HELPER FUNCTION 3: FORMALISASI TANGGAL FILE (YYYY-MM-DD HH:MM)
  // =========================================================================
  String _getFileDateString(File file) {
    try {
      final DateTime date = file.lastModifiedSync();
      final String year = date.year.toString();
      final String month = date.month.toString().padLeft(2, '0');
      final String day = date.day.toString().padLeft(2, '0');
      final String hour = date.hour.toString().padLeft(2, '0');
      final String minute = date.minute.toString().padLeft(2, '0');
      return "$year-$month-$day $hour:$minute";
    } catch (_) {
      return "-";
    }
  }

  Future<void> _importFileFromDevice() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        allowMultiple: true,
      );
      if (result != null && result.files.isNotEmpty) {
        setState(() => isLoading = true);

        int successCount = 0;

        for (var pickedFile in result.files) {
          if (pickedFile.path == null) continue;
          final File sourceFile = File(pickedFile.path!);
          final String fileName = pickedFile.name;

          DocumentNameConflictPolicy policy =
              DocumentNameConflictPolicy.keepBoth;

          if (await _fileService.fileExistsInGroup(widget.group.id, fileName)) {
            // Sembunyikan loading sejenak agar dialog terlihat jelas
            setState(() => isLoading = false);

            final String? choice = await _showDuplicateConflictDialog(fileName);
            setState(() => isLoading = true);

            if (choice == 'cancel' || choice == null) {
              continue; // Lewati file ini, lanjut ke file berikutnya jika ada
            }

            policy = choice == 'overwrite'
                ? DocumentNameConflictPolicy.overwrite
                : DocumentNameConflictPolicy.keepBoth;
          }

          final File? imported = await _fileService.importFile(
            groupId: widget.group.id,
            sourceFile: sourceFile,
            fileName: fileName,
            relativePath: _documentsController.folderRelativePath(
              _currentGroup,
              _currentFolderId,
            ),
            conflictPolicy: policy,
          );
          if (imported != null) successCount++;
        }

        await _loadPhysicalFiles();

        if (successCount > 0 && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Berhasil mengimpor $successCount dokumen!'),
              backgroundColor: Colors.teal,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Gagal mengimpor berkas luar: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<String?> _showDuplicateConflictDialog(String fileName) async {
    return await showDialog<String>(
      context: context,
      barrierDismissible: false, // Pengguna wajib memilih opsi
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text('File Sudah Ada'),
          ],
        ),
        content: Text(
          'Berkas dengan nama "$fileName" sudah ada di grup ini. Apa yang ingin Anda lakukan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'copy'),
            child: const Text(
              'Buat Salinan',
              style: TextStyle(color: Colors.teal),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'overwrite'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Timpah', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _exportPhysicalFile(File file) async {
    try {
      String? selectedDirectory = await FilePicker.getDirectoryPath();

      if (selectedDirectory != null && selectedDirectory.isNotEmpty) {
        setState(() => isLoading = true);

        final String fileName = file.path.split('/').last;
        final String targetPath = '$selectedDirectory/$fileName';

        await file.copy(targetPath);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Berhasil mengekspor "$fileName" ke direktori tujuan!',
              ),
              backgroundColor: Colors.teal,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Gagal mengekspor berkas: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor berkas: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _exportMassiveFiles(List<File> selectedFiles) async {
    if (selectedFiles.isEmpty) return;
    try {
      String? selectedDirectory = await FilePicker.getDirectoryPath();
      if (selectedDirectory != null && selectedDirectory.isNotEmpty) {
        setState(() => isLoading = true);
        int successCount = 0;

        for (var file in selectedFiles) {
          if (await file.exists()) {
            final String fileName = file.path.split('/').last;
            final String targetPath = '$selectedDirectory/$fileName';
            await file.copy(targetPath);
            successCount++;
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Berhasil mengekspor $successCount dari ${selectedFiles.length} berkas!',
              ),
              backgroundColor: Colors.teal,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Gagal melakukan ekspor masal: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal ekspor masal: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _sharePhysicalFile(File file) async {
    try {
      if (await file.exists()) {
        final String fileName = file.path.split('/').last;
        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'Membagikan berkas: $fileName');
      }
    } catch (e) {
      debugPrint("Gagal membagikan berkas: $e");
    }
  }

  Future<void> _shareMassiveFiles(List<File> selectedFiles) async {
    if (selectedFiles.isEmpty) return;
    try {
      List<XFile> xFilesToShare = [];
      for (var file in selectedFiles) {
        if (await file.exists()) {
          xFilesToShare.add(XFile(file.path));
        }
      }
      if (xFilesToShare.isNotEmpty) {
        await Share.shareXFiles(
          xFilesToShare,
          text: 'Membagikan ${xFilesToShare.length} berkas dokumen.',
        );
      }
    } catch (e) {
      debugPrint("Gagal membagikan beberapa berkas secara masal: $e");
    }
  }

  void _renamePhysicalFile(File file) {
    final String currentFullName = file.path.split('/').last;
    final int lastDotIndex = currentFullName.lastIndexOf('.');

    final String currentNameWithoutExt = lastDotIndex != -1
        ? currentFullName.substring(0, lastDotIndex)
        : currentFullName;
    final String extension = lastDotIndex != -1
        ? currentFullName.substring(lastDotIndex)
        : '';

    final TextEditingController renameController = TextEditingController(
      text: currentNameWithoutExt,
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.edit_note_rounded, color: Colors.white, size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Ubah Nama File',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: renameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nama File Baru',
                suffixText: extension,
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama file tidak boleh kosong';
                }
                if (value.contains(RegExp(r'[\\/:*?"<>|]'))) {
                  return 'Nama mengandung karakter ilegal';
                }
                return null;
              },
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final String newName = renameController.text.trim();

                  Navigator.pop(ctx);
                  setState(() => isLoading = true);
                  try {
                    final oldRel = _fileService.relativePath(
                      widget.group.id,
                      file,
                    );
                    final renamed = await _fileService.renameFile(
                      groupId: widget.group.id,
                      file: file,
                      newFileName: '$newName$extension',
                      relativePath: _documentsController.folderRelativePath(
                        _currentGroup,
                        _currentFolderId,
                      ),
                      autoRenameOnConflict: true,
                    );
                    if (renamed != null) {
                      final newRel = _fileService.relativePath(
                        widget.group.id,
                        renamed,
                      );
                      await _linkService.updateLinkPath(
                        widget.group.id,
                        oldRel,
                        newRel,
                        _fileService.fileName(renamed),
                      );
                    }
                    await _loadPhysicalFiles();
                  } catch (e) {
                    debugPrint("Gagal ganti nama: $e");
                  } finally {
                    setState(() => isLoading = false);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                child: const Text(
                  'Simpan',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMoveDocumentsDialog(
    List<File> filesToMove, {
    bool isCopy = false,
    DocumentGroup? targetGroup,
    bool isCrossGroup = false,
    String? currentFolderIdCursor,
    bool useCurrentLocation = true,
  }) async {
    if (targetGroup == null) {
      await _documentsController.loadGroupsData();
    }
    final activeTargetGroup = targetGroup ?? _currentGroup;
    final effectiveCursor =
        useCurrentLocation && !isCrossGroup
            ? _currentFolderId
            : currentFolderIdCursor;
    final availableGroups = _documentsController.getAvailableTargetGroups(
      widget.group.id,
    );

    if (!isCopy &&
        !isCrossGroup &&
        availableGroups.isEmpty &&
        _currentGroup.folders.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tidak ada grup dokumen lain yang tersedia sebagai tujuan.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    DocumentFolder? currentFolderObj;
    if (effectiveCursor != null) {
      final idx = activeTargetGroup.folders.indexWhere(
        (f) => f.id == effectiveCursor,
      );
      if (idx != -1) currentFolderObj = activeTargetGroup.folders[idx];
    }

    final foldersHere = _documentsController.getChildFolders(
      activeTargetGroup,
      effectiveCursor,
    );

    final List<Object> options = [
      if (!isCrossGroup && effectiveCursor == null) '__cross_group__',
      if (effectiveCursor != null) '__back__',
      '__here__',
      ...foldersHere,
    ];

    if (!mounted) return;
    await MoveTargetPickerDialog.showSingleLevel<Object>(
      context: context,
      title: isCrossGroup
          ? '${isCopy ? 'Salin' : 'Pindah'} ke ${activeTargetGroup.groupName}'
          : (isCopy ? 'Salin ke Folder' : 'Pindah ke Folder'),
      subtitleLabel: currentFolderObj == null
          ? 'Pilih Folder Tujuan (Root):'
          : 'Folder: ${currentFolderObj.name}',
      themeColor: Colors.indigo,
      items: options,
      itemTitle: (opt) {
        if (opt == '__cross_group__') {
          return isCopy
              ? 'Salin ke Group Document Lain'
              : 'Pindah ke Group Document Lain';
        }
        if (opt == '__back__') return 'Kembali ke Folder Induk';
        if (opt == '__here__') {
          return currentFolderObj == null
              ? (isCopy ? 'Salin ke Root' : 'Pindahkan ke Root')
              : (isCopy
                  ? 'Salin ke "${currentFolderObj.name}"'
                  : 'Pindahkan ke "${currentFolderObj.name}"');
        }
        return (opt as DocumentFolder).name;
      },
      itemSubtitle: (opt) {
        if (opt == '__cross_group__') return 'Pilih Section → Group → Folder';
        if (opt == '__back__') return 'Naik satu tingkat';
        if (opt == '__here__') return 'Simpan di lokasi ini';
        return 'Buka sub-folder';
      },
      itemIcon: Icons.folder_rounded,
      itemLeadingBuilder: (opt) {
        if (opt == '__cross_group__') {
          return const Icon(
            Icons.drive_file_move_rounded,
            color: Colors.indigo,
            size: 20,
          );
        }
        if (opt == '__back__') {
          return Icon(
            Icons.arrow_upward_rounded,
            color: Colors.orange[700],
            size: 20,
          );
        }
        if (opt == '__here__') {
          return Icon(
            currentFolderObj == null
                ? Icons.home_rounded
                : Icons.check_circle_outline_rounded,
            color: Colors.indigo,
            size: 20,
          );
        }
        final target = opt as DocumentFolder;
        return Text(
          target.icon.isNotEmpty ? target.icon : '📁',
          style: const TextStyle(fontSize: 20),
        );
      },
      onSelect: (opt) async {
        if (opt == '__cross_group__') {
          await _pickCrossGroupForDocuments(filesToMove, isCopy: isCopy);
        } else if (opt == '__back__') {
          await _showMoveDocumentsDialog(
            filesToMove,
            isCopy: isCopy,
            targetGroup: activeTargetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: currentFolderObj?.parentId,
            useCurrentLocation: false,
          );
        } else if (opt == '__here__') {
          await _executeMoveOrCopyDocuments(
            filesToMove: filesToMove,
            targetGroup: activeTargetGroup,
            targetFolderId: effectiveCursor,
            isCopy: isCopy,
          );
        } else {
          final nextFolder = opt as DocumentFolder;
          await _showMoveDocumentsDialog(
            filesToMove,
            isCopy: isCopy,
            targetGroup: activeTargetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: nextFolder.id,
            useCurrentLocation: false,
          );
        }
      },
    );
  }

  Future<void> _pickCrossGroupForDocuments(
    List<File> filesToMove, {
    required bool isCopy,
  }) async {
    final otherGroups = _documentsController.getAvailableTargetGroups(
      widget.group.id,
    );
    if (otherGroups.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada group document lain yang tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<DocumentGroup>(
      context: context,
      title: 'Pilih Group Document',
      themeColor: Colors.indigo,
      items: otherGroups,
      sectionOf: (g) =>
          g.sectionCategory.trim().isEmpty ? 'Umum' : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemIconEmoji: (g) => g.icon.isEmpty ? '📁' : g.icon,
      onSelect: (selectedGroup) {
        _showMoveDocumentsDialog(
          filesToMove,
          isCopy: isCopy,
          targetGroup: selectedGroup,
          isCrossGroup: true,
        );
      },
    );
  }

  Future<void> _executeMoveOrCopyDocuments({
    required List<File> filesToMove,
    required DocumentGroup targetGroup,
    required String? targetFolderId,
    required bool isCopy,
  }) async {
    final targetRelPath = _documentsController.folderRelativePath(
      targetGroup,
      targetFolderId,
    );

    final success = await MoveProgressDialog.run<File>(
      context: context,
      title: isCopy ? 'Menyalin Dokumen...' : 'Memindahkan Dokumen...',
      items: filesToMove,
      itemLabelBuilder: (file) => _fileService.fileName(file),
      onMoveItem: (file) async {
        if (isCopy) {
          final copied = await _fileService.copyFile(
            file: file,
            targetGroupId: targetGroup.id,
            targetRelativePath: targetRelPath,
            autoRenameWithNumber: true,
          );
          return copied != null;
        }
        final oldRel = _fileService.relativePath(widget.group.id, file);
        final moved = await _fileService.moveFile(
          file: file,
          targetGroupId: targetGroup.id,
          targetRelativePath: targetRelPath,
          autoRenameWithNumber: true,
        );
        if (moved == null) return false;
        final newRel = _fileService.relativePath(targetGroup.id, moved);
        await _linkService.updateLinkPath(
          widget.group.id,
          oldRel,
          newRel,
          _fileService.fileName(moved),
          newGroupId: targetGroup.id,
        );
        return true;
      },
    );

    await _loadPhysicalFiles();
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isCopy
                ? 'Berhasil menyalin dokumen ke "${targetGroup.groupName}${targetRelPath.isEmpty ? '' : '/$targetRelPath'}"'
                : 'Berhasil memindahkan dokumen ke "${targetGroup.groupName}${targetRelPath.isEmpty ? '' : '/$targetRelPath'}"',
          ),
          backgroundColor: Colors.teal,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isCopy
                ? 'Gagal menyalin beberapa berkas.'
                : 'Gagal memindahkan beberapa berkas.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _deletePhysicalFile(File file) async {
    final String fileName = file.path.split('/').last;
    final bool confirm = await _showConfirmDeleteDialog(
      title: 'Hapus File?',
      content: 'Apakah Anda yakin ingin menghapus "$fileName" selamanya?',
    );
    if (confirm) {
      final relPath = _fileService.relativePath(widget.group.id, file);
      await _fileService.deleteFile(file);
      final cleared = await _linkService.clearLinkForItem(
        widget.group.id,
        relPath,
      );
      await _loadPhysicalFiles();
      if (cleared > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tautan checklist terkait telah dilepas'),
          ),
        );
      }
    }
  }

  Future<void> _deleteMassiveFiles(List<File> selectedFiles) async {
    if (selectedFiles.isEmpty) return;
    final bool confirm = await _showConfirmDeleteDialog(
      title: 'Hapus Masal Berkas',
      content:
          'Apakah Anda yakin ingin menghapus ${selectedFiles.length} file secara masal?',
    );
    if (confirm) {
      setState(() => isLoading = true);
      await _fileService.deleteFiles(selectedFiles);
      await _loadPhysicalFiles();
      setState(() => isLoading = false);
    }
  }

  Future<bool> _showConfirmDeleteDialog({
    required String title,
    required String content,
  }) async {
    return await ConfirmDialog.show(
      context: context,
      title: title,
      message: content,
      confirmText: 'Hapus',
      themeColor: Colors.redAccent,
    );
  }

  Future<void> _openDocumentFile(File file) async {
    try {
      final String filePath = file.path.toLowerCase();

      if (filePath.endsWith('.apk')) {
        await OpenFile.open(
          file.path,
          type: "application/vnd.android.package-archive",
        );
      } else if (filePath.endsWith('.zip')) {
        if (mounted) {
          await ZipPreviewDialog.show(
            context: context,
            zipFile: file,
            extractTargetDirPath: file.parent.path,
            onEnsureFolder: (folderName) async {
              final exists = _currentGroup.folders.any(
                (f) =>
                    f.parentId == _currentFolderId &&
                    f.name.toLowerCase() == folderName.toLowerCase(),
              );
              if (!exists) {
                await _documentsController.createFolder(
                  groupId: _currentGroup.id,
                  name: folderName,
                  parentId: _currentFolderId,
                );
              }
            },
            onExtracted: _loadPhysicalFiles,
          );
        }
      } else {
        if (mounted) {
          await MultimediaOpenerService.openFile(context, file);
        }
      }
    } catch (e) {
      debugPrint("Gagal membuka file: $e");
    }
  }

  List<DocumentFolder> _breadcrumbFolders() {
    final byId = {for (final f in _currentGroup.folders) f.id: f};
    final chain = <DocumentFolder>[];
    String? current = _currentFolderId;
    final visited = <String>{};
    while (current != null && current.isNotEmpty) {
      if (!visited.add(current)) break;
      final folder = byId[current];
      if (folder == null) break;
      chain.add(folder);
      current = folder.parentId;
    }
    return chain.reversed.toList();
  }

  Widget _buildBreadcrumbBar() {
    final chain = _breadcrumbFolders();
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            InkWell(
              onTap: _currentFolderId == null
                  ? null
                  : () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  _currentGroup.groupName,
                  style: TextStyle(
                    fontWeight: _currentFolderId == null
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: _currentFolderId == null
                        ? Colors.indigo
                        : Colors.blueGrey,
                  ),
                ),
              ),
            ),
            for (int i = 0; i < chain.length; i++) ...[
              const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
              InkWell(
                onTap: i == chain.length - 1
                    ? null
                    : () {
                        final stepsBack = chain.length - 1 - i;
                        int popped = 0;
                        Navigator.of(context).popUntil((_) => popped++ >= stepsBack);
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    chain[i].name,
                    style: TextStyle(
                      fontWeight: i == chain.length - 1
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: i == chain.length - 1
                          ? Colors.indigo
                          : Colors.blueGrey,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFolderSection() {
    if (_childFolders.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final folder in _childFolders)
          Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.grey.shade100, width: 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _openFolder(folder),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE8EAF6),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        folder.icon.isNotEmpty ? folder.icon : '📁',
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            folder.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _folderSummaryText(folder.id),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppPopupMenuButton<String>(
                      icon: Icons.more_vert,
                      iconColor: Colors.grey[600],
                      iconSize: 20,
                      onSelected: (action) {
                        if (action == 'rename') {
                          _showRenameFolderDialog(folder);
                        } else if (action == 'move') {
                          _showMoveFolderDialog(folder);
                        } else if (action == 'share_zip') {
                          _shareFolderAsZip(folder);
                        } else if (action == 'delete') {
                          _confirmDeleteFolder(folder);
                        }
                      },
                      items: const [
                        AppPopupMenuItemData<String>(
                          value: 'rename',
                          label: 'Ubah Nama',
                          icon: Icons.edit_outlined,
                          color: Colors.teal,
                        ),
                        AppPopupMenuItemData<String>(
                          value: 'move',
                          label: 'Pindahkan',
                          icon: Icons.drive_file_move_outlined,
                          color: Colors.indigo,
                        ),
                        AppPopupMenuItemData<String>(
                          value: 'share_zip',
                          label: 'Bagikan (ZIP)',
                          icon: Icons.folder_zip_outlined,
                          color: Colors.blue,
                        ),
                        AppPopupMenuItemData<String>(
                          value: 'delete',
                          label: 'Hapus',
                          icon: Icons.delete_outline,
                          isDestructive: true,
                          showDividerBefore: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _shareFolderAsZip(DocumentFolder folder) async {
    final relPath = _documentsController.folderRelativePath(
      _currentGroup,
      folder.id,
    );
    final folderDir = Directory(
      '${_fileService.groupDirectory(_currentGroup.id).path}/$relPath',
    );
    final List<String> fileNames = [];
    int totalBytes = 0;

    if (await folderDir.exists()) {
      await for (final entity in folderDir.list(recursive: true)) {
        if (entity is File) {
          fileNames.add(entity.path.replaceFirst('${folderDir.path}/', ''));
          totalBytes += await entity.length();
        }
      }
    }

    if (!mounted) return;
    String statusText = 'Mengompresi ${fileNames.length} berkas ke ZIP...';
    StateSetter? dialogSetState;
    bool dialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          dialogSetState = setDialogState;
          return BasePopupDialog(
            themeColor: Colors.indigo,
            titleColor: Colors.white,
            title: const Row(
              children: [
                Icon(Icons.folder_zip_rounded, color: Colors.white, size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Menyiapkan ZIP Folder',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Folder: ${folder.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${fileNames.length} berkas • ${_formatFileSize(totalBytes)}',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(color: Colors.indigo),
                    const SizedBox(height: 8),
                    Text(
                      statusText,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.indigo,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (fileNames.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 6),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: fileNames.length,
                          itemBuilder: (_, idx) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.insert_drive_file_outlined,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    fileNames[idx],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            footer: const SizedBox.shrink(),
          );
        },
      ),
    ).then((_) => dialogOpen = false);

    File? zipFile;
    try {
      zipFile = await _fileService.zipFolder(
        groupId: _currentGroup.id,
        relativePath: relPath,
        zipFileName: folder.name,
      );
      statusText = 'Membuka menu bagikan...';
      dialogSetState?.call(() {});
      if (dialogOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        dialogOpen = false;
      }
      await Share.shareXFiles([XFile(zipFile.path)]);
    } catch (e) {
      debugPrint('Gagal membagikan folder ZIP: $e');
      if (dialogOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        dialogOpen = false;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat ZIP: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (dialogOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (zipFile != null && await zipFile.exists()) {
        await zipFile.delete();
      }
    }
  }

  String _folderSummaryText(String folderId) {
    final counts = _folderCounts[folderId];
    if (counts == null) return 'Kosong';
    if (counts.folderCount == 0 && counts.fileCount == 0) return 'Kosong';
    return '${counts.folderCount} folder • ${counts.fileCount} berkas';
  }

  Future<void> _openFolder(DocumentFolder folder) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(
          group: _currentGroup,
          baseDir: widget.baseDir,
          initialFolderId: folder.id,
        ),
      ),
    );
    await _loadPhysicalFiles();
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    String selectedIcon = '📁';
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => BasePopupDialog(
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          title: const Row(
            children: [
              Icon(
                Icons.create_new_folder_outlined,
                color: Colors.white,
                size: 22,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Folder Baru',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Folder',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DocumentEmojiPicker(
                  selectedEmoji: selectedIcon,
                  onSelected: (emoji) =>
                      setDialogState(() => selectedIcon = emoji),
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final err = await _documentsController.createFolder(
                      groupId: _currentGroup.id,
                      parentId: _currentFolderId,
                      name: controller.text,
                      icon: selectedIcon,
                    );
                    if (!ctx.mounted) return;
                    if (err != null) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(err)),
                      );
                    } else {
                      Navigator.pop(ctx, true);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                  ),
                  child: const Text(
                    'Buat',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (created == true) {
      await _loadPhysicalFiles();
    }
  }

  Future<void> _showRenameFolderDialog(DocumentFolder folder) async {
    final controller = TextEditingController(text: folder.name);
    String selectedIcon = folder.icon.isEmpty ? '📁' : folder.icon;
    final renamed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => BasePopupDialog(
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          title: const Row(
            children: [
              Icon(
                Icons.drive_file_rename_outline,
                color: Colors.white,
                size: 22,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ubah Nama & Ikon Folder',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Folder',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DocumentEmojiPicker(
                  selectedEmoji: selectedIcon,
                  onSelected: (emoji) =>
                      setDialogState(() => selectedIcon = emoji),
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final err = await _documentsController.renameFolder(
                      groupId: _currentGroup.id,
                      folderId: folder.id,
                      newName: controller.text,
                      newIcon: selectedIcon,
                    );
                    if (!ctx.mounted) return;
                    if (err != null) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(err)),
                      );
                    } else {
                      Navigator.pop(ctx, true);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                  ),
                  child: const Text(
                    'Simpan',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (renamed == true) {
      await _loadPhysicalFiles();
    }
  }

  Future<void> _showMoveFolderDialog(
    DocumentFolder folder, {
    DocumentGroup? targetGroup,
    bool isCrossGroup = false,
    String? currentFolderIdCursor,
    bool useCurrentLocation = true,
  }) async {
    final activeTargetGroup = targetGroup ?? _currentGroup;
    final effectiveCursor =
        useCurrentLocation && !isCrossGroup
            ? folder.parentId
            : currentFolderIdCursor;
    DocumentFolder? currentFolderObj;
    if (effectiveCursor != null) {
      final idx = activeTargetGroup.folders.indexWhere(
        (f) => f.id == effectiveCursor,
      );
      if (idx != -1) currentFolderObj = activeTargetGroup.folders[idx];
    }

    final foldersHere = activeTargetGroup.folders
        .where(
          (f) =>
              f.parentId == effectiveCursor &&
              (isCrossGroup || f.id != folder.id),
        )
        .toList();

    final List<Object> options = [
      if (!isCrossGroup && effectiveCursor == null) '__cross_group__',
      if (effectiveCursor != null) '__back__',
      '__here__',
      ...foldersHere,
    ];

    await MoveTargetPickerDialog.showSingleLevel<Object>(
      context: context,
      title: isCrossGroup
          ? 'Pindah ke ${activeTargetGroup.groupName}'
          : 'Pindah ke Folder',
      subtitleLabel: currentFolderObj == null
          ? 'Pilih Folder Tujuan (Root):'
          : 'Folder: ${currentFolderObj.name}',
      themeColor: Colors.indigo,
      items: options,
      itemTitle: (opt) {
        if (opt == '__cross_group__') return 'Pindah ke Group Document Lain';
        if (opt == '__back__') return 'Kembali ke Folder Induk';
        if (opt == '__here__') {
          return currentFolderObj == null
              ? 'Pindahkan ke Root'
              : 'Pindahkan ke "${currentFolderObj.name}"';
        }
        return (opt as DocumentFolder).name;
      },
      itemSubtitle: (opt) {
        if (opt == '__cross_group__') return 'Pilih Section → Group → Folder';
        if (opt == '__back__') return 'Naik satu tingkat';
        if (opt == '__here__') return 'Simpan di lokasi ini';
        return 'Buka sub-folder';
      },
      itemIcon: Icons.folder_rounded,
      itemLeadingBuilder: (opt) {
        if (opt == '__cross_group__') {
          return const Icon(
            Icons.drive_file_move_rounded,
            color: Colors.indigo,
            size: 20,
          );
        }
        if (opt == '__back__') {
          return Icon(
            Icons.arrow_upward_rounded,
            color: Colors.orange[700],
            size: 20,
          );
        }
        if (opt == '__here__') {
          return Icon(
            currentFolderObj == null
                ? Icons.home_rounded
                : Icons.check_circle_outline_rounded,
            color: Colors.indigo,
            size: 20,
          );
        }
        final target = opt as DocumentFolder;
        return Text(
          target.icon.isNotEmpty ? target.icon : '📁',
          style: const TextStyle(fontSize: 20),
        );
      },
      onSelect: (opt) async {
        if (opt == '__cross_group__') {
          await _pickCrossGroupForFolder(folder);
        } else if (opt == '__back__') {
          await _showMoveFolderDialog(
            folder,
            targetGroup: activeTargetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: currentFolderObj?.parentId,
            useCurrentLocation: false,
          );
        } else if (opt == '__here__') {
          final messenger = ScaffoldMessenger.of(context);
          final err = isCrossGroup
              ? await _documentsController.moveFolderToGroup(
                  sourceGroupId: _currentGroup.id,
                  folderId: folder.id,
                  targetGroupId: activeTargetGroup.id,
                  newParentId: effectiveCursor,
                )
              : await _documentsController.moveFolder(
                  groupId: _currentGroup.id,
                  folderId: folder.id,
                  newParentId: effectiveCursor,
                );
          if (!mounted) return;
          if (err != null) {
            messenger.showSnackBar(SnackBar(content: Text(err)));
          } else {
            if (isCrossGroup) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Folder "${folder.name}" dipindahkan ke "${activeTargetGroup.groupName}".',
                  ),
                  backgroundColor: Colors.indigo,
                ),
              );
            }
            await _loadPhysicalFiles();
          }
        } else {
          final nextFolder = opt as DocumentFolder;
          await _showMoveFolderDialog(
            folder,
            targetGroup: activeTargetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: nextFolder.id,
            useCurrentLocation: false,
          );
        }
      },
    );
  }

  Future<void> _pickCrossGroupForFolder(DocumentFolder folder) async {
    final otherGroups = _documentsController.getAvailableTargetGroups(
      _currentGroup.id,
    );
    if (otherGroups.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada group document lain yang tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<DocumentGroup>(
      context: context,
      title: 'Pilih Group Document',
      themeColor: Colors.indigo,
      items: otherGroups,
      sectionOf: (g) =>
          g.sectionCategory.trim().isEmpty ? 'Umum' : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemIconEmoji: (g) => g.icon.isEmpty ? '📁' : g.icon,
      onSelect: (selectedGroup) {
        _showMoveFolderDialog(
          folder,
          targetGroup: selectedGroup,
          isCrossGroup: true,
        );
      },
    );
  }

  Future<void> _confirmDeleteFolder(DocumentFolder folder) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Folder?',
      message:
          'Folder "${folder.name}" beserta seluruh subfolder dan berkas di dalamnya akan dihapus permanen.',
      confirmText: 'Hapus',
      themeColor: Colors.redAccent,
    );
    if (confirmed) {
      await _documentsController.deleteFolder(
        groupId: _currentGroup.id,
        folderId: folder.id,
      );
      await _loadPhysicalFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String pageTitleWithIcon =
        '${widget.group.icon}  ${widget.group.groupName}';

    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.blueGrey),
            )
          : physicalFiles.isEmpty && _childFolders.isEmpty
          ? Scaffold(
              appBar: AppBar(
                title: Text(widget.group.groupName),
                backgroundColor: Colors.blueGrey[800],
                actions: [
                  IconButton(
                    icon: const Icon(Icons.create_new_folder_outlined),
                    tooltip: 'Folder Baru',
                    onPressed: _showCreateFolderDialog,
                  ),
                ],
              ),
              body: Column(
                children: [
                  if (_currentFolderId != null) _buildBreadcrumbBar(),
                  Expanded(
                    child: UniversalEmptyState(
                      icon: Icons.drive_folder_upload_rounded,
                      title: 'Grup Dokumen Kosong',
                      description: 'Belum ada berkas tersimpan di grup ini.',
                      buttonLabel: 'Masukkan File',
                      themeColor: Colors.blueGrey,
                      onPressed: _importFileFromDevice,
                    ),
                  ),
                ],
              ),
              // IMPLEMENTASI LAYOUT FOOTER BANNER MENGGUNAKAN WIDGET ADAPTIVE PADA KONDISI DATA KOSONG
              bottomNavigationBar: const AdaptiveBannerAd(
                adKey: 'document_detail_banner',
              ),
            )
          : BaseDetailListScreen<File>(
              pageTitle: pageTitleWithIcon,
              items: physicalFiles,
              headerWidget: (_currentFolderId != null || _childFolders.isNotEmpty)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_currentFolderId != null) _buildBreadcrumbBar(),
                        if (_childFolders.isNotEmpty) _buildFolderSection(),
                      ],
                    )
                  : null,
              enableSearch: true,
              enableMultiSelect: true,
              enableAddButton: true,
              enableFavoriteSort: false,
              itemTitle: (file) => file.path.split('/').last,
              itemIconBuilder: (file) => _getFileIconWidget(file.path),
              itemSubtitle: (file) {
                final String sizeStr = _getFileSizeString(file);
                final String dateStr = _getFileDateString(file);
                return Text(
                  "$sizeStr  •  $dateStr",
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                );
              },
              additionalAction: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      color: Colors.white,
                    ),
                    tooltip: 'Folder Baru',
                    onPressed: _showCreateFolderDialog,
                  ),
                  AppPopupMenuButton<String>(
                    icon: Icons.sort_rounded,
                    iconColor: Colors.white,
                    tooltip: 'Urutkan Dokumen',
                    onSelected: (sortType) =>
                        _handleSort(sortType, persist: true),
                    items: [
                      AppPopupMenuItemData<String>(
                        value: 'manual',
                        label: 'Urutan Manual (Waktu)',
                        icon: Icons.tune_rounded,
                        color: _currentSortType == 'manual'
                            ? Colors.indigo
                            : Colors.grey,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'az',
                        label: 'Abjad: A ➔ Z',
                        icon: Icons.sort_by_alpha_rounded,
                        color: _currentSortType == 'az'
                            ? Colors.indigo
                            : Colors.grey,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'za',
                        label: 'Abjad: Z ➔ A',
                        icon: Icons.sort_by_alpha_rounded,
                        color: _currentSortType == 'za'
                            ? Colors.indigo
                            : Colors.grey,
                      ),
                    ],
                  ),
                ],
              ),
              itemSearchString: (file) => file.path.split('/').last,
              itemIsFavorite: (file) => false,
              onAddPressed: _importFileFromDevice,
              onItemTap: _openDocumentFile,
              itemMenuBuilder: (file) =>
                  AppPopupMenuHelper.buildEntries<String>(const [
                    AppPopupMenuItemData<String>(
                      value: 'rename',
                      label: 'Ubah Nama',
                      icon: Icons.edit_outlined,
                      color: Colors.teal,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'move',
                      label: 'Pindahkan Grup',
                      icon: Icons.drive_file_move_outlined,
                      color: Colors.indigo,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'share',
                      label: 'Bagikan Berkas',
                      icon: Icons.share_rounded,
                      color: Colors.blue,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'delete',
                      label: 'Hapus',
                      icon: Icons.delete_outline,
                      isDestructive: true,
                      showDividerBefore: true,
                    ),
                  ]),
              onItemMenuSelected: (value, file) {
                if (value == 'rename') {
                  _renamePhysicalFile(file);
                } else if (value == 'move') {
                  _showMoveDocumentsDialog([file]);
                } else if (value == 'share') {
                  _sharePhysicalFile(file);
                } else if (value == 'delete') {
                  _deletePhysicalFile(file);
                }
              },
              onDeleteMassive: (selectedItems) async {
                await _deleteMassiveFiles(selectedItems);
              },
              onCopyMassive: (selectedItems) {
                _showMoveDocumentsDialog(selectedItems, isCopy: true);
              },
              onMoveMassive: (selectedItems) {
                _showMoveDocumentsDialog(selectedItems);
              },
              onShareMassive: (selectedItems) async {
                await _shareMassiveFiles(selectedItems);
              },
            ),
      // MENGGUNAKAN WIDGET KUSTOM ADMOB YANG BARU DAN MODULAR PADA FOOTER LAYOUT DATA UTAMA
      bottomNavigationBar: const AdaptiveBannerAd(
        adKey: 'document_detail_banner',
      ),
    );
  }
}

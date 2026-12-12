// lib/features/data_center/presentation/screens/data_center_screen.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/services/assistive_ball_service.dart';
import 'package:rutinitasku/features/data_center/presentation/backup/backup_tab.dart';
import 'package:rutinitasku/features/data_center/presentation/local_sharing/local_sharing_tab.dart';
import 'package:rutinitasku/core/presentation/widgets/adaptive_banner_ad.dart'; // <--- IMPORT WIDGET ADMOB BARU DARI CORE[cite: 2, 4]
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/presentation/widgets/drawer_menu.dart';
import '../../task_master_new/data/repositories/task_repository_factory.dart';
import '../../task_master_new/domain/repositories/task_repository.dart';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import '../../my_quiz/data/services/my_quiz_backup_service.dart';

class DataCenterScreen extends StatefulWidget {
  const DataCenterScreen({super.key});

  @override
  State<DataCenterScreen> createState() => _DataCenterScreenState();
}

class _DataCenterScreenState extends State<DataCenterScreen> {
  final StorageService _storageService = StorageService();
  late final TaskRepository _taskRepository = createTaskRepository(
    storageService: _storageService,
  );
  String _baseDir = 'Documents';
  bool _isLoading = false;

  Map<String, String>? _lastRestoreInfo;

  final GlobalKey<BackupTabState> _backupTabKey = GlobalKey<BackupTabState>();
  final GlobalKey<LocalSharingTabState> _sharingTabKey =
      GlobalKey<LocalSharingTabState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AssistiveBallService.instance.setCurrentPage(
        const PinnedPageItem(
          id: 'main_data_center',
          title: 'Data Center',
          subtitle: 'Halaman Utama',
          routeType: 'main_page',
          payload: 'Data Center',
        ),
      );
    });
    _loadBaseDirectory();
    _loadLastRestoreInfo();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _loadBaseDirectory() async {
    String dir = await _storageService.getBaseDirSetting();
    if (mounted) {
      setState(() {
        _baseDir = dir;
      });
      _sharingTabKey.currentState?.refreshServerBackups();
    }
  }

  void _loadLastRestoreInfo() async {
    try {
      String? savedInfo = await _storageService.getLastRestoreInfo();
      if (savedInfo != null && savedInfo.isNotEmpty) {
        Map<String, dynamic> decoded = jsonDecode(savedInfo);
        if (mounted) {
          setState(() {
            _lastRestoreInfo = decoded.map(
              (key, value) => MapEntry(key, value.toString()),
            );
          });
        }
      }
    } catch (e) {
      debugPrint("Gagal memuat status riwayat restore terakhir: $e");
    }
  }

  // =========================================================================
  // LOGIKA RESET PABRIK (WIPE SEMUA DATA)
  // =========================================================================
  void _showResetDataDialog() {
    final TextEditingController confirmController = TextEditingController();
    const String confirmationText = "HAPUS SEMUA DATA";
    bool isMatch = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return BasePopupDialog(
              title: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Reset Sistem',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              themeColor: Colors.red,
              titleColor: Colors.white,
              content: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Peringatan Kritis! Tindakan ini akan menghapus seluruh data (Task, Jurnal, Checklist, Catatan, Prompt, MyQuiz, Dokumen) secara permanen tanpa kecuali.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Untuk melanjutkan, ketik persis kalimat berikut:',
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: const SelectableText(
                        confirmationText,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          letterSpacing: 2.0,
                          color: Colors.red,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: confirmController,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Ketik di sini...',
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red),
                        ),
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          isMatch = val == confirmationText;
                        });
                      },
                    ),
                  ],
                ),
              ),
              footer: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        'Batal',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: isMatch
                          ? () async {
                              Navigator.pop(ctx);
                              await _performFactoryReset();
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        disabledBackgroundColor: Colors.red.shade200,
                      ),
                      child: const Text(
                        'Ya, Hapus Bersih',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _performFactoryReset() async {
    setState(() => _isLoading = true);
    try {
      await _storageService.wipeAllData();

      // Refresh state di tab
      _backupTabKey.currentState?.refreshLocalBackups();
      _sharingTabKey.currentState?.refreshServerBackups();

      setState(() {
        _lastRestoreInfo = null;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sistem berhasil di-reset. Seluruh data telah dibersihkan.',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal melakukan reset: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================================================================
  // LOGIKA OVERWRITE TOTAL SELURUH ISI ZIP (Dibutuhkan oleh kedua Tab)
  // =========================================================================
  Widget _buildImportResultRow(
    String label,
    bool isSuccess,
    String statusText, {
    bool isPreserved = false,
  }) {
    final Color statusColor = isSuccess
        ? Colors.green[700]!
        : (isPreserved ? Colors.blue[700]! : Colors.orange[700]!);
    final IconData icon = isSuccess
        ? Icons.check_circle
        : (isPreserved ? Icons.shield_outlined : Icons.info_outline);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: statusColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13)),
          ),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: statusColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZipSummaryRow(String label, int count, {bool isSingle = false}) {
    final bool exists = count > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            exists ? Icons.check_circle : Icons.cancel,
            size: 16,
            color: exists ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Text(
            exists ? (isSingle ? 'Ada' : '$count file') : 'Tidak ada',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: exists ? Colors.green[700] : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  void _importAllFromZip(File zipFile) async {
    try {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => BasePopupDialog(
          title: const Text(
            'Menganalisis File Backup',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          content: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'Sedang memeriksa isi file ZIP...',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );

      List<int> bytes = await zipFile.readAsBytes();
      Archive archive = ZipDecoder().decodeBytes(bytes);

      const taskEntryName = 'my_tasks.json';
      ArchiveFile? taskArchiveFile;
      int jurnalCount = 0;
      int checklistCount = 0;
      int notesCount = 0;
      int promptsCount = 0;
      int myQuizCount = 0;
      int documentsCount = 0;

      for (final file in archive.files) {
        if (!file.isFile) continue;
        if (file.name == taskEntryName) {
          taskArchiveFile = file;
        } else if (file.name.startsWith('jurnal_aktivitas/')) {
          jurnalCount++;
        } else if (file.name.startsWith('my_checklist/')) {
          checklistCount++;
        } else if (file.name.startsWith('notes/')) {
          notesCount++;
        } else if (file.name.startsWith('prompts/')) {
          promptsCount++;
        } else if (file.name.startsWith('my_quiz/')) {
          myQuizCount++;
        } else if (file.name.startsWith('my_documents/')) {
          documentsCount++;
        }
      }

      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (!mounted) return;

      final bool? confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => BasePopupDialog(
          title: const Text(
            'Konfirmasi Import Backup',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          content: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'File: ${zipFile.path.split('/').last}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Isi di dalam ZIP:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                _buildZipSummaryRow('Task Master', taskArchiveFile != null ? 1 : 0, isSingle: true),
                _buildZipSummaryRow('Activity Jurnal', jurnalCount),
                _buildZipSummaryRow('My Checklist', checklistCount),
                _buildZipSummaryRow('MyNote', notesCount),
                _buildZipSummaryRow('My Prompt', promptsCount),
                _buildZipSummaryRow('MyQuiz', myQuizCount),
                _buildZipSummaryRow('My Documents', documentsCount),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    documentsCount > 0
                        ? 'Perhatian: Semua data fitur (termasuk My Documents) akan dihapus dan diganti dengan isi ZIP.'
                        : 'Perhatian: Data Task Master, Activity Jurnal, My Checklist, MyNote, My Prompt, dan MyQuiz akan dihapus dan diganti dengan isi ZIP (meskipun kosong di ZIP).\nMy Documents tidak ada di ZIP sehingga tetap aman dan tidak dihapus.',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Lanjutkan Import'),
                ),
              ],
            ),
          ),
        ),
      );

      if (confirmed != true) return;

      // Validasi file Task Master lebih dulu. Bila file di dalam ZIP tidak
      // valid, seluruh proses restore dibatalkan sebelum data lama disentuh.
      String? taskContent;
      if (taskArchiveFile != null) {
        taskContent = utf8.decode(taskArchiveFile.content as List<int>);
        await _taskRepository.validateImportJson(taskContent);
      }

      // Bersihkan dan inisialisasi folder Jurnal Aktivitas partisi multi-file kustom
      String folderJurnal = '$_baseDir/jurnal_aktivitas';
      Directory jurnalDir = Directory(folderJurnal);
      if (jurnalDir.existsSync()) {
        jurnalDir.deleteSync(recursive: true);
      }
      jurnalDir.createSync(recursive: true);

      String folderChecklist = await _storageService.getChecklistDirPath(
        _baseDir,
      );
      Directory checklistDir = Directory(folderChecklist);
      if (checklistDir.existsSync()) {
        checklistDir.deleteSync(recursive: true);
      }
      checklistDir.createSync(recursive: true);

      Directory notesDir = await _storageService.getNotesDir(_baseDir);
      if (notesDir.existsSync()) {
        notesDir.deleteSync(recursive: true);
      }
      notesDir.createSync(recursive: true);

      Directory promptsDir = await _storageService.getPromptDir(_baseDir);
      if (promptsDir.existsSync()) {
        promptsDir.deleteSync(recursive: true);
      }
      promptsDir.createSync(recursive: true);

      bool hasDocumentsInZip = archive.any(
        (file) => file.isFile && file.name.startsWith('my_documents/'),
      );
      if (hasDocumentsInZip) {
        Directory documentsDir = Directory('$_baseDir/my_documents');
        if (documentsDir.existsSync()) {
          documentsDir.deleteSync(recursive: true);
        }
        documentsDir.createSync(recursive: true);
      }

      final appDir = await getApplicationDocumentsDirectory();
      final myQuizGroupsDir = Directory('${appDir.path}/my_quiz_groups');
      if (myQuizGroupsDir.existsSync()) {
        myQuizGroupsDir.deleteSync(recursive: true);
      }
      myQuizGroupsDir.createSync(recursive: true);

      final myQuizDir = Directory('${appDir.path}/my_quiz');
      if (myQuizDir.existsSync()) {
        myQuizDir.deleteSync(recursive: true);
      }
      myQuizDir.createSync(recursive: true);

      await MyQuizBackupService().clearAll();

      for (ArchiveFile file in archive) {
        if (file.isFile) {
          if (file.name == taskEntryName) {
            // Ditangani setelah seluruh ekstraksi selesai agar memakai jalur
            // validasi, backup, dan atomic write Task Master New.
            continue;
          } else if (file.name.startsWith('jurnal_aktivitas/')) {
            // Mengekstraksi multi-file berkas partisi bulanan ke dalam subfolder jurnal_aktivitas/
            String namaFileJurnal = file.name.split('/').last;
            if (namaFileJurnal.isNotEmpty) {
              await File(
                '$folderJurnal/$namaFileJurnal',
              ).writeAsBytes(file.content);
            }
          } else if (file.name.startsWith('my_checklist/')) {
            String namaFileHub = file.name.split('/').last;
            if (namaFileHub.isNotEmpty) {
              await File(
                '$folderChecklist/$namaFileHub',
              ).writeAsBytes(file.content);
            }
          } else if (file.name.startsWith('notes/')) {
            String namaFileNote = file.name.split('/').last;
            if (namaFileNote.isNotEmpty) {
              await File(
                '${notesDir.path}/$namaFileNote',
              ).writeAsBytes(file.content);
            }
          } else if (file.name.startsWith('prompts/')) {
            String namaFilePrompt = file.name.split('/').last;
            if (namaFilePrompt.isNotEmpty) {
              await File(
                '${promptsDir.path}/$namaFilePrompt',
              ).writeAsBytes(file.content);
            }
          } else if (file.name.startsWith('my_documents/')) {
            File targetFile = File('$_baseDir/${file.name}');

            if (!targetFile.parent.existsSync()) {
              targetFile.parent.createSync(recursive: true);
            }
            await targetFile.writeAsBytes(file.content);
          } else if (file.name == 'my_quiz/folders.json') {
            final content = utf8.decode(file.content as List<int>);
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            await MyQuizBackupService().importAll({
              'folders': decoded['folders'],
              'hiddenSections': decoded['hiddenSections'],
            });
          } else if (file.name.startsWith('my_quiz/my_quiz_groups/')) {
            final namaFile = file.name.split('/').last;
            if (namaFile.isNotEmpty) {
              final appDir = await getApplicationDocumentsDirectory();
              final targetFile = File(
                '${appDir.path}/my_quiz_groups/$namaFile',
              );
              if (!targetFile.parent.existsSync()) {
                targetFile.parent.createSync(recursive: true);
              }
              await targetFile.writeAsBytes(file.content);
            }
          } else if (file.name.startsWith('my_quiz/my_quiz/')) {
            final namaFile = file.name.split('/').last;
            if (namaFile.isNotEmpty) {
              final appDir = await getApplicationDocumentsDirectory();
              final targetFile = File('${appDir.path}/my_quiz/$namaFile');
              if (!targetFile.parent.existsSync()) {
                targetFile.parent.createSync(recursive: true);
              }
              await targetFile.writeAsBytes(file.content);
            }
          } else if (file.name == 'my_quiz/my_quiz_data.json') {
            final content = utf8.decode(file.content as List<int>);
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            await MyQuizBackupService().importAll(decoded);
          }
        }
      }

      if (taskContent != null) {
        await _taskRepository.importJson(taskContent);
      } else {
        await _taskRepository.importJson('{"tasks":[],"groups":[],"sections":[]}');
      }

      _loadBaseDirectory();
      _backupTabKey.currentState?.refreshLocalBackups();

      final String fileName = zipFile.path.split('/').last;
      final now = DateTime.now();
      final String timeString =
          "${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";

      final infoData = {
        'source':
            fileName.startsWith('server_backup') ||
                fileName.startsWith('client_backup')
            ? 'Server Sharing'
            : 'Penyimpanan Lokal',
        'time': timeString,
        'file': fileName,
      };

      setState(() {
        _lastRestoreInfo = infoData;
      });

      await _storageService.saveLastRestoreInfo(jsonEncode(infoData));

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => BasePopupDialog(
          title: const Text(
            'Hasil Import Backup',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          themeColor: Colors.teal,
          titleColor: Colors.white,
          content: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'File: $fileName',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Waktu: $timeString',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ringkasan Status Fitur:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                _buildImportResultRow(
                  'Task Master',
                  taskContent != null,
                  taskContent != null ? 'Berhasil diimpor' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'Activity Jurnal',
                  jurnalCount > 0,
                  jurnalCount > 0 ? 'Berhasil ($jurnalCount file)' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'My Checklist',
                  checklistCount > 0,
                  checklistCount > 0 ? 'Berhasil ($checklistCount file)' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'MyNote',
                  notesCount > 0,
                  notesCount > 0 ? 'Berhasil ($notesCount file)' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'My Prompt',
                  promptsCount > 0,
                  promptsCount > 0 ? 'Berhasil ($promptsCount file)' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'MyQuiz',
                  myQuizCount > 0,
                  myQuizCount > 0 ? 'Berhasil ($myQuizCount file)' : 'Dikosongkan (tidak ada di ZIP)',
                ),
                _buildImportResultRow(
                  'My Documents',
                  documentsCount > 0,
                  documentsCount > 0 ? 'Berhasil ($documentsCount file)' : 'Tetap aman (tidak dihapus)',
                  isPreserved: documentsCount == 0,
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint("Gagal mengimpor file ZIP global: $e");
    }
  }

  void _importZipLokal() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result != null && result.files.single.path != null) {
        File selectedZipFile = File(result.files.single.path!);

        if (!mounted) return;
        _importAllFromZip(selectedZipFile);
      }
    } catch (e) {
      debugPrint("Gagal mengimport file cadangan ZIP: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Data Center'),
          backgroundColor: Colors.indigo[700],
          actions: [
            // TOMBOL RESET DATA DITAMBAHKAN DI SINI
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
              tooltip: 'Reset Semua Data',
              onPressed: _showResetDataDialog,
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.amberAccent,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
            tabs: [
              Tab(icon: Icon(Icons.backup_outlined), text: 'Backup'),
              Tab(icon: Icon(Icons.wifi_find_outlined), text: 'Local Sharing'),
            ],
          ),
        ),
        body: Stack(
          children: [
            TabBarView(
              children: [
                // TAB 1: Backup
                BackupTab(
                  key: _backupTabKey,
                  lastRestoreInfo: _lastRestoreInfo,
                  onRestoreAllZip: (file) => _importAllFromZip(file),
                  onImportZip: () => _importZipLokal(),
                ),
                // TAB 2: Local Sharing
                LocalSharingTab(
                  key: _sharingTabKey,
                  lastRestoreInfo: _lastRestoreInfo,
                  onRestoreAllZip: (file) => _importAllFromZip(file),
                  onLoadingStatusChanged: (statusLoading) {
                    setState(() {
                      _isLoading = statusLoading;
                    });
                  },
                  onDataSynchronized: () {
                    _backupTabKey.currentState?.refreshLocalBackups();
                  },
                ),
              ],
            ),
            if (_isLoading)
              Container(
                color: Colors.black.withOpacity(0.4),
                child: const Center(
                  child: Card(
                    elevation: 4,
                    shape: CircleBorder(),
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.indigo,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        // MENGGUNAKAN WIDGET KUSTOM ADMOB YANG BARU DAN MODULAR PADA FOOTER LAYOUT[cite: 2]
        bottomNavigationBar: const AdaptiveBannerAd(
          adKey: 'jurnal_activity_banner',
        ),
      ),
    );
  }
}

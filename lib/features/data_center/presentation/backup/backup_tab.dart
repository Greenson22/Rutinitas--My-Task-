import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:rutinitasku/features/data_center/presentation/widgets/transfer_progress_dialog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import '../../../../core/services/storage_service.dart';
import '../../../task_master_new/data/repositories/task_repository_factory.dart';
import '../../../task_master_new/domain/repositories/task_repository.dart';
import '../widgets/last_restore_banner.dart'; // Sertakan impor banner
import '../../../my_quiz/data/services/my_quiz_backup_service.dart';

class BackupTab extends StatefulWidget {
  final Map<String, String>? lastRestoreInfo; // Konstruktor tambahan
  final Function(File) onRestoreAllZip;
  final VoidCallback onImportZip;

  const BackupTab({
    super.key,
    this.lastRestoreInfo,
    required this.onRestoreAllZip,
    required this.onImportZip,
  });

  @override
  State<BackupTab> createState() => BackupTabState();
}

class BackupTabState extends State<BackupTab> {
  final StorageService _storageService = StorageService();
  late final TaskRepository _taskRepository = createTaskRepository(
    storageService: _storageService,
  );
  String _baseDir = 'Documents';
  List<File> _localBackupFiles = [];
  bool _isSelectionMode = false;
  final List<File> _selectedFiles = [];

  @override
  void initState() {
    super.initState();
    _loadBaseDirectory();
  }

  Future<void> _loadBaseDirectory() async {
    String dir = await _storageService.getBaseDirSetting();
    if (mounted) {
      setState(() {
        _baseDir = dir;
      });
      _loadLocalBackups();
    }
  }

  Future<void> _loadLocalBackups() async {
    List<File> files = await _storageService.getAllLocalBackupFiles(_baseDir);
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    setState(() {
      _localBackupFiles = files;
    });
  }

  void refreshLocalBackups() {
    _loadLocalBackups();
  }

  String _getFormattedFileName(String prefix, String extension) {
    final now = DateTime.now();
    const daftarHari = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    String namaHari = daftarHari[now.weekday - 1];
    String tanggal =
        "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    String waktu =
        "${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}";
    return "${prefix}_${tanggal}_${namaHari}_$waktu.$extension";
  }

  // =========================================================================
  // HELPER FUNCTION: DIALOG PROGRESS BACKUP REAL-TIME (MENCEGAH UI FREEZE)
  // =========================================================================
  void _showBackupProgressDialog({
    required BuildContext context,
    required String title,
    required ValueNotifier<String> statusNotifier,
    required Function(BuildContext) onReady,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onReady(dialogCtx));
        return BasePopupDialog(
          title: Row(
            children: [
              const Icon(Icons.backup_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          themeColor: Colors.teal,
          titleColor: Colors.white,
          content: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Colors.teal),
                const SizedBox(height: 16),
                ValueListenableBuilder<String>(
                  valueListenable: statusNotifier,
                  builder: (context, status, _) {
                    return Text(
                      status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.5),
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Informasi Penting:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '• Jangan tutup aplikasi selama proses berlangsung.\n'
                        '• Seluruh data fitur sedang dikompresi ke file ZIP.\n'
                        '• Pastikan ruang penyimpanan perangkat mencukupi.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _backupAllFeature() async {
    try {
      // Tampilkan dialog konfirmasi pilihan kustom
      final bool? includeDocuments = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          return BasePopupDialog(
            title: const Row(
              children: [
                Icon(Icons.backup_outlined, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  'Buat Cadangan Baru',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            themeColor: Colors.teal,
            titleColor: Colors.white,
            content: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Data yang akan dicadangkan:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  _buildBackupInfoRow('Task Master', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('Activity Jurnal', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('My Checklist', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('MyNote', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('My Prompt', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('MyQuiz', 'Disertakan', Colors.green[700]!),
                  _buildBackupInfoRow('My Documents', 'Opsional', Colors.blue[700]!),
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
                    child: const Text(
                      'Catatan: Menyertakan seluruh berkas fisik dari "My Documents" (PDF, Gambar, dll.) dapat membuat ukuran file cadangan menjadi lebih besar.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            'Tanpa Dokumen',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            'Sertakan Dokumen',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx, null),
                      child: const Text(
                        'Batal',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

      // Jika user menekan tombol Batal atau menutup dialog tanpa memilih, hentikan proses
      if (includeDocuments == null) return;

      // INISIALISASI DIALOG PROGRESS REAL-TIME
      BuildContext? progressCtx;
      final statusNotifier = ValueNotifier<String>('Menginisialisasi modul...');

      if (mounted) {
        _showBackupProgressDialog(
          context: context,
          title: 'Membuat Cadangan Data',
          statusNotifier: statusNotifier,
          onReady: (ctx) => progressCtx = ctx,
        );
      }

      statusNotifier.value = 'Membaca berkas Task Master...';
      File fileTasks = await _storageService.getTargetJsonFile(_baseDir);
      String kontenTasks = await fileTasks.exists()
          ? await fileTasks.readAsString()
          : "{}";

      statusNotifier.value = 'Mengumpulkan berkas Jurnal (Multi-file)...';
      final Directory jurnalDir = Directory('$_baseDir/jurnal_aktivitas');
      List<File> jurnalFiles = [];
      if (await jurnalDir.exists()) {
        jurnalFiles = jurnalDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList();
      }

      statusNotifier.value = 'Mengumpulkan data Checklist...';
      List<File> hubFiles = await _storageService.getAllChecklistGroups(
        _baseDir,
      );

      statusNotifier.value = 'Mengumpulkan catatan harian (Notes)...';
      List<File> noteFiles = await _storageService.getAllNoteGroups(_baseDir);

      statusNotifier.value = 'Mengumpulkan data Prompts AI...';
      List<File> promptFiles = await _storageService.getAllPromptGroups(
        _baseDir,
      );

      final Archive backupArchive = Archive();

      backupArchive.addFile(
        ArchiveFile(
          'my_tasks.json',
          utf8.encode(kontenTasks).length,
          utf8.encode(kontenTasks),
        ),
      );

      // Memasukkan seluruh partisi file JSON Jurnal bulanan & template harian ke arsip ZIP
      for (var file in jurnalFiles) {
        final String namaFile = file.path.split('/').last;
        final List<int> bytes = await file.readAsBytes();
        backupArchive.addFile(
          ArchiveFile('jurnal_aktivitas/$namaFile', bytes.length, bytes),
        );
      }

      for (var file in hubFiles) {
        final String namaFile = file.path.split('/').last;
        final List<int> bytes = await file.readAsBytes();
        backupArchive.addFile(
          ArchiveFile('my_checklist/$namaFile', bytes.length, bytes),
        );
      }

      for (var file in noteFiles) {
        final String namaFile = file.path.split('/').last;
        final List<int> bytes = await file.readAsBytes();
        backupArchive.addFile(
          ArchiveFile('notes/$namaFile', bytes.length, bytes),
        );
      }

      for (var file in promptFiles) {
        final String namaFile = file.path.split('/').last;
        final List<int> bytes = await file.readAsBytes();
        backupArchive.addFile(
          ArchiveFile('prompts/$namaFile', bytes.length, bytes),
        );
      }

      // Memasukkan data MyQuiz sebagai kumpulan file JSON terpisah
      final myQuizData = await MyQuizBackupService().exportAll();
      final foldersMetaBytes = utf8.encode(jsonEncode({
        'folders': myQuizData['folders'] ?? [],
        'hiddenSections': myQuizData['hiddenSections'] ?? [],
      }));
      backupArchive.addFile(
        ArchiveFile(
          'my_quiz/folders.json',
          foldersMetaBytes.length,
          foldersMetaBytes,
        ),
      );

      final subFoldersByGroup =
          myQuizData['subFoldersByGroup'] as Map<String, dynamic>? ?? {};
      final itemsByGroup =
          myQuizData['itemsByGroup'] as Map<String, dynamic>? ?? {};
      final allGroupIds = <String>{
        ...subFoldersByGroup.keys,
        ...itemsByGroup.keys,
      };
      for (final groupId in allGroupIds) {
        final groupBytes = utf8.encode(jsonEncode({
          'subFolders': subFoldersByGroup[groupId] ?? [],
          'items': itemsByGroup[groupId] ?? [],
        }));
        backupArchive.addFile(
          ArchiveFile(
            'my_quiz/my_quiz_groups/$groupId.json',
            groupBytes.length,
            groupBytes,
          ),
        );
      }

      final quizFiles =
          myQuizData['quizFiles'] as Map<String, dynamic>? ?? {};
      for (final entry in quizFiles.entries) {
        final quizBytes = utf8.encode(jsonEncode(entry.value));
        backupArchive.addFile(
          ArchiveFile(
            'my_quiz/my_quiz/${entry.key}.json',
            quizBytes.length,
            quizBytes,
          ),
        );
      }

      // Logika tambahan untuk memasukkan Folder Dokumen secara terstruktur dengan progress real-time
      if (includeDocuments == true) {
        final Directory documentsDir = Directory('$_baseDir/my_documents');
        if (await documentsDir.exists()) {
          statusNotifier.value = 'Memindai seluruh isi subfolder dokumen...';
          final List<FileSystemEntity> entities = documentsDir.listSync(
            recursive: true,
          );

          final List<File> filesToProcess = entities.whereType<File>().toList();
          int totalFiles = filesToProcess.length;

          for (int i = 0; i < totalFiles; i++) {
            final File file = filesToProcess[i];
            final String namaFileReal = file.path.split('/').last;

            // Memperbarui UI progress setiap file yang diproses agar tidak disangka hang/crash
            statusNotifier.value =
                'Mengompresi dokumen [${i + 1}/$totalFiles]\n$namaFileReal';

            // Dapatkan relative path agar struktur folder di dalam ZIP terjaga
            String relativePath = file.path.substring(
              documentsDir.parent.path.length + 1,
            );
            // Standardisasi karakter pembatas folder agar kompatibel saat dibuka di OS manapun
            relativePath = relativePath.replaceAll('\\', '/');

            final List<int> fileBytes = await file.readAsBytes();
            backupArchive.addFile(
              ArchiveFile(relativePath, fileBytes.length, fileBytes),
            );
          }
        }
      }

      statusNotifier.value =
          'Mengonversi dan menyusun berkas arsip ZIP final...';
      // Jeda mikro agar UI sempat merender teks status penyusunan ZIP
      await Future.delayed(const Duration(milliseconds: 100));

      final List<int>? finalZipBytes = ZipEncoder().encode(backupArchive);
      if (finalZipBytes == null) {
        if (progressCtx != null && progressCtx!.mounted)
          Navigator.pop(progressCtx!);
        return;
      }

      // Berikan penanda nama arsip yang jelas berdasarkan pilihan pengguna
      String prefixName = includeDocuments
          ? 'local_backup_full'
          : 'local_backup_core';
      String namaZipDinamis = _getFormattedFileName(prefixName, 'zip');

      statusNotifier.value = 'Menulis berkas cadangan ke penyimpanan HP...';
      File fileZipTarget = await _storageService.getLocalBackupZipFile(
        _baseDir,
        namaZipDinamis,
      );
      await fileZipTarget.writeAsBytes(finalZipBytes);

      // Tutup progress dialog sesaat setelah file selesai ditulis
      if (progressCtx != null && progressCtx!.mounted) {
        Navigator.pop(progressCtx!);
      }

      _loadLocalBackups();
      if (!mounted) return;
      final sizeKb = finalZipBytes.length / 1024;
      final sizeLabel = sizeKb >= 1024
          ? '${(sizeKb / 1024).toStringAsFixed(2)} MB'
          : '${sizeKb.toStringAsFixed(1)} KB';

      await showDialog<void>(
        context: context,
        builder: (ctx) => BasePopupDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text(
                'Backup Selesai',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          themeColor: Colors.teal,
          titleColor: Colors.white,
          content: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildBackupInfoRow(
                  'Mode Backup',
                  includeDocuments ? 'Full (Dengan Dokumen)' : 'Core (Tanpa Dokumen)',
                  includeDocuments ? Colors.teal[700]! : Colors.indigo[700]!,
                ),
                _buildBackupInfoRow('Ukuran File', sizeLabel, Colors.grey[700]!),
                const SizedBox(height: 10),
                const Text(
                  'Nama File Backup:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    namaZipDinamis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Data yang berhasil dicadangkan:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 4),
                _buildBackupInfoRow('Task Master', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow('Activity Jurnal', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow('My Checklist', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow('MyNote', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow('My Prompt', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow('MyQuiz', 'Berhasil', Colors.green[700]!),
                _buildBackupInfoRow(
                  'My Documents',
                  includeDocuments ? 'Berhasil' : 'Tidak disertakan',
                  includeDocuments ? Colors.green[700]! : Colors.grey[600]!,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Backup semua fitur berhasil disimpan: $namaZipDinamis',
          ),
          backgroundColor: Colors.teal,
        ),
      );
    } catch (e) {
      debugPrint("Gagal membuat backup lokal: $e");
    }
  }

  void _exportBackupToCustomFolder(File fileBackup) async {
    key:
    try {
      final String namaFile = fileBackup.path.split('/').last;

      if (Platform.isLinux) {
        String? lokasiSimpan = await FilePicker.saveFile(
          dialogTitle: 'Simpan Berkas Cadangan',
          fileName: namaFile,
          type: FileType.custom,
          allowedExtensions: ['zip'],
        );

        if (lokasiSimpan != null) {
          await fileBackup.copy(lokasiSimpan);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Berkas berhasil disimpan ke: $lokasiSimpan'),
              backgroundColor: Colors.teal,
            ),
          );
        }
      } else {
        String? direktoriPilihan = await FilePicker.getDirectoryPath(
          dialogTitle: 'Pilih Folder Tujuan Penyimpanan',
        );

        if (direktoriPilihan != null) {
          final String pathTargetBaru = '$direktoriPilihan/$namaFile';
          await fileBackup.copy(pathTargetBaru);

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Berkas sukses disalin ke folder kustom!'),
              backgroundColor: Colors.teal,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Gagal mengekspor berkas backup ke folder kustom: $e");
    }
  }

  void _exportTaskMaster() async {
    try {
      final File fileAsli = await _storageService.getTargetJsonFile(_baseDir);
      if (!await fileAsli.exists()) return;

      // Ekspor memakai konten file asli agar status enkripsi tetap terjaga.
      // Import Task Master memahami konten terenkripsi dan memvalidasinya
      // sebelum menulis, sehingga hasil ekspor tetap dapat dibaca kembali.
      final String kontenTasks = await _taskRepository.exportJson();

      if (Platform.isLinux) {
        String? lokasiSimpan = await FilePicker.saveFile(
          dialogTitle: 'Simpan Backup Task Master',
          fileName: _getFormattedFileName('my_tasks_backup', 'json'),
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
        if (lokasiSimpan != null) {
          await File(lokasiSimpan).writeAsString(kontenTasks, flush: true);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup Berhasil Disimpan di Linux!')),
          );
        }
      } else {
        String namaDinamis = _getFormattedFileName('my_tasks_backup', 'json');
        final tempFile = File('${Directory.systemTemp.path}/$namaDinamis');
        await tempFile.writeAsString(kontenTasks, flush: true);
        await Share.shareXFiles([
          XFile(tempFile.path),
        ], text: 'Backup Task Master Data');
      }
    } catch (e) {
      debugPrint("Gagal export: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor Task Master: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _importTaskMaster() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result != null && result.files.single.path != null) {
        String fileContent = await File(
          result.files.single.path!,
        ).readAsString();

        // Validasi, backup, dan penulisan semuanya lewat repository Task
        // Master New. File tidak valid ditolak sebelum data lama disentuh.
        await _taskRepository.importJson(fileContent);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data Task Master berhasil di-import!'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal import Task Master: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Import Task Master gagal. Data lama tidak diubah: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _exportJurnal() async {
    try {
      final Directory jurnalDir = Directory('$_baseDir/jurnal_aktivitas');
      if (!await jurnalDir.exists()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data Jurnal ditemukan.')),
        );
        return;
      }
      final List<File> jurnalFiles = jurnalDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();

      if (jurnalFiles.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Folder Jurnal kosong.')));
        return;
      }

      File? zipFile;
      await _runWithZipLoadingDialog(
        featureName: 'Activity Jurnal',
        task: () async {
          final Archive archive = Archive();
          for (var file in jurnalFiles) {
            archive.addFile(
              ArchiveFile(
                file.path.split('/').last,
                file.lengthSync(),
                await file.readAsBytes(),
              ),
            );
          }

          final List<int> zipBytes = ZipEncoder().encode(archive);

          String namaZipDinamis = _getFormattedFileName('jurnal_backup', 'zip');
          zipFile = File('${Directory.systemTemp.path}/$namaZipDinamis')
            ..writeAsBytesSync(zipBytes);
        },
      );
      if (zipFile != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'Activity Jurnal',
          backupFile: zipFile!,
          shareText: 'Backup Semua Partisi Jurnal Aktivitas (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal export ZIP Jurnal: $e");
    }
  }

  void _importJurnal() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result != null && result.files.single.path != null) {
        File selectedZipFile = File(result.files.single.path!);
        List<int> bytes = await selectedZipFile.readAsBytes();
        Archive archive = ZipDecoder().decodeBytes(bytes);

        String targetFolder = '$_baseDir/jurnal_aktivitas';
        Directory(targetFolder).createSync(recursive: true);

        int hitungSukses = 0;
        for (ArchiveFile file in archive) {
          if (file.isFile) {
            String namaFileBaru = file.name;
            File fileBaru = File('$targetFolder/$namaFileBaru');

            if (await fileBaru.exists()) {
              final String timestamp = DateTime.now().millisecondsSinceEpoch
                  .toString();
              namaFileBaru = namaFileBaru.replaceAll(
                '.json',
                '_$timestamp.json',
              );
              fileBaru = File('$targetFolder/$namaFileBaru');
            }

            await fileBaru.writeAsBytes(file.content);
            hitungSukses++;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil mengimport $hitungSukses partisi file Jurnal!',
            ),
            backgroundColor: Colors.teal,
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal import Jurnal: $e");
    }
  }

  void _exportChecklist() async {
    try {
      List<File> hubFiles = await _storageService.getAllChecklistGroups(
        _baseDir,
      );
      if (hubFiles.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data checklist untuk di-backup.'),
          ),
        );
        return;
      }
      File? zipFile;
      await _runWithZipLoadingDialog(
        featureName: 'My Checklist',
        task: () async {
          final Archive archive = Archive();
          for (var file in hubFiles) {
            archive.addFile(
              ArchiveFile(
                file.path.split('/').last,
                file.lengthSync(),
                await file.readAsBytes(),
              ),
            );
          }
          final List<int> zipBytes = ZipEncoder().encode(archive);

          String namaZipDinamis = _getFormattedFileName(
            'checklist_backup',
            'zip',
          );
          zipFile = File('${Directory.systemTemp.path}/$namaZipDinamis')
            ..writeAsBytesSync(zipBytes);
        },
      );
      if (zipFile != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'My Checklist',
          backupFile: zipFile!,
          shareText: 'Backup Semua Hub Checklist Data (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal export ZIP Checklist: $e");
    }
  }

  void _importChecklist() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result != null && result.files.isNotEmpty) {
        String targetFolder = await _storageService.getChecklistDirPath(
          _baseDir,
        );
        int hitungSukses = 0;
        for (var pickedFile in result.files) {
          if (pickedFile.path != null) {
            String isiFile = await File(pickedFile.path!).readAsString();
            String namaFileBaru = pickedFile.name;
            File fileBaru = File('$targetFolder/$namaFileBaru');
            if (await fileBaru.exists()) {
              final String timestamp = DateTime.now().millisecondsSinceEpoch
                  .toString();
              namaFileBaru = namaFileBaru.replaceAll(
                '.json',
                '_$timestamp.json',
              );
              fileBaru = File('$targetFolder/$namaFileBaru');
            }
            await _storageService.saveJsonData(fileBaru, isiFile);
            hitungSukses++;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil mengimport $hitungSukses file Hub Checklist!',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal import Checklist: $e");
    }
  }

  void _exportNotesIndividual() async {
    try {
      List<File> noteFiles = await _storageService.getAllNoteGroups(_baseDir);
      if (noteFiles.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Tidak ada data Notes.')));
        return;
      }
      File? tmp;
      await _runWithZipLoadingDialog(
        featureName: 'MyNote',
        task: () async {
          final Archive archive = Archive();
          for (var f in noteFiles) {
            archive.addFile(
              ArchiveFile(
                f.path.split('/').last,
                f.lengthSync(),
                await f.readAsBytes(),
              ),
            );
          }
          final List<int> zip = ZipEncoder().encode(archive);

          String name = _getFormattedFileName('notes_individual_backup', 'zip');
          tmp = File('${Directory.systemTemp.path}/$name')
            ..writeAsBytesSync(zip);
        },
      );
      if (tmp != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'MyNote',
          backupFile: tmp!,
          shareText: 'Backup Notes (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal ekspor Notes: $e");
    }
  }

  void _importNotesIndividual() async {
    try {
      FilePickerResult? res = await FilePicker.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (res != null && res.files.isNotEmpty) {
        Directory dir = await _storageService.getNotesDir(_baseDir);
        for (var pf in res.files) {
          if (pf.path != null) {
            File(pf.path!).copySync('${dir.path}/${pf.name}');
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notes berhasil di-import!')),
        );
      }
    } catch (e) {
      debugPrint("Gagal import Notes: $e");
    }
  }

  void _exportPromptsIndividual() async {
    try {
      List<File> promptFiles = await _storageService.getAllPromptGroups(
        _baseDir,
      );
      if (promptFiles.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data Prompts.')),
        );
        return;
      }
      File? tmp;
      await _runWithZipLoadingDialog(
        featureName: 'My Prompt',
        task: () async {
          final Archive archive = Archive();
          for (var f in promptFiles) {
            archive.addFile(
              ArchiveFile(
                f.path.split('/').last,
                f.lengthSync(),
                await f.readAsBytes(),
              ),
            );
          }
          final List<int> zip = ZipEncoder().encode(archive);

          String name = _getFormattedFileName(
            'prompts_individual_backup',
            'zip',
          );
          tmp = File('${Directory.systemTemp.path}/$name')
            ..writeAsBytesSync(zip);
        },
      );
      if (tmp != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'My Prompt',
          backupFile: tmp!,
          shareText: 'Backup Prompts (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal ekspor Prompts: $e");
    }
  }

  void _importPromptsIndividual() async {
    try {
      FilePickerResult? res = await FilePicker.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (res != null && res.files.isNotEmpty) {
        Directory dir = await _storageService.getPromptDir(_baseDir);
        for (var pf in res.files) {
          if (pf.path != null) {
            File(pf.path!).copySync('${dir.path}/${pf.name}');
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Prompts berhasil di-import!')),
        );
      }
    } catch (e) {
      debugPrint("Gagal import Prompts: $e");
    }
  }

  void _exportDocumentsIndividual() async {
    try {
      final Directory documentsDir = Directory('$_baseDir/my_documents');

      if (!await documentsDir.exists()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data Documents untuk diekspor.'),
          ),
        );
        return;
      }

      final List<FileSystemEntity> entities = documentsDir.listSync(
        recursive: true,
      );

      if (entities.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Folder Documents kosong.')),
        );
        return;
      }

      File? tmp;
      await _runWithZipLoadingDialog(
        featureName: 'My Documents',
        task: () async {
          final Archive archive = Archive();

          for (var entity in entities) {
            if (entity is File) {
              String relativePath = entity.path.substring(
                documentsDir.parent.path.length + 1,
              );
              relativePath = relativePath.replaceAll('\\', '/');

              final List<int> fileBytes = await entity.readAsBytes();
              archive.addFile(
                ArchiveFile(relativePath, fileBytes.length, fileBytes),
              );
            }
          }

          final List<int> zip = ZipEncoder().encode(archive);

          String name = _getFormattedFileName(
            'documents_individual_backup',
            'zip',
          );
          tmp = File('${Directory.systemTemp.path}/$name')
            ..writeAsBytesSync(zip);
        },
      );
      if (tmp != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'My Documents',
          backupFile: tmp!,
          shareText: 'Backup Dokumen & Struktur Grup (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal ekspor individual Documents: $e");
    }
  }

  void _importDocumentsIndividual() async {
    try {
      FilePickerResult? res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (res != null && res.files.single.path != null) {
        File selectedZipFile = File(res.files.single.path!);
        List<int> bytes = await selectedZipFile.readAsBytes();
        Archive archive = ZipDecoder().decodeBytes(bytes);

        int hitungFile = 0;

        for (ArchiveFile file in archive) {
          if (file.isFile) {
            File targetFile = File('$_baseDir/${file.name}');

            if (!targetFile.parent.existsSync()) {
              targetFile.parent.createSync(recursive: true);
            }

            await targetFile.writeAsBytes(file.content);
            hitungFile++;
          }
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil mengekstrak $hitungFile berkas ke folder my_documents!',
            ),
            backgroundColor: Colors.teal,
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal import individual Documents: $e");
    }
  }

  Future<void> _runWithZipLoadingDialog({
    required String featureName,
    required Future<void> Function() task,
  }) async {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => BasePopupDialog(
        title: Text(
          'Membuat Backup $featureName',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Sedang mengompresi data $featureName ke dalam file ZIP...',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                'Mohon tunggu dan jangan tutup aplikasi selama proses berlangsung.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      await task();
    } finally {
      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  Future<void> _showSingleBackupReadyDialog({
    required String featureName,
    required File backupFile,
    required String shareText,
  }) async {
    if (!mounted) return;
    final fileName = backupFile.path.split('/').last;
    await showDialog<void>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        title: Text(
          'Backup $featureName Siap',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        themeColor: Colors.teal,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: Colors.teal,
                size: 48,
              ),
              const SizedBox(height: 12),
              const Text(
                'File backup berhasil dibuat:',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.grey.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  fileName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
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
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Tutup'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  if (Platform.isLinux) {
                    String? path = await FilePicker.saveFile(
                      dialogTitle: 'Simpan $featureName (ZIP)',
                      fileName: fileName,
                      type: FileType.custom,
                      allowedExtensions: ['zip'],
                    );
                    if (path != null) await backupFile.copy(path);
                  } else {
                    await Share.shareXFiles([
                      XFile(backupFile.path),
                    ], text: shareText);
                  }
                },
                icon: const Icon(Icons.share, size: 18),
                label: const Text('Bagikan File'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _exportMyQuizIndividual() async {
    try {
      File? tempFile;
      await _runWithZipLoadingDialog(
        featureName: 'MyQuiz',
        task: () async {
          final myQuizData = await MyQuizBackupService().exportAll();
          final archive = Archive();

          final foldersMetaBytes = utf8.encode(jsonEncode({
            'folders': myQuizData['folders'] ?? [],
            'hiddenSections': myQuizData['hiddenSections'] ?? [],
          }));
          archive.addFile(
            ArchiveFile(
              'folders.json',
              foldersMetaBytes.length,
              foldersMetaBytes,
            ),
          );

          final subFoldersByGroup =
              myQuizData['subFoldersByGroup'] as Map<String, dynamic>? ?? {};
          final itemsByGroup =
              myQuizData['itemsByGroup'] as Map<String, dynamic>? ?? {};
          final allGroupIds = <String>{
            ...subFoldersByGroup.keys,
            ...itemsByGroup.keys,
          };
          for (final groupId in allGroupIds) {
            final groupBytes = utf8.encode(jsonEncode({
              'subFolders': subFoldersByGroup[groupId] ?? [],
              'items': itemsByGroup[groupId] ?? [],
            }));
            archive.addFile(
              ArchiveFile(
                'my_quiz_groups/$groupId.json',
                groupBytes.length,
                groupBytes,
              ),
            );
          }

          final quizFiles =
              myQuizData['quizFiles'] as Map<String, dynamic>? ?? {};
          for (final entry in quizFiles.entries) {
            final quizBytes = utf8.encode(jsonEncode(entry.value));
            archive.addFile(
              ArchiveFile(
                'my_quiz/${entry.key}.json',
                quizBytes.length,
                quizBytes,
              ),
            );
          }

          final zipBytes = ZipEncoder().encode(archive);
          String name = _getFormattedFileName(
            'my_quiz_individual_backup',
            'zip',
          );
          tempFile = File('$_baseDir/$name');
          await tempFile!.writeAsBytes(zipBytes);
        },
      );
      if (tempFile != null) {
        await _showSingleBackupReadyDialog(
          featureName: 'MyQuiz',
          backupFile: tempFile!,
          shareText: 'Backup MyQuiz (ZIP)',
        );
      }
    } catch (e) {
      debugPrint("Gagal ekspor individual MyQuiz: $e");
    }
  }

  void _importMyQuizIndividual() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip', 'json'],
      );
      if (result != null && result.files.single.path != null) {
        final selectedFile = File(result.files.single.path!);
        if (selectedFile.path.toLowerCase().endsWith('.zip')) {
          final bytes = await selectedFile.readAsBytes();
          final archive = ZipDecoder().decodeBytes(bytes);
          final appDir = await getApplicationDocumentsDirectory();

          for (final file in archive.files) {
            if (!file.isFile) continue;
            if (file.name == 'folders.json' ||
                file.name == 'my_quiz/folders.json') {
              final content = utf8.decode(file.content as List<int>);
              final decoded = jsonDecode(content) as Map<String, dynamic>;
              await MyQuizBackupService().importAll({
                'folders': decoded['folders'],
                'hiddenSections': decoded['hiddenSections'],
              });
            } else if (file.name.startsWith('my_quiz_groups/') ||
                file.name.startsWith('my_quiz/my_quiz_groups/')) {
              final namaFile = file.name.split('/').last;
              if (namaFile.isNotEmpty) {
                final targetFile = File(
                  '${appDir.path}/my_quiz_groups/$namaFile',
                );
                if (!targetFile.parent.existsSync()) {
                  targetFile.parent.createSync(recursive: true);
                }
                await targetFile.writeAsBytes(file.content);
              }
            } else if (file.name.startsWith('my_quiz/')) {
              final namaFile = file.name.split('/').last;
              if (namaFile.isNotEmpty) {
                final targetFile = File('${appDir.path}/my_quiz/$namaFile');
                if (!targetFile.parent.existsSync()) {
                  targetFile.parent.createSync(recursive: true);
                }
                await targetFile.writeAsBytes(file.content);
              }
            }
          }
        } else {
          final raw = await selectedFile.readAsString();
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          await MyQuizBackupService().importAll(decoded);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data MyQuiz berhasil diimpor!'),
            backgroundColor: Colors.indigo,
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal import individual MyQuiz: $e");
    }
  }

  Future<bool> _showConfirmDeleteDialog({
    required String title,
    required String content,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: const [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('Konfirmasi Hapus'),
              ],
            ),
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'Batal',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Hapus',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _buildBackupInfoRow(String label, String status, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(
            status,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColoredBackupFileName(String fileName) {
    final regex = RegExp(
      r'^(.*?)_(\d{4}-\d{2}-\d{2})_([A-Za-z]+)_(\d{2}-\d{2}-\d{2})(\.\w+)$',
    );
    final match = regex.firstMatch(fileName);
    if (match == null) {
      return Text(fileName);
    }

    final prefix = match.group(1)!;
    final date = match.group(2)!;
    final day = match.group(3)!;
    final time = match.group(4)!;
    final ext = match.group(5)!;

    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 14, color: Colors.black87),
        children: [
          TextSpan(
            text: prefix,
            style: TextStyle(
              color: Colors.indigo[700],
              fontWeight: FontWeight.w600,
            ),
          ),
          const TextSpan(text: '_'),
          TextSpan(
            text: date,
            style: TextStyle(
              color: Colors.teal[700],
              fontWeight: FontWeight.w600,
            ),
          ),
          const TextSpan(text: '_'),
          TextSpan(
            text: day,
            style: TextStyle(
              color: Colors.deepOrange[700],
              fontWeight: FontWeight.w600,
            ),
          ),
          const TextSpan(text: '_'),
          TextSpan(
            text: time,
            style: TextStyle(
              color: Colors.purple[700],
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: ext,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        LastRestoreBanner(lastRestoreInfo: widget.lastRestoreInfo),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCompactButton(
                  'Task Master',
                  Icons.format_list_bulleted,
                  _exportTaskMaster,
                  _importTaskMaster,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'Checklist',
                  Icons.checklist_rtl,
                  _exportChecklist,
                  _importChecklist,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'Jurnal',
                  Icons.menu_book,
                  _exportJurnal,
                  _importJurnal,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'Notes',
                  Icons.note_alt,
                  _exportNotesIndividual,
                  _importNotesIndividual,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'Prompts',
                  Icons.smart_toy,
                  _exportPromptsIndividual,
                  _importPromptsIndividual,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'Documents',
                  Icons.description,
                  _exportDocumentsIndividual,
                  _importDocumentsIndividual,
                ),
                const SizedBox(width: 16),
                _buildCompactButton(
                  'MyQuiz',
                  Icons.quiz_outlined,
                  _exportMyQuizIndividual,
                  _importMyQuizIndividual,
                ),
              ],
            ),
          ),
        ),
        const Divider(thickness: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Daftar Berkas Backup',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              FittedBox(
                child: Row(
                  children: [
                    if (_isSelectionMode) ...[
                      IconButton(
                        icon: Icon(
                          _selectedFiles.length == _localBackupFiles.length
                              ? Icons.deselect
                              : Icons.select_all,
                          size: 18,
                          color: Colors.teal[700],
                        ),
                        tooltip:
                            _selectedFiles.length == _localBackupFiles.length
                            ? 'Batal Semua'
                            : 'Pilih Semua',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(6),
                        onPressed: () {
                          setState(() {
                            if (_selectedFiles.length ==
                                _localBackupFiles.length) {
                              _selectedFiles.clear();
                            } else {
                              _selectedFiles.clear();
                              _selectedFiles.addAll(_localBackupFiles);
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_selectedFiles.length} Terpilih',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _selectedFiles.isEmpty
                            ? null
                            : () async {
                                final bool
                                confirm = await _showConfirmDeleteDialog(
                                  title: 'Hapus Masal',
                                  content:
                                      'Apakah Anda yakin ingin menghapus ${_selectedFiles.length} berkas cadangan terpilih secara permanen?',
                                );
                                if (confirm) {
                                  for (var file in _selectedFiles) {
                                    if (await file.exists()) {
                                      await file.delete();
                                    }
                                  }
                                  setState(() {
                                    _selectedFiles.clear();
                                    _isSelectionMode = false;
                                  });
                                  _loadLocalBackups();
                                }
                              },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedFiles.isEmpty
                                ? Colors.grey[200]
                                : Colors.red.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _selectedFiles.isEmpty
                                  ? Colors.grey[300]!
                                  : Colors.red.withOpacity(0.2),
                            ),
                          ),
                          child: Icon(
                            Icons.delete_sweep,
                            size: 18,
                            color: _selectedFiles.isEmpty
                                ? Colors.grey[400]
                                : Colors.red,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(() {
                            _selectedFiles.clear();
                            _isSelectionMode = false;
                          });
                        },
                        child: const Text(
                          'Batal',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                    ] else ...[
                      ElevatedButton.icon(
                        onPressed: widget.onImportZip,
                        icon: const Icon(Icons.unarchive, size: 14),
                        label: const Text(
                          'Import',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton.icon(
                        onPressed: _backupAllFeature,
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text(
                          'Backup',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        _localBackupFiles.isEmpty
            ? const Center(child: Text('Belum ada file backup.'))
            : ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _localBackupFiles.length,
                itemBuilder: (context, index) {
                  final file = _localBackupFiles[index];
                  final isSelected = _selectedFiles.contains(file);
                  final String fileName = file.path.split('/').last;
                  return ListTile(
                    onLongPress: () {
                      setState(() {
                        _isSelectionMode = true;
                        if (!isSelected) _selectedFiles.add(file);
                      });
                    },
                    onTap: _isSelectionMode
                        ? () {
                            setState(() {
                              if (isSelected) {
                                _selectedFiles.remove(file);
                              } else {
                                _selectedFiles.add(file);
                              }
                            });
                          }
                        : () {
                            widget.onRestoreAllZip(file);
                          },
                    leading: _isSelectionMode
                        ? Checkbox(
                            value: isSelected,
                            activeColor: Colors.red,
                            onChanged: (bool? checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedFiles.add(file);
                                } else {
                                  _selectedFiles.remove(file);
                                }
                              });
                            },
                          )
                        : const Icon(Icons.folder_zip, color: Colors.amber),
                    title: _buildColoredBackupFileName(fileName),
                    trailing: _isSelectionMode
                        ? null
                        : PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.grey,
                            ),
                            padding: EdgeInsets.zero,
                            onSelected: (value) async {
                              if (value == 'export_folder') {
                                _exportBackupToCustomFolder(file);
                              } else if (value == 'share_backup') {
                                // BARU: Mengirim berkas cadangan ke luar aplikasi (WhatsApp, Telegram, dll)
                                await Share.shareXFiles([
                                  XFile(file.path),
                                ], text: 'Berkas Cadangan Aplikasi: $fileName');
                              } else if (value == 'delete_backup') {
                                final bool
                                confirm = await _showConfirmDeleteDialog(
                                  title: 'Hapus Berkas Backup',
                                  content:
                                      'Apakah Anda yakin ingin menghapus berkas cadangan "$fileName" secara permanen?',
                                );
                                if (confirm) {
                                  if (await file.exists()) await file.delete();
                                  _loadLocalBackups();
                                }
                              }
                            },
                            itemBuilder: (BuildContext context) => [
                              const PopupMenuItem<String>(
                                value: 'export_folder',
                                child: ListTile(
                                  leading: Icon(
                                    Icons.drive_file_move,
                                    color: Colors.indigo,
                                    size: 20,
                                  ),
                                  title: Text('Simpan ke Folder Kustom'),
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                ),
                              ),
                              const PopupMenuDivider(),
                              const PopupMenuItem<String>(
                                value: 'share_backup',
                                child: ListTile(
                                  leading: Icon(
                                    Icons.share_outlined,
                                    color: Colors.teal,
                                    size: 20,
                                  ),
                                  title: Text('Bagikan Berkas'),
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                ),
                              ),
                              const PopupMenuDivider(),
                              const PopupMenuItem<String>(
                                value: 'delete_backup',
                                child: ListTile(
                                  leading: Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  title: Text(
                                    'Hapus Permanen',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                ),
                              ),
                            ],
                          ),
                  );
                },
              ),
      ],
    );
  }

  Widget _buildCompactButton(
    String label,
    IconData icon,
    VoidCallback onUp,
    VoidCallback onDown,
  ) {
    return Column(
      children: [
        CircleAvatar(child: Icon(icon, color: Colors.white)),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(
                Icons.cloud_upload_outlined,
                color: Colors.blue,
                size: 20,
              ),
              onPressed: onUp,
            ),
            const SizedBox(width: 8),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(
                Icons.cloud_download_outlined,
                color: Colors.green,
                size: 20,
              ),
              onPressed: onDown,
            ),
          ],
        ),
      ],
    );
  }
}

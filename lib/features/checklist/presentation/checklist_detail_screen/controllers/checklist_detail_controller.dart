// lib/features/daily/presentation/checklist_detail_screen/controllers/checklist_detail_controller.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rutinitasku/core/utils/atomic_write_helper.dart';
import '../../../../../core/services/storage_service.dart';
import '../../../../../core/utils/crypto_helper.dart'; // <--- IMPORT BARU UNTUK ENKRIPSI
import '../../../data/models/daily_model.dart';
import '../../../data/services/checklist_item_storage_service.dart';
import '../widgets/checklist_dialog.dart';
import '../widgets/add_checklist_subject_dialog.dart';
import '../checklist_detail_screen.dart';

abstract class ChecklistDetailController extends State<ChecklistDetailScreen> {
  final StorageService storageService = StorageService();
  final ChecklistItemStorageService itemStorageService =
      ChecklistItemStorageService();
  bool isPageEditMode = false;
  bool isSectionEditMode = false;
  late ChecklistGroup currentGroup;
  String searchQuery = '';
  static const String defaultSectionName = "Seksi Utama";

  // State Folder Bercabang & 1-Card-1-JSON
  String? currentFolderId;
  List<DailySubject> groupSubjects = [];
  bool isLoadingSubjects = true;

  // State Collapse Per-Seksi
  bool sectionDefaultCollapsed = false;
  bool sectionRememberCollapseState = true;
  final Map<String, bool> sessionCollapsedSections = {};

  @override
  void initState() {
    super.initState();
    currentGroup = widget.group;
    _loadCollapseSettings();
    _initFolderAndSubjects();
  }

  Future<void> _initFolderAndSubjects() async {
    if (currentGroup.allList.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        String statusMessage = 'Mempersiapkan migrasi data lama...';
        int currentProgress = 0;
        int totalProgress = 0;
        ChecklistMigrationResult? result;
        bool isDone = false;
        StateSetter? dialogSetState;

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              dialogSetState = setDialogState;
              return AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      isDone
                          ? Icons.check_circle_rounded
                          : Icons.sync_rounded,
                      color: isDone ? Colors.green[700] : Colors.teal[700],
                    ),
                    const SizedBox(width: 8),
                    Text(isDone ? 'Migrasi Selesai' : 'Migrasi Data Checklist'),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isDone) ...[
                      LinearProgressIndicator(
                        value: totalProgress > 0
                            ? currentProgress / totalProgress
                            : null,
                        color: Colors.teal[700],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        statusMessage,
                        style: const TextStyle(fontSize: 13),
                      ),
                      if (totalProgress > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Progres: $currentProgress / $totalProgress item',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ] else if (result != null) ...[
                      Text(
                        'Migrasi data lama berhasil diselesaikan:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('• Folder dibuat: ${result!.folderCount}'),
                      Text(
                        '• File JSON checklist dibuat: ${result!.itemCount}',
                      ),
                      if (result!.folderNames.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Rincian folder:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...result!.folderNames.map(
                          (name) => Text(
                            '  📁 $name',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
                actions: [
                  if (isDone)
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('OK'),
                    ),
                ],
              );
            },
          ),
        );

        result = await itemStorageService.migrateGroupIfNeeded(
          currentGroup,
          onProgress: (msg, current, total) {
            statusMessage = msg;
            currentProgress = current;
            totalProgress = total;
            dialogSetState?.call(() {});
          },
        );

        if (result!.migrated) {
          await saveGroupData();
        }

        final loaded =
            await itemStorageService.loadSubjectsForGroup(currentGroup);
        if (mounted) {
          setState(() {
            groupSubjects = loaded;
            isLoadingSubjects = false;
          });
          isDone = true;
          dialogSetState?.call(() {});
        }
      });
      return;
    }

    final loaded = await itemStorageService.loadSubjectsForGroup(currentGroup);
    if (mounted) {
      setState(() {
        groupSubjects = loaded;
        isLoadingSubjects = false;
      });
    }
  }

  List<ChecklistSubFolder> get currentFolders {
    return currentGroup.subFolders
        .where((f) => f.parentId == currentFolderId)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  }

  List<DailySubject> get currentItems {
    return groupSubjects.where((item) {
      if (item.folderId != currentFolderId) return false;
      if (searchQuery.isNotEmpty) {
        return item.subjectName.toLowerCase().contains(searchQuery);
      }
      return true;
    }).toList();
  }

  List<ChecklistSubFolder> getBreadcrumbs() {
    final List<ChecklistSubFolder> trail = [];
    String? cursor = currentFolderId;
    while (cursor != null) {
      final idx = currentGroup.subFolders.indexWhere((f) => f.id == cursor);
      if (idx == -1) break;
      final folder = currentGroup.subFolders[idx];
      trail.insert(0, folder);
      cursor = folder.parentId;
    }
    return trail;
  }

  void openFolder(String? folderId) {
    setState(() {
      currentFolderId = folderId;
    });
  }

  Future<void> createFolder(String name, {String icon = '📁'}) async {
    final newFolder = ChecklistSubFolder(
      id: 'folder_${DateTime.now().microsecondsSinceEpoch}',
      parentId: currentFolderId,
      name: name.trim(),
      icon: icon,
      orderIndex: currentFolders.length,
    );
    setState(() {
      currentGroup.subFolders.add(newFolder);
    });
    await saveGroupData();
  }

  Future<void> renameFolder(
    ChecklistSubFolder folder,
    String newName, {
    String? newIcon,
  }) async {
    setState(() {
      folder.name = newName.trim();
      if (newIcon != null) folder.icon = newIcon;
    });
    await saveGroupData();
  }

  Future<void> deleteFolderAndContents(ChecklistSubFolder folder) async {
    final Set<String> folderIdsToDelete = {folder.id};
    bool added = true;
    while (added) {
      added = false;
      for (final f in currentGroup.subFolders) {
        if (f.parentId != null &&
            folderIdsToDelete.contains(f.parentId) &&
            !folderIdsToDelete.contains(f.id)) {
          folderIdsToDelete.add(f.id);
          added = true;
        }
      }
    }

    final itemsToDelete = groupSubjects
        .where((s) => s.folderId != null && folderIdsToDelete.contains(s.folderId))
        .toList();

    for (final item in itemsToDelete) {
      await itemStorageService.deleteSubject(currentGroup, item.id);
      currentGroup.itemIds.remove(item.id);
    }

    setState(() {
      groupSubjects.removeWhere(
        (s) => s.folderId != null && folderIdsToDelete.contains(s.folderId),
      );
      currentGroup.subFolders.removeWhere(
        (f) => folderIdsToDelete.contains(f.id),
      );
      if (currentFolderId != null &&
          folderIdsToDelete.contains(currentFolderId)) {
        currentFolderId = folder.parentId;
      }
    });
    await saveGroupData();
  }

  Future<void> moveSubjectToFolder(
    DailySubject subject,
    String? targetFolderId,
  ) async {
    setState(() {
      subject.folderId = targetFolderId;
    });
    await itemStorageService.saveSubject(currentGroup, subject);
  }

  Future<void> saveSingleSubject(DailySubject subject) async {
    await itemStorageService.saveSubject(currentGroup, subject);
    if (!currentGroup.itemIds.contains(subject.id)) {
      currentGroup.itemIds.add(subject.id);
      await saveGroupData();
    }
  }

  Future<void> _loadCollapseSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final defaultCollapsed = prefs.getBool('section_default_collapsed') ?? false;
    final rememberState = prefs.getBool('section_remember_collapse_state') ?? true;

    setState(() {
      sectionDefaultCollapsed = defaultCollapsed;
      sectionRememberCollapseState = rememberState;

      for (var section in currentGroup.allList) {
        if (rememberState) {
          sessionCollapsedSections[section.sectionName] = section.isCollapsed;
        } else {
          sessionCollapsedSections[section.sectionName] = defaultCollapsed;
        }
      }
    });
  }

  bool isSectionCollapsed(String sectionName) {
    if (sessionCollapsedSections.containsKey(sectionName)) {
      return sessionCollapsedSections[sectionName]!;
    }
    return sectionDefaultCollapsed;
  }

  Future<void> toggleSectionCollapsed(ChecklistSection section) async {
    final currentCollapsed = isSectionCollapsed(section.sectionName);
    final newCollapsed = !currentCollapsed;

    setState(() {
      sessionCollapsedSections[section.sectionName] = newCollapsed;
      if (sectionRememberCollapseState) {
        section.isCollapsed = newCollapsed;
      }
    });

    if (sectionRememberCollapseState) {
      await saveGroupData();
    }
  }

  void updateSearchQuery(String query) {
    setState(() {
      searchQuery = query.toLowerCase();
    });
  }

  // Fungsi menyimpan khusus ke file JSON milik Hub ini saja (Menghormati status isEncrypted)
  Future<void> _writeGroupFile(ChecklistGroup group) async {
    final Map<String, dynamic> updatedMap = group.toJson();
    String jsonString = const JsonEncoder.withIndent('  ').convert(updatedMap);

    try {
      File jsonFile = await storageService.getSpecificGroupFile(
        widget.baseDir,
        group.id,
      );

      if (group.isEncrypted) {
        String? password = await storageService.getEncryptionPassword();
        if (password != null && password.isNotEmpty) {
          jsonString = CryptoHelper.encrypt(jsonString, password);
        }
      }

      await AtomicWriteHelper.writeSafe(
        targetFile: jsonFile,
        content: jsonString,
      );
    } catch (e) {
      debugPrint("Error saving group data (${group.id}): $e");
    }
  }

  Future<void> saveGroupData() async {
    await _writeGroupFile(currentGroup);

    if (widget.allAvailableGroups != null &&
        widget.allAvailableGroups!.isNotEmpty) {
      final Set<String> externalGroupIds = {};
      void collectGroupIds(List<MonitorItemRef> refs) {
        for (final r in refs) {
          if (r.sourceGroupId != null &&
              r.sourceGroupId!.isNotEmpty &&
              r.sourceGroupId != currentGroup.id) {
            externalGroupIds.add(r.sourceGroupId!);
          }
          if (r.children.isNotEmpty) {
            collectGroupIds(r.children);
          }
        }
      }

      for (final sec in currentGroup.allList) {
        for (final subj in sec.items) {
          if (subj.isMonitorMode && subj.monitorItems.isNotEmpty) {
            collectGroupIds(subj.monitorItems);
          }
        }
      }

      for (final extId in externalGroupIds) {
        final extGroup = widget.allAvailableGroups!.firstWhere(
          (g) => g.id == extId,
          orElse: () => ChecklistGroup(
            id: '',
            groupName: '',
            icon: '',
            allList: [],
          ),
        );
        if (extGroup.id.isNotEmpty) {
          await _writeGroupFile(extGroup);
        }
      }
    }
  }

  Future<void> toggleSectionHidden(ChecklistSection section) async {
    setState(() {
      section.isHidden = !section.isHidden;
    });

    await saveGroupData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            section.isHidden
                ? 'Seksi "${section.sectionName}" berhasil disembunyikan'
                : 'Seksi "${section.sectionName}" berhasil ditampilkan kembali',
          ),
          backgroundColor: Colors.teal,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> toggleSubjectVisibility(DailySubject subject) async {
    setState(() {
      subject.isHidden = !subject.isHidden;
    });

    await saveGroupData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            subject.isHidden
                ? 'Item "${subject.subjectName}" berhasil disembunyikan'
                : 'Item "${subject.subjectName}" berhasil ditampilkan kembali',
          ),
          backgroundColor: Colors.teal,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> copyChecklistToAnotherGroup({
    required DailySubject subject,
    required ChecklistGroup targetGroup,
  }) async {
    final bool confirm = await ConfirmDialog.show(
      context: context,
      title: 'Konfirmasi Salin Grup',
      message:
          'Salin item "${subject.subjectName}" ke grup "${targetGroup.groupName}"?',
      confirmText: 'Ya, Salin',
    );

    if (!confirm) return;

    try {
      String targetSectionName = defaultSectionName;
      if (targetGroup.allList.isNotEmpty) {
        targetSectionName = targetGroup.allList.first.sectionName;
      } else {
        targetGroup.allList.add(
          ChecklistSection(sectionName: targetSectionName, items: []),
        );
      }

      final clonedSubject = DailySubject.fromJson(
        jsonDecode(jsonEncode(subject.toJson())) as Map<String, dynamic>,
      );
      clonedSubject.section = targetSectionName;
      targetGroup.allList.first.items.add(clonedSubject);

      String targetJsonString = const JsonEncoder.withIndent(
        '  ',
      ).convert(targetGroup.toJson());

      if (targetGroup.isEncrypted) {
        final String? password = await storageService.getEncryptionPassword();
        if (password != null && password.isNotEmpty) {
          targetJsonString = CryptoHelper.encrypt(targetJsonString, password);
        }
      }

      final File targetJsonFile = await storageService.getSpecificGroupFile(
        widget.baseDir,
        targetGroup.id,
      );
      await targetJsonFile.writeAsString(targetJsonString);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"${subject.subjectName}" berhasil disalin ke "${targetGroup.groupName}"',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyalin item: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> moveChecklistToAnotherGroup({
    required List<DailySubject> currentSectionItems,
    required DailySubject subject,
    required ChecklistGroup targetGroup,
  }) async {
    final bool confirm =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(Icons.drive_file_move_rounded, color: Colors.teal),
                SizedBox(width: 8),
                Text('Konfirmasi Pindah Grup'),
              ],
            ),
            content: Text(
              'Apakah Anda yakin ingin memindahkan item "${subject.subjectName}" keluar dari grup saat ini menuju grup "${targetGroup.groupName}"?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Batal',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                child: const Text(
                  'Ya, Pindahkan',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) return;

    try {
      String targetSectionName = defaultSectionName;
      if (targetGroup.allList.isNotEmpty) {
        targetSectionName = targetGroup.allList.first.sectionName;
      } else {
        targetGroup.allList.add(
          ChecklistSection(sectionName: targetSectionName, items: []),
        );
      }

      subject.section = targetSectionName;

      targetGroup.allList
          .firstWhere((sec) => sec.sectionName == targetSectionName)
          .items
          .add(subject);

      String targetJsonString = const JsonEncoder.withIndent(
        '  ',
      ).convert(targetGroup.toJson());

      // MODIFIKASI: Hormati properti enkripsi khusus group target!
      if (targetGroup.isEncrypted) {
        String? password = await storageService.getEncryptionPassword();
        if (password != null && password.isNotEmpty) {
          targetJsonString = CryptoHelper.encrypt(targetJsonString, password);
        }
      }

      File targetJsonFile = await storageService.getSpecificGroupFile(
        widget.baseDir,
        targetGroup.id,
      );

      await AtomicWriteHelper.writeSafe(
        targetFile: targetJsonFile,
        content: targetJsonString,
      );

      setState(() {
        currentSectionItems.remove(subject);
      });

      await saveGroupData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil memindahkan "${subject.subjectName}" ke grup "${targetGroup.groupName}"!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal memindahkan checklist antar grup: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal memindahkan item akibat kesalahan penyimpanan file sistem.',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void showEditJsonDialog(DailySubject subject) {
    final TextEditingController jsonController = TextEditingController();

    try {
      final map = subject.toJson();
      jsonController.text = const JsonEncoder.withIndent('  ').convert(map);
    } catch (e) {
      jsonController.text = "{}";
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.data_object_rounded, color: Colors.deepOrange),
              SizedBox(width: 8),
              Text(
                'Edit Raw JSON Item',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.of(context).size.height * 0.62,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Peringatan: Struktur JSON harus valid. Perubahan properti sub-materi akan langsung diperbarui.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.copy_all,
                            color: Colors.indigo,
                            size: 20,
                          ),
                          tooltip: 'Salin JSON',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: jsonController.text),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('JSON disalin ke clipboard!'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            }
                          },
                        ),
                        const SizedBox(width: 14),
                        IconButton(
                          icon: const Icon(
                            Icons.paste,
                            color: Colors.teal,
                            size: 20,
                          ),
                          tooltip: 'Tempel JSON',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () async {
                            final data = await Clipboard.getData(
                              Clipboard.kTextPlain,
                            );
                            if (data != null && data.text != null) {
                              jsonController.text = data.text!;
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TextField(
                    controller: jsonController,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(
                      fontFamily: 'Courier',
                      fontSize: 13,
                      height: 1.3,
                    ),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      fillColor: Color(0xFFF8F9FA),
                      filled: true,
                      hintText:
                          'Masukkan atau tempel struktur objek JSON yang valid...',
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                try {
                  final String rawInput = jsonController.text.trim();
                  if (rawInput.isEmpty)
                    throw Exception("Konten JSON tidak boleh kosong.");

                  final decoded = jsonDecode(rawInput);
                  if (decoded is! Map<String, dynamic>) {
                    throw const FormatException(
                      'Format root JSON harus berupa Objek Map kriting {...}',
                    );
                  }

                  final parsedSubject = DailySubject.fromJson(decoded);

                  setState(() {
                    subject.subjectName = parsedSubject.subjectName;
                    subject.progress = parsedSubject.progress;
                    subject.subMateri = parsedSubject.subMateri;
                    subject.backgroundColor = parsedSubject.backgroundColor;
                    subject.textColor = parsedSubject.textColor;
                    subject.progressBarColor = parsedSubject.progressBarColor;
                    subject.icon = parsedSubject.icon;
                    subject.isHidden = parsedSubject.isHidden;
                    subject.type = parsedSubject.type;
                    subject.noteContent = parsedSubject.noteContent;
                    subject.date = parsedSubject.date;
                    subject.isDateActive = parsedSubject.isDateActive;
                    subject.dateType = parsedSubject.dateType;
                    subject.endDate = parsedSubject.endDate;
                    subject.isMarkdownEnabled = parsedSubject.isMarkdownEnabled;
                    subject.defaultExpanded = parsedSubject.defaultExpanded;

                    for (var root in subject.subMateri) {
                      root.updateStatusFromChildren();
                    }
                  });

                  saveGroupData();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Data JSON Card berhasil disimpan & diperbarui!',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  debugPrint("JSON Parse Error: $e");
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Gagal menyimpan! Format koding JSON tidak valid.\nDetail: $e',
                      ),
                      backgroundColor: Colors.redAccent,
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
              child: const Text(
                'Simpan JSON',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  void openMateriChecklist(DailySubject subject) {
    List<DailySubject> allAvailableSubjects = [];
    for (var section in currentGroup.allList) {
      allAvailableSubjects.addAll(section.items);
    }

    showDialog(
      context: context,
      builder: (context) => DailyChecklistDialog(
        subject: subject,
        allAvailableSubjects: allAvailableSubjects,
        onDataChanged: () {
          saveGroupData();
          setState(() {});
        },
      ),
    );
  }

  void showAddSectionDialog() {
    final sectionController = TextEditingController();

    final themeColor = Colors.teal[700]!;

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        themeColor: themeColor,
        titleColor: Colors.white,
        title: const Text(
          'Tambah Seksi Checklist',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: sectionController,
            decoration: const InputDecoration(hintText: 'Nama Seksi Baru...'),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  if (sectionController.text.isNotEmpty) {
                    setState(() {
                      if (currentGroup.allList.length == 1 &&
                          currentGroup.allList.first.sectionName ==
                              defaultSectionName) {
                        currentGroup.allList.first.sectionName = "Seksi Utama";
                      }

                      currentGroup.allList.add(
                        ChecklistSection(
                          sectionName: sectionController.text.trim(),
                          items: [],
                        ),
                      );
                    });
                    saveGroupData();
                    Navigator.pop(context);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: themeColor),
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

  void addItemToSection(BuildContext context, ChecklistSection? targetSection) {
    showDialog(
      context: context,
      builder: (context) => AddDailySubjectDialog(
        existingSections: currentGroup.allList.isEmpty
            ? [defaultSectionName]
            : currentGroup.allList.map((sec) => sec.sectionName).toList(),
        onSave: (newSubject) {
          setState(() {
            if (currentGroup.allList.isEmpty) {
              final newSection = ChecklistSection(
                sectionName: defaultSectionName,
                items: [newSubject],
              );
              currentGroup.allList.add(newSection);
            } else {
              if (targetSection != null) {
                targetSection.items.add(newSubject);
              } else if (currentGroup.allList.isNotEmpty) {
                currentGroup.allList.first.items.add(newSubject);
              }
            }
          });
          saveGroupData();
        },
      ),
    );
  }

  void deleteItemFromSection(
    List<DailySubject> subjectsList,
    DailySubject subject,
  ) async {
    final bool confirm = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Item Checklist?',
      message:
          'Apakah Anda yakin ingin menghapus "${subject.subjectName}" beserta seluruh sub-materinya?',
      confirmText: 'Hapus',
      cancelText: 'Batal',
      themeColor: Colors.redAccent,
      icon: Icons.delete_outline_rounded,
    );

    if (confirm) {
      setState(() {
        subjectsList.remove(subject);
      });
      saveGroupData();
    }
  }

  void editSectionName(ChecklistSection section) {
    final editController = TextEditingController(text: section.sectionName);
    final themeColor = Colors.teal[700]!;

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        themeColor: themeColor,
        titleColor: Colors.white,
        title: const Text(
          'Ubah Nama Seksi',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(controller: editController),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  if (editController.text.isNotEmpty) {
                    setState(
                      () => section.sectionName = editController.text.trim(),
                    );
                    saveGroupData();
                    Navigator.pop(context);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: themeColor),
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

  void deleteSection(ChecklistSection section) async {
    // Alur hapus seksi kosong: hapus langsung tanpa dialog konfirmasi
    if (section.items.isEmpty) {
      setState(() => currentGroup.allList.remove(section));
      saveGroupData();
      return;
    }

    final int totalItems = section.items.length;
    final int hiddenItemsCount = section.items.where((i) => i.isHidden).length;

    final String itemInfo = hiddenItemsCount > 0
        ? '$totalItems item ($hiddenItemsCount tersembunyi)'
        : '$totalItems item';

    final bool confirm = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Seksi?',
      message:
          'Seksi "${section.sectionName}" masih berisi $itemInfo. Apakah Anda yakin ingin menghapus seksi ini beserta seluruh isinya?',
      confirmText: 'Hapus Semua',
      themeColor: Colors.red,
      icon: Icons.warning_amber_rounded,
    );

    if (confirm) {
      setState(() => currentGroup.allList.remove(section));
      saveGroupData();
    }
  }

  void moveSectionOrder(int currentIndex, int direction) {
    int newIndex = currentIndex + direction;
    if (newIndex < 0 || newIndex >= currentGroup.allList.length) return;

    setState(() {
      final temp = currentGroup.allList[currentIndex];
      currentGroup.allList[currentIndex] = currentGroup.allList[newIndex];
      currentGroup.allList[newIndex] = temp;
    });

    saveGroupData();
  }

  // =========================================================================
  // OPERASI INTI DAILY TRACKER
  // =========================================================================

  /// Menyimpan snapshot status seluruh item checklist secara rekursif.
  /// Menggunakan tanggal yang terpasang pada checklist (`subject.date`) jika aktif,
  /// atau jatuh kembali ke tanggal hari ini jika tidak ada.
  /// Jika sudah ada entri di hari yang sama, data akan di-overwrite.
  /// Mengembalikan string key tanggal yang berhasil disimpan (format yyyy-MM-dd).
  Future<String> saveTodayLog(DailySubject subject) async {
    final List<DailyLogEntry> entries = subject.subMateri
        .map((item) => DailyLogEntry.fromSubSubjectItem(item))
        .toList();

    if (subject.isDateActive &&
        subject.dateType == 'range' &&
        subject.date != null &&
        subject.date!.isNotEmpty &&
        subject.endDate != null &&
        subject.endDate!.isNotEmpty) {
      final start = DateTime.tryParse(subject.date!);
      final end = DateTime.tryParse(subject.endDate!);
      if (start != null && end != null && !end.isBefore(start)) {
        final startKey =
            '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
        final endKey =
            '${end.year.toString().padLeft(4, '0')}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
        final rangeKey = '$startKey..$endKey';
        subject.dailyLogs[rangeKey] = entries;
        await saveGroupData();
        return '$startKey s/d $endKey';
      }
    }

    DateTime targetDate = DateTime.now();
    if (subject.isDateActive &&
        subject.date != null &&
        subject.date!.isNotEmpty) {
      final parsed = DateTime.tryParse(subject.date!);
      if (parsed != null) {
        targetDate = parsed;
      }
    }

    final String todayKey =
        '${targetDate.year.toString().padLeft(4, '0')}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';

    subject.dailyLogs[todayKey] = entries;
    await saveGroupData();
    return todayKey;
  }

  /// Menampilkan dialog konfirmasi dan mereset status semua item checklist
  /// ke 'belum' dan currentValue ke 0 secara rekursif tanpa mengubah dailyLogs.
  Future<bool> resetForNewDay(DailySubject subject) async {
    final bool confirm =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Reset Hari Baru?'),
            content: Text(
              'Apakah Anda yakin ingin mereset seluruh item pada "${subject.subjectName}" untuk memulai hari baru? Status centang akan dikosongkan, namun riwayat DailyTracker yang sudah tersimpan tetap aman.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                child: const Text(
                  'Ya, Reset',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) return false;

    final now = DateTime.now();
    void resetRecursive(List<SubSubjectItem> items) {
      for (var item in items) {
        item.applyResetSchedule(now);
        item.progress = 'belum';
        item.currentValue =
            (item.itemType == 'countdown' && item.targetValue > 0)
            ? item.targetValue
            : 0;
        if (item.subMateri.isNotEmpty) {
          resetRecursive(item.subMateri);
        }
      }
    }

    setState(() {
      resetRecursive(subject.subMateri);
    });

    await saveGroupData();
    return true;
  }

  /// Menghapus seluruh riwayat dailyLogs pada DailySubject.
  Future<void> deleteDailyLog(DailySubject subject) async {
    setState(() {
      subject.dailyLogs.clear();
    });
    await saveGroupData();
  }

  /// Menghapus entri dailyLogs yang memiliki key diawali dengan yearMonth (format yyyy-MM).
  Future<void> deleteDailyLogsByMonth(
    DailySubject subject,
    String yearMonth,
  ) async {
    setState(() {
      subject.dailyLogs.removeWhere((key, _) => key.startsWith(yearMonth));
    });
    await saveGroupData();
  }

  /// Memperbarui entri dailyLogs pada tanggal tertentu (dateKey) dengan daftar entri baru.
  Future<void> editDailyLogEntry(
    DailySubject subject,
    String dateKey,
    List<DailyLogEntry> updatedEntries,
  ) async {
    setState(() {
      subject.dailyLogs[dateKey] = updatedEntries;
    });
    await saveGroupData();
  }

  /// Menghapus entri dailyLogs pada tanggal tertentu (dateKey).
  Future<void> deleteDailyLogEntry(
    DailySubject subject,
    String dateKey,
  ) async {
    setState(() {
      subject.dailyLogs.remove(dateKey);
    });
    await saveGroupData();
  }
}

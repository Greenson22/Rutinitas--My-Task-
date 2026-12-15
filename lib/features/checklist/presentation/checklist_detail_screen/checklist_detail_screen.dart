// lib/features/daily/presentation/screens/checklist_detail_screen.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/checklist_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/daily_tracker_history_screen/daily_tracker_history_screen.dart';
import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../core/services/assistive_ball_service.dart';
import '../../../../core/presentation/widgets/raw_json_editor_dialog.dart';
import 'package:flutter/services.dart'; // TAAMBAHAN: Diperlukan untuk interaksi Clipboard (Salin/Tempel JSON)[cite: 5]
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import '../../data/models/daily_model.dart';
import '../../utils/checklist_calculation_helper.dart';
import 'controllers/checklist_detail_controller.dart';
import '../../../../core/presentation/widgets/grouped_section_layout.dart';
import '../../../../core/presentation/widgets/interactive_grid_card.dart';
import '../../../../core/presentation/widgets/interactive_section_header.dart';
import '../../../../core/presentation/widgets/universal_empty_state.dart'; // Using Universal Widget from Core[cite: 5]
import '../../../../core/presentation/widgets/adaptive_banner_ad.dart'; // <--- IMPORT WIDGET ADMOB BARU
import 'widgets/checklist_dialog.dart'; // Import Dialog kustom[cite: 5]
import '../daily_tracker_history_screen/daily_tracker_history_screen.dart';

class ChecklistDetailScreen extends StatefulWidget {
  final ChecklistGroup group;
  final String baseDir;

  // Parameter opsional penampung manifes seluruh subjek grup untuk sinkronisasi instan
  final List<ChecklistGroup>? allAvailableGroups;

  const ChecklistDetailScreen({
    super.key,
    required this.group,
    required this.baseDir,
    this.allAvailableGroups,
  });

  @override
  State<ChecklistDetailScreen> createState() => _ChecklistDetailScreenState();
}

class _ChecklistDetailScreenState extends ChecklistDetailController {
  bool _isSectionEditMode = false;
  List<ChecklistGroup> _loadedAllGroups = [];

  // === STATE SAKELAR GLOBAL: Tampil/Sembunyikan item tersembunyi ===
  bool _showHiddenItems = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AssistiveBallService.instance.setCurrentPage(
        PinnedPageItem(
          id: 'checklist_detail_${widget.group.id}',
          title: widget.group.groupName,
          subtitle: 'Checklist Detail',
          routeType: 'checklist_detail',
          payload: widget.group.id,
        ),
      );
    });
    if (widget.allAvailableGroups != null) {
      _loadedAllGroups = widget.allAvailableGroups!;
    } else {
      _loadExtendedGroupsManifest();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  // Fungsi fail-safe untuk memuat daftar seluruh berkas grup checklist eksternal dari disk
  Future<void> _loadExtendedGroupsManifest() async {
    try {
      List<File> files = await storageService.getAllChecklistGroups(
        widget.baseDir,
      );
      List<ChecklistGroup> groups = [];
      for (var f in files) {
        if (!await f.exists()) continue;
        String content = await f.readAsString();
        String fName = f.path.split('/').last.replaceAll('.json', '');
        final trimmed = content.trim();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          final map = jsonDecode(trimmed);
          map['id'] = fName;
          groups.add(ChecklistGroup.fromJson(map));
        }
      }
      setState(() => _loadedAllGroups = groups);
    } catch (e) {
      debugPrint("Gagal memuat manifest grup eksternal: $e");
    }
  }

  // FITUR BARU: Menampilkan Dialog khusus untuk memilih kelompok Grup Tujuan Pemindahan Card Checklist
  void _showTargetGroupSelectionDialog({
    required ChecklistSection originalSection,
    required DailySubject subject,
    bool isCopy = false,
  }) {
    // Saring grup yang valid (bukan grup aktif saat ini, dan bukan berkas korup)[cite: 5]
    final List<ChecklistGroup> validTargetGroups = _loadedAllGroups
        .where((g) => g.id != currentGroup.id && !g.id.startsWith("CORRUPTED_"))
        .toList();

    // Jika tidak ada grup lain selain grup ini, tampilkan notifikasi sama seperti Notes[cite: 5]
    if (validTargetGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada grup checklist lain yang tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    MoveTargetPickerDialog.showGrouped(
      context: context,
      title: isCopy
          ? 'Salin "${subject.subjectName}"'
          : 'Pindahkan "${subject.subjectName}"',
      themeColor: Colors.indigo,
      items: validTargetGroups,
      sectionOf: (g) => g.sectionCategory.trim().isEmpty
          ? 'Umum'
          : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemIconEmoji: (g) => g.icon.isEmpty ? '📁' : g.icon,
      onSelect: (targetGroupObj) {
        if (isCopy) {
          copyChecklistToAnotherGroup(
            subject: subject,
            targetGroup: targetGroupObj,
          );
        } else {
          moveChecklistToAnotherGroup(
            currentSectionItems: originalSection.items,
            subject: subject,
            targetGroup: targetGroupObj,
          );
        }
      },
    );
  }

  // =========================================================================
  // FITUR UTAMA BARU: Dialog Editor Raw JSON Item Checklist (Sangat Interaktif)
  // =========================================================================
  Future<void> _showEditJsonDialog(DailySubject subject) async {
    String initialJson;
    try {
      initialJson = const JsonEncoder.withIndent('  ').convert(subject.toJson());
    } catch (_) {
      initialJson = '{}';
    }

    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Edit Raw JSON Item',
      themeColor: Colors.deepOrange,
    );

    if (result == null || !mounted) return;

    try {
      final decodedMap = jsonDecode(result) as Map<String, dynamic>;
      final parsedSubject = DailySubject.fromJson(decodedMap);

      setState(() {
        subject.subjectName = parsedSubject.subjectName;
        subject.progress = parsedSubject.progress;
        subject.subMateri = parsedSubject.subMateri;
        subject.backgroundColor = parsedSubject.backgroundColor;
        subject.textColor = parsedSubject.textColor;
        subject.progressBarColor = parsedSubject.progressBarColor;
        subject.icon = parsedSubject.icon;
        subject.isHidden = parsedSubject.isHidden;
        subject.section = parsedSubject.section;
        subject.type = parsedSubject.type;
        subject.noteContent = parsedSubject.noteContent;
        subject.notePages = parsedSubject.notePages;
        subject.currentNotePage = parsedSubject.currentNotePage;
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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sempurna! Perubahan via JSON berhasil diterapkan.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (err) {
      debugPrint("Gagal memproses pengeditan JSON: $err");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menyimpan! Format atau parameter JSON tidak valid.\nDetail: $err',
          ),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // SOLUSI UTAMA: Meng-override fungsi openMateriChecklist dari Controller untuk menyuntikkan ukuran Dialog melar[cite: 5]
  @override
  void openMateriChecklist(DailySubject subject) {
    // Kumpulkan semua kotak materi (DailySubject) dari seluruh seksi yang tersedia untuk parameter dialog[cite: 5]
    List<DailySubject> allAvailableSubjects = [];
    for (var section in currentGroup.allList) {
      for (var item in section.items) {
        // SINKRONISASI AKTIF: Paksa isi properti item.section agar mutlak sesuai
        // dengan nama seksi tempat penampung visualnya saat ini sebelum dioper ke dialog.[cite: 5]
        item.section = section.sectionName;
        allAvailableSubjects.add(item);
      }
    }

    final double screenWidth = MediaQuery.of(context).size.width;

    // GlobalKey baru untuk mengakses status internal (_isNoteModified) dari dialog secara langsung[cite: 5]
    final globalDialogKey = GlobalKey<State<DailyChecklistDialog>>();

    // Fungsi lokal untuk menampilkan pop-up konfirmasi simpan/buang perubahan[cite: 5]
    Future<bool> _showExitConfirmationDialog(BuildContext targetCtx) async {
      final result = await showDialog<String>(
        context: targetCtx,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text('Perubahan Belum Disimpan'),
            ],
          ),
          content: const Text(
            'Apakah Anda ingin menyimpan perubahan pada catatan ini sebelum menutup?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(
                ctx,
                'cancel',
              ), // Tetap berada di dialog[cite: 5]
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(
                ctx,
                'discard',
              ), // Keluar dan buang perubahan[cite: 5]
              child: const Text(
                'Jangan Simpan',
                style: TextStyle(color: Colors.red),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(
                ctx,
                'save',
              ), // Simpan data lalu keluar[cite: 5]
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
              child: const Text(
                'Simpan',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );

      if (result == 'save') {
        // Melakukan pemanggilan paksa metode simpan bawaan dialog melalui State Object[cite: 5]
        final stateObj = globalDialogKey.currentState;
        if (stateObj != null && stateObj.mounted) {
          // Menggunakan pendekatan dinamik panggilan method privat atau method penolong di state target[cite: 5]
          try {
            (stateObj as dynamic).saveManualNoteExternal();
          } catch (_) {
            try {
              (stateObj as dynamic)._saveManualNote();
            } catch (e) {
              debugPrint("Gagal memanggil fungsi eksekusi simpan otomatis: $e");
            }
          }
        }
        return true; // Keluar setelah simpan berhasil[cite: 5]
      } else if (result == 'discard') {
        return true; // Keluar tanpa menyimpan[cite: 5]
      }
      return false; // Batalkan proses keluar, tetap di dialog edit[cite: 5]
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        // Bungkus dengan Theme kustom lokal agar widget Dialog internal milik BasePopupDialog ikut melebar[cite: 5]
        return Theme(
          data: Theme.of(dialogContext).copyWith(
            dialogTheme: DialogThemeData(
              // Jarak tepi luar dialog seminimal mungkin agar area checklist terasa luas[cite: 5]
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 24.0,
              ),
              // Konfigurasi pembatas melar: 92% layar smartphone, maksimal lebar 960px pada tablet/PC[cite: 5]
              constraints: BoxConstraints(
                minWidth: (screenWidth * 0.92).clamp(0.0, 960.0),
                maxWidth: 960,
              ),
            ),
          ),
          child: PopScope(
            canPop:
                false, // Menutup pop otomatis bawaan sistem demi intervensi dialog konfirmasi[cite: 5]
            onPopInvokedWithResult: (didPop, result) async {
              if (didPop) return;

              // Ambil status riil modifikasi catatan langsung dari state dialog kustom[cite: 5]
              final stateObj = globalDialogKey.currentState;
              bool hasNoteChanges = false;
              if (stateObj != null) {
                try {
                  hasNoteChanges =
                      (stateObj as dynamic).isNoteModifiedExternal ?? false;
                } catch (_) {
                  try {
                    hasNoteChanges =
                        (stateObj as dynamic)._isNoteModified ?? false;
                  } catch (_) {}
                }
              }

              // Pemicu validasi pop-up pengaman jika tipe dialog saat ini adalah catatan berkonten modifikasi[cite: 5]
              if (subject.type == 'note' && hasNoteChanges) {
                final shouldPop = await _showExitConfirmationDialog(
                  dialogContext,
                );
                if (shouldPop && dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              } else {
                Navigator.pop(dialogContext);
              }
            },
            child: DailyChecklistDialog(
              key:
                  globalDialogKey, // Pasang instans kunci kontrol state[cite: 5]
              subject: subject,
              allAvailableSubjects: allAvailableSubjects,
              allAvailableGroups:
                  _loadedAllGroups, // <-- OVERRIDE SINKRONISASI: Suntikkan seluruh manifest grup terunduh ke dialog[cite: 5]
              baseDir: widget
                  .baseDir, // <--- BARU: Menyuntikkan baseDir penyimpanan untuk sinkronisasi otomatis
              onDataChanged: () {
                saveGroupData();
                setState(() {});
              },
              // Parameter kustom penangan aksi tombol tutup dari internal widget[cite: 5]
              onCustomClosePressed: () async {
                final stateObj = globalDialogKey.currentState;
                bool hasNoteChanges = false;
                if (stateObj != null) {
                  try {
                    hasNoteChanges =
                        (stateObj as dynamic).isNoteModifiedExternal ?? false;
                  } catch (_) {
                    try {
                      hasNoteChanges =
                          (stateObj as dynamic)._isNoteModified ?? false;
                    } catch (_) {}
                  }
                }

                if (subject.type == 'note' && hasNoteChanges) {
                  final shouldPop = await _showExitConfirmationDialog(
                    dialogContext,
                  );
                  if (shouldPop && dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                } else {
                  Navigator.pop(dialogContext);
                }
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingSubjects) {
      return Scaffold(
        appBar: AppBar(
          title: Text('${currentGroup.icon} ${currentGroup.groupName}'),
          backgroundColor: Colors.teal[700],
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final foldersHere = currentFolders;
    final itemsHere = currentItems
        .where((s) => _showHiddenItems || !s.isHidden)
        .toList();
    final breadcrumbs = getBreadcrumbs();

    return Scaffold(
      appBar: AppBar(
        title: Text('${currentGroup.icon} ${currentGroup.groupName}'),
        backgroundColor: Colors.teal[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(
              _showHiddenItems ? Icons.visibility : Icons.visibility_off,
              color: Colors.white,
            ),
            tooltip: _showHiddenItems
                ? 'Sembunyikan Item Tersembunyi'
                : 'Tampilkan Item Tersembunyi',
            onPressed: () {
              setState(() {
                _showHiddenItems = !_showHiddenItems;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'Buat Folder Baru',
            onPressed: _showCreateFolderDialog,
          ),
          IconButton(
            icon: const Icon(Icons.post_add_rounded),
            tooltip: 'Tambah Checklist Baru',
            onPressed: _showAddChecklistInCurrentFolder,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              onChanged: updateSearchQuery,
              decoration: InputDecoration(
                hintText: 'Cari checklist...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          // Breadcrumb bar
          if (breadcrumbs.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.teal.withValues(alpha: 0.06),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => openFolder(null),
                      child: Row(
                        children: [
                          Icon(Icons.home_rounded,
                              size: 16, color: Colors.teal[700]),
                          const SizedBox(width: 4),
                          Text(
                            'Root',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.teal[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final folder in breadcrumbs) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(Icons.chevron_right, size: 16),
                      ),
                      InkWell(
                        onTap: () => openFolder(folder.id),
                        child: Text(
                          '${folder.icon} ${folder.name}',
                          style: TextStyle(
                            fontWeight: folder.id == currentFolderId
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: folder.id == currentFolderId
                                ? Colors.teal[900]
                                : Colors.teal[700],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Expanded(
            child: (foldersHere.isEmpty && itemsHere.isEmpty)
                ? UniversalEmptyState(
                    icon: Icons.fact_check_rounded,
                    title: currentFolderId == null
                        ? 'Materi Checklist Masih Kosong'
                        : 'Folder Ini Masih Kosong',
                    description:
                        'Tambahkan folder atau card checklist baru di sini.',
                    buttonLabel: 'Tambah Checklist',
                    themeColor: Colors.teal[700]!,
                    onPressed: _showAddChecklistInCurrentFolder,
                  )
                : ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (foldersHere.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Folder (${foldersHere.length})',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                        ...foldersHere.map(_buildFolderTile),
                        const SizedBox(height: 12),
                      ],
                      if (itemsHere.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Checklist (${itemsHere.length})',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                        ...itemsHere.map(_buildSimpleSubjectTile),
                      ],
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddChecklistInCurrentFolder,
        backgroundColor: Colors.teal[700],
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
    );
  }

  Widget _buildFolderTile(ChecklistSubFolder folder) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Text(folder.icon, style: const TextStyle(fontSize: 22)),
        title: Text(
          folder.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        onTap: () => openFolder(folder.id),
        trailing: AppPopupMenuButton<String>(
          onSelected: (val) async {
            if (val == 'rename') {
              await _showRenameFolderDialog(folder);
            } else if (val == 'delete') {
              final ok = await ConfirmDialog.show(
                context: context,
                title: 'Hapus Folder',
                message:
                    'Folder "${folder.name}" beserta seluruh isinya akan dihapus.',
                confirmText: 'Hapus',
              );
              if (ok) {
                await deleteFolderAndContents(folder);
              }
            }
          },
          items: const [
            AppPopupMenuItemData<String>(
              value: 'rename',
              icon: Icons.edit_outlined,
              label: 'Ubah Nama',
            ),
            AppPopupMenuItemData<String>(
              value: 'delete',
              icon: Icons.delete_outline,
              label: 'Hapus Folder',
              isDestructive: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleSubjectTile(DailySubject subject) {
    final String? dateText =
        (subject.isDateActive && subject.date != null && subject.date!.isNotEmpty)
            ? (subject.dateType == 'range' &&
                    subject.endDate != null &&
                    subject.endDate!.isNotEmpty
                ? '${subject.date} - ${subject.endDate}'
                : subject.date)
            : null;
    final String firstItemText = subject.subMateri.isNotEmpty
        ? subject.subMateri.first.subjectName
        : 'Belum ada item';
    final int doneCount = subject.subMateri
        .where((item) => item.progress == 'selesai')
        .length;
    final String progressText = subject.subMateri.isNotEmpty
        ? '${subject.progress} ($doneCount/${subject.subMateri.length})'
        : subject.progress;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Color(subject.backgroundColor).withValues(alpha: 0.14),
      child: ListTile(
        leading: Text(subject.icon, style: const TextStyle(fontSize: 22)),
        title: Text(
          subject.subjectName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (dateText != null)
              Text(
                '📅 $dateText',
                style: TextStyle(fontSize: 12, color: Colors.teal[800]),
              ),
            Text(
              '• $firstItemText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
            Text(
              'Progress: $progressText',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        onTap: () {
          showDialog(
            context: context,
            builder: (_) => DailyChecklistDialog(
              subject: subject,
              allAvailableSubjects: groupSubjects,
              onDataChanged: () async {
                await saveSingleSubject(subject);
                if (mounted) setState(() {});
              },
            ),
          );
        },
        trailing: AppPopupMenuButton<String>(
          onSelected: (val) async {
            if (val == 'save_today') {
              final now = DateTime.now();
              final todayKey =
                  '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
              subject.dailyLogs[todayKey] = subject.subMateri
                  .map(
                    (e) => DailyLogEntry(
                      itemName: e.subjectName,
                      progress: e.progress,
                      itemType: e.itemType,
                      currentValue: e.currentValue,
                      targetValue: e.targetValue,
                    ),
                  )
                  .toList();
              await saveSingleSubject(subject);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Progress "${subject.subjectName}" hari ini ($todayKey) disimpan.',
                    ),
                  ),
                );
              }
            } else if (val == 'history') {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DailyTrackerHistoryScreen(
                    subject: subject,
                    onEditEntry: (dateKey, updated) async {
                      subject.dailyLogs[dateKey] = updated;
                      await saveSingleSubject(subject);
                    },
                    onDeleteEntry: (dateKey) async {
                      subject.dailyLogs.remove(dateKey);
                      await saveSingleSubject(subject);
                    },
                  ),
                ),
              );
              if (mounted) setState(() {});
            } else if (val == 'move') {
              await _showMoveSubjectDialog(subject);
            } else if (val == 'delete') {
              final ok = await ConfirmDialog.show(
                context: context,
                title: 'Hapus Checklist',
                message: 'Hapus "${subject.subjectName}"?',
                confirmText: 'Hapus',
              );
              if (ok) {
                await itemStorageService.deleteSubject(currentGroup, subject.id);
                setState(() {
                  groupSubjects.removeWhere((s) => s.id == subject.id);
                  currentGroup.itemIds.remove(subject.id);
                });
                await saveGroupData();
              }
            }
          },
          items: const [
            AppPopupMenuItemData<String>(
              value: 'save_today',
              icon: Icons.today_rounded,
              label: 'Simpan Hari Ini',
            ),
            AppPopupMenuItemData<String>(
              value: 'history',
              icon: Icons.history_rounded,
              label: 'Lihat History',
            ),
            AppPopupMenuItemData<String>(
              value: 'move',
              icon: Icons.drive_file_move_outline,
              label: 'Pindah ke Folder',
            ),
            AppPopupMenuItemData<String>(
              value: 'delete',
              icon: Icons.delete_outline,
              label: 'Hapus',
              isDestructive: true,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Folder Baru'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nama folder'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await createFolder(name);
    }
  }

  Future<void> _showRenameFolderDialog(ChecklistSubFolder folder) async {
    final controller = TextEditingController(text: folder.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Nama Folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nama folder'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await renameFolder(folder, name);
    }
  }

  Future<void> _showMoveSubjectDialog(DailySubject subject) async {
    bool isCrossGroupMode = false;
    bool isLoadingGroups = false;
    List<ChecklistGroup> allGroups = [];
    String? selectedSection;
    ChecklistGroup? selectedGroup = currentGroup;
    String? targetFolderId;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> loadOtherGroups() async {
            setDialogState(() {
              isCrossGroupMode = true;
              isLoadingGroups = true;
              selectedSection = null;
              selectedGroup = null;
              targetFolderId = null;
            });

            final files = await storageService.getAllChecklistGroups(
              await storageService.getBaseDirSetting(),
            );
            final List<ChecklistGroup> loaded = [];
            for (final file in files) {
              try {
                final raw = await storageService.loadOrInitializeJson(file);
                final decoded = jsonDecode(raw);
                if (decoded is Map<String, dynamic>) {
                  loaded.add(ChecklistGroup.fromJson(decoded));
                } else if (decoded is Map) {
                  loaded.add(
                    ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded)),
                  );
                }
              } catch (_) {}
            }
            if (ctx.mounted) {
              setDialogState(() {
                allGroups = loaded
                    .where((g) => g.id != currentGroup.id)
                    .toList();
                isLoadingGroups = false;
              });
            }
          }

          Widget buildContent() {
            if (isLoadingGroups) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            // Mode Group Lain: Pilih Section
            if (isCrossGroupMode &&
                selectedGroup == null &&
                selectedSection == null) {
              final sections = allGroups
                  .map(
                    (g) => g.sectionCategory.trim().isEmpty
                        ? 'Lainnya'
                        : g.sectionCategory.trim(),
                  )
                  .toSet()
                  .toList()
                ..sort();

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setDialogState(() {
                        isCrossGroupMode = false;
                        selectedGroup = currentGroup;
                        targetFolderId = null;
                      });
                    },
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                    label: const Text('Kembali ke Group Saat Ini'),
                  ),
                  const Text(
                    'Pilih Section:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  if (sections.isEmpty)
                    const Text(
                      'Tidak ada group checklist lain.',
                      style: TextStyle(color: Colors.grey),
                    )
                  else
                    for (final sec in sections)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.category_rounded,
                            color: Colors.teal),
                        title: Text(sec),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            setDialogState(() => selectedSection = sec),
                      ),
                ],
              );
            }

            // Mode Group Lain: Pilih Group dalam Section
            if (isCrossGroupMode && selectedGroup == null) {
              final groupsInSec = allGroups.where((g) {
                final cat = g.sectionCategory.trim().isEmpty
                    ? 'Lainnya'
                    : g.sectionCategory.trim();
                return cat == selectedSection;
              }).toList();

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        setDialogState(() => selectedSection = null),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                    label: Text('Section: $selectedSection'),
                  ),
                  const Text(
                    'Pilih Group Checklist:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  for (final grp in groupsInSec)
                    ListTile(
                      dense: true,
                      leading: Text(grp.icon,
                          style: const TextStyle(fontSize: 18)),
                      title: Text(grp.groupName),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await itemStorageService.migrateGroupIfNeeded(grp);
                        if (ctx.mounted) {
                          setDialogState(() {
                            selectedGroup = grp;
                            targetFolderId = null;
                          });
                        }
                      },
                    ),
                ],
              );
            }

            // Pemilihan Folder Bertahap (Group Saat Ini atau Group Lain)
            final grp = selectedGroup!;
            final foldersHere = grp.subFolders
                .where((f) => f.parentId == targetFolderId)
                .toList()
              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

            ChecklistSubFolder? currentFolderObj;
            if (targetFolderId != null) {
              final idx =
                  grp.subFolders.indexWhere((f) => f.id == targetFolderId);
              if (idx != -1) currentFolderObj = grp.subFolders[idx];
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isCrossGroupMode) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: loadOtherGroups,
                      icon: const Icon(Icons.drive_file_move_outlined, size: 18),
                      label: const Text('Pindah ke Group Checklist Lain'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.indigo,
                        side: const BorderSide(color: Colors.indigo),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ] else ...[
                  TextButton.icon(
                    onPressed: () {
                      if (targetFolderId != null) {
                        setDialogState(
                          () => targetFolderId = currentFolderObj?.parentId,
                        );
                      } else {
                        setDialogState(() => selectedGroup = null);
                      }
                    },
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                    label: Text(
                      targetFolderId != null
                          ? 'Kembali ke Folder Induk'
                          : 'Group: ${grp.groupName}',
                    ),
                  ),
                ],
                if (!isCrossGroupMode && targetFolderId != null)
                  TextButton.icon(
                    onPressed: () => setDialogState(
                      () => targetFolderId = currentFolderObj?.parentId,
                    ),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                    label: const Text('Kembali ke Folder Induk'),
                  ),
                const Text(
                  'Pilih Folder Tujuan:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                ListTile(
                  dense: true,
                  tileColor: Colors.teal.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  leading: Icon(
                    targetFolderId == null
                        ? Icons.home_rounded
                        : Icons.folder_open_rounded,
                    color: Colors.teal[700],
                  ),
                  title: Text(
                    targetFolderId == null
                        ? 'Pindahkan ke Root'
                        : 'Pindahkan ke "${currentFolderObj?.name ?? 'Folder Ini'}"',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.teal[800],
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (!isCrossGroupMode) {
                      await moveSubjectToFolder(subject, targetFolderId);
                    } else {
                      subject.folderId = targetFolderId;
                      currentGroup.itemIds.remove(subject.id);
                      if (!grp.itemIds.contains(subject.id)) {
                        grp.itemIds.add(subject.id);
                      }
                      await itemStorageService.saveSubject(grp, subject);
                      await saveGroupData();
                      // Simpan group tujuan
                      final targetFile =
                          await storageService.getSpecificGroupFile(
                        await storageService.getBaseDirSetting(),
                        grp.id,
                      );
                      await storageService.saveJsonData(
                        targetFile,
                        const JsonEncoder.withIndent('  ')
                            .convert(grp.toJson()),
                      );
                      if (mounted) {
                        setState(() {
                          groupSubjects.removeWhere((s) => s.id == subject.id);
                        });
                      }
                    }
                  },
                ),
                const SizedBox(height: 6),
                for (final folder in foldersHere)
                  ListTile(
                    dense: true,
                    leading: Text(folder.icon,
                        style: const TextStyle(fontSize: 18)),
                    title: Text(folder.name),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        setDialogState(() => targetFolderId = folder.id),
                  ),
              ],
            );
          }

          return AlertDialog(
            title: const Text('Pindah ke Folder'),
            content: SizedBox(
              width: 380,
              child: SingleChildScrollView(child: buildContent()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddChecklistInCurrentFolder() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Checklist Baru'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nama checklist'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      final newSubject = DailySubject(
        subjectName: name,
        progress: 'belum',
        subMateri: [],
        folderId: currentFolderId,
      );
      setState(() {
        groupSubjects.add(newSubject);
      });
      await saveSingleSubject(newSubject);
    }
  }
}

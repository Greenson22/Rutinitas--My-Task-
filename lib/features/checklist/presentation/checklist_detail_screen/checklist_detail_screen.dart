// lib/features/daily/presentation/screens/checklist_detail_screen.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_progress_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/features/checklist/data/services/checklist_history_storage_service.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/checklist_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/daily_tracker_history_screen/daily_tracker_history_screen.dart';
import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../core/services/assistive_ball_service.dart';
import '../../../../core/presentation/widgets/base_popup_dialog.dart';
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
import 'widgets/checklist_teams_dialog.dart';
import 'widgets/reminder_picker_dialog.dart';
import '../../../../core/services/notification_service.dart';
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
  bool _isSearchPanelExpanded = false;

  // === STATE MODE EDIT / PILIH MASAL CARD CHECKLIST ===
  bool _isSelectionMode = false;
  final Set<String> _selectedSubjectIds = {};

  void _enterSelectionMode(DailySubject subject) {
    setState(() {
      _isSelectionMode = true;
      _selectedSubjectIds.add(subject.id);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedSubjectIds.clear();
    });
  }

  void _toggleSubjectSelection(DailySubject subject) {
    setState(() {
      if (_selectedSubjectIds.contains(subject.id)) {
        _selectedSubjectIds.remove(subject.id);
        if (_selectedSubjectIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedSubjectIds.add(subject.id);
      }
    });
  }

  List<DailySubject> _getSelectedSubjects() {
    return groupSubjects
        .where((s) => _selectedSubjectIds.contains(s.id))
        .toList();
  }

  Future<void> _showCreateTeamDialog() async {
    final selected = _getSelectedSubjects();
    if (selected.isEmpty) return;

    final teamName = await ChecklistTeamsDialog.showNameInputDialog(
      context: context,
      title: 'Jadikan Team',
      icon: Icons.groups_rounded,
      confirmText: 'Buat Team',
      helperText:
          '${selected.length} checklist terpilih akan digabungkan ke dalam satu team.',
      hintText: 'Contoh: Team Harian Pagi',
    );

    if (teamName == null || teamName.isEmpty || !mounted) return;

    final newTeam = ChecklistTeam(
      id: 'team_${DateTime.now().microsecondsSinceEpoch}',
      name: teamName,
      subjectIds: selected.map((s) => s.id).toList(),
    );

    setState(() {
      currentGroup.teams.add(newTeam);
      _isSelectionMode = false;
      _selectedSubjectIds.clear();
    });
    await saveGroupData();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Team "$teamName" berhasil dibuat (${selected.length} checklist).',
        ),
        backgroundColor: Colors.teal[700],
      ),
    );
  }

  void _showTeamsDialog() {
    ChecklistTeamsDialog.show(
      context: context,
      teams: currentGroup.teams,
      subjects: groupSubjects,
      onOpenSubject: (subject) {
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
      onRenameTeam: (team, newName) async {
        setState(() {
          team.name = newName;
        });
        await saveGroupData();
      },
      onDeleteTeam: (team) async {
        setState(() {
          currentGroup.teams.removeWhere((t) => t.id == team.id);
        });
        await saveGroupData();
      },
      onRemoveMember: (team, subjectId) async {
        setState(() {
          team.subjectIds.remove(subjectId);
        });
        await saveGroupData();
      },
      onResetTeam: (team, members) async {
        final now = DateTime.now();
        int changedTypeCount = 0;

        void resetRecursive(List<SubSubjectItem> items) {
          for (var item in items) {
            if (item.applyResetSchedule(now)) {
              changedTypeCount++;
            }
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

        final resetNames = <String>[];
        setState(() {
          for (final subject in members) {
            resetRecursive(subject.subMateri);
            resetNames.add(subject.subjectName);
          }
        });
        for (final subject in members) {
          await saveSingleSubject(subject);
        }
        await saveGroupData();
        final typeNote = changedTypeCount > 0
            ? ' • $changedTypeCount item berubah tipe sesuai jadwal hari ini.'
            : '';
        return 'Team "${team.name}": ${resetNames.length} checklist berhasil direset (${resetNames.join(', ')})$typeNote';
      },
      onSaveTodayTeam: (team, members) async {
        final monitorMembers = members.where((s) => s.isMonitorMode).toList();
        if (monitorMembers.isEmpty) {
          return 'Team "${team.name}" tidak memiliki checklist tipe Monitor.';
        }
        final savedDetails = <String>[];
        for (final subject in monitorMembers) {
          final dateLabel = await saveTodayLog(subject);
          await saveSingleSubject(subject);
          savedDetails.add('${subject.subjectName} ($dateLabel)');
        }
        final skippedCount = members.length - monitorMembers.length;
        final skippedNote = skippedCount > 0
            ? ' • $skippedCount non-monitor dilewati.'
            : '';
        return 'Team "${team.name}": ${savedDetails.length} checklist Monitor disimpan hari ini (${savedDetails.join(', ')})$skippedNote';
      },
    );
  }

  // === PENGURUTAN UNIK PER FOLDER / GROUP ===
  String get _currentSortMode {
    if (currentFolderId == null) {
      return currentGroup.sortMode;
    }
    final idx = currentGroup.subFolders.indexWhere(
      (f) => f.id == currentFolderId,
    );
    if (idx != -1) {
      return currentGroup.subFolders[idx].sortMode;
    }
    return 'manual';
  }

  Future<void> _setCurrentSortMode(String mode) async {
    setState(() {
      if (currentFolderId == null) {
        currentGroup.sortMode = mode;
      } else {
        final idx = currentGroup.subFolders.indexWhere(
          (f) => f.id == currentFolderId,
        );
        if (idx != -1) {
          currentGroup.subFolders[idx].sortMode = mode;
        }
      }
    });
    await saveGroupData();
  }

  List<DailySubject> _sortSubjectsForCurrentLocation(
    List<DailySubject> items,
  ) {
    final sorted = List<DailySubject>.from(items);
    final mode = _currentSortMode;
    if (mode == 'az') {
      sorted.sort(
        (a, b) => a.subjectName.toLowerCase().compareTo(
          b.subjectName.toLowerCase(),
        ),
      );
    } else if (mode == 'za') {
      sorted.sort(
        (a, b) => b.subjectName.toLowerCase().compareTo(
          a.subjectName.toLowerCase(),
        ),
      );
    } else if (mode == 'time') {
      DateTime? parseCreatedAt(DailySubject s) {
        if (s.createdAt != null && s.createdAt!.trim().isNotEmpty) {
          final parsed = DateTime.tryParse(s.createdAt!.trim());
          if (parsed != null) return parsed;
        }
        final digits = RegExp(r'\d{13,16}').firstMatch(s.id)?.group(0);
        if (digits != null) {
          final numVal = int.tryParse(digits);
          if (numVal != null) {
            return digits.length >= 16
                ? DateTime.fromMicrosecondsSinceEpoch(numVal)
                : DateTime.fromMillisecondsSinceEpoch(numVal);
          }
        }
        return null;
      }

      sorted.sort((a, b) {
        final ta = parseCreatedAt(a);
        final tb = parseCreatedAt(b);
        if (ta != null && tb != null) {
          final cmp = tb.compareTo(ta);
          if (cmp != 0) return cmp;
        } else if (ta != null) {
          return -1;
        } else if (tb != null) {
          return 1;
        }
        return b.id.compareTo(a.id);
      });
    } else {
      // 'manual': ikuti urutan currentGroup.itemIds
      final orderMap = <String, int>{};
      for (int i = 0; i < currentGroup.itemIds.length; i++) {
        orderMap[currentGroup.itemIds[i]] = i;
      }
      sorted.sort((a, b) {
        final ia = orderMap[a.id] ?? 1 << 30;
        final ib = orderMap[b.id] ?? 1 << 30;
        return ia.compareTo(ib);
      });
    }
    return sorted;
  }

  Future<void> _onReorderManualSubjects(
    List<DailySubject> currentSortedItems,
    int oldIndex,
    int newIndex,
  ) async {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final reordered = List<DailySubject>.from(currentSortedItems);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    final Set<String> reorderedIds = reordered.map((e) => e.id).toSet();
    final List<String> updatedOrder = [];

    // Pastikan seluruh ID di groupSubjects masuk ke currentGroup.itemIds
    final allIdsInGroup = currentGroup.itemIds.toList();
    for (final s in groupSubjects) {
      if (!allIdsInGroup.contains(s.id)) {
        allIdsInGroup.add(s.id);
      }
    }

    int insertIdx = 0;
    bool inserted = false;
    for (final id in allIdsInGroup) {
      if (reorderedIds.contains(id)) {
        if (!inserted) {
          updatedOrder.addAll(reordered.map((e) => e.id));
          inserted = true;
        }
      } else {
        updatedOrder.add(id);
      }
      insertIdx++;
    }
    if (!inserted && insertIdx >= 0) {
      updatedOrder.addAll(reordered.map((e) => e.id));
    }

    setState(() {
      currentGroup.itemIds
        ..clear()
        ..addAll(updatedOrder);
    });
    await saveGroupData();
  }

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

    final foldersHere =
        currentFolders.where((f) => _showHiddenItems || !f.isHidden).toList();
    final itemsHere = _sortSubjectsForCurrentLocation(
      currentItems.where((s) => _showHiddenItems || !s.isHidden).toList(),
    );
    final breadcrumbs = getBreadcrumbs();

    void handleBack() {
      if (currentFolderId != null) {
        final idx = currentGroup.subFolders
            .indexWhere((f) => f.id == currentFolderId);
        final parentId = idx != -1 ? currentGroup.subFolders[idx].parentId : null;
        openFolder(parentId);
      } else {
        Navigator.pop(context);
      }
    }

    return PopScope(
      canPop: currentFolderId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentFolderId != null) {
          handleBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _isSelectionMode
              ? IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Keluar Mode Pilih',
                  onPressed: _exitSelectionMode,
                )
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: handleBack,
                ),
          title: _isSelectionMode
              ? Text('${_selectedSubjectIds.length} dipilih')
              : Text('${currentGroup.icon} ${currentGroup.groupName}'),
          backgroundColor: _isSelectionMode ? Colors.teal[900] : Colors.teal[700],
          foregroundColor: Colors.white,
          actions: _isSelectionMode
              ? [
                  AppPopupMenuButton<String>(
                    iconColor: Colors.white,
                    tooltip: 'Opsi Pilih Masal',
                    onSelected: (val) async {
                      if (val == 'create_team') {
                        await _showCreateTeamDialog();
                      } else if (val == 'bulk_toggle_hide') {
                        final selected = _getSelectedSubjects();
                        if (selected.isNotEmpty) {
                          final shouldShow = selected.every((s) => s.isHidden);
                          setState(() {
                            for (final s in selected) {
                              s.isHidden = !shouldShow;
                            }
                            _isSelectionMode = false;
                            _selectedSubjectIds.clear();
                          });
                          for (final s in selected) {
                            await saveSingleSubject(s);
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  shouldShow
                                      ? '${selected.length} checklist berhasil ditampilkan.'
                                      : '${selected.length} checklist berhasil disembunyikan.',
                                ),
                              ),
                            );
                          }
                        }
                      } else if (val == 'bulk_move') {
                        await _showBulkMoveOrCopyDialog(isCopy: false);
                      } else if (val == 'bulk_copy') {
                        await _showBulkMoveOrCopyDialog(isCopy: true);
                      } else if (val == 'bulk_delete') {
                        await _confirmBulkDelete();
                      }
                    },
                    items: const [
                      AppPopupMenuItemData<String>(
                        value: 'create_team',
                        icon: Icons.groups_rounded,
                        label: 'Jadikan Team',
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'bulk_toggle_hide',
                        icon: Icons.visibility_off_outlined,
                        label: 'Sembunyikan Masal',
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'bulk_move',
                        icon: Icons.drive_file_move_outline,
                        label: 'Pindah Masal',
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'bulk_copy',
                        icon: Icons.copy_all_rounded,
                        label: 'Salin Masal',
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'bulk_delete',
                        icon: Icons.delete_outline,
                        label: 'Hapus Masal',
                        isDestructive: true,
                        showDividerBefore: true,
                      ),
                    ],
                  ),
                ]
              : [
          AppPopupMenuButton<String>(
            icon: Icons.more_vert_rounded,
            iconColor: Colors.white,
            tooltip: 'Opsi',
            onSelected: (val) {
              if (val == 'teams') {
                _showTeamsDialog();
              } else if (val == 'toggle_hidden') {
                setState(() {
                  _showHiddenItems = !_showHiddenItems;
                });
              } else if (val.startsWith('sort_')) {
                _setCurrentSortMode(val.replaceFirst('sort_', ''));
              }
            },
            items: [
              const AppPopupMenuItemData<String>(
                value: 'teams',
                icon: Icons.groups_rounded,
                label: 'Daftar Team',
              ),
              AppPopupMenuItemData<String>(
                value: 'toggle_hidden',
                icon: _showHiddenItems
                    ? Icons.visibility
                    : Icons.visibility_off,
                label: _showHiddenItems
                    ? 'Sembunyikan Tersembunyi'
                    : 'Tampilkan Tersembunyi',
              ),
              AppPopupMenuItemData<String>(
                value: 'sort_manual',
                icon: _currentSortMode == 'manual'
                    ? Icons.check_rounded
                    : Icons.drag_indicator_rounded,
                label: 'Urutkan: Manual',
                color: _currentSortMode == 'manual' ? Colors.teal[700] : null,
                showDividerBefore: true,
              ),
              AppPopupMenuItemData<String>(
                value: 'sort_az',
                icon: _currentSortMode == 'az'
                    ? Icons.check_rounded
                    : Icons.sort_by_alpha_rounded,
                label: 'Urutkan: A-Z',
                color: _currentSortMode == 'az' ? Colors.teal[700] : null,
              ),
              AppPopupMenuItemData<String>(
                value: 'sort_za',
                icon: _currentSortMode == 'za'
                    ? Icons.check_rounded
                    : Icons.sort_by_alpha_rounded,
                label: 'Urutkan: Z-A',
                color: _currentSortMode == 'za' ? Colors.teal[700] : null,
              ),
              AppPopupMenuItemData<String>(
                value: 'sort_time',
                icon: _currentSortMode == 'time'
                    ? Icons.check_rounded
                    : Icons.access_time_rounded,
                label: 'Urutkan: Time',
                color: _currentSortMode == 'time' ? Colors.teal[700] : null,
              ),
            ],
          ),
          IconButton(
            icon: Icon(
              _isSearchPanelExpanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: Colors.white,
            ),
            tooltip: _isSearchPanelExpanded
                ? 'Sembunyikan Pencarian & Tambah'
                : 'Tampilkan Pencarian & Tambah',
            onPressed: () {
              setState(() {
                _isSearchPanelExpanded = !_isSearchPanelExpanded;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar + Tombol Tambah (toggle dari panah AppBar, mirip MyQuiz)
          if (_isSearchPanelExpanded)
            Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: updateSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Cari folder atau checklist...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.teal[700],
                  borderRadius: BorderRadius.circular(10),
                  child: PopupMenuButton<String>(
                    tooltip: 'Tambah Folder atau Checklist',
                    icon: const Icon(
                      Icons.add_box_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                    onSelected: (val) {
                      if (val == 'folder') {
                        _showCreateFolderDialog();
                      } else if (val == 'checklist') {
                        _showAddChecklistInCurrentFolder();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem<String>(
                        value: 'folder',
                        child: Row(
                          children: [
                            Icon(Icons.create_new_folder_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Buat Folder Baru'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'checklist',
                        child: Row(
                          children: [
                            Icon(Icons.post_add_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Tambah Checklist Baru'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Breadcrumb bar (selalu tampil seperti MyQuiz)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Colors.teal.withValues(alpha: 0.06),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  InkWell(
                    onTap: currentFolderId == null ? null : () => openFolder(null),
                    child: Text(
                      '${currentGroup.icon} ${currentGroup.groupName}',
                      style: TextStyle(
                        fontWeight: currentFolderId == null
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: currentFolderId == null
                            ? Colors.teal[900]
                            : Colors.teal[700],
                      ),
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
                : (_isSelectionMode && _currentSortMode == 'manual')
                    ? ReorderableListView.builder(
                        padding: const EdgeInsets.all(12),
                        buildDefaultDragHandles: false,
                        header: foldersHere.isEmpty
                            ? null
                            : Column(
                                children: foldersHere
                                    .map(_buildFolderTile)
                                    .toList(),
                              ),
                        itemCount: itemsHere.length,
                        onReorder: (oldIndex, newIndex) =>
                            _onReorderManualSubjects(
                              itemsHere,
                              oldIndex,
                              newIndex,
                            ),
                        itemBuilder: (context, index) {
                          final subject = itemsHere[index];
                          return KeyedSubtree(
                            key: ValueKey('reorder_${subject.id}'),
                            child: _buildSimpleSubjectTile(
                              subject,
                              reorderIndex: index,
                            ),
                          );
                        },
                      )
                    : ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          ...foldersHere.map(_buildFolderTile),
                          ...itemsHere.map(_buildSimpleSubjectTile),
                        ],
                      ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildFolderTile(ChecklistSubFolder folder) {
    final int subFolderCount =
        currentGroup.subFolders.where((f) => f.parentId == folder.id).length;
    final int fileCount =
        groupSubjects.where((s) => s.folderId == folder.id).length;
    final List<String> countParts = [
      if (subFolderCount > 0) '$subFolderCount folder',
      if (fileCount > 0) '$fileCount file',
    ];

    return Opacity(
      opacity: folder.isHidden ? 0.55 : 1.0,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        color: folder.isHidden ? Colors.grey.withValues(alpha: 0.25) : null,
        child: ListTile(
          leading: Text(folder.icon, style: const TextStyle(fontSize: 22)),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  folder.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (folder.isHidden)
                Icon(
                  Icons.visibility_off,
                  size: 16,
                  color: Colors.grey[600],
                ),
            ],
          ),
          subtitle: countParts.isNotEmpty
              ? Text(
                  countParts.join(' • '),
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                )
              : null,
          onTap: () => openFolder(folder.id),
          trailing: AppPopupMenuButton<String>(
            onSelected: (val) async {
              if (val == 'rename') {
                await _showRenameFolderDialog(folder);
              } else if (val == 'move') {
                await _showMoveFolderDialog(folder);
              } else if (val == 'toggle_hide') {
                setState(() {
                  folder.isHidden = !folder.isHidden;
                });
                await saveGroupData();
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
            items: [
              const AppPopupMenuItemData<String>(
                value: 'rename',
                icon: Icons.edit_outlined,
                label: 'Ubah Nama',
              ),
              const AppPopupMenuItemData<String>(
                value: 'move',
                icon: Icons.drive_file_move_outline,
                label: 'Pindah ke Folder',
              ),
              AppPopupMenuItemData<String>(
                value: 'toggle_hide',
                icon: folder.isHidden
                    ? Icons.visibility
                    : Icons.visibility_off,
                label: folder.isHidden ? 'Tampilkan' : 'Sembunyikan',
              ),
              const AppPopupMenuItemData<String>(
                value: 'delete',
                icon: Icons.delete_outline,
                label: 'Hapus Folder',
                isDestructive: true,
                showDividerBefore: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  SubSubjectItem? _findSubItemById(List<SubSubjectItem> items, String id) {
    for (final item in items) {
      if (item.id == id) return item;
      if (item.subMateri.isNotEmpty) {
        final found = _findSubItemById(item.subMateri, id);
        if (found != null) return found;
      }
    }
    return null;
  }

  String? _findFirstMonitorItemName(List<MonitorItemRef> refs) {
    for (final ref in refs) {
      if (ref.isGroupParent || ref.children.isNotEmpty) {
        final childName = _findFirstMonitorItemName(ref.children);
        if (childName != null && childName.isNotEmpty) return childName;
        if (ref.parentTitle != null && ref.parentTitle!.trim().isNotEmpty) {
          return ref.parentTitle!.trim();
        }
      } else if (ref.sourceItemId.isNotEmpty) {
        for (final s in groupSubjects) {
          if (ref.sourceSubjectName.isNotEmpty &&
              s.subjectName != ref.sourceSubjectName) {
            continue;
          }
          final item = _findSubItemById(s.subMateri, ref.sourceItemId);
          if (item != null && item.subjectName.trim().isNotEmpty) {
            return item.subjectName.trim();
          }
        }
        if (ref.sourceSubjectName.trim().isNotEmpty) {
          return ref.sourceSubjectName.trim();
        }
      }
    }
    return null;
  }

  Widget _buildModeBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleSubjectTile(DailySubject subject, {int? reorderIndex}) {
    final String? dateText =
        (subject.isDateActive && subject.date != null && subject.date!.isNotEmpty)
            ? (subject.dateType == 'range' &&
                    subject.endDate != null &&
                    subject.endDate!.isNotEmpty
                ? '${subject.date} - ${subject.endDate}'
                : subject.date)
            : null;
    final String? firstItemText = subject.isMonitorMode
        ? _findFirstMonitorItemName(subject.monitorItems)
        : (subject.subMateri.isNotEmpty
            ? subject.subMateri.first.subjectName
            : null);
    final int totalCount = subject.subMateri.length;
    final int doneCount = subject.subMateri
        .where((item) => item.progress == 'selesai')
        .length;
    final double calcTotal =
        ChecklistCalculationHelper.countTotalItems(subject.subMateri);
    final double calcFinished =
        ChecklistCalculationHelper.countFinishedItems(subject.subMateri);
    final double progressRatio = calcTotal > 0
        ? (calcFinished / calcTotal).clamp(0.0, 1.0)
        : (subject.progress == 'selesai' ? 1.0 : 0.0);
    final int progressPercent = (progressRatio * 100).round();
    final String progressText = totalCount > 0
        ? '${subject.progress} ($doneCount/$totalCount) • $progressPercent%'
        : '${subject.progress} • $progressPercent%';
    final Color subjectColor = Color(subject.backgroundColor);
    final Color progressBarColor = progressRatio < 0.5
        ? Color.lerp(
            Colors.red.shade500,
            Colors.amber.shade600,
            progressRatio * 2,
          )!
        : Color.lerp(
            Colors.amber.shade600,
            Colors.green.shade600,
            (progressRatio - 0.5) * 2,
          )!;

    final bool isSelected = _selectedSubjectIds.contains(subject.id);

    return Opacity(
      opacity: subject.isHidden ? 0.55 : 1.0,
      child: Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: isSelected
          ? Colors.teal.withValues(alpha: 0.12)
          : subject.isHidden
              ? Colors.grey.withValues(alpha: 0.25)
              : Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? Colors.teal.shade700
              : subject.isHidden
                  ? Colors.grey.shade500
                  : subjectColor,
          width: isSelected ? 2.2 : 1.5,
        ),
      ),
      child: ListTile(
        leading: (_isSelectionMode &&
                _currentSortMode == 'manual' &&
                reorderIndex != null)
            ? ReorderableDragStartListener(
                index: reorderIndex,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    color: Colors.grey[600],
                    size: 24,
                  ),
                ),
              )
            : _isSelectionMode
                ? Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? Colors.teal[700] : Colors.grey[500],
                    size: 26,
                  )
                : Text(subject.icon, style: const TextStyle(fontSize: 22)),
        title: Text(
          subject.subjectName,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: subjectColor,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (subject.isMonitorMode ||
                subject.isDailyTrackerEnabled ||
                (subject.reminderDateTime != null &&
                    subject.reminderDateTime!.isNotEmpty)) ...[
              const SizedBox(height: 3),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (subject.isMonitorMode)
                    _buildModeBadge(
                      icon: Icons.monitor_outlined,
                      label: 'monitor',
                      color: Colors.indigo.shade600,
                    ),
                  if (subject.isDailyTrackerEnabled)
                    _buildModeBadge(
                      icon: Icons.repeat,
                      label: 'daily',
                      color: Colors.teal.shade700,
                    ),
                  if (subject.reminderDateTime != null &&
                      subject.reminderDateTime!.isNotEmpty)
                    _buildModeBadge(
                      icon: Icons.notifications_active_rounded,
                      label: 'pengingat',
                      color: Colors.deepOrange.shade600,
                    ),
                ],
              ),
              const SizedBox(height: 3),
            ],
            if (dateText != null)
              Text(
                '📅 $dateText',
                style: TextStyle(fontSize: 12, color: Colors.teal[800]),
              ),
            if (firstItemText != null)
              Text(
                '• $firstItemText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 6,
                width: double.infinity,
                child: Stack(
                  children: [
                    Container(color: Colors.grey.shade200),
                    if (progressRatio > 0)
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progressRatio,
                        child: Container(color: progressBarColor),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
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
        onLongPress: () {
          if (!_isSelectionMode) {
            _enterSelectionMode(subject);
          } else {
            _toggleSubjectSelection(subject);
          }
        },
        onTap: () {
          if (_isSelectionMode) {
            _toggleSubjectSelection(subject);
            return;
          }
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
        trailing: _isSelectionMode
            ? (_currentSortMode == 'manual' && reorderIndex != null
                ? Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? Colors.teal[700] : Colors.grey[500],
                    size: 26,
                  )
                : null)
            : AppPopupMenuButton<String>(
          onSelected: (val) async {
            if (val == 'save_today') {
              final history = await _ensureAndLoadHistory(subject);
              if (history == null) return;
              final now = DateTime.now();
              final todayKey =
                  '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
              history.logs[todayKey] = subject.subMateri
                  .map(DailyLogEntry.fromSubSubjectItem)
                  .toList();
              await ChecklistHistoryStorageService().saveHistory(history);
              await saveSingleSubject(subject);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Progress "${subject.subjectName}" hari ini ($todayKey) disimpan ke ${history.name}.',
                    ),
                  ),
                );
              }
            } else if (val == 'history') {
              final history = await _ensureAndLoadHistory(subject);
              if (history == null || !mounted) return;
              // Sinkronkan sementara ke subject.dailyLogs untuk tampilan DailyTrackerHistoryScreen
              subject.dailyLogs
                ..clear()
                ..addAll(history.logs);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DailyTrackerHistoryScreen(
                    subject: subject,
                    onEditEntry: (dateKey, updated) async {
                      history.logs[dateKey] = updated;
                      subject.dailyLogs[dateKey] = updated;
                      await ChecklistHistoryStorageService().saveHistory(history);
                    },
                    onDeleteEntry: (dateKey) async {
                      history.logs.remove(dateKey);
                      subject.dailyLogs.remove(dateKey);
                      await ChecklistHistoryStorageService().saveHistory(history);
                    },
                    onRenameHistory: (newName) async {
                      history.name = newName;
                      subject.linkedHistoryName = newName;
                      await ChecklistHistoryStorageService().saveHistory(history);
                      await saveSingleSubject(subject);
                    },
                  ),
                ),
              );
              subject.dailyLogs.clear();
              if (mounted) setState(() {});
            } else if (val == 'move') {
              await _showMoveSubjectDialog(subject);
            } else if (val == 'set_reminder') {
              final result = await ReminderPickerDialog.show(
                context: context,
                title: subject.subjectName,
                initialReminderIso: subject.reminderDateTime,
              );
              if (result == null) return;
              if (result.removed) {
                setState(() {
                  subject.reminderDateTime = null;
                });
                await NotificationService.instance
                    .cancelReminder('subject_${subject.id}');
                await saveSingleSubject(subject);
              } else if (result.dateTime != null) {
                setState(() {
                  subject.reminderDateTime =
                      result.dateTime!.toIso8601String();
                });
                await NotificationService.instance.scheduleReminder(
                  key: 'subject_${subject.id}',
                  title: 'Pengingat Checklist',
                  body: '${subject.icon} ${subject.subjectName}',
                  scheduledDateTime: result.dateTime!,
                );
                await saveSingleSubject(subject);
              }
            } else if (val == 'toggle_hide') {
              setState(() {
                subject.isHidden = !subject.isHidden;
              });
              await saveSingleSubject(subject);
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
          items: [
            const AppPopupMenuItemData<String>(
              value: 'save_today',
              icon: Icons.today_rounded,
              label: 'Simpan Hari Ini',
            ),
            const AppPopupMenuItemData<String>(
              value: 'history',
              icon: Icons.history_rounded,
              label: 'Lihat History',
            ),
            const AppPopupMenuItemData<String>(
              value: 'move',
              icon: Icons.drive_file_move_outline,
              label: 'Pindah ke Folder',
            ),
            AppPopupMenuItemData<String>(
              value: 'toggle_hide',
              icon: subject.isHidden
                  ? Icons.visibility
                  : Icons.visibility_off,
              label: subject.isHidden ? 'Tampilkan' : 'Sembunyikan',
            ),
            AppPopupMenuItemData<String>(
              value: 'set_reminder',
              icon: subject.reminderDateTime != null
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              label: subject.reminderDateTime != null
                  ? 'Ubah Pengingat'
                  : 'Atur Pengingat',
              color: Colors.indigo,
            ),
            const AppPopupMenuItemData<String>(
              value: 'delete',
              icon: Icons.delete_outline,
              label: 'Hapus',
              isDestructive: true,
              showDividerBefore: true,
            ),
          ],
        ),
      ),
    ),
    );
  }

  Future<ChecklistHistoryFile?> _ensureAndLoadHistory(
    DailySubject subject,
  ) async {
    final historyService = ChecklistHistoryStorageService();

    // Migrasi otomatis jika masih ada dailyLogs lama di card checklist
    if (subject.linkedHistoryId == null && subject.dailyLogs.isNotEmpty) {
      String statusMessage = 'Mempersiapkan migrasi history...';
      bool isDone = false;
      ChecklistHistoryFile? migratedFile;
      StateSetter? dialogSetState;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            dialogSetState = setDialogState;
            final themeColor =
                isDone ? Colors.green.shade700 : Colors.teal.shade700;
            return BasePopupDialog(
              themeColor: themeColor,
              titleColor: Colors.white,
              title: Row(
                children: [
                  Icon(
                    isDone ? Icons.check_circle_rounded : Icons.sync_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isDone ? 'Migrasi History Selesai' : 'Migrasi History',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isDone) ...[
                      LinearProgressIndicator(color: themeColor),
                      const SizedBox(height: 12),
                      Text(
                        statusMessage,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ] else if (migratedFile != null) ...[
                      const Text(
                        'History lama berhasil dimigrasikan:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '• Nama History: ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: migratedFile!.name,
                              style: TextStyle(
                                color: Colors.teal.shade800,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '• File JSON: ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: '${migratedFile!.id}.json',
                              style: TextStyle(
                                color: Colors.indigo.shade700,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '• Jumlah hari log: ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: '${migratedFile!.logs.length}',
                              style: TextStyle(
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              footer: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (isDone)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: themeColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('OK'),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );

      migratedFile = await historyService.migrateLegacyLogsIfNeeded(
        subject,
        onProgress: (msg) {
          statusMessage = msg;
          dialogSetState?.call(() {});
        },
      );
      await saveSingleSubject(subject);
      isDone = true;
      dialogSetState?.call(() {});
      return migratedFile;
    }

    if (subject.linkedHistoryId != null) {
      final existing =
          await historyService.loadHistory(subject.linkedHistoryId!);
      if (existing != null) return existing;
    }

    // Buat file history baru jika belum ada
    final newHistory = ChecklistHistoryFile(
      id: 'hist_${DateTime.now().microsecondsSinceEpoch}',
      name: 'History ${subject.subjectName}',
    );
    await historyService.saveHistory(newHistory);
    subject.linkedHistoryId = newHistory.id;
    subject.linkedHistoryName = newHistory.name;
    await saveSingleSubject(subject);
    return newHistory;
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
    final nameController = TextEditingController(text: folder.name);
    final iconController = TextEditingController(text: folder.icon);
    final themeColor = Colors.teal.shade700;

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: themeColor,
        titleColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.edit, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text(
              'Ubah Nama Folder',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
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
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nama Folder',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: iconController,
                decoration: const InputDecoration(
                  labelText: 'Ikon / Emoji',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Batal', style: TextStyle(color: themeColor)),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, {
                  'name': nameController.text.trim(),
                  'icon': iconController.text.trim(),
                }),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null) {
      final newName = result['name'] ?? '';
      final newIcon = result['icon'] ?? '';
      if (newName.isNotEmpty) {
        await renameFolder(
          folder,
          newName,
          newIcon: newIcon.isNotEmpty ? newIcon : folder.icon,
        );
      }
    }
  }

  Future<void> _showMoveSubjectDialog(DailySubject subject) async {
    await _pickFolderStepByStep(
      subject: subject,
      targetGroup: currentGroup,
      isCrossGroup: false,
      currentFolderIdCursor: null,
    );
  }

  Future<void> _pickFolderStepByStep({
    required DailySubject subject,
    required ChecklistGroup targetGroup,
    required bool isCrossGroup,
    required String? currentFolderIdCursor,
  }) async {
    ChecklistSubFolder? currentFolderObj;
    if (currentFolderIdCursor != null) {
      final idx = targetGroup.subFolders
          .indexWhere((f) => f.id == currentFolderIdCursor);
      if (idx != -1) currentFolderObj = targetGroup.subFolders[idx];
    }

    final foldersHere = targetGroup.subFolders
        .where((f) => f.parentId == currentFolderIdCursor)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    // Sentinel item values:
    // '__cross_group__' -> Pindah ke Group Checklist Lain
    // '__back__' -> Kembali ke Folder Induk
    // '__here__' -> Pindahkan ke Root / Folder Ini
    // ChecklistSubFolder -> Masuk ke folder tersebut
    final List<Object> options = [
      if (!isCrossGroup && currentFolderIdCursor == null) '__cross_group__',
      if (currentFolderIdCursor != null) '__back__',
      '__here__',
      ...foldersHere,
    ];

    await MoveTargetPickerDialog.showSingleLevel<Object>(
      context: context,
      title: isCrossGroup
          ? 'Pindah ke ${targetGroup.groupName}'
          : 'Pindah ke Folder',
      subtitleLabel: currentFolderObj == null
          ? 'Pilih Folder Tujuan (Root):'
          : 'Folder: ${currentFolderObj.name}',
      themeColor: Colors.teal[700]!,
      items: options,
      itemTitle: (opt) {
        if (opt == '__cross_group__') return 'Pindah ke Group Checklist Lain';
        if (opt == '__back__') return 'Kembali ke Folder Induk';
        if (opt == '__here__') {
          return currentFolderObj == null
              ? 'Pindahkan ke Root'
              : 'Pindahkan ke "${currentFolderObj.name}"';
        }
        return (opt as ChecklistSubFolder).name;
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
            color: Colors.teal[700],
            size: 20,
          );
        }
        final folder = opt as ChecklistSubFolder;
        return Text(folder.icon, style: const TextStyle(fontSize: 20));
      },
      onSelect: (opt) async {
        if (opt == '__cross_group__') {
          await _pickCrossGroupForSubject(subject);
        } else if (opt == '__back__') {
          await _pickFolderStepByStep(
            subject: subject,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: currentFolderObj?.parentId,
          );
        } else if (opt == '__here__') {
          if (!isCrossGroup) {
            await moveSubjectToFolder(subject, currentFolderIdCursor);
          } else {
            subject.folderId = currentFolderIdCursor;
            currentGroup.itemIds.remove(subject.id);
            if (!targetGroup.itemIds.contains(subject.id)) {
              targetGroup.itemIds.add(subject.id);
            }
            await itemStorageService.saveSubject(targetGroup, subject);
            await saveGroupData();
            final targetFile = await storageService.getSpecificGroupFile(
              await storageService.getBaseDirSetting(),
              targetGroup.id,
            );
            await storageService.saveJsonData(
              targetFile,
              const JsonEncoder.withIndent('  ').convert(targetGroup.toJson()),
            );
            if (mounted) {
              setState(() {
                groupSubjects.removeWhere((s) => s.id == subject.id);
              });
            }
          }
        } else if (opt is ChecklistSubFolder) {
          await _pickFolderStepByStep(
            subject: subject,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: opt.id,
          );
        }
      },
    );
  }

  Future<void> _pickCrossGroupForSubject(DailySubject subject) async {
    final files = await storageService.getAllChecklistGroups(
      await storageService.getBaseDirSetting(),
    );
    final List<ChecklistGroup> otherGroups = [];
    for (final file in files) {
      try {
        final raw = await storageService.loadOrInitializeJson(file);
        final decoded = jsonDecode(raw);
        final grp = decoded is Map<String, dynamic>
            ? ChecklistGroup.fromJson(decoded)
            : ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded as Map));
        if (grp.id != currentGroup.id) {
          otherGroups.add(grp);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (otherGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada group checklist lain.')),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<ChecklistGroup>(
      context: context,
      title: 'Pilih Group Checklist',
      themeColor: Colors.teal[700]!,
      items: otherGroups,
      sectionOf: (g) => g.sectionCategory.trim().isEmpty
          ? 'Lainnya'
          : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemSubtitle: (g) => '${g.itemIds.length} checklist',
      onSelect: (selectedGroup) async {
        await itemStorageService.migrateGroupIfNeeded(selectedGroup);
        if (!mounted) return;
        await _pickFolderStepByStep(
          subject: subject,
          targetGroup: selectedGroup,
          isCrossGroup: true,
          currentFolderIdCursor: null,
        );
      },
    );
  }

  Set<String> _collectDescendantFolderIds(
    ChecklistGroup group,
    String rootFolderId,
  ) {
    final Set<String> ids = {rootFolderId};
    bool added = true;
    while (added) {
      added = false;
      for (final f in group.subFolders) {
        if (f.parentId != null &&
            ids.contains(f.parentId) &&
            !ids.contains(f.id)) {
          ids.add(f.id);
          added = true;
        }
      }
    }
    return ids;
  }

  Future<void> _showMoveFolderDialog(ChecklistSubFolder folder) async {
    final excludedIds = _collectDescendantFolderIds(currentGroup, folder.id);
    await _pickFolderStepByStepForFolder(
      movingFolder: folder,
      excludedFolderIds: excludedIds,
      targetGroup: currentGroup,
      isCrossGroup: false,
      currentFolderIdCursor: null,
    );
  }

  Future<void> _pickFolderStepByStepForFolder({
    required ChecklistSubFolder movingFolder,
    required Set<String> excludedFolderIds,
    required ChecklistGroup targetGroup,
    required bool isCrossGroup,
    required String? currentFolderIdCursor,
  }) async {
    ChecklistSubFolder? currentFolderObj;
    if (currentFolderIdCursor != null) {
      final idx = targetGroup.subFolders
          .indexWhere((f) => f.id == currentFolderIdCursor);
      if (idx != -1) currentFolderObj = targetGroup.subFolders[idx];
    }

    final foldersHere = targetGroup.subFolders
        .where(
          (f) =>
              f.parentId == currentFolderIdCursor &&
              (!isCrossGroup ? !excludedFolderIds.contains(f.id) : true),
        )
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final List<Object> options = [
      if (!isCrossGroup && currentFolderIdCursor == null) '__cross_group__',
      if (currentFolderIdCursor != null) '__back__',
      '__here__',
      ...foldersHere,
    ];

    await MoveTargetPickerDialog.showSingleLevel<Object>(
      context: context,
      title: isCrossGroup
          ? 'Pindah Folder ke ${targetGroup.groupName}'
          : 'Pindah Folder "${movingFolder.name}"',
      subtitleLabel: currentFolderObj == null
          ? 'Pilih Folder Tujuan (Root):'
          : 'Folder: ${currentFolderObj.name}',
      themeColor: Colors.teal[700]!,
      items: options,
      itemTitle: (opt) {
        if (opt == '__cross_group__') return 'Pindah ke Group Checklist Lain';
        if (opt == '__back__') return 'Kembali ke Folder Induk';
        if (opt == '__here__') {
          return currentFolderObj == null
              ? 'Pindahkan ke Root'
              : 'Pindahkan ke "${currentFolderObj.name}"';
        }
        return (opt as ChecklistSubFolder).name;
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
            color: Colors.teal[700],
            size: 20,
          );
        }
        final folder = opt as ChecklistSubFolder;
        return Text(folder.icon, style: const TextStyle(fontSize: 20));
      },
      onSelect: (opt) async {
        if (opt == '__cross_group__') {
          await _pickCrossGroupForFolder(movingFolder, excludedFolderIds);
        } else if (opt == '__back__') {
          await _pickFolderStepByStepForFolder(
            movingFolder: movingFolder,
            excludedFolderIds: excludedFolderIds,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: currentFolderObj?.parentId,
          );
        } else if (opt == '__here__') {
          if (!isCrossGroup) {
            setState(() {
              movingFolder.parentId = currentFolderIdCursor;
            });
            await saveGroupData();
          } else {
            final foldersToMove = currentGroup.subFolders
                .where((f) => excludedFolderIds.contains(f.id))
                .toList();
            movingFolder.parentId = currentFolderIdCursor;

            final itemsToMove = groupSubjects
                .where(
                  (s) =>
                      s.folderId != null &&
                      excludedFolderIds.contains(s.folderId),
                )
                .toList();

            currentGroup.subFolders
                .removeWhere((f) => excludedFolderIds.contains(f.id));
            targetGroup.subFolders.addAll(foldersToMove);

            for (final item in itemsToMove) {
              currentGroup.itemIds.remove(item.id);
              if (!targetGroup.itemIds.contains(item.id)) {
                targetGroup.itemIds.add(item.id);
              }
            }

            await saveGroupData();
            final targetFile = await storageService.getSpecificGroupFile(
              await storageService.getBaseDirSetting(),
              targetGroup.id,
            );
            await storageService.saveJsonData(
              targetFile,
              const JsonEncoder.withIndent('  ').convert(targetGroup.toJson()),
            );

            if (mounted) {
              setState(() {
                groupSubjects.removeWhere(
                  (s) =>
                      s.folderId != null &&
                      excludedFolderIds.contains(s.folderId),
                );
                if (currentFolderId != null &&
                    excludedFolderIds.contains(currentFolderId)) {
                  currentFolderId = null;
                }
              });
            }
          }
        } else if (opt is ChecklistSubFolder) {
          await _pickFolderStepByStepForFolder(
            movingFolder: movingFolder,
            excludedFolderIds: excludedFolderIds,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            currentFolderIdCursor: opt.id,
          );
        }
      },
    );
  }

  Future<void> _pickCrossGroupForFolder(
    ChecklistSubFolder movingFolder,
    Set<String> excludedFolderIds,
  ) async {
    final files = await storageService.getAllChecklistGroups(
      await storageService.getBaseDirSetting(),
    );
    final List<ChecklistGroup> otherGroups = [];
    for (final file in files) {
      try {
        final raw = await storageService.loadOrInitializeJson(file);
        final decoded = jsonDecode(raw);
        final grp = decoded is Map<String, dynamic>
            ? ChecklistGroup.fromJson(decoded)
            : ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded as Map));
        if (grp.id != currentGroup.id) {
          otherGroups.add(grp);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (otherGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada group checklist lain.')),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<ChecklistGroup>(
      context: context,
      title: 'Pilih Group Checklist',
      themeColor: Colors.teal[700]!,
      items: otherGroups,
      sectionOf: (g) => g.sectionCategory.trim().isEmpty
          ? 'Lainnya'
          : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemSubtitle: (g) => '${g.itemIds.length} checklist',
      onSelect: (selectedGroup) async {
        await itemStorageService.migrateGroupIfNeeded(selectedGroup);
        if (!mounted) return;
        await _pickFolderStepByStepForFolder(
          movingFolder: movingFolder,
          excludedFolderIds: excludedFolderIds,
          targetGroup: selectedGroup,
          isCrossGroup: true,
          currentFolderIdCursor: null,
        );
      },
    );
  }

  Future<void> _showAddChecklistInCurrentFolder() async {
    final controller = TextEditingController();
    final themeColor = Colors.teal.shade700;
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: themeColor,
        titleColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.add_task, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text(
              'Checklist Baru',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama checklist',
              hintText: 'Masukkan nama checklist',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Batal', style: TextStyle(color: themeColor)),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                child: const Text('Buat'),
              ),
            ],
          ),
        ),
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

  // === AKSI MASAL: PINDAH / SALIN / HAPUS ===
  Future<void> _showBulkMoveOrCopyDialog({required bool isCopy}) async {
    final selected = _getSelectedSubjects();
    if (selected.isEmpty) return;

    await _pickFolderStepByStepForBulk(
      subjects: selected,
      targetGroup: currentGroup,
      isCrossGroup: false,
      isCopy: isCopy,
      currentFolderIdCursor: currentFolderId,
    );
  }

  Future<void> _pickFolderStepByStepForBulk({
    required List<DailySubject> subjects,
    required ChecklistGroup targetGroup,
    required bool isCrossGroup,
    required bool isCopy,
    required String? currentFolderIdCursor,
  }) async {
    final actionVerb = isCopy ? 'Salin' : 'Pindah';
    final ChecklistSubFolder? currentFolderObj = currentFolderIdCursor == null
        ? null
        : targetGroup.subFolders
              .cast<ChecklistSubFolder?>()
              .firstWhere(
                (f) => f?.id == currentFolderIdCursor,
                orElse: () => null,
              );

    final foldersHere = targetGroup.subFolders
        .where((f) => f.parentId == currentFolderIdCursor)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final List<Object> options = [
      if (!isCrossGroup && currentFolderIdCursor == null) '__cross_group__',
      if (currentFolderIdCursor != null) '__back__',
      '__here__',
      ...foldersHere,
    ];

    await MoveTargetPickerDialog.showSingleLevel<Object>(
      context: context,
      title: isCrossGroup
          ? '$actionVerb ${subjects.length} ke ${targetGroup.groupName}'
          : '$actionVerb ${subjects.length} Checklist',
      subtitleLabel: currentFolderObj == null
          ? 'Pilih Folder Tujuan (Root):'
          : 'Folder: ${currentFolderObj.name}',
      themeColor: Colors.teal[700]!,
      items: options,
      itemTitle: (opt) {
        if (opt == '__cross_group__') {
          return '$actionVerb ke Group Checklist Lain';
        }
        if (opt == '__back__') return 'Kembali ke Folder Induk';
        if (opt == '__here__') {
          return currentFolderObj == null
              ? '$actionVerb ke Root'
              : '$actionVerb ke "${currentFolderObj.name}"';
        }
        return (opt as ChecklistSubFolder).name;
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
          return Icon(
            isCopy ? Icons.copy_all_rounded : Icons.drive_file_move_rounded,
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
            color: Colors.teal[700],
            size: 20,
          );
        }
        final folder = opt as ChecklistSubFolder;
        return Text(folder.icon, style: const TextStyle(fontSize: 20));
      },
      onSelect: (opt) async {
        if (opt == '__cross_group__') {
          await _pickCrossGroupForBulk(subjects: subjects, isCopy: isCopy);
        } else if (opt == '__back__') {
          await _pickFolderStepByStepForBulk(
            subjects: subjects,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            isCopy: isCopy,
            currentFolderIdCursor: currentFolderObj?.parentId,
          );
        } else if (opt == '__here__') {
          final done = await MoveProgressDialog.run<DailySubject>(
            context: context,
            items: subjects,
            title: isCopy ? 'Menyalin Checklist' : 'Memindahkan Checklist',
            unitLabel: 'checklist',
            itemLabelBuilder: (s) => s.subjectName,
            onMoveItem: (subject) async {
              if (isCopy) {
                final copyJson = Map<String, dynamic>.from(subject.toJson());
                final newId =
                    '${DateTime.now().microsecondsSinceEpoch}_${subjects.indexOf(subject)}';
                copyJson['id'] = newId;
                copyJson['folderId'] = currentFolderIdCursor;
                final copied = DailySubject.fromJson(copyJson);
                if (!targetGroup.itemIds.contains(copied.id)) {
                  targetGroup.itemIds.add(copied.id);
                }
                await itemStorageService.saveSubject(targetGroup, copied);
                if (!isCrossGroup && mounted) {
                  groupSubjects.add(copied);
                }
              } else {
                if (!isCrossGroup) {
                  await moveSubjectToFolder(subject, currentFolderIdCursor);
                } else {
                  subject.folderId = currentFolderIdCursor;
                  currentGroup.itemIds.remove(subject.id);
                  if (!targetGroup.itemIds.contains(subject.id)) {
                    targetGroup.itemIds.add(subject.id);
                  }
                  await itemStorageService.saveSubject(targetGroup, subject);
                  if (mounted) {
                    groupSubjects.removeWhere((s) => s.id == subject.id);
                  }
                }
              }
              return true;
            },
          );

          await saveGroupData();
          if (isCrossGroup) {
            final targetFile = await storageService.getSpecificGroupFile(
              await storageService.getBaseDirSetting(),
              targetGroup.id,
            );
            await storageService.saveJsonData(
              targetFile,
              const JsonEncoder.withIndent('  ').convert(targetGroup.toJson()),
            );
          }

          if (mounted) {
            _exitSelectionMode();
            if (done) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isCopy
                        ? '${subjects.length} checklist berhasil disalin.'
                        : '${subjects.length} checklist berhasil dipindahkan.',
                  ),
                ),
              );
            }
          }
        } else if (opt is ChecklistSubFolder) {
          await _pickFolderStepByStepForBulk(
            subjects: subjects,
            targetGroup: targetGroup,
            isCrossGroup: isCrossGroup,
            isCopy: isCopy,
            currentFolderIdCursor: opt.id,
          );
        }
      },
    );
  }

  Future<void> _pickCrossGroupForBulk({
    required List<DailySubject> subjects,
    required bool isCopy,
  }) async {
    final files = await storageService.getAllChecklistGroups(
      await storageService.getBaseDirSetting(),
    );
    final List<ChecklistGroup> otherGroups = [];
    for (final file in files) {
      try {
        final raw = await storageService.loadOrInitializeJson(file);
        final decoded = jsonDecode(raw);
        final grp = decoded is Map<String, dynamic>
            ? ChecklistGroup.fromJson(decoded)
            : ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded as Map));
        if (grp.id != currentGroup.id) {
          otherGroups.add(grp);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (otherGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada group checklist lain.')),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<ChecklistGroup>(
      context: context,
      title: 'Pilih Group Checklist',
      themeColor: Colors.teal[700]!,
      items: otherGroups,
      sectionOf: (g) => g.sectionCategory.trim().isEmpty
          ? 'Lainnya'
          : g.sectionCategory.trim(),
      itemTitle: (g) => g.groupName,
      itemSubtitle: (g) => '${g.itemIds.length} checklist',
      onSelect: (selectedGroup) async {
        await itemStorageService.migrateGroupIfNeeded(selectedGroup);
        if (!mounted) return;
        await _pickFolderStepByStepForBulk(
          subjects: subjects,
          targetGroup: selectedGroup,
          isCrossGroup: true,
          isCopy: isCopy,
          currentFolderIdCursor: null,
        );
      },
    );
  }

  Future<void> _confirmBulkDelete() async {
    final selected = _getSelectedSubjects();
    if (selected.isEmpty) return;

    final ok = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Checklist Masal',
      message: 'Hapus ${selected.length} checklist yang dipilih?',
      confirmText: 'Hapus',
    );
    if (!ok) return;

    for (final subject in selected) {
      await itemStorageService.deleteSubject(currentGroup, subject.id);
      groupSubjects.removeWhere((s) => s.id == subject.id);
      currentGroup.itemIds.remove(subject.id);
    }
    await saveGroupData();

    if (mounted) {
      _exitSelectionMode();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${selected.length} checklist berhasil dihapus.'),
        ),
      );
    }
  }
}

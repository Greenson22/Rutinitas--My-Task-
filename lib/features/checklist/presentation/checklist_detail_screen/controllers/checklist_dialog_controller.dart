// lib/features/daily/presentation/widgets/checklist_detail/checklist_dialog/checklist_dialog_controller.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/note_target_picker_dialog.dart';
import 'package:rutinitasku/core/utils/atomic_write_helper.dart'; // <--- IMPORT BARU UNTUK ATOMIC WRITE
import 'package:rutinitasku/core/utils/crypto_helper.dart';
import 'package:rutinitasku/features/notes/models/note_model.dart';
import 'package:rutinitasku/features/notes/presentation/controllers/note_detail_controller.dart';
import '../../../data/models/daily_model.dart';
import '../../../utils/checklist_calculation_helper.dart';
import '../widgets/checklist_dialog.dart';
import '../../../../../core/services/storage_service.dart';

abstract class ChecklistDialogController extends State<DailyChecklistDialog> {
  final TextEditingController singleInputController = TextEditingController();
  late TextEditingController noteController;

  bool isEditMode = false;
  bool showControlPanel = false;
  bool hideFinishedItems = false;

  final List<SubSubjectItem> selectedItems = [];
  final List<List<SubSubjectItem>> undoStack = [];
  final List<List<SubSubjectItem>> redoStack = [];

  SubSubjectItem? highlightedItem;
  Map<SubSubjectItem, int> get sessionFilledProgressValues;
  bool isNoteModified = false;
  bool isMarkdownEnabled = false;
  bool isNoteViewMode = true;

  // =========================================================================
  // STATE BARU: MANAJEMEN PAGING HALAMAN CATATAN
  // =========================================================================
  int currentNotePage = 0;
  List<String> notePages = [];
  List<String> notePageTitles = [];

  // =========================================================================
  // STATE BARU: MANAJEMEN PAGING HALAMAN DAFTAR ITEM
  // =========================================================================
  int currentItemPage = 0;
  List<List<SubSubjectItem>> itemPages = [];
  List<String> itemPageTitles = [];
  bool isLinkedNoteMissing = false;
  bool isSyncingLinkedNote = false;

  // State untuk linked note bertipe 'field' (tabel)
  NoteGroup? linkedNoteGroup;
  NoteModel? linkedNoteModel;
  NoteDetailController? linkedNoteController;
  List<String> linkedFieldKeys = [];
  Map<String, String> linkedFieldTypes = {};
  List<Map<String, TextEditingController>> linkedTableRows = [];
  Map<String, TextEditingController> linkedFormControllers = {};
  int? linkedSortColumnIndex;
  bool linkedIsAscending = true;
  bool isLinkedCopyMode = false;

  bool get isNoteModifiedExternal => isNoteModified;
  void saveManualNoteExternal() => saveManualNote();

  @override
  void initState() {
    super.initState();

    // Inisialisasi daftar halaman catatan dinamis
    if (widget.subject.notePages != null &&
        widget.subject.notePages!.isNotEmpty) {
      notePages = List<String>.from(widget.subject.notePages!);
    } else {
      // Fail-safe migrasi dari skema catatan satu halaman versi lama
      notePages = [widget.subject.noteContent ?? ''];
    }

    // Mengunci posisi halaman aktif dari objek manifes
    currentNotePage = widget.subject.currentNotePage ?? 0;
    if (currentNotePage >= notePages.length || currentNotePage < 0) {
      currentNotePage = 0;
    }

    if (widget.subject.notePageTitles != null &&
        widget.subject.notePageTitles!.isNotEmpty) {
      notePageTitles = List<String>.from(widget.subject.notePageTitles!);
    } else {
      notePageTitles = [];
    }
    while (notePageTitles.length < notePages.length) {
      notePageTitles.add('Halaman ${notePageTitles.length + 1}');
    }

    noteController = TextEditingController(text: notePages[currentNotePage]);

    isMarkdownEnabled = widget.subject.isMarkdownEnabled;
    isNoteViewMode = noteController.text.isNotEmpty;

    // Inisialisasi daftar halaman daftar item dinamis
    if (widget.subject.itemPages != null &&
        widget.subject.itemPages!.isNotEmpty) {
      itemPages = widget.subject.itemPages!
          .map((page) => List<SubSubjectItem>.from(page))
          .toList();
    } else {
      itemPages = [List<SubSubjectItem>.from(widget.subject.subMateri)];
    }

    currentItemPage = widget.subject.currentItemPage ?? 0;
    if (currentItemPage >= itemPages.length || currentItemPage < 0) {
      currentItemPage = 0;
    }
    widget.subject.subMateri = itemPages[currentItemPage];
    _applyDefaultExpansion(
      widget.subject.subMateri,
      widget.subject.defaultExpanded,
    );

    if (widget.subject.itemPageTitles != null &&
        widget.subject.itemPageTitles!.isNotEmpty) {
      itemPageTitles = List<String>.from(widget.subject.itemPageTitles!);
    } else {
      itemPageTitles = [];
    }
    while (itemPageTitles.length < itemPages.length) {
      itemPageTitles.add('Halaman ${itemPageTitles.length + 1}');
    }

    if (widget.subject.type == 'note' &&
        widget.subject.linkedNoteId != null &&
        widget.subject.linkedNoteGroupId != null) {
      _loadLinkedNoteIfAny();
    }
  }

  @override
  void dispose() {
    singleInputController.dispose();
    noteController.dispose();
    _disposeLinkedFieldControllers();
    super.dispose();
  }

  // =========================================================================
  // LOGIKA MANAJEMEN HALAMAN CATATAN (NEW PAGE METHODS)
  // =========================================================================

  void addNewNotePage() {
    // Jalankan komit penyimpanan otomatis jika halaman aktif saat ini sedang diubah
    if (isNoteModified) {
      notePages[currentNotePage] = noteController.text;
    }

    setState(() {
      notePages.add(''); // Alokasikan halaman string kosong baru
      notePageTitles.add('Halaman ${notePages.length}');
      currentNotePage = notePages.length - 1;
      noteController.text = notePages[currentNotePage];
      isNoteViewMode = false; // Langsung arahkan fokus ke mode Edit
      isNoteModified = true;
    });

    _syncNoteDataToModel();
  }

  void switchNotePage(int newIndex) {
    if (newIndex < 0 || newIndex >= notePages.length) return;

    // Komit perubahan teks sebelum melompat ke indeks halaman lain
    if (isNoteModified) {
      notePages[currentNotePage] = noteController.text;
    }

    setState(() {
      currentNotePage = newIndex;
      noteController.text = notePages[currentNotePage];
      isNoteModified = false;
      isNoteViewMode = noteController.text.isNotEmpty;
    });

    _syncNoteDataToModel();
  }

  void renameCurrentNotePage(String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    if (currentNotePage < 0 || currentNotePage >= notePageTitles.length) return;
    setState(() {
      notePageTitles[currentNotePage] = trimmed;
    });
    _syncNoteDataToModel();
  }

  // =========================================================================
  // FUNGSI KONTROL HALAMAN DAFTAR ITEM (MULTI-PAGE CHECKLIST)
  // =========================================================================

  void _syncItemPagesToModel() {
    if (itemPages.isNotEmpty &&
        currentItemPage >= 0 &&
        currentItemPage < itemPages.length) {
      itemPages[currentItemPage] = widget.subject.subMateri;
    }
    widget.subject.itemPages = itemPages;
    widget.subject.itemPageTitles = itemPageTitles;
    widget.subject.currentItemPage = currentItemPage;
    widget.onDataChanged();
  }

  void addNewItemPage() {
    setState(() {
      if (itemPages.isNotEmpty &&
          currentItemPage >= 0 &&
          currentItemPage < itemPages.length) {
        itemPages[currentItemPage] = List<SubSubjectItem>.from(
          widget.subject.subMateri,
        );
      }
      itemPages.add([]);
      itemPageTitles.add('Halaman ${itemPages.length}');
      currentItemPage = itemPages.length - 1;
      widget.subject.subMateri = itemPages[currentItemPage];
    _applyDefaultExpansion(
      widget.subject.subMateri,
      widget.subject.defaultExpanded,
    );
      selectedItems.clear();
    });
    _syncItemPagesToModel();
  }

  void switchItemPage(int newIndex) {
    if (newIndex < 0 || newIndex >= itemPages.length) return;
    if (newIndex == currentItemPage) return;

    setState(() {
      itemPages[currentItemPage] = List<SubSubjectItem>.from(
        widget.subject.subMateri,
      );
      currentItemPage = newIndex;
      widget.subject.subMateri = itemPages[currentItemPage];
    _applyDefaultExpansion(
      widget.subject.subMateri,
      widget.subject.defaultExpanded,
    );
      _applyDefaultExpansion(
        widget.subject.subMateri,
        widget.subject.defaultExpanded,
      );
      selectedItems.clear();
    });
    _syncItemPagesToModel();
  }

  void deleteCurrentItemPage() {
    if (itemPages.length <= 1) return;

    setState(() {
      itemPages.removeAt(currentItemPage);
      if (currentItemPage < itemPageTitles.length) {
        itemPageTitles.removeAt(currentItemPage);
      }
      if (currentItemPage >= itemPages.length) {
        currentItemPage = itemPages.length - 1;
      }
      widget.subject.subMateri = itemPages[currentItemPage];
    _applyDefaultExpansion(
      widget.subject.subMateri,
      widget.subject.defaultExpanded,
    );
      selectedItems.clear();
    });
    _syncItemPagesToModel();
  }

  void renameCurrentItemPage(String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    if (currentItemPage < 0 || currentItemPage >= itemPageTitles.length) return;
    setState(() {
      itemPageTitles[currentItemPage] = trimmed;
    });
    _syncItemPagesToModel();
  }

  void deleteCurrentNotePage() {
    if (notePages.length <= 1) {
      // Jika halaman tunggal, bersihkan konten teks ke bentuk dasar
      setState(() {
        notePages[0] = '';
        noteController.text = '';
        isNoteModified = true;
      });
      saveManualNote();
      return;
    }

    setState(() {
      notePages.removeAt(currentNotePage);
      if (currentNotePage < notePageTitles.length) {
        notePageTitles.removeAt(currentNotePage);
      }
      if (currentNotePage >= notePages.length) {
        currentNotePage = notePages.length - 1;
      }
      noteController.text = notePages[currentNotePage];
      isNoteModified = true;
    });

    saveManualNote();
  }

  void toggleMarkdownEnabled() {
    setState(() {
      isMarkdownEnabled = !isMarkdownEnabled;
      widget.subject.isMarkdownEnabled = isMarkdownEnabled;
    });
    widget.onDataChanged();
    _syncToLinkedNote();
  }

  void _disposeLinkedFieldControllers() {
    for (final row in linkedTableRows) {
      for (final ctrl in row.values) {
        ctrl.dispose();
      }
    }
    linkedTableRows.clear();
    for (final ctrl in linkedFormControllers.values) {
      ctrl.dispose();
    }
    linkedFormControllers.clear();
  }

  void _initLinkedFieldNoteState(NoteGroup group, NoteModel note) {
    _disposeLinkedFieldControllers();
    linkedNoteGroup = group;
    linkedNoteModel = note;
    linkedNoteController = NoteDetailController(
      context: context,
      noteGroup: group,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
    );
    linkedFieldKeys = note.fieldKeys.isNotEmpty
        ? List<String>.from(note.fieldKeys)
        : group.fields.keys.toList();
    linkedFieldTypes = Map<String, String>.from(note.fieldTypes);
    for (final entry in group.fields.entries) {
      linkedFieldTypes.putIfAbsent(entry.key, () => entry.value);
    }

    for (final key in linkedFieldKeys) {
      linkedFormControllers[key] = TextEditingController();
    }

    for (final rowData in note.tableData) {
      final Map<String, TextEditingController> rowCtrls = {};
      for (final key in linkedFieldKeys) {
        rowCtrls[key] = TextEditingController(text: rowData[key] ?? '');
      }
      linkedTableRows.add(rowCtrls);
    }
  }

  Future<void> syncLinkedFieldNoteToStorage() async {
    final group = linkedNoteGroup;
    final oldNote = linkedNoteModel;
    if (group == null || oldNote == null) return;

    final List<Map<String, String>> updatedTableData = linkedTableRows.map((row) {
      final Map<String, String> map = {};
      for (final key in linkedFieldKeys) {
        map[key] = row[key]?.text ?? '';
      }
      return map;
    }).toList();

    final updatedNote = NoteModel(
      id: oldNote.id,
      title: oldNote.title,
      content: oldNote.content,
      backContent: oldNote.backContent,
      createdAt: oldNote.createdAt,
      updatedAt: DateTime.now(),
      type: oldNote.type,
      fieldKeys: List<String>.from(linkedFieldKeys),
      fieldTypes: Map<String, String>.from(linkedFieldTypes),
      tableData: updatedTableData,
      isMarkdownEnabled: oldNote.isMarkdownEnabled,
      notePages: oldNote.notePages,
      currentNotePage: oldNote.currentNotePage,
    );

    linkedNoteModel = updatedNote;

    try {
      final storage = StorageService();
      final baseDir = await _resolveBaseDir();
      final files = await storage.getAllNoteGroups(baseDir);
      final bool isEncrypted = await storage.isEncryptionEnabled();
      final String? password = await storage.getEncryptionPassword();

      for (final file in files) {
        try {
          String content = await file.readAsString();
          if (isEncrypted && password != null && content.contains(':')) {
            content = CryptoHelper.decrypt(content, password);
          }
          final freshGroup = NoteGroup.fromJson(
            jsonDecode(content) as Map<String, dynamic>,
          );
          if (freshGroup.id == group.id) {
            final idx = freshGroup.notes.indexWhere((n) => n.id == updatedNote.id);
            if (idx != -1) {
              freshGroup.notes[idx] = updatedNote;
              await storage.saveNoteGroup(
                baseDir,
                freshGroup.id,
                jsonEncode(freshGroup.toJson()),
              );
            }
            break;
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> showLinkedBackContentDialog() async {
    final note = linkedNoteModel;
    final group = linkedNoteGroup;
    if (note == null || group == null) return;

    final backCtrl = TextEditingController(text: note.backContent);
    bool isEditing = false;
    final themeColor = Color(widget.subject.backgroundColor);
    final titleColor = Color(widget.subject.textColor);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => BasePopupDialog(
          themeColor: themeColor,
          titleColor: titleColor,
          title: Row(
            children: [
              Icon(Icons.flip_to_back, size: 20, color: titleColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sisi Belakang: ${note.title.isNotEmpty ? note.title : '(Tanpa Judul)'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  isEditing ? Icons.visibility : Icons.edit,
                  size: 20,
                  color: titleColor,
                ),
                tooltip: isEditing ? 'Mode Lihat' : 'Edit Sisi Belakang',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  setDialogState(() {
                    isEditing = !isEditing;
                  });
                },
              ),
            ],
          ),
          content: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320, minHeight: 120),
              child: isEditing
                  ? TextField(
                      controller: backCtrl,
                      maxLines: 10,
                      minLines: 5,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Tulis catatan sisi belakang...',
                        border: OutlineInputBorder(),
                      ),
                    )
                  : SingleChildScrollView(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SelectableText(
                          backCtrl.text.trim().isNotEmpty
                              ? backCtrl.text
                              : 'Catatan sisi belakang masih kosong.',
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.5,
                            color: backCtrl.text.trim().isNotEmpty
                                ? Colors.black87
                                : Colors.grey,
                            fontStyle: backCtrl.text.trim().isNotEmpty
                                ? FontStyle.normal
                                : FontStyle.italic,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          footer: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Tutup'),
              ),
              if (isEditing) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: titleColor,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Simpan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      final updatedNote = NoteModel(
        id: note.id,
        title: note.title,
        content: note.content,
        backContent: backCtrl.text,
        createdAt: note.createdAt,
        updatedAt: DateTime.now(),
        type: note.type,
        fieldKeys: note.fieldKeys,
        fieldTypes: note.fieldTypes,
        tableData: note.tableData,
        isMarkdownEnabled: note.isMarkdownEnabled,
        notePages: note.notePages,
        currentNotePage: note.currentNotePage,
      );
      linkedNoteModel = updatedNote;

      try {
        final storage = StorageService();
        final baseDir = await _resolveBaseDir();
        final files = await storage.getAllNoteGroups(baseDir);
        final bool isEncrypted = await storage.isEncryptionEnabled();
        final String? password = await storage.getEncryptionPassword();

        for (final file in files) {
          try {
            String content = await file.readAsString();
            if (isEncrypted && password != null && content.contains(':')) {
              content = CryptoHelper.decrypt(content, password);
            }
            final freshGroup = NoteGroup.fromJson(
              jsonDecode(content) as Map<String, dynamic>,
            );
            if (freshGroup.id == group.id) {
              final idx = freshGroup.notes.indexWhere((n) => n.id == updatedNote.id);
              if (idx != -1) {
                freshGroup.notes[idx] = updatedNote;
                await storage.saveNoteGroup(
                  baseDir,
                  freshGroup.id,
                  jsonEncode(freshGroup.toJson()),
                );
              }
              break;
            }
          } catch (_) {}
        }
      } catch (_) {}
    }
    backCtrl.dispose();
  }

  Future<String> _resolveBaseDir() async {
    if (widget.baseDir != null && widget.baseDir!.isNotEmpty) {
      return widget.baseDir!;
    }
    return StorageService().getBaseDirSetting();
  }

  Future<void> _loadLinkedNoteIfAny() async {
    final groupId = widget.subject.linkedNoteGroupId;
    final noteId = widget.subject.linkedNoteId;
    if (groupId == null || noteId == null) return;

    setState(() {
      isSyncingLinkedNote = true;
      _disposeLinkedFieldControllers();
      linkedNoteGroup = null;
      linkedNoteModel = null;
      linkedNoteController = null;
      isLinkedNoteMissing = false;
    });

    try {
      final storage = StorageService();
      final baseDir = await _resolveBaseDir();
      final files = await storage.getAllNoteGroups(baseDir);
      final bool isEncrypted = await storage.isEncryptionEnabled();
      final String? password = await storage.getEncryptionPassword();

      NoteGroup? foundGroup;
      NoteModel? foundNote;

      for (final file in files) {
        try {
          String content = await file.readAsString();
          if (isEncrypted && password != null && content.contains(':')) {
            content = CryptoHelper.decrypt(content, password);
          }
          final group = NoteGroup.fromJson(
            jsonDecode(content) as Map<String, dynamic>,
          );
          if (group.id == groupId) {
            foundGroup = group;
            final idx = group.notes.indexWhere((n) => n.id == noteId);
            if (idx != -1) {
              foundNote = group.notes[idx];
            }
            break;
          }
        } catch (_) {}
      }

      if (!mounted) return;

      if (foundGroup == null || foundNote == null) {
        setState(() {
          isLinkedNoteMissing = true;
          isSyncingLinkedNote = false;
        });
        return;
      }

      final List<String> syncedPages =
          (foundNote.notePages != null && foundNote.notePages!.isNotEmpty)
              ? List<String>.from(foundNote.notePages!)
              : [foundNote.content];

      int syncedPageIdx = foundNote.currentNotePage ?? 0;
      if (syncedPageIdx < 0 || syncedPageIdx >= syncedPages.length) {
        syncedPageIdx = 0;
      }

      setState(() {
        widget.subject.linkedNoteGroupName = foundGroup!.groupName;
        widget.subject.linkedNoteTitle = foundNote!.title;
        widget.subject.isMarkdownEnabled = foundNote.isMarkdownEnabled;

        if (foundNote.type == 'field' ||
            foundGroup.type == 'field' ||
            foundNote.fieldKeys.isNotEmpty) {
          _initLinkedFieldNoteState(foundGroup, foundNote);
        } else {
          _disposeLinkedFieldControllers();
          linkedNoteGroup = foundGroup;
          linkedNoteModel = foundNote;
          linkedNoteController = null;
        }

        notePages = syncedPages;
        currentNotePage = syncedPageIdx;
        isMarkdownEnabled = foundNote.isMarkdownEnabled;
        noteController.text = notePages[currentNotePage];
        isNoteModified = false;
        isNoteViewMode = noteController.text.isNotEmpty;
        isLinkedNoteMissing = false;
        isSyncingLinkedNote = false;
      });
      _syncNoteDataToModel();
    } catch (_) {
      if (mounted) {
        setState(() => isSyncingLinkedNote = false);
      }
    }
  }

  Future<void> linkToNote() async {
    final selection = await NoteTargetPickerDialog.show(context);
    if (selection == null || !mounted) return;

    final bool hasExistingContent =
        notePages.any((page) => page.trim().isNotEmpty) ||
            noteController.text.trim().isNotEmpty;

    if (hasExistingContent) {
      final confirmed = await ConfirmDialog.show(
        context: context,
        title: 'Ganti Isi Catatan?',
        message:
            'Menghubungkan dengan "${selection.note.title.isNotEmpty ? selection.note.title : '(Tanpa Judul)'}" akan mengganti seluruh isi checklist notes saat ini.',
        confirmText: 'Hubungkan & Ganti',
        themeColor: Color(widget.subject.backgroundColor),
      );
      if (!confirmed || !mounted) return;
    }

    final note = selection.note;
    final List<String> newPages =
        (note.notePages != null && note.notePages!.isNotEmpty)
            ? List<String>.from(note.notePages!)
            : [note.content];
    int newPageIdx = note.currentNotePage ?? 0;
    if (newPageIdx < 0 || newPageIdx >= newPages.length) {
      newPageIdx = 0;
    }

    final bool wasAlreadyLinked = widget.subject.linkedNoteId != null;

    setState(() {
      if (!wasAlreadyLinked) {
        widget.subject.backupNotePages = List<String>.from(notePages);
        widget.subject.backupNoteContent =
            notePages.isNotEmpty ? notePages[0] : '';
        widget.subject.backupCurrentNotePage = currentNotePage;
        widget.subject.backupIsMarkdownEnabled = isMarkdownEnabled;
      }

      widget.subject.linkedNoteGroupId = selection.group.id;
      widget.subject.linkedNoteId = note.id;
      widget.subject.linkedNoteGroupName = selection.group.groupName;
      widget.subject.linkedNoteTitle = note.title;
      widget.subject.isMarkdownEnabled = note.isMarkdownEnabled;

      if (note.type == 'field' ||
          selection.group.type == 'field' ||
          note.fieldKeys.isNotEmpty) {
        _initLinkedFieldNoteState(selection.group, note);
      } else {
        _disposeLinkedFieldControllers();
        linkedNoteGroup = selection.group;
        linkedNoteModel = note;
        linkedNoteController = null;
      }

      notePages = newPages;
      currentNotePage = newPageIdx;
      isMarkdownEnabled = note.isMarkdownEnabled;
      noteController.value = TextEditingValue(text: notePages[currentNotePage]);
      isNoteModified = false;
      isNoteViewMode = noteController.text.isNotEmpty;
      _disposeLinkedFieldControllers();
      linkedNoteGroup = null;
      linkedNoteModel = null;
      linkedNoteController = null;
      isLinkedNoteMissing = false;
    });

    _syncNoteDataToModel();
  }

  Future<void> unlinkNote() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Putuskan Hubungan Note?',
      message:
          'Checklist notes ini akan dikembalikan ke isi catatan lokal sebelumnya dan tidak lagi tersinkron dengan MyNotes.',
      confirmText: 'Putuskan',
      themeColor: Colors.red,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      if (widget.subject.backupNotePages != null &&
          widget.subject.backupNotePages!.isNotEmpty) {
        notePages = List<String>.from(widget.subject.backupNotePages!);
        currentNotePage = widget.subject.backupCurrentNotePage ?? 0;
        if (currentNotePage < 0 || currentNotePage >= notePages.length) {
          currentNotePage = 0;
        }
        isMarkdownEnabled = widget.subject.backupIsMarkdownEnabled ?? false;
        widget.subject.isMarkdownEnabled = isMarkdownEnabled;
        noteController.value = TextEditingValue(
          text: notePages[currentNotePage],
        );
        isNoteViewMode = noteController.text.isNotEmpty;
        isNoteModified = false;
      }

      widget.subject.linkedNoteGroupId = null;
      widget.subject.linkedNoteId = null;
      widget.subject.linkedNoteTitle = null;
      widget.subject.linkedNoteGroupName = null;
      widget.subject.backupNotePages = null;
      widget.subject.backupNoteContent = null;
      widget.subject.backupCurrentNotePage = null;
      widget.subject.backupIsMarkdownEnabled = null;
      _disposeLinkedFieldControllers();
      linkedNoteGroup = null;
      linkedNoteModel = null;
      linkedNoteController = null;
      isLinkedNoteMissing = false;
    });
    _syncNoteDataToModel();
  }

  Future<void> _syncToLinkedNote() async {
    final groupId = widget.subject.linkedNoteGroupId;
    final noteId = widget.subject.linkedNoteId;
    if (groupId == null || noteId == null) return;

    try {
      final storage = StorageService();
      final baseDir = await _resolveBaseDir();
      final files = await storage.getAllNoteGroups(baseDir);
      final bool isEncrypted = await storage.isEncryptionEnabled();
      final String? password = await storage.getEncryptionPassword();

      for (final file in files) {
        try {
          String content = await file.readAsString();
          if (isEncrypted && password != null && content.contains(':')) {
            content = CryptoHelper.decrypt(content, password);
          }
          final group = NoteGroup.fromJson(
            jsonDecode(content) as Map<String, dynamic>,
          );
          if (group.id == groupId) {
            final idx = group.notes.indexWhere((n) => n.id == noteId);
            if (idx != -1) {
              final oldNote = group.notes[idx];
              group.notes[idx] = NoteModel(
                id: oldNote.id,
                title: oldNote.title,
                content: notePages.isNotEmpty ? notePages[0] : '',
                backContent: oldNote.backContent,
                createdAt: oldNote.createdAt,
                updatedAt: DateTime.now(),
                type: oldNote.type,
                fieldKeys: oldNote.fieldKeys,
                fieldTypes: oldNote.fieldTypes,
                tableData: oldNote.tableData,
                isMarkdownEnabled: isMarkdownEnabled,
                notePages: List<String>.from(notePages),
                currentNotePage: currentNotePage,
              );
              await storage.saveNoteGroup(
                baseDir,
                group.id,
                jsonEncode(group.toJson()),
              );
            }
            break;
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  void _syncNoteDataToModel() {
    widget.subject.notePages = notePages;
    widget.subject.notePageTitles = notePageTitles;
    widget.subject.currentNotePage = currentNotePage;
    // Fallback sinkronisasi properti string tunggal versi lama agar card layout terluar tidak crash
    widget.subject.noteContent = notePages.isNotEmpty ? notePages[0] : '';
    widget.onDataChanged();
  }

  // =========================================================================
  // LOGIKA PENGATURAN STATE & TREE FOLDING
  // =========================================================================

  void _applyDefaultExpansion(List<SubSubjectItem> items, bool expand) {
    for (var item in items) {
      item.isExpanded = expand;
      if (item.subMateri.isNotEmpty) {
        _applyDefaultExpansion(item.subMateri, expand);
      }
    }
  }

  void toggleItemExpansion(SubSubjectItem item) {
    setState(() => item.isExpanded = !item.isExpanded);
  }

  void _applyMonitorExpansion(List<MonitorItemRef> refs, bool expand) {
    for (final ref in refs) {
      if (ref.isGroupParent) {
        ref.isExpanded = expand;
        if (ref.children.isNotEmpty) {
          _applyMonitorExpansion(ref.children, expand);
        }
      }
    }
  }

  void expandOrCollapseAllMateri(bool expand) {
    setState(() {
      _applyDefaultExpansion(widget.subject.subMateri, expand);
      if (widget.subject.isMonitorMode) {
        _applyMonitorExpansion(widget.subject.monitorItems, expand);
      }
    });
    if (widget.subject.isMonitorMode) {
      widget.onDataChanged();
    }
  }

  void toggleCardDefaultExpandedPreference(bool val) {
    setState(() => widget.subject.defaultExpanded = val);
    widget.onDataChanged();
  }

  // =========================================================================
  // LOGIKA RIWAYAT (UNDO / REDO)
  // =========================================================================

  final List<Map<String, List<SubSubjectItem>>> _externalUndoStack = [];
  final List<Map<String, List<SubSubjectItem>>> _externalRedoStack = [];

  Map<String, List<SubSubjectItem>> _captureExternalSnapshot() {
    return {
      for (final sub in widget.allAvailableSubjects)
        if (sub.subjectName != widget.subject.subjectName)
          sub.subjectName: sub.subMateri.map((e) => e.clone()).toList(),
    };
  }

  void _restoreExternalSnapshot(Map<String, List<SubSubjectItem>> snapshot) {
    for (final sub in widget.allAvailableSubjects) {
      final saved = snapshot[sub.subjectName];
      if (saved != null) {
        sub.subMateri = saved.map((e) => e.clone()).toList();
      }
    }
  }

  void saveToHistory() {
    final List<SubSubjectItem> currentSnapshot = widget.subject.subMateri
        .map((item) => item.clone())
        .toList();
    undoStack.add(currentSnapshot);
    redoStack.clear();
    _externalUndoStack.add(_captureExternalSnapshot());
    _externalRedoStack.clear();
  }

  void executeUndo() {
    if (undoStack.isEmpty) return;
    setState(() {
      final List<SubSubjectItem> currentSnapshot = widget.subject.subMateri
          .map((item) => item.clone())
          .toList();
      redoStack.add(currentSnapshot);
      widget.subject.subMateri = undoStack.removeLast();
      if (_externalUndoStack.isNotEmpty) {
        _externalRedoStack.add(_captureExternalSnapshot());
        _restoreExternalSnapshot(_externalUndoStack.removeLast());
      }
      updateSubjectOverallProgress();
    });
    widget.onDataChanged();
  }

  void executeRedo() {
    if (redoStack.isEmpty) return;
    setState(() {
      final List<SubSubjectItem> currentSnapshot = widget.subject.subMateri
          .map((item) => item.clone())
          .toList();
      undoStack.add(currentSnapshot);
      widget.subject.subMateri = redoStack.removeLast();
      if (_externalRedoStack.isNotEmpty) {
        _externalUndoStack.add(_captureExternalSnapshot());
        _restoreExternalSnapshot(_externalRedoStack.removeLast());
      }
      updateSubjectOverallProgress();
    });
    widget.onDataChanged();
  }

  // =========================================================================
  // LOGIKA PERUBAHAN STATUS & PROGRESS
  // =========================================================================

  void markAllSubMateriAsDone() {
    if (widget.subject.subMateri.isEmpty) return;
    saveToHistory();
    final String formattedDate =
        "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";

    void markDoneRecursive(List<SubSubjectItem> list) {
      for (var item in list) {
        if (item.isDisabled ||
            (item.linkedSubjectName != null &&
                item.linkedSubjectName!.isNotEmpty)) {
          continue;
        }
        if (item.itemType == 'countdown') {
          item.currentValue = 0;
        }
        item.progress = 'selesai';
        item.finishedDate = formattedDate;
        if (item.subMateri.isNotEmpty) markDoneRecursive(item.subMateri);
      }
    }

    setState(() => markDoneRecursive(widget.subject.subMateri));
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void resetProgressData(bool totalReset) {
    saveToHistory();
    final now = DateTime.now();
    void resetRecursive(List<SubSubjectItem> list) {
      for (var item in list) {
        if (totalReset) item.isDisabled = false;
        item.applyResetSchedule(now);

        if (!item.isDisabled) {
          item.progress = 'belum';
          item.finishedDate = null;
          if (item.itemType == 'countdown') {
            item.currentValue = item.targetValue;
          } else {
            item.currentValue = 0;
          }
        }
        resetRecursive(item.subMateri);
      }
    }

    setState(() {
      resetRecursive(widget.subject.subMateri);
      if (widget.subject.isDateActive && widget.subject.dateType != 'range') {
        final now = DateTime.now();
        widget.subject.date =
            "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      }
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void _applyExternalAccumulation(
    SubSubjectItem item,
    int delta,
    String todayStr,
  ) {
    final externalCard = widget.allAvailableSubjects.firstWhere(
      (sub) => sub.subjectName == item.linkedExternalCardName,
      orElse: () =>
          DailySubject(subjectName: '', progress: 'belum', subMateri: []),
    );
    if (externalCard.subjectName.isEmpty) return;

    final List<SubSubjectItem> extFlattened = [];
    getAllItemsFlattened(externalCard.subMateri, extFlattened);
    final extItemTarget = extFlattened.firstWhere(
      (el) {
        if (item.linkedExternalItemId != null &&
            item.linkedExternalItemId!.isNotEmpty) {
          return el.id == item.linkedExternalItemId;
        }
        return el.subjectName == item.linkedExternalItemName;
      },
      orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
    );
    if (extItemTarget.subjectName.isEmpty) return;

    if (extItemTarget.itemType == 'countdown') {
      extItemTarget.currentValue =
          (extItemTarget.currentValue - delta).clamp(0, 999999999);
      if (extItemTarget.currentValue <= 0) {
        extItemTarget.progress = 'selesai';
        extItemTarget.finishedDate = todayStr;
      } else {
        extItemTarget.progress = 'belum';
        extItemTarget.finishedDate = null;
      }
    } else {
      extItemTarget.currentValue =
          (extItemTarget.currentValue + delta).clamp(0, 999999999);
      if (extItemTarget.itemType == 'progress' &&
          extItemTarget.targetValue > 0) {
        if (extItemTarget.currentValue >= extItemTarget.targetValue) {
          extItemTarget.progress = 'selesai';
          extItemTarget.finishedDate ??= todayStr;
        } else {
          extItemTarget.progress = 'belum';
          extItemTarget.finishedDate = null;
        }
      }
    }
  }

  void handleCheckStatusChanged(SubSubjectItem target, bool? checked) {
    saveToHistory();
    setState(() {
      final String todayStr =
          "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
      bool isDone = checked == true;

      void toggleRecursive(SubSubjectItem item) {
        if (item.isDisabled) return;
        if (item.itemType == 'progress') {
          if (isDone) {
            if (item.stepOnCheckboxTap) {
              final step =
                  item.checkboxStepValue > 0 ? item.checkboxStepValue : 1;
              item.currentValue += step;
              sessionFilledProgressValues[item] =
                  (sessionFilledProgressValues[item] ?? 0) + step;
              if (item.targetValue > 0 &&
                  item.currentValue >= item.targetValue) {
                item.progress = 'selesai';
                item.finishedDate = todayStr;
              }
            } else {
              item.currentValue = item.targetValue;
              item.progress = 'selesai';
              item.finishedDate = todayStr;
            }
          } else {
            item.currentValue = 0;
            item.progress = 'belum';
            item.finishedDate = null;
          }
        } else if (item.itemType == 'countdown') {
          if (isDone) {
            if (item.stepOnCheckboxTap) {
              final step =
                  item.checkboxStepValue > 0 ? item.checkboxStepValue : 1;
              final oldVal = item.currentValue;
              item.currentValue =
                  (item.currentValue - step).clamp(0, item.currentValue);
              final diff = oldVal - item.currentValue;
              if (diff > 0) {
                sessionFilledProgressValues[item] =
                    (sessionFilledProgressValues[item] ?? 0) + diff;
              }
              if (item.currentValue <= 0) {
                item.progress = 'selesai';
                item.finishedDate = todayStr;
              }
            } else {
              item.currentValue = 0;
              item.progress = 'selesai';
              item.finishedDate = todayStr;
            }
          } else {
            item.currentValue = item.targetValue;
            item.progress = 'belum';
            item.finishedDate = null;
          }
        } else {
          final bool wasDone = item.progress == 'selesai';
          item.progress = isDone ? 'selesai' : 'belum';
          item.finishedDate = isDone ? todayStr : null;
          if (wasDone != isDone &&
              item.linkedExternalCardName != null &&
              ((item.linkedExternalItemId != null &&
                      item.linkedExternalItemId!.isNotEmpty) ||
                  (item.linkedExternalItemName != null &&
                      item.linkedExternalItemName!.isNotEmpty))) {
            final delta = isDone
                ? item.externalIncrementAmount
                : -item.externalIncrementAmount;
            _applyExternalAccumulation(item, delta, todayStr);
          }
        }

        for (var child in item.subMateri) toggleRecursive(child);
      }

      toggleRecursive(target);
      for (var r in widget.subject.subMateri) r.updateStatusFromChildren();
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void handleTapToggleStatusData(SubSubjectItem target) {
    saveToHistory();
    setState(() {
      final String todayStr =
          "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
      bool isDone = target.progress != 'selesai';

      void toggleRecursive(SubSubjectItem item) {
        if (item.isDisabled) return;
        if (item.itemType == 'progress') {
          if (isDone) {
            if (item.stepOnCheckboxTap) {
              final step =
                  item.checkboxStepValue > 0 ? item.checkboxStepValue : 1;
              item.currentValue += step;
              sessionFilledProgressValues[item] =
                  (sessionFilledProgressValues[item] ?? 0) + step;
              if (item.targetValue > 0 &&
                  item.currentValue >= item.targetValue) {
                item.progress = 'selesai';
                item.finishedDate = todayStr;
              }
            } else {
              item.currentValue = item.targetValue;
              item.progress = 'selesai';
              item.finishedDate = todayStr;
            }
          } else {
            item.currentValue = 0;
            item.progress = 'belum';
            item.finishedDate = null;
          }
        } else if (item.itemType == 'countdown') {
          if (isDone) {
            if (item.stepOnCheckboxTap) {
              final step =
                  item.checkboxStepValue > 0 ? item.checkboxStepValue : 1;
              final oldVal = item.currentValue;
              item.currentValue =
                  (item.currentValue - step).clamp(0, item.currentValue);
              final diff = oldVal - item.currentValue;
              if (diff > 0) {
                sessionFilledProgressValues[item] =
                    (sessionFilledProgressValues[item] ?? 0) + diff;
              }
              if (item.currentValue <= 0) {
                item.progress = 'selesai';
                item.finishedDate = todayStr;
              }
            } else {
              item.currentValue = 0;
              item.progress = 'selesai';
              item.finishedDate = todayStr;
            }
          } else {
            item.currentValue = item.targetValue;
            item.progress = 'belum';
            item.finishedDate = null;
          }
        } else {
          final bool wasDone = item.progress == 'selesai';
          item.progress = isDone ? 'selesai' : 'belum';
          item.finishedDate = isDone ? todayStr : null;
          if (wasDone != isDone &&
              item.linkedExternalCardName != null &&
              ((item.linkedExternalItemId != null &&
                      item.linkedExternalItemId!.isNotEmpty) ||
                  (item.linkedExternalItemName != null &&
                      item.linkedExternalItemName!.isNotEmpty))) {
            final delta = isDone
                ? item.externalIncrementAmount
                : -item.externalIncrementAmount;
            _applyExternalAccumulation(item, delta, todayStr);
          }
        }

        for (var child in item.subMateri) toggleRecursive(child);
      }

      toggleRecursive(target);
      for (var r in widget.subject.subMateri) r.updateStatusFromChildren();
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void updateProgressValueData(
    SubSubjectItem item,
    int addValue,
    bool isCountdown,
  ) {
    saveToHistory();
    setState(() {
      if (isCountdown) {
        item.currentValue = item.currentValue - addValue;
        if (item.currentValue <= 0) {
          item.currentValue = 0;
          item.progress = 'selesai';
          item.finishedDate =
              "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
        } else {
          item.progress = 'belum';
          item.finishedDate = null;
        }
      } else {
        item.currentValue = item.currentValue + addValue;
        if (item.currentValue >= item.targetValue) {
          item.progress = 'selesai';
          item.finishedDate =
              "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
        } else {
          item.progress = 'belum';
          item.finishedDate = null;
        }
      }

      if ((item.accumulatorItemId != null && item.accumulatorItemId!.isNotEmpty) ||
          (item.accumulatorItemName != null && item.accumulatorItemName!.isNotEmpty)) {
        List<SubSubjectItem> flattened = [];
        getAllItemsFlattened(widget.subject.subMateri, flattened);
        final accumulatorTarget = flattened.firstWhere(
          (el) {
            if (item.accumulatorItemId != null && item.accumulatorItemId!.isNotEmpty) {
              return el.id == item.accumulatorItemId;
            }
            return el.subjectName == item.accumulatorItemName;
          },
          orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
        );

        if (accumulatorTarget.subjectName.isNotEmpty) {
          if (accumulatorTarget.itemType == 'countdown') {
            accumulatorTarget.currentValue -= addValue;
            if (accumulatorTarget.currentValue <= 0) {
              accumulatorTarget.currentValue = 0;
              accumulatorTarget.progress = 'selesai';
              accumulatorTarget.finishedDate =
                  "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
            } else {
              accumulatorTarget.progress = 'belum';
              accumulatorTarget.finishedDate = null;
            }
          } else {
            accumulatorTarget.currentValue += addValue;
            if (accumulatorTarget.itemType == 'progress' &&
                accumulatorTarget.targetValue > 0) {
              if (accumulatorTarget.currentValue >=
                  accumulatorTarget.targetValue) {
                accumulatorTarget.progress = 'selesai';
                accumulatorTarget.finishedDate =
                    "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
              } else {
                accumulatorTarget.progress = 'belum';
                accumulatorTarget.finishedDate = null;
              }
            }
          }
        }
      }

      if (item.linkedExternalCardName != null &&
          ((item.linkedExternalItemId != null && item.linkedExternalItemId!.isNotEmpty) ||
              (item.linkedExternalItemName != null && item.linkedExternalItemName!.isNotEmpty))) {
        final externalCard = widget.allAvailableSubjects.firstWhere(
          (sub) => sub.subjectName == item.linkedExternalCardName,
          orElse: () =>
              DailySubject(subjectName: '', progress: 'belum', subMateri: []),
        );

        if (externalCard.subjectName.isNotEmpty) {
          List<SubSubjectItem> extFlattened = [];
          getAllItemsFlattened(externalCard.subMateri, extFlattened);
          final extItemTarget = extFlattened.firstWhere(
            (el) {
              if (item.linkedExternalItemId != null && item.linkedExternalItemId!.isNotEmpty) {
                return el.id == item.linkedExternalItemId;
              }
              return el.subjectName == item.linkedExternalItemName;
            },
            orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
          );

          if (extItemTarget.subjectName.isNotEmpty) {
            if (extItemTarget.itemType == 'countdown') {
              extItemTarget.currentValue -= addValue;
              if (extItemTarget.currentValue <= 0) {
                extItemTarget.currentValue = 0;
                extItemTarget.progress = 'selesai';
                extItemTarget.finishedDate =
                    "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
              } else {
                extItemTarget.progress = 'belum';
                extItemTarget.finishedDate = null;
              }
            } else {
              extItemTarget.currentValue += addValue;
              if (extItemTarget.itemType == 'progress' &&
                  extItemTarget.targetValue > 0) {
                if (extItemTarget.currentValue >= extItemTarget.targetValue) {
                  extItemTarget.progress = 'selesai';
                  extItemTarget.finishedDate =
                      "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
                } else {
                  extItemTarget.progress = 'belum';
                  extItemTarget.finishedDate = null;
                }
              }
            }
            for (var root in externalCard.subMateri) {
              root.updateStatusFromChildren();
            }
            _forceSaveExternalCardData(externalCard);
          }
        }
      }
      for (var r in widget.subject.subMateri) r.updateStatusFromChildren();
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  // =========================================================================
  // LOGIKA MUTASI STRUKTUR & DATA ITEM
  // =========================================================================

  void addRootSubMateri() {
    final text = singleInputController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      widget.subject.subMateri.add(
        SubSubjectItem(subjectName: text, progress: 'belum'),
      );
      singleInputController.clear();
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void addChildSubMateriData(SubSubjectItem parentItem, String text) {
    setState(
      () => parentItem.subMateri.add(
        SubSubjectItem(subjectName: text, progress: 'belum'),
      ),
    );
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  bool deleteItemFromTree(
    List<SubSubjectItem> treeList,
    SubSubjectItem target,
  ) {
    if (treeList.contains(target)) {
      treeList.remove(target);
      return true;
    }
    for (var item in treeList) {
      if (deleteItemFromTree(item.subMateri, target)) return true;
    }
    return false;
  }

  void deleteSingleSubMateriData(SubSubjectItem item) {
    setState(() {
      deleteItemFromTree(widget.subject.subMateri, item);
      selectedItems.remove(item);
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void pasteFromClipboardData(List<String> lines) {
    setState(() {
      for (var line in lines) {
        widget.subject.subMateri.add(
          SubSubjectItem(subjectName: line.trim(), progress: 'belum'),
        );
      }
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void updateItemTypeData(
    SubSubjectItem item,
    String targetType,
    int targetValue,
  ) {
    setState(() {
      item.itemType = targetType;
      item.targetValue = targetValue;
      item.currentValue = targetType == 'countdown' ? targetValue : 0;
      item.progress = 'belum';
    });
    for (var r in widget.subject.subMateri) r.updateStatusFromChildren();
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void updateItemNameAndRelationsData({
    required SubSubjectItem item,
    required String newName,
    required String? linkedSubjectId,
    required String? linkedSubjectName,
    required String? accumulatorItemId,
    required String? accumulatorItemName,
    required String? linkedExternalCardName,
    required String? linkedExternalItemId,
    required String? linkedExternalItemName,
    required int parsedCurrent,
    required int parsedTarget,
    required DailySubject? selectedExternalCard,
  }) {
    saveToHistory();
    setState(() {
      item.subjectName = newName;
      item.linkedSubjectId = linkedSubjectId;
      item.linkedSubjectName = linkedSubjectName;
      item.accumulatorItemId = accumulatorItemId;
      item.accumulatorItemName = accumulatorItemName;
      item.linkedExternalCardName = linkedExternalCardName;
      item.linkedExternalItemId = linkedExternalItemId;
      item.linkedExternalItemName = linkedExternalItemName;

      if (item.itemType == 'progress' || item.itemType == 'countdown') {
        item.currentValue = parsedCurrent;
        item.targetValue = parsedTarget > 0 ? parsedTarget : 1;

        if (item.itemType == 'countdown') {
          if (item.currentValue <= 0) {
            item.currentValue = 0;
            item.progress = 'selesai';
            if (item.finishedDate == null) {
              item.finishedDate =
                  "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
            }
          } else {
            item.progress = 'belum';
            item.finishedDate = null;
          }
        } else {
          if (item.currentValue >= item.targetValue) {
            item.progress = 'selesai';
            if (item.finishedDate == null) {
              item.finishedDate =
                  "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
            }
          } else {
            item.progress = 'belum';
            item.finishedDate = null;
          }
        }
      }
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
    if (selectedExternalCard != null && linkedExternalItemName != null) {
      _forceSaveExternalCardData(selectedExternalCard);
    }
  }

  void moveItemOrder(SubSubjectItem item, int direction) {
    bool moveItemInTree(
      List<SubSubjectItem> treeList,
      SubSubjectItem target,
      int dir,
    ) {
      if (treeList.contains(target)) {
        int idx = treeList.indexOf(target);
        int newIdx = idx + dir;
        if (newIdx >= 0 && newIdx < treeList.length) {
          final active = treeList.removeAt(idx);
          treeList.insert(newIdx, active);
          return true;
        }
        return false;
      }
      for (var sub in treeList) {
        if (moveItemInTree(sub.subMateri, target, dir)) return true;
      }
      return false;
    }

    setState(() {
      moveItemInTree(widget.subject.subMateri, item, direction);
      highlightedItem = item;
    });
    widget.onDataChanged();
    if (mounted && highlightedItem == item) {
      setState(() => highlightedItem = null);
    }
  }

  void moveSelectedItemsToOtherSubject(DailySubject targetSubject) {
    saveToHistory();
    setState(() {
      // 1. Hapus semua item yang dipilih dari tree asal terlebih dahulu
      for (var item in selectedItems) {
        deleteItemFromTree(widget.subject.subMateri, item);
      }

      // 2. Saring item terpilih agar item yang merupakan "anak" dari item terpilih lainnya tidak di-insert ulang
      final topLevelItemsToMove = selectedItems.where((item) {
        bool hasParentInSelection(
          List<SubSubjectItem> checklist,
          SubSubjectItem target,
        ) {
          for (var element in checklist) {
            if (element.subMateri.contains(target)) return true;
            if (hasParentInSelection(element.subMateri, target)) return true;
          }
          return false;
        }

        // Jika parent dari item ini juga ada di dalam selectedItems, jangan masukkan lagi
        return !hasParentInSelection(selectedItems, item);
      }).toList();

      // 3. Masukkan hanya top-level items yang disaring ke target baru
      targetSubject.subMateri.addAll(topLevelItemsToMove);
      selectedItems.clear();
      isEditMode = false;
    });

    // Logika kalkulasi progress di bawah tetap sama...
    for (var root in widget.subject.subMateri) root.updateStatusFromChildren();
    updateSubjectOverallProgress();

    double countTotal(List<SubSubjectItem> list) {
      double total = 0;
      for (var i in list)
        total += i.subMateri.isNotEmpty ? countTotal(i.subMateri) : 1.0;
      return total;
    }

    double countFinished(List<SubSubjectItem> list) {
      double fin = 0;
      for (var i in list) {
        fin += i.subMateri.isNotEmpty
            ? countFinished(i.subMateri)
            : (i.progress == 'selesai' ? 1.0 : 0.0);
      }
      return fin;
    }

    double t = countTotal(targetSubject.subMateri);
    double s = countFinished(targetSubject.subMateri);
    targetSubject.progress = t == 0
        ? 'belum'
        : (s == t ? 'selesai' : (s > 0 ? 'sementara' : 'belum'));
    widget.onDataChanged();
  }

  void moveSelectedItemsToTarget({SubSubjectItem? targetParent}) {
    saveToHistory();
    setState(() {
      // 1. Hapus semua dari tree asal
      for (var item in selectedItems) {
        deleteItemFromTree(widget.subject.subMateri, item);
      }

      // 2. Saring hanya top-level items dari list yang dipilih
      final topLevelItemsToMove = selectedItems.where((item) {
        bool hasParentInSelection(
          List<SubSubjectItem> checklist,
          SubSubjectItem target,
        ) {
          for (var element in checklist) {
            if (element.subMateri.contains(target)) return true;
            if (hasParentInSelection(element.subMateri, target)) return true;
          }
          return false;
        }

        return !hasParentInSelection(selectedItems, item);
      }).toList();

      // 3. Tambahkan ke target parent internal yang dituju
      if (targetParent == null) {
        widget.subject.subMateri.addAll(topLevelItemsToMove);
      } else {
        targetParent.subMateri.addAll(topLevelItemsToMove);
      }
      selectedItems.clear();
      isEditMode = false;
    });

    for (var root in widget.subject.subMateri) root.updateStatusFromChildren();
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void importSubMateriFromJson(String jsonString) {
    saveToHistory();
    final decoded = jsonDecode(jsonString.trim());
    setState(() {
      if (decoded is List) {
        for (var itemJson in decoded) {
          if (itemJson is Map<String, dynamic>) {
            widget.subject.subMateri.add(SubSubjectItem.fromJson(itemJson));
          }
        }
      } else if (decoded is Map<String, dynamic>) {
        widget.subject.subMateri.add(SubSubjectItem.fromJson(decoded));
      } else {
        throw const FormatException(
          'Struktur JSON harus berupa Objek {} atau Array []',
        );
      }
      _applyDefaultExpansion(
        widget.subject.subMateri,
        widget.subject.defaultExpanded,
      );
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void handleToggleDisableItem(SubSubjectItem item) {
    saveToHistory();
    setState(() {
      // Menentukan status target baru (kebalikan dari status induk saat ini)
      final bool targetDisableStatus = !item.isDisabled;

      // Fungsi internal rekursif untuk mengubah status induk beserta seluruh anak bersarangnya
      void toggleDisableRecursive(SubSubjectItem currentItem, bool isDisabled) {
        currentItem.isDisabled = isDisabled;
        if (isDisabled) {
          currentItem.progress = 'belum';
          currentItem.currentValue = currentItem.itemType == 'countdown'
              ? currentItem.targetValue
              : 0;
          currentItem.finishedDate = null;
        }

        // Telusuri struktur pohon subMateri lebih dalam jika ada
        for (var child in currentItem.subMateri) {
          toggleDisableRecursive(child, isDisabled);
        }
      }

      // Jalankan rekursif dari item utama yang dipilih
      toggleDisableRecursive(item, targetDisableStatus);

      // Sinkronisasi status naik kembali ke atas (parent status calculation)
      for (var r in widget.subject.subMateri) r.updateStatusFromChildren();
    });
    updateSubjectOverallProgress();
    widget.onDataChanged();
  }

  void saveManualNote() {
    setState(() {
      notePages[currentNotePage] = noteController.text;
      isNoteModified = false;
      isNoteViewMode = true;
    });
    _syncNoteDataToModel();
    _syncToLinkedNote();
  }

  // =========================================================================
  // LOGIKA SISTEM (SINKRONISASI, AKUMULASI, UTILITIES)
  // =========================================================================

  void _forceSaveExternalCardData(DailySubject targetCard) {
    if (widget.allAvailableGroups != null && widget.baseDir != null) {
      final storageService = StorageService();
      for (var group in widget.allAvailableGroups!) {
        bool match = false;
        for (var sec in group.allList) {
          if (sec.items.contains(targetCard)) {
            match = true;
            break;
          }
        }
        if (match) {
          final String jsonString = const JsonEncoder.withIndent(
            '  ',
          ).convert(group.toJson());
          storageService.getSpecificGroupFile(widget.baseDir!, group.id).then((
            file,
          ) async {
            // TERAPKAN ATOMIC WRITE DI SINI[cite: 1, 2]
            await AtomicWriteHelper.writeSafe(
              targetFile: file,
              content: jsonString,
            );
          });
          break;
        }
      }
    }
  }

  void validateAndSetLinkedProgress(List<SubSubjectItem> list) {
    for (var item in list) {
      if ((item.linkedSubjectId != null && item.linkedSubjectId!.isNotEmpty) ||
          (item.linkedSubjectName != null && item.linkedSubjectName!.isNotEmpty)) {
        DailySubject targetSubject = DailySubject(
          subjectName: '',
          progress: 'belum',
          subMateri: [],
        );
        if (widget.allAvailableGroups != null) {
          for (var group in widget.allAvailableGroups!) {
            for (var section in group.allList) {
              final found = section.items.firstWhere(
                (sub) {
                  if (item.linkedSubjectId != null && item.linkedSubjectId!.isNotEmpty) {
                    if (sub.subjectName == item.linkedSubjectId) return true;
                  }
                  return sub.subjectName == item.linkedSubjectName;
                },
                orElse: () => DailySubject(
                  subjectName: '',
                  progress: 'belum',
                  subMateri: [],
                ),
              );
              if (found.subjectName.isNotEmpty) {
                targetSubject = found;
                break;
              }
            }
            if (targetSubject.subjectName.isNotEmpty) break;
          }
        }
        if (targetSubject.subjectName.isEmpty) {
          targetSubject = widget.allAvailableSubjects.firstWhere(
            (sub) {
              if (item.linkedSubjectId != null && item.linkedSubjectId!.isNotEmpty) {
                if (sub.subjectName == item.linkedSubjectId) return true;
              }
              return sub.subjectName == item.linkedSubjectName;
            },
            orElse: () =>
                DailySubject(subjectName: '', progress: 'belum', subMateri: []),
          );
        }

        if (targetSubject.subjectName.isNotEmpty) {
          if (targetSubject.progress == 'selesai') {
            item.progress = 'selesai';
            if (item.finishedDate == null) {
              item.finishedDate =
                  "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";
            }
          } else {
            item.progress = 'belum';
            item.finishedDate = null;
          }
        }
      }
      if (item.subMateri.isNotEmpty) {
        validateAndSetLinkedProgress(item.subMateri);
      }
    }
  }

  void updateSubjectOverallProgress() {
    if (itemPages.isNotEmpty &&
        currentItemPage >= 0 &&
        currentItemPage < itemPages.length) {
      itemPages[currentItemPage] = widget.subject.subMateri;
      if (widget.subject.itemPages != null) {
        widget.subject.itemPages = itemPages;
      }
    }
    validateAndSetLinkedProgress(widget.subject.subMateri);

    double total = ChecklistCalculationHelper.countTotalItems(widget.subject.subMateri);
    double selesai = ChecklistCalculationHelper.countFinishedItems(widget.subject.subMateri);

    if (total == 0) {
      widget.subject.progress = 'belum';
    } else if (selesai == total) {
      widget.subject.progress = 'selesai';
    } else if (selesai > 0) {
      widget.subject.progress = 'sementara';
    } else {
      widget.subject.progress = 'belum';
    }

    if (widget.allAvailableGroups != null && widget.baseDir != null) {
      final storageService = StorageService();
      final String =
          "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}";

      for (var group in widget.allAvailableGroups!) {
        bool groupChanged = false;
        for (var section in group.allList) {
          for (var sub in section.items) {
            void updateLinkedItemsRecursive(List<SubSubjectItem> items) {
              for (var item in items) {
                final bool isLinked = (item.linkedSubjectId != null &&
                        item.linkedSubjectId!.isNotEmpty &&
                        item.linkedSubjectId == widget.subject.subjectName) ||
                    (item.linkedSubjectName == widget.subject.subjectName);
                if (isLinked) {
                  if (widget.subject.progress == 'selesai') {
                    if (item.progress != 'selesai') {
                      item.progress = 'selesai';
                      item.finishedDate = String;
                      groupChanged = true;
                    }
                  } else {
                    if (item.progress == 'selesai') {
                      item.progress = 'belum';
                      item.finishedDate = null;
                      groupChanged = true;
                    }
                  }
                }
                if (item.subMateri.isNotEmpty)
                  updateLinkedItemsRecursive(item.subMateri);
              }
            }

            updateLinkedItemsRecursive(sub.subMateri);

            if (groupChanged) {
              for (var root in sub.subMateri) root.updateStatusFromChildren();
              double subTotal = ChecklistCalculationHelper.countTotalItems(sub.subMateri);
              double subSelesai = ChecklistCalculationHelper.countFinishedItems(sub.subMateri);

              if (subTotal == 0) {
                sub.progress = 'belum';
              } else if (subSelesai == subTotal) {
                sub.progress = 'selesai';
              } else if (subSelesai > 0) {
                sub.progress = 'sementara';
              } else {
                sub.progress = 'belum';
              }
            }
          }
        }

        if (groupChanged) {
          try {
            final jsonString = const JsonEncoder.withIndent(
              '  ',
            ).convert(group.toJson());
            storageService.getSpecificGroupFile(widget.baseDir!, group.id).then(
              (file) async {
                // TERAPKAN ATOMIC WRITE DI SINI[cite: 1, 2]
                await AtomicWriteHelper.writeSafe(
                  targetFile: file,
                  content: jsonString,
                );
              },
            );
          } catch (e) {
            debugPrint("Gagal mensinkronisasikan berkas grup eksternal: $e");
          }
        }
      }
    }
  }

  void getAllItemsFlattened(
    List<SubSubjectItem> source,
    List<SubSubjectItem> destination,
  ) {
    for (var element in source) {
      destination.add(element);
      if (element.subMateri.isNotEmpty) {
        getAllItemsFlattened(element.subMateri, destination);
      }
    }
  }
}

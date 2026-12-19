// lib/features/daily/presentation/widgets/checklist_dialog.dart

import 'package:flutter/material.dart';
import 'package:rutinitasku/features/notes/presentation/screens/widgets/note_table_data_view.dart';
import 'package:flutter/services.dart';
import 'package:rutinitasku/core/utils/string_helper.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/edit_item_relations_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/edit_subject_name_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/import_json_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/move_selected_items_dialog.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/update_progress_value_dialog.dart';
import '../../../data/models/daily_model.dart';
import 'change_color_dialog.dart';
import 'checklist_control_panel.dart';
import 'checklist_tree_view.dart';
import 'checklist_note_view.dart';
import '../controllers/checklist_dialog_controller.dart';
import '../../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../../core/presentation/widgets/base_popup_dialog.dart';
import '../../../../../core/presentation/widgets/confirm_dialog.dart';
import '../../../../../core/presentation/widgets/move_target_picker_dialog.dart';

class DailyChecklistDialog extends StatefulWidget {
  final DailySubject subject;
  final VoidCallback onDataChanged;
  final List<DailySubject> allAvailableSubjects;
  final List<ChecklistGroup>? allAvailableGroups;
  final VoidCallback? onCustomClosePressed;
  final String? baseDir;

  const DailyChecklistDialog({
    super.key,
    required this.subject,
    required this.onDataChanged,
    required this.allAvailableSubjects,
    this.allAvailableGroups,
    this.onCustomClosePressed,
    this.baseDir,
  });

  @override
  State<DailyChecklistDialog> createState() => _DailyChecklistDialogState();
}

class _DailyChecklistDialogState extends ChecklistDialogController {
  bool _showFinishedItems = false;
  // =========================================================================
  // IMPLEMENTASI SEMUA VIEW & DIALOG (UI ONLY)
  // =========================================================================

  Future<bool> showConfirmDialogView({
    required String title,
    required String content,
    Color themeColor = Colors.redAccent,
  }) async {
    return await ConfirmDialog.show(
      context: context,
      title: title,
      message: content,
      confirmText: 'Konfirmasi',
      themeColor: themeColor,
    );
  }

  void showEditSubjectNameDialogView() {
    showDialog(
      context: context,
      builder: (context) => EditSubjectNameDialog(
        initialName: widget.subject.subjectName,
        onSave: (newName) {
          setState(() => widget.subject.subjectName = newName);
          widget.onDataChanged();
        },
      ),
    );
  }

  void addChildSubMateriDialogView(SubSubjectItem parentItem) {
    final childController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        title: Text(
          'Tambah Anak di bawah "${parentItem.subjectName}"',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        themeColor: Colors.teal,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: childController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Nama anak sub-materi...',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: (_) {
              final text = childController.text.trim();
              if (text.isNotEmpty) {
                addChildSubMateriData(parentItem, text);
              }
              Navigator.pop(ctx);
            },
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  final text = childController.text.trim();
                  if (text.isNotEmpty) {
                    addChildSubMateriData(parentItem, text);
                  }
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Tambah'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void showImportJsonDialogView() {
    showDialog(
      context: context,
      builder: (context) => ImportJsonDialog(
        onImport: (rawInput) {
          try {
            importSubMateriFromJson(rawInput);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎉 Sukses mengimpor dari data JSON!'),
                backgroundColor: Colors.green,
              ),
            );
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Gagal memuat JSON! Detail: $e'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> selectSubjectDatePicker(bool isEndDate) async {
    DateTime initialDate = DateTime.now();
    String? dateToParse = isEndDate
        ? widget.subject.endDate
        : widget.subject.date;
    if (dateToParse != null && dateToParse.isNotEmpty) {
      try {
        initialDate = DateTime.parse(dateToParse);
      } catch (_) {}
    }
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        String formatted =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
        if (isEndDate) {
          widget.subject.endDate = formatted;
        } else {
          widget.subject.date = formatted;
        }
      });
      widget.onDataChanged();
    }
  }

  void pasteFromClipboardView() async {
    ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text == null || data!.text!.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Clipboard kosong.')));
      return;
    }
    List<String> lines = data.text!
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) return;

    bool konfirmasi = await showConfirmDialogView(
      title: 'Konfirmasi Paste Banyak List',
      content:
          'Apakah Anda yakin ingin menambahkan ${lines.length} item baru dari clipboard?',
    );

    if (konfirmasi) {
      pasteFromClipboardData(lines);
    }
  }

  void deleteSingleSubMateriView(SubSubjectItem item) async {
    bool confirm = await showConfirmDialogView(
      title: 'Hapus Sub-Materi',
      content:
          'Apakah Anda yakin ingin menghapus "${item.subjectName}" beserta seluruh turunannya?',
    );
    if (confirm) {
      deleteSingleSubMateriData(item);
    }
  }

  void deleteCurrentNotePageView() async {
    bool confirm = await showConfirmDialogView(
      title: 'Hapus Halaman',
      content:
          'Apakah Anda yakin ingin menghapus halaman catatan aktif saat ini secara permanen?',
    );
    if (confirm) {
      deleteCurrentNotePage();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🗑️ Halaman catatan berhasil dihapus!'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void handleTapToggleStatusView(SubSubjectItem target) {
    if (target.linkedSubjectName != null &&
        target.linkedSubjectName!.isNotEmpty) {
      _showLinkedPrerequisiteDialog(target);
      return;
    }
    if (target.itemType == 'progress' || target.itemType == 'countdown') {
      showUpdateProgressValueDialogView(target);
      return;
    }
    handleTapToggleStatusData(target);
  }

  int? _resolvePrerequisitePercentage(SubSubjectItem target) {
    final targetName = target.linkedSubjectName ?? '';
    final targetId = target.linkedSubjectId;
    if (targetName.isEmpty && (targetId == null || targetId.isEmpty)) {
      return null;
    }

    DailySubject? linkedCard;
    for (final sub in widget.allAvailableSubjects) {
      if ((targetId != null &&
              targetId.isNotEmpty &&
              sub.subjectName == targetId) ||
          sub.subjectName == targetName) {
        linkedCard = sub;
        break;
      }
    }
    if (linkedCard == null && widget.allAvailableGroups != null) {
      for (final group in widget.allAvailableGroups!) {
        for (final section in group.allList) {
          for (final sub in section.items) {
            if ((targetId != null &&
                    targetId.isNotEmpty &&
                    sub.subjectName == targetId) ||
                sub.subjectName == targetName) {
              linkedCard = sub;
              break;
            }
          }
          if (linkedCard != null) break;
        }
        if (linkedCard != null) break;
      }
    }

    if (linkedCard == null) return null;
    final List<SubSubjectItem> flatItems = [];
    getAllItemsFlattened(linkedCard.subMateri, flatItems);
    if (flatItems.isEmpty) return 0;
    final doneCount = flatItems.where((el) => el.progress == 'selesai').length;
    return ((doneCount / flatItems.length) * 100).round();
  }

  void _showLinkedPrerequisiteDialog(SubSubjectItem target) {
    final targetName = target.linkedSubjectName ?? '';
    final targetId = target.linkedSubjectId;

    DailySubject? linkedCard;
    for (final sub in widget.allAvailableSubjects) {
      if ((targetId != null && targetId.isNotEmpty && sub.subjectName == targetId) ||
          sub.subjectName == targetName) {
        linkedCard = sub;
        break;
      }
    }
    if (linkedCard == null && widget.allAvailableGroups != null) {
      for (final group in widget.allAvailableGroups!) {
        for (final section in group.allList) {
          for (final sub in section.items) {
            if ((targetId != null &&
                    targetId.isNotEmpty &&
                    sub.subjectName == targetId) ||
                sub.subjectName == targetName) {
              linkedCard = sub;
              break;
            }
          }
          if (linkedCard != null) break;
        }
        if (linkedCard != null) break;
      }
    }

    final List<SubSubjectItem> flatItems = [];
    if (linkedCard != null) {
      getAllItemsFlattened(linkedCard.subMateri, flatItems);
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Item Terkunci Prasyarat',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selesaikan terlebih dahulu Card "${linkedCard != null ? '${linkedCard.icon} ${linkedCard.subjectName}' : targetName}" sebelum mencentang "${target.subjectName}":',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (flatItems.isEmpty)
                const Text(
                  'Tidak ada daftar item yang ditemukan pada Card prasyarat.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: flatItems.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = flatItems[index];
                      final isDone = item.progress == 'selesai';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          isDone
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: isDone ? Colors.green : Colors.amber[700],
                          size: 20,
                        ),
                        title: Text(
                          item.subjectName,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: isDone
                                ? TextDecoration.lineThrough
                                : null,
                            color: isDone ? Colors.grey : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  final Map<SubSubjectItem, int> _sessionFilledProgressValues = {};

  @override
  Map<SubSubjectItem, int> get sessionFilledProgressValues =>
      _sessionFilledProgressValues;

  void showUpdateProgressValueDialogView(SubSubjectItem item) {
    showDialog(
      context: context,
      builder: (context) => UpdateProgressValueDialog(
        item: item,
        onConfirm: (targetItem, value, isCountdown) {
          if (value > 0 &&
              (targetItem.itemType == 'progress' ||
                  targetItem.itemType == 'countdown')) {
            setState(() {
              _sessionFilledProgressValues[targetItem] =
                  (_sessionFilledProgressValues[targetItem] ?? 0) + value;
            });
          }
          updateProgressValueData(targetItem, value, isCountdown);
        },
      ),
    );
  }

  void _reorderSubMateriList(
    List<SubSubjectItem> list,
    int oldIndex,
    int newIndex,
  ) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final moved = list.removeAt(oldIndex);
      list.insert(newIndex, moved);
    });
    widget.onDataChanged();
  }

  void handleToggleItemTypeView(SubSubjectItem item, String targetType) {
    if (targetType == 'normal') {
      updateItemTypeData(item, 'normal', 0);
    } else {
      final targetController = TextEditingController();
      showDialog(
        context: context,
        builder: (ctx) => BasePopupDialog(
          title: Text(
            targetType == 'countdown'
                ? 'Set Target Angka Awal Hitung Mundur'
                : 'Set Target Angka Progres',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          themeColor: Colors.deepOrange,
          titleColor: Colors.white,
          content: Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: targetController,
              keyboardType: TextInputType.number,
              autofocus: true,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nil Value (Misal: 10, 1.000, 1.000.000)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (val) {
                if (val.isEmpty) return;
                String cleanText = val.replaceAll('.', '');
                String formattedText = StringHelper.formatRibuan(
                  int.tryParse(cleanText) ?? 0,
                );
                targetController.value = TextEditingValue(
                  text: formattedText,
                  selection: TextSelection.collapsed(
                    offset: formattedText.length,
                  ),
                );
              },
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final String rawText = targetController.text
                        .replaceAll('.', '')
                        .trim();
                    final int? target = int.tryParse(rawText);
                    if (target != null && target > 0) {
                      Navigator.pop(ctx);
                      updateItemTypeData(item, targetType, target);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepOrange,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Set Target'),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  ({DailySubject sourceSubject, SubSubjectItem item})? _resolveMonitorRef(
    MonitorItemRef ref,
  ) {
    List<DailySubject> searchSubjects = widget.allAvailableSubjects;
    if (ref.sourceGroupId != null &&
        ref.sourceGroupId!.isNotEmpty &&
        widget.allAvailableGroups != null) {
      final group = widget.allAvailableGroups!.firstWhere(
        (g) => g.id == ref.sourceGroupId,
        orElse: () => ChecklistGroup(
          id: '',
          groupName: '',
          icon: '',
          allList: [],
        ),
      );
      if (group.id.isNotEmpty) {
        searchSubjects = group.allList.expand((sec) => sec.items).toList();
      }
    }

    final sourceSubject = searchSubjects.firstWhere(
      (s) => s.subjectName == ref.sourceSubjectName,
      orElse: () => DailySubject(
        subjectName: '',
        progress: 'belum',
        subMateri: const [],
      ),
    );
    if (sourceSubject.subjectName.isEmpty) return null;

    final List<SubSubjectItem> flat = [];
    getAllItemsFlattened(sourceSubject.subMateri, flat);
    final sourceItem = flat.firstWhere(
      (i) => i.id == ref.sourceItemId,
      orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
    );
    if (sourceItem.subjectName.isEmpty) return null;
    return (sourceSubject: sourceSubject, item: sourceItem);
  }

  void _moveMonitorEntryOrder(
    List<MonitorItemRef> list,
    int index,
    int delta,
  ) {
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= list.length) return;
    setState(() {
      final item = list.removeAt(index);
      list.insert(newIndex, item);
    });
    widget.onDataChanged();
  }

  void _showAddMonitorParentDialog({
    MonitorItemRef? existingParent,
    List<MonitorItemRef>? targetList,
  }) {
    final controller = TextEditingController(
      text: existingParent?.parentTitle ?? '',
    );
    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        title: Text(
          existingParent == null ? 'Tambah Parent Monitor' : 'Ubah Nama Parent',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Nama kelompok/parent...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final title = controller.text.trim();
                  if (title.isEmpty) return;
                  setState(() {
                    if (existingParent != null) {
                      existingParent.parentTitle = title;
                    } else {
                      (targetList ?? widget.subject.monitorItems).add(
                        MonitorItemRef(
                          isGroupParent: true,
                          parentTitle: title,
                        ),
                      );
                    }
                  });
                  widget.onDataChanged();
                  Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMonitorParentActions(
    MonitorItemRef entry,
    List<MonitorItemRef> containerList,
    Offset globalPosition,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: AppPopupMenuHelper.buildEntries<String>([
        const AppPopupMenuItemData(
          value: 'add_item',
          label: 'Tambah Item Monitor',
          icon: Icons.add_circle_outline,
          color: Colors.teal,
        ),
        const AppPopupMenuItemData(
          value: 'add_subparent',
          label: 'Tambah Sub-Parent',
          icon: Icons.create_new_folder_outlined,
          color: Colors.indigo,
        ),
        const AppPopupMenuItemData(
          value: 'rename',
          label: 'Ubah Nama Parent',
          icon: Icons.edit_outlined,
          color: Colors.blueGrey,
        ),
        const AppPopupMenuItemData(
          value: 'delete',
          label: 'Hapus Parent',
          icon: Icons.delete_outline,
          isDestructive: true,
          showDividerBefore: true,
        ),
      ]),
    );

    if (!mounted || selected == null) return;
    switch (selected) {
      case 'add_item':
        _showAddMonitorItemDialog(targetParent: entry);
        break;
      case 'add_subparent':
        setState(() => entry.isExpanded = true);
        _showAddMonitorParentDialog(targetList: entry.children);
        break;
      case 'rename':
        _showAddMonitorParentDialog(existingParent: entry);
        break;
      case 'delete':
        final confirm = await ConfirmDialog.show(
          context: context,
          title: 'Hapus Parent Monitor?',
          message:
              'Hapus parent "${entry.parentTitle ?? 'Parent'}" beserta seluruh daftar bayangan di dalamnya?\n(Item asli di card sumber tidak akan terhapus.)',
          confirmText: 'Hapus',
        );
        if (confirm) {
          setState(() => containerList.remove(entry));
          widget.onDataChanged();
        }
        break;
    }
  }

  void _reorderMonitorEntryList(
    List<MonitorItemRef> list,
    int oldIndex,
    int newIndex,
  ) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final moved = list.removeAt(oldIndex);
      list.insert(newIndex, moved);
    });
    widget.onDataChanged();
  }

  Widget _buildMonitorParentNode(
    MonitorItemRef entry,
    List<MonitorItemRef> containerList,
    int index,
    int total,
  ) {
    final isFirst = index == 0;
    final isLast = index == total - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onLongPressStart: (details) => _showMonitorParentActions(
            entry,
            containerList,
            details.globalPosition,
          ),
          child: InkWell(
            onTap: () {
              setState(() => entry.isExpanded = !entry.isExpanded);
              widget.onDataChanged();
            },
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                if (isEditMode) ...[
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
                Icon(
                  entry.isExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 20,
                  color: Colors.indigo,
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.folder_outlined,
                  size: 18,
                  color: Colors.indigo,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    entry.parentTitle ?? 'Parent',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.indigo,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
        if (entry.isExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 18.0),
            child: entry.children.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                    child: Text(
                      'Kosong — tahan parent untuk menambah item/sub-parent',
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey,
                      ),
                    ),
                  )
                : isEditMode
                    ? ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        itemCount: entry.children.length,
                        onReorder: (oldIdx, newIdx) => _reorderMonitorEntryList(
                          entry.children,
                          oldIdx,
                          newIdx,
                        ),
                        itemBuilder: (context, cIdx) {
                          final child = entry.children[cIdx];
                          return KeyedSubtree(
                            key: ValueKey(child),
                            child: child.isGroupParent
                                ? _buildMonitorParentNode(
                                    child,
                                    entry.children,
                                    cIdx,
                                    entry.children.length,
                                  )
                                : _buildMonitorShadowRow(
                                    child,
                                    entry.children,
                                    cIdx,
                                    entry.children.length,
                                  ),
                          );
                        },
                      )
                    : Column(
                    children: List.generate(entry.children.length, (cIdx) {
                      final child = entry.children[cIdx];
                      if (child.isGroupParent) {
                        return _buildMonitorParentNode(
                          child,
                          entry.children,
                          cIdx,
                          entry.children.length,
                        );
                      }
                      return _buildMonitorShadowRow(
                        child,
                        entry.children,
                        cIdx,
                        entry.children.length,
                      );
                    }),
                  ),
          ),
      ],
    );
  }

  Future<void> _confirmRemoveMonitorItem(
    List<MonitorItemRef> containerList,
    int index,
    String itemName,
    String sourceSubjectName,
  ) async {
    final confirm = await ConfirmDialog.show(
      context: context,
      title: 'Lepas Item Bayangan?',
      message:
          'Lepaskan "$itemName" dari daftar monitor?\n(Item asli di "$sourceSubjectName" tidak akan terhapus.)',
      confirmText: 'Lepaskan',
    );
    if (confirm) {
      setState(() {
        if (index >= 0 && index < containerList.length) {
          containerList.removeAt(index);
        }
      });
      widget.onDataChanged();
    }
  }

  Widget _buildMonitorShadowRow(
    MonitorItemRef ref,
    List<MonitorItemRef> containerList,
    int index,
    int total,
  ) {
    final resolved = _resolveMonitorRef(ref);
    if (resolved == null) return const SizedBox.shrink();
    final sourceItem = resolved.item;
    final sourceSubject = resolved.sourceSubject;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: ChecklistTreeView(
            item: sourceItem,
            depth: 0,
            isEditMode: isEditMode,
            selectedItems: selectedItems,
            highlightedItem: null,
            isFirst: index == 0,
            isLast: index == total - 1,
            monitorSourceLabel: (ref.sourceGroupName != null &&
                    ref.sourceGroupName!.isNotEmpty)
                ? 'Bayangan • ${ref.sourceGroupName} > ${sourceSubject.subjectName}'
                : 'Bayangan • Dari: ${sourceSubject.subjectName}',
            onSelectItem: (target, add) => setState(
              () => add
                  ? selectedItems.add(target)
                  : selectedItems.remove(target),
            ),
            onMoveOrder: (_, delta) =>
                _moveMonitorEntryOrder(containerList, index, delta),
            dragIndex: index,
            onEditName: (target) => showEditNameDialogView(target),
            onLongPressToggle: () => setState(() => isEditMode = !isEditMode),
            onCheckStatusChanged: (target, val) {
              setState(() {
                if ((target.itemType == 'countdown' ||
                        target.itemType == 'progress') &&
                    target.stepOnCheckboxTap &&
                    val == true) {
                  final step =
                      target.checkboxStepValue > 0 ? target.checkboxStepValue : 1;
                  if (target.itemType == 'countdown') {
                    final oldVal = target.currentValue;
                    target.currentValue =
                        (target.currentValue - step).clamp(0, target.currentValue);
                    final diff = oldVal - target.currentValue;
                    if (diff > 0) {
                      _sessionFilledProgressValues[target] =
                          (_sessionFilledProgressValues[target] ?? 0) + diff;
                    }
                    if (target.currentValue <= 0) {
                      target.progress = 'selesai';
                      target.finishedDate = DateTime.now().toIso8601String();
                    }
                  } else {
                    target.currentValue += step;
                    _sessionFilledProgressValues[target] =
                        (_sessionFilledProgressValues[target] ?? 0) + step;
                    if (target.targetValue > 0 &&
                        target.currentValue >= target.targetValue) {
                      target.progress = 'selesai';
                      target.finishedDate = DateTime.now().toIso8601String();
                    }
                  }
                } else {
                  target.progress = (val == true) ? 'selesai' : 'belum';
                  target.finishedDate =
                      (val == true) ? DateTime.now().toIso8601String() : null;
                }
              });
              widget.onDataChanged();
            },
            onTapToggleStatus: (target) {
              handleTapToggleStatusView(target);
            },
            onAddChild: (_) {},
            onDeleteItem: (_) => _confirmRemoveMonitorItem(
              containerList,
              index,
              sourceItem.subjectName,
              sourceSubject.subjectName,
            ),
            onToggleItemType: handleToggleItemTypeView,
            onResetScheduleChanged: (_) {
              setState(() {});
              widget.onDataChanged();
            },
            onUpdateProgressValue: showUpdateProgressValueDialogView,
            sessionFilledProgressValues: _sessionFilledProgressValues,
            onToggleDisable: (target) {
              setState(() => target.isDisabled = !target.isDisabled);
              widget.onDataChanged();
            },
            onToggleExpansion: (target) {
              setState(() => target.isExpanded = !target.isExpanded);
            },
          ),
        ),
        IconButton(
          icon: const Icon(
            Icons.link_off,
            size: 18,
            color: Colors.redAccent,
          ),
          tooltip: 'Lepas dari monitor',
          padding: const EdgeInsets.symmetric(horizontal: 6),
          constraints: const BoxConstraints(),
          onPressed: () => _confirmRemoveMonitorItem(
            containerList,
            index,
            sourceItem.subjectName,
            sourceSubject.subjectName,
          ),
        ),
      ],
    );
  }

  Widget _buildMonitorListView() {
    final items = widget.subject.monitorItems;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Colors.indigo.withValues(alpha: 0.08),
          child: Row(
            children: [
              const Icon(
                Icons.monitor_heart_rounded,
                size: 16,
                color: Colors.indigo,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Mode Monitor Aktif',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.indigo,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showAddMonitorParentDialog(),
                icon: const Icon(Icons.create_new_folder_outlined, size: 15),
                label: const Text('Parent', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: () => _showAddMonitorItemDialog(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Item', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24.0),
            child: Text(
              'Belum ada item monitor.\nTekan "+ Parent" untuk membuat kelompok atau "+ Item" untuk memantau item dari card lain.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          )
        else
          Flexible(
            child: isEditMode
                ? ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    itemCount: items.length,
                    onReorder: (oldIdx, newIdx) =>
                        _reorderMonitorEntryList(items, oldIdx, newIdx),
                    itemBuilder: (context, index) {
                      final entry = items[index];
                      return KeyedSubtree(
                        key: ValueKey(entry),
                        child: entry.isGroupParent
                            ? _buildMonitorParentNode(
                                entry,
                                items,
                                index,
                                items.length,
                              )
                            : _buildMonitorShadowRow(
                                entry,
                                items,
                                index,
                                items.length,
                              ),
                      );
                    },
                  )
                : ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final entry = items[index];
                if (entry.isGroupParent) {
                  return _buildMonitorParentNode(
                    entry,
                    items,
                    index,
                    items.length,
                  );
                }

                return _buildMonitorShadowRow(
                  entry,
                  items,
                  index,
                  items.length,
                );
              },
            ),
          ),
      ],
    );
  }

  void _showAddMonitorItemDialog({MonitorItemRef? targetParent}) {
    final targetList = targetParent != null
        ? targetParent.children
        : widget.subject.monitorItems;
    final otherSubjects = widget.allAvailableSubjects
        .where(
          (s) =>
              s.subjectName != widget.subject.subjectName &&
              s.type == 'list' &&
              s.subMateri.isNotEmpty,
        )
        .toList();

    final externalGroups = (widget.allAvailableGroups ?? [])
        .where(
          (g) =>
              !g.allList
                  .expand((sec) => sec.items)
                  .any((s) => identical(s, widget.subject)) &&
              g.allList
                  .expand((sec) => sec.items)
                  .any((s) => s.type == 'list' && s.subMateri.isNotEmpty),
        )
        .toList();

    if (otherSubjects.isEmpty && externalGroups.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => BasePopupDialog(
          title: const Text(
            'Pilih Item untuk Dimonitor',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          content: const Padding(
            padding: EdgeInsets.all(20.0),
            child: Text('Tidak ada card list lain yang tersedia.'),
          ),
        ),
      );
      return;
    }

    if (otherSubjects.isEmpty && externalGroups.isNotEmpty) {
      _showPickExternalGroupDialog(externalGroups, targetList);
      return;
    }

    MoveTargetPickerDialog.showGrouped<DailySubject>(
      context: context,
      title: 'Pilih Card untuk Dimonitor',
      themeColor: Colors.indigo,
      items: otherSubjects,
      sectionOf: (s) => s.section,
      itemTitle: (s) => s.subjectName,
      itemSubtitle: (s) => '${s.subMateri.length} item',
      itemIconEmoji: (s) => s.icon,
      bottomActionBuilder: externalGroups.isEmpty
          ? null
          : (dialogCtx) => InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  Navigator.pop(dialogCtx);
                  _showPickExternalGroupDialog(externalGroups, targetList);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.indigo.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.indigo.withValues(alpha: 0.25),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.folder_shared_outlined,
                        color: Colors.indigo,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Pilih dari Group Checklist Lain',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Colors.indigo,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: Colors.indigo,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
      onSelect: (selectedSubject) {
        _showPickMonitorItemFromSubjectDialog(selectedSubject, targetList);
      },
    );
  }

  void _showPickExternalGroupDialog(
    List<ChecklistGroup> externalGroups,
    List<MonitorItemRef> targetList,
  ) {
    MoveTargetPickerDialog.showGrouped<ChecklistGroup>(
      context: context,
      title: 'Pilih Group Checklist',
      themeColor: Colors.indigo,
      items: externalGroups,
      sectionOf: (g) => g.sectionCategory,
      itemTitle: (g) => g.groupName,
      itemSubtitle: (g) =>
          '${g.allList.expand((sec) => sec.items).where((s) => s.type == 'list' && s.subMateri.isNotEmpty).length} card',
      itemIconEmoji: (g) => g.icon,
      sectionLabel: 'Pilih Seksi Group:',
      sectionCountSuffix: 'Group',
      onSelect: (selectedGroup) {
        final groupCards = selectedGroup.allList
            .expand((sec) => sec.items)
            .where((s) => s.type == 'list' && s.subMateri.isNotEmpty)
            .toList();
        MoveTargetPickerDialog.showGrouped<DailySubject>(
          context: context,
          title: 'Pilih Card (${selectedGroup.groupName})',
          themeColor: Colors.indigo,
          items: groupCards,
          sectionOf: (s) => s.section,
          itemTitle: (s) => s.subjectName,
          itemSubtitle: (s) => '${s.subMateri.length} item',
          itemIconEmoji: (s) => s.icon,
          onSelect: (selectedSubject) {
            _showPickMonitorItemFromSubjectDialog(
              selectedSubject,
              targetList,
              sourceGroup: selectedGroup,
            );
          },
        );
      },
    );
  }

  void _showPickMonitorItemFromSubjectDialog(
    DailySubject selectedSubject,
    List<MonitorItemRef> targetList, {
    ChecklistGroup? sourceGroup,
  }) {
    List<({SubSubjectItem item, int depth})> flattenWithDepth(
      List<SubSubjectItem> list, [
      int depth = 0,
    ]) {
      final result = <({SubSubjectItem item, int depth})>[];
      for (final item in list) {
        result.add((item: item, depth: depth));
        if (item.subMateri.isNotEmpty) {
          result.addAll(flattenWithDepth(item.subMateri, depth + 1));
        }
      }
      return result;
    }

    final flatItems = flattenWithDepth(selectedSubject.subMateri);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return BasePopupDialog(
            title: Text(
              'Pilih Item (${selectedSubject.subjectName})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            themeColor: Colors.indigo,
            titleColor: Colors.white,
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: flatItems.length,
                itemBuilder: (context, idx) {
                  final entry = flatItems[idx];
                  final it = entry.item;
                  final depth = entry.depth;
                  final alreadyAdded = targetList.any(
                    (m) =>
                        !m.isGroupParent &&
                        (m.sourceGroupId ?? '') == (sourceGroup?.id ?? '') &&
                        m.sourceSubjectName == selectedSubject.subjectName &&
                        m.sourceItemId == it.id,
                  );

                  String? numericInfo;
                  if (it.itemType == 'progress') {
                    numericInfo = 'Progress: ${it.currentValue} / ${it.targetValue}';
                  } else if (it.itemType == 'countdown') {
                    numericInfo = 'Hitung Mundur: ${it.currentValue} / ${it.targetValue}';
                  }

                  final bool isCompleted =
                      it.progress == 'selesai' ||
                      (it.itemType == 'progress' &&
                          it.targetValue > 0 &&
                          it.currentValue >= it.targetValue) ||
                      (it.itemType == 'countdown' && it.currentValue <= 0);

                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.only(
                      left: 16.0 + (depth * 18.0),
                      right: 12.0,
                    ),
                    leading: depth > 0
                        ? const Icon(
                            Icons.subdirectory_arrow_right,
                            size: 16,
                            color: Colors.grey,
                          )
                        : null,
                    title: Text(
                      it.subjectName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: depth == 0 ? FontWeight.w600 : FontWeight.normal,
                        decoration: isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: isCompleted ? Colors.grey : null,
                      ),
                    ),
                    subtitle: numericInfo != null
                        ? Text(
                            numericInfo,
                            style: TextStyle(
                              fontSize: 11,
                              color: it.itemType == 'progress'
                                  ? Colors.teal
                                  : Colors.deepOrange,
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        : null,
                    trailing: alreadyAdded
                        ? const Icon(
                            Icons.check_circle,
                            color: Colors.teal,
                            size: 20,
                          )
                        : const Icon(
                            Icons.add_circle_outline,
                            color: Colors.indigo,
                            size: 20,
                          ),
                    onTap: () {
                      setState(() {
                        if (alreadyAdded) {
                          targetList.removeWhere(
                            (m) =>
                                !m.isGroupParent &&
                                (m.sourceGroupId ?? '') ==
                                    (sourceGroup?.id ?? '') &&
                                m.sourceSubjectName ==
                                    selectedSubject.subjectName &&
                                m.sourceItemId == it.id,
                          );
                        } else {
                          targetList.add(
                            MonitorItemRef(
                              sourceSubjectName: selectedSubject.subjectName,
                              sourceItemId: it.id,
                              sourceGroupId: sourceGroup?.id,
                              sourceGroupName: sourceGroup?.groupName,
                            ),
                          );
                        }
                      });
                      setDialogState(() {});
                      widget.onDataChanged();
                    },
                  );
                },
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Selesai'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void showEditNameDialogView(SubSubjectItem item) {
    showDialog(
      context: context,
      builder: (context) => EditItemRelationsDialog(
        item: item,
        currentSubject: widget.subject,
        allAvailableSubjects: widget.allAvailableSubjects,
        allAvailableGroups: widget.allAvailableGroups,
        getAllItemsFlattened: getAllItemsFlattened,
        onConfirm:
            ({
              required item,
              required newName,
              required linkedSubjectId,
              required linkedSubjectName,
              required accumulatorItemId,
              required accumulatorItemName,
              required linkedExternalCardName,
              required linkedExternalItemId,
              required linkedExternalItemName,
              required parsedCurrent,
              required parsedTarget,
              required selectedExternalCard,
              required textColor,
            }) {
              void applyTextColorRecursive(SubSubjectItem target, int? color) {
                target.textColor = color;
                for (final child in target.subMateri) {
                  applyTextColorRecursive(child, color);
                }
              }

              applyTextColorRecursive(item, textColor);
              updateItemNameAndRelationsData(
                item: item,
                newName: newName,
                linkedSubjectId: linkedSubjectId,
                linkedSubjectName: linkedSubjectName,
                accumulatorItemId: accumulatorItemId,
                accumulatorItemName: accumulatorItemName,
                linkedExternalCardName: linkedExternalCardName,
                linkedExternalItemId: linkedExternalItemId,
                linkedExternalItemName: linkedExternalItemName,
                parsedCurrent: parsedCurrent,
                parsedTarget: parsedTarget,
                selectedExternalCard: selectedExternalCard,
              );
            },
      ),
    );
  }

  void showMoveSelectedItemsDialogView(List<SubSubjectItem> allFlattened) {
    List<ChecklistSection>? currentSections;
    if (widget.allAvailableGroups != null) {
      for (final group in widget.allAvailableGroups!) {
        if (group.allList.any((sec) => sec.items.contains(widget.subject))) {
          currentSections = group.allList;
          break;
        }
      }
    }
    showDialog(
      context: context,
      builder: (context) => MoveSelectedItemsDialog(
        allFlattened: allFlattened,
        selectedItems: selectedItems,
        currentSubject: widget.subject,
        allAvailableSubjects: widget.allAvailableSubjects,
        sections: currentSections,
        onMoveToTarget: ({targetParent}) {
          moveSelectedItemsToTarget(targetParent: targetParent);
        },
        onMoveMonitorToTarget: (targetParent) {
          setState(() {
            final movedRefs = <MonitorItemRef>[];
            void extractSelected(List<MonitorItemRef> list) {
              list.removeWhere((ref) {
                if (!ref.isGroupParent) {
                  final resolved = _resolveMonitorRef(ref);
                  if (resolved != null &&
                      selectedItems.contains(resolved.item)) {
                    movedRefs.add(ref);
                    return true;
                  }
                } else {
                  extractSelected(ref.children);
                }
                return false;
              });
            }

            extractSelected(widget.subject.monitorItems);
            if (targetParent != null) {
              targetParent.children.addAll(movedRefs);
              targetParent.isExpanded = true;
            } else {
              widget.subject.monitorItems.addAll(movedRefs);
            }
            selectedItems.clear();
          });
          widget.onDataChanged();
        },
        onMoveToOtherSubject: (targetSubject) {
          moveSelectedItemsToOtherSubject(targetSubject);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Berhasil memindahkan item ke kotak "${targetSubject.subjectName}"',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
    );
  }
  // =========================================================================

  String? _resolveExternalAccumulationText(SubSubjectItem item) {
    if (item.linkedExternalCardName == null) return null;
    if (item.linkedExternalItemId == null && item.linkedExternalItemName == null) {
      return null;
    }

    final targetSubject = widget.allAvailableSubjects.firstWhere(
      (sub) => sub.subjectName == item.linkedExternalCardName,
      orElse: () =>
          DailySubject(subjectName: '', progress: 'belum', subMateri: []),
    );
    if (targetSubject.subjectName.isEmpty) return null;

    final List<SubSubjectItem> flattened = [];
    getAllItemsFlattened(targetSubject.subMateri, flattened);

    final targetItem = flattened.firstWhere(
      (el) {
        if (item.linkedExternalItemId != null &&
            item.linkedExternalItemId!.isNotEmpty) {
          return el.id == item.linkedExternalItemId;
        }
        return el.subjectName == item.linkedExternalItemName;
      },
      orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
    );

    if (targetItem.subjectName.isEmpty) return null;
    return '(${_formatNumber(targetItem.currentValue)}/${_formatNumber(targetItem.targetValue)})';
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    List<SubSubjectItem> allFlattened = [];
    getAllItemsFlattened(widget.subject.subMateri, allFlattened);

    bool isAllSelected =
        allFlattened.isNotEmpty &&
        allFlattened.every((i) => selectedItems.contains(i));
    List<SubSubjectItem> finishedItems = allFlattened
        .where((i) => i.progress == 'selesai')
        .toList();
    bool isAllFinishedSelected =
        finishedItems.isNotEmpty &&
        finishedItems.every((i) => selectedItems.contains(i));

    return BasePopupDialog(
      themeColor: Color(widget.subject.backgroundColor),
      titleColor: Color(widget.subject.textColor),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: InkWell(
              onTap: showEditSubjectNameDialogView,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 4.0,
                  horizontal: 2.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${widget.subject.subjectName} ',
                            style: TextStyle(
                              color: Color(widget.subject.textColor),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (widget.subject.isDateActive &&
                              widget.subject.date != null)
                            ...DailySubject.buildColoredDateSpans(
                              widget.subject,
                              inHeader: true,
                            ),
                        ],
                      ),
                    ),
                    if (widget.subject.type == 'note' &&
                        notePages.length > 1) ...[
                      const SizedBox(height: 2),
                      Text(
                        currentNotePage < notePageTitles.length
                            ? notePageTitles[currentNotePage]
                            : 'Halaman ${currentNotePage + 1}',
                        style: TextStyle(
                          color: Color(
                            widget.subject.textColor,
                          ).withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ] else if (widget.subject.type != 'note' &&
                        itemPages.length > 1) ...[
                      const SizedBox(height: 2),
                      Text(
                        currentItemPage < itemPageTitles.length
                            ? itemPageTitles[currentItemPage]
                            : 'Halaman ${currentItemPage + 1}',
                        style: TextStyle(
                          color: Color(
                            widget.subject.textColor,
                          ).withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.subject.type == 'note') ...[
                AppPopupMenuButton<String>(
                  icon: Icons.more_vert,
                  iconColor:
                      Color(widget.subject.backgroundColor).computeLuminance() >
                          0.5
                      ? Colors.black87
                      : Colors.white,
                  iconSize: 22,
                  tooltip: 'Opsi Catatan',
                  items: [
                    AppPopupMenuItemData<String>(
                      value: 'toggle_view',
                      label: isNoteViewMode
                          ? 'Edit Catatan'
                          : 'Pratinjau Catatan',
                      icon: isNoteViewMode
                          ? Icons.edit
                          : Icons.chrome_reader_mode,
                      color: Colors.blueGrey,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'toggle_md',
                      label: isMarkdownEnabled
                          ? 'Markdown: Aktif'
                          : 'Markdown: Nonaktif',
                      icon: isMarkdownEnabled
                          ? Icons.toggle_on
                          : Icons.toggle_off_outlined,
                      color: isMarkdownEnabled ? Colors.teal : Colors.grey,
                      showDividerBefore: true,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'add_page',
                      label: 'Tambah Halaman',
                      icon: Icons.note_add_outlined,
                      color: Colors.indigo,
                      showDividerBefore: true,
                    ),
                    if (notePages.length > 1) ...[
                      const AppPopupMenuItemData<String>(
                        value: 'rename_page',
                        label: 'Ubah Judul Halaman',
                        icon: Icons.edit_outlined,
                        color: Colors.teal,
                      ),
                      const AppPopupMenuItemData<String>(
                        value: 'delete_page',
                        label: 'Hapus Halaman Ini',
                        icon: Icons.delete_outline,
                        isDestructive: true,
                      ),
                    ],
                    const AppPopupMenuItemData<String>(
                      value: 'change_color',
                      label: 'Ganti Warna',
                      icon: Icons.palette,
                      color: Colors.deepOrange,
                      showDividerBefore: true,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'switch_to_list',
                      label: 'Ke Mode Daftar Item',
                      icon: Icons.checklist,
                      color: Colors.blueGrey,
                    ),
                  ],
                  onSelected: (String value) async {
                    if (value == 'toggle_view') {
                      setState(() => isNoteViewMode = !isNoteViewMode);
                    } else if (value == 'toggle_md') {
                      toggleMarkdownEnabled();
                    } else if (value == 'add_page') {
                      addNewNotePage();
                    } else if (value == 'rename_page') {
                      final controller = TextEditingController(
                        text: currentNotePage < notePageTitles.length
                            ? notePageTitles[currentNotePage]
                            : 'Halaman ${currentNotePage + 1}',
                      );
                      final newTitle = await showDialog<String>(
                        context: context,
                        builder: (ctx) => BasePopupDialog(
                          themeColor: Color(widget.subject.backgroundColor),
                          titleColor: Color(widget.subject.textColor),
                          title: const Text(
                            'Ubah Judul Halaman',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          content: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: TextField(
                              controller: controller,
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'Masukkan judul halaman...',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          footer: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Batal'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, controller.text),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(
                                      widget.subject.backgroundColor,
                                    ),
                                    foregroundColor: Color(
                                      widget.subject.textColor,
                                    ),
                                  ),
                                  child: const Text('Simpan'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (newTitle != null) {
                        renameCurrentNotePage(newTitle);
                      }
                    } else if (value == 'delete_page') {
                      final confirmed = await ConfirmDialog.show(
                        context: context,
                        title: 'Hapus Halaman',
                        message:
                            'Apakah Anda yakin ingin menghapus halaman catatan ini secara permanen?',
                        confirmText: 'Hapus',
                      );
                      if (confirmed) {
                        deleteCurrentNotePage();
                      }
                    } else if (value == 'change_color') {
                      showDialog(
                        context: context,
                        builder: (ctx) => ChangeColorDialog(
                          subject: widget.subject,
                          onColorSaved: () {
                            setState(() {});
                            widget.onDataChanged();
                          },
                        ),
                      );
                    } else if (value == 'switch_to_list') {
                      setState(() {
                        widget.subject.type = 'list';
                      });
                      widget.onDataChanged();
                    }
                  },
                ),
              ],

              if (widget.subject.type != 'note')
                AppPopupMenuButton<String>(
                  icon: Icons.more_vert,
                  iconColor:
                      Color(widget.subject.backgroundColor).computeLuminance() >
                          0.5
                      ? Colors.black87
                      : Colors.white,
                  iconSize: 20,
                  tooltip: 'Opsi Halaman Daftar Item',
                  items: [
                    const AppPopupMenuItemData<String>(
                      value: 'add_root_item',
                      label: 'Tambah Sub-Materi Baru',
                      icon: Icons.add_rounded,
                      color: Colors.teal,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'paste_clipboard',
                      label: 'Tambah dari Clipboard',
                      icon: Icons.assignment_returned_outlined,
                      color: Colors.indigo,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'import_json',
                      label: 'Import dari JSON',
                      icon: Icons.code_rounded,
                      color: Colors.deepOrange,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'add_page',
                      label: 'Tambah Halaman',
                      icon: Icons.note_add_outlined,
                      color: Colors.indigo,
                      showDividerBefore: true,
                    ),
                    if (itemPages.length > 1) ...[
                      const AppPopupMenuItemData<String>(
                        value: 'rename_page',
                        label: 'Ubah Judul Halaman',
                        icon: Icons.edit_outlined,
                        color: Colors.teal,
                      ),
                      const AppPopupMenuItemData<String>(
                        value: 'delete_page',
                        label: 'Hapus Halaman Ini',
                        icon: Icons.delete_outline,
                        isDestructive: true,
                      ),
                    ],
                    const AppPopupMenuItemData<String>(
                      value: 'change_color',
                      label: 'Ganti Warna',
                      icon: Icons.palette,
                      color: Colors.deepOrange,
                      showDividerBefore: true,
                    ),
                    const AppPopupMenuItemData<String>(
                      value: 'switch_to_note',
                      label: 'Ke Mode Note',
                      icon: Icons.notes,
                      color: Colors.blueGrey,
                    ),
                  ],
                  onSelected: (value) async {
                    if (value == 'add_root_item') {
                      singleInputController.clear();
                      final added = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => BasePopupDialog(
                          title: const Text(
                            'Tambah Sub-Materi Baru',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          themeColor: Colors.teal,
                          titleColor: Colors.white,
                          content: Padding(
                            padding: const EdgeInsets.all(16),
                            child: TextField(
                              controller: singleInputController,
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'Masukkan nama sub-materi...',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onSubmitted: (_) => Navigator.pop(ctx, true),
                            ),
                          ),
                          footer: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Batal'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Tambah'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (added == true) {
                        addRootSubMateri();
                      }
                    } else if (value == 'paste_clipboard') {
                      pasteFromClipboardView();
                    } else if (value == 'import_json') {
                      showImportJsonDialogView();
                    } else if (value == 'add_page') {
                      addNewItemPage();
                    } else if (value == 'rename_page') {
                      final controller = TextEditingController(
                        text: currentItemPage < itemPageTitles.length
                            ? itemPageTitles[currentItemPage]
                            : 'Halaman ${currentItemPage + 1}',
                      );
                      final newTitle = await showDialog<String>(
                        context: context,
                        builder: (ctx) => BasePopupDialog(
                          themeColor: Color(widget.subject.backgroundColor),
                          titleColor: Color(widget.subject.textColor),
                          title: const Text(
                            'Ubah Judul Halaman',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          content: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: TextField(
                              controller: controller,
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'Masukkan judul halaman...',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          footer: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Batal'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, controller.text),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(
                                      widget.subject.backgroundColor,
                                    ),
                                    foregroundColor: Color(
                                      widget.subject.textColor,
                                    ),
                                  ),
                                  child: const Text('Simpan'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (newTitle != null) {
                        renameCurrentItemPage(newTitle);
                      }
                    } else if (value == 'delete_page') {
                      final confirmed = await ConfirmDialog.show(
                        context: context,
                        title: 'Hapus Halaman',
                        message:
                            'Apakah Anda yakin ingin menghapus halaman daftar item ini secara permanen?',
                        confirmText: 'Hapus',
                      );
                      if (confirmed) {
                        deleteCurrentItemPage();
                      }
                    } else if (value == 'change_color') {
                      showDialog(
                        context: context,
                        builder: (ctx) => ChangeColorDialog(
                          subject: widget.subject,
                          onColorSaved: () {
                            setState(() {});
                            widget.onDataChanged();
                          },
                        ),
                      );
                    } else if (value == 'switch_to_note') {
                      setState(() {
                        widget.subject.type = 'note';
                        showControlPanel = false;
                      });
                      widget.onDataChanged();
                    }
                  },
                ),

              if (widget.subject.type == 'note' && isNoteModified)
                IconButton(
                  icon: const Icon(
                    Icons.save_as,
                    color: Colors.amberAccent,
                    size: 24,
                  ),
                  onPressed: () {
                    saveManualNote();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('📝 Catatan disimpan!'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),

              if (widget.subject.type != 'note')
                IconButton(
                  icon: Icon(
                    showControlPanel ? Icons.tune : Icons.tune_outlined,
                    color: showControlPanel
                        ? Colors.amberAccent
                        : (Color(widget.subject.backgroundColor).computeLuminance() > 0.5
                            ? Colors.black87
                            : Colors.white),
                    size: 20,
                  ),
                  onPressed: () =>
                      setState(() => showControlPanel = !showControlPanel),
                ),
            ],
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: showControlPanel
                ? ChecklistControlPanel(
                    subject: widget.subject,
                    singleInputController: singleInputController,
                    onAddRootItem: addRootSubMateri,
                    onPasteFromClipboard: pasteFromClipboardView,
                    onDateActiveChanged: (val) {
                      setState(() {
                        widget.subject.isDateActive = val;
                        if (val && (widget.subject.date ?? '').isEmpty) {
                          final now = DateTime.now();
                          widget.subject.date =
                              "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
                        }
                      });
                      widget.onDataChanged();
                    },
                    onDateTypeChanged: (val) {
                      if (val != null) {
                        setState(() {
                          widget.subject.dateType = val;
                          if (val == 'range' &&
                              (widget.subject.endDate ?? '').isEmpty) {
                            final besok = DateTime.now().add(
                              const Duration(days: 1),
                            );
                            widget.subject.endDate =
                                "${besok.year}-${besok.month.toString().padLeft(2, '0')}-${besok.day.toString().padLeft(2, '0')}";
                          }
                        });
                        widget.onDataChanged();
                      }
                    },
                    onSelectStartDate: () => selectSubjectDatePicker(false),
                    onSelectEndDate: () => selectSubjectDatePicker(true),
                    isEditMode: isEditMode,
                    isAllSelected: isAllSelected,
                    onSelectAllChanged: (checked) {
                      setState(() {
                        selectedItems.clear();
                        if (checked == true) selectedItems.addAll(allFlattened);
                      });
                    },
                    isAllFinishedSelected: isAllFinishedSelected,
                    onSelectAllFinishedChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          for (var i in finishedItems) {
                            if (!selectedItems.contains(i))
                              selectedItems.add(i);
                          }
                        } else {
                          selectedItems.removeWhere(
                            (i) => i.progress == 'selesai',
                          );
                        }
                      });
                    },
                    onMarkAllDone: markAllSubMateriAsDone,
                    hideFinishedItems: hideFinishedItems,
                    onToggleHideFinished: () =>
                        setState(() => hideFinishedItems = !hideFinishedItems),
                    defaultCardExpanded: widget.subject.defaultExpanded,
                    onDefaultExpandedPrefChanged:
                        toggleCardDefaultExpandedPreference,
                    onTriggerAllExpansion: expandOrCollapseAllMateri,
                    onImportJsonPressed: showImportJsonDialogView,
                    onToggleMonitorMode: (val) {
                      setState(() {
                        widget.subject.isMonitorMode = val;
                        if (val) {
                          isEditMode = false;
                        }
                      });
                      widget.onDataChanged();
                    },
                    onToggleDailyTracker: (val) {
                      setState(() {
                        widget.subject.isDailyTrackerEnabled = val;
                        if (val && !widget.subject.isDateActive) {
                          widget.subject.isDateActive = true;
                          if ((widget.subject.date ?? '').isEmpty) {
                            final now = DateTime.now();
                            widget.subject.date =
                                "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
                          }
                        }
                      });
                      widget.onDataChanged();
                    },
                  )
                : const SizedBox.shrink(),
          ),
          Flexible(
            child: widget.subject.type == 'note'
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.subject.linkedNoteId != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isLinkedNoteMissing
                                ? Colors.amber.withValues(alpha: 0.15)
                                : Color(widget.subject.backgroundColor)
                                    .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isLinkedNoteMissing
                                  ? Colors.amber
                                  : Color(widget.subject.backgroundColor)
                                      .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isLinkedNoteMissing
                                    ? Icons.warning_amber_rounded
                                    : Icons.link,
                                size: 16,
                                color: isLinkedNoteMissing
                                    ? Colors.amber[800]
                                    : Color(widget.subject.backgroundColor),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isLinkedNoteMissing
                                      ? 'Note terhubung tidak ditemukan (${widget.subject.linkedNoteTitle ?? '-'})'
                                      : 'Terhubung: ${widget.subject.linkedNoteGroupName ?? ''} • ${widget.subject.linkedNoteTitle?.isNotEmpty == true ? widget.subject.linkedNoteTitle! : '(Tanpa Judul)'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: isLinkedNoteMissing
                                        ? Colors.amber[900]
                                        : null,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSyncingLinkedNote)
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              if (linkedNoteModel != null)
                                InkWell(
                                  onTap: showLinkedBackContentDialog,
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.flip_to_back,
                                      size: 16,
                                      color: Color(
                                        widget.subject.backgroundColor,
                                      ),
                                    ),
                                  ),
                                ),
                              if (linkedNoteController != null &&
                                  (linkedNoteModel?.type == 'field' ||
                                      linkedNoteGroup?.type == 'field' ||
                                      linkedFieldKeys.isNotEmpty))
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      isLinkedCopyMode = !isLinkedCopyMode;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(4),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: isLinkedCopyMode
                                          ? Color(
                                              widget.subject.backgroundColor,
                                            ).withValues(alpha: 0.2)
                                          : null,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Icon(
                                      Icons.content_copy,
                                      size: 16,
                                      color: isLinkedCopyMode
                                          ? Color(
                                              widget.subject.backgroundColor,
                                            )
                                          : Colors.grey[700],
                                    ),
                                  ),
                                ),
                              InkWell(
                                onTap: linkToNote,
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    'Ganti',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(
                                        widget.subject.backgroundColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: unlinkNote,
                                borderRadius: BorderRadius.circular(4),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.link_off,
                                    size: 16,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Flexible(
                        child: (widget.subject.linkedNoteId != null &&
                                linkedNoteController != null &&
                                (linkedNoteModel?.type == 'field' ||
                                    linkedNoteGroup?.type == 'field' ||
                                    linkedFieldKeys.isNotEmpty))
                            ? SizedBox(
                                height: (MediaQuery.of(context).size.height -
                                        MediaQuery.of(context)
                                            .viewInsets
                                            .bottom) *
                                    0.52,
                                child: NoteTableDataView(
                                  controller: linkedNoteController!,
                                  currentFieldKeys: linkedFieldKeys,
                                  currentFieldTypes: linkedFieldTypes,
                                  tableRows: linkedTableRows,
                                  formControllers: linkedFormControllers,
                                  sortColumnIndex: linkedSortColumnIndex,
                                  isAscending: linkedIsAscending,
                                  isViewMode: isNoteViewMode,
                                  isCopyMode: isLinkedCopyMode,
                                  onSortChanged: (colIdx, asc) {
                                    setState(() {
                                      linkedSortColumnIndex = colIdx;
                                      linkedIsAscending = asc;
                                    });
                                  },
                                  onChanged: () {
                                    setState(() {});
                                    syncLinkedFieldNoteToStorage();
                                  },
                                ),
                              )
                            : ChecklistNoteView(
                                noteController: noteController,
                                isMarkdownEnabled: isMarkdownEnabled,
                                isViewMode: isNoteViewMode,
                                onChanged: (text) {
                                  // Modifikasi pelacakan perubahan teks agar sensitif terhadap halaman aktif saat ini
                                  final String orig = notePages.isNotEmpty
                                      ? notePages[currentNotePage]
                                      : '';
                                  setState(() => isNoteModified = text != orig);
                                },
                              ),
                      ),
                    ],
                  )
                : (widget.subject.isMonitorMode
                      ? _buildMonitorListView()
                      : (widget.subject.subMateri.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24.0),
                                child: Text('Tidak ada item sub materi.'),
                              )
                            : isEditMode
                                ? ReorderableListView.builder(
                                    shrinkWrap: true,
                                    buildDefaultDragHandles: false,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    itemCount: widget.subject.subMateri.length,
                                    footer: (!hideFinishedItems &&
                                            widget.subject.subMateri.any(
                                              (i) => i.progress == 'selesai',
                                            ))
                                        ? Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 8.0,
                                                  horizontal: 16.0,
                                                ),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  onTap: () => setState(
                                                    () => _showFinishedItems =
                                                        !_showFinishedItems,
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      vertical: 4.0,
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        const Expanded(
                                                          child: Divider(
                                                            thickness: 1.5,
                                                            color: Colors.green,
                                                          ),
                                                        ),
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 10.0,
                                                          ),
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Text(
                                                                'List Telah Selesai (${widget.subject.subMateri.where((i) => i.progress == 'selesai').length})',
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Colors
                                                                      .green,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Icon(
                                                                _showFinishedItems
                                                                    ? Icons
                                                                          .keyboard_arrow_down_rounded
                                                                    : Icons
                                                                          .keyboard_arrow_right_rounded,
                                                                size: 18,
                                                                color: Colors
                                                                    .green,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        const Expanded(
                                                          child: Divider(
                                                            thickness: 1.5,
                                                            color: Colors.green,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              if (_showFinishedItems)
                                                ...List.generate(
                                                  widget
                                                      .subject
                                                      .subMateri
                                                      .length,
                                                  (index) {
                                                    final item = widget
                                                        .subject
                                                        .subMateri[index];
                                                    if (item.progress !=
                                                        'selesai') {
                                                      return const SizedBox
                                                          .shrink();
                                                    }
                                                    return ChecklistTreeView(
                                                      item: item,
                                                      depth: 0,
                                                      isEditMode: isEditMode,
                                                      selectedItems:
                                                          selectedItems,
                                                      highlightedItem:
                                                          highlightedItem,
                                                      isFirst: index == 0,
                                                      isLast: index ==
                                                          widget
                                                                  .subject
                                                                  .subMateri
                                                                  .length -
                                                              1,
                                                      resolvePrerequisitePercentage:
                                                          _resolvePrerequisitePercentage,
                                                      onSelectItem:
                                                          (target, add) =>
                                                              setState(
                                                        () => add
                                                            ? selectedItems.add(
                                                                target,
                                                              )
                                                            : selectedItems
                                                                .remove(target),
                                                      ),
                                                      onMoveOrder:
                                                          moveItemOrder,
                                                      onEditName:
                                                          (targetItem) =>
                                                              showEditNameDialogView(
                                                        targetItem,
                                                      ),
                                                      onLongPressToggle: () =>
                                                          setState(() {
                                                        isEditMode =
                                                            !isEditMode;
                                                        selectedItems.clear();
                                                      }),
                                                      onCheckStatusChanged:
                                                          handleCheckStatusChanged,
                                                      onTapToggleStatus:
                                                          handleTapToggleStatusView,
                                                      onAddChild:
                                                          (targetItem) =>
                                                              addChildSubMateriDialogView(
                                                        targetItem,
                                                      ),
                                                      onDeleteItem:
                                                          (targetItem) =>
                                                              deleteSingleSubMateriView(
                                                        targetItem,
                                                      ),
                                                      onToggleItemType:
                                                          handleToggleItemTypeView,
                                                      onUpdateProgressValue:
                                                          showUpdateProgressValueDialogView,
                                                      sessionFilledProgressValues:
                                                          _sessionFilledProgressValues,
                                                      onToggleDisable:
                                                          handleToggleDisableItem,
                                                      onToggleExpansion:
                                                          toggleItemExpansion,
                                                      resolveExternalAccumulationText:
                                                          _resolveExternalAccumulationText,
                                                    );
                                                  },
                                                ),
                                            ],
                                          )
                                        : null,
                                    onReorder: (oldIndex, newIndex) =>
                                        _reorderSubMateriList(
                                      widget.subject.subMateri,
                                      oldIndex,
                                      newIndex,
                                    ),
                                    itemBuilder: (context, index) {
                                      final item =
                                          widget.subject.subMateri[index];
                                      if (item.progress == 'selesai') {
                                        return SizedBox.shrink(
                                          key: ValueKey(item),
                                        );
                                      }
                                      return KeyedSubtree(
                                        key: ValueKey(item),
                                        child: ChecklistTreeView(
                                          item: item,
                                          depth: 0,
                                          isEditMode: isEditMode,
                                          selectedItems: selectedItems,
                                          highlightedItem: highlightedItem,
                                          isFirst: index == 0,
                                          isLast: index ==
                                              widget.subject.subMateri.length -
                                                  1,
                                          resolvePrerequisitePercentage:
                                              _resolvePrerequisitePercentage,
                                          onSelectItem: (target, add) =>
                                              setState(
                                            () => add
                                                ? selectedItems.add(target)
                                                : selectedItems.remove(target),
                                          ),
                                          onMoveOrder: moveItemOrder,
                                          dragIndex: index,
                                          onReorderChildren:
                                              _reorderSubMateriList,
                                          onEditName: (targetItem) =>
                                              showEditNameDialogView(
                                            targetItem,
                                          ),
                                          onLongPressToggle: () => setState(() {
                                            isEditMode = !isEditMode;
                                            selectedItems.clear();
                                          }),
                                          onCheckStatusChanged:
                                              handleCheckStatusChanged,
                                          onTapToggleStatus:
                                              handleTapToggleStatusView,
                                          onAddChild: (targetItem) =>
                                              addChildSubMateriDialogView(
                                            targetItem,
                                          ),
                                          onDeleteItem: (targetItem) =>
                                              deleteSingleSubMateriView(
                                            targetItem,
                                          ),
                                          onToggleItemType:
                                              handleToggleItemTypeView,
                                          onUpdateProgressValue:
                                              showUpdateProgressValueDialogView,
                                          sessionFilledProgressValues:
                                              sessionFilledProgressValues,
                                          onToggleDisable: (targetItem) {
                                            setState(() {
                                              targetItem.isDisabled =
                                                  !targetItem.isDisabled;
                                            });
                                            updateSubjectOverallProgress();
                                            widget.onDataChanged();
                                          },
                                          onToggleExpansion: (targetItem) {
                                            setState(() {
                                              targetItem.isExpanded =
                                                  !targetItem.isExpanded;
                                            });
                                            widget.onDataChanged();
                                          },
                                        ),
                                      );
                                    },
                                  )
                                : ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 4,
                          ),
                          children: [
                            ...List.generate(widget.subject.subMateri.length, (
                              index,
                            ) {
                              final item = widget.subject.subMateri[index];
                              if (item.progress == 'selesai')
                                return const SizedBox.shrink();
                              return ChecklistTreeView(
                                item: item,
                                depth: 0,
                                isEditMode: isEditMode,
                                selectedItems: selectedItems,
                                highlightedItem: highlightedItem,
                                isFirst: index == 0,
                                isLast:
                                    index ==
                                    widget.subject.subMateri.length - 1,
                                resolvePrerequisitePercentage:
                                    _resolvePrerequisitePercentage,
                                onSelectItem: (target, add) => setState(
                                  () => add
                                      ? selectedItems.add(target)
                                      : selectedItems.remove(target),
                                ),
                                onMoveOrder: moveItemOrder,
                                onEditName: (targetItem) =>
                                    showEditNameDialogView(targetItem),
                                onLongPressToggle: () => setState(() {
                                  isEditMode = !isEditMode;
                                  selectedItems.clear();
                                }),
                                onCheckStatusChanged: handleCheckStatusChanged,
                                onTapToggleStatus: handleTapToggleStatusView,
                                onAddChild: (targetItem) =>
                                    addChildSubMateriDialogView(targetItem),
                                onDeleteItem: (targetItem) =>
                                    deleteSingleSubMateriView(targetItem),
                                onToggleItemType: handleToggleItemTypeView,
            onResetScheduleChanged: (_) {
              setState(() {});
              widget.onDataChanged();
            },
                                onUpdateProgressValue:
                                    showUpdateProgressValueDialogView,
                                sessionFilledProgressValues:
                                    _sessionFilledProgressValues,
                                onToggleDisable: handleToggleDisableItem,
                                onToggleExpansion: toggleItemExpansion,
                                resolveExternalAccumulationText:
                                    _resolveExternalAccumulationText,
                              );
                            }),
                            if (!hideFinishedItems &&
                                widget.subject.subMateri.any(
                                  (i) => i.progress == 'selesai',
                                ))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                  horizontal: 16.0,
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => setState(
                                    () => _showFinishedItems =
                                        !_showFinishedItems,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4.0,
                                    ),
                                    child: Row(
                                      children: [
                                        const Expanded(
                                          child: Divider(
                                            thickness: 1.5,
                                            color: Colors.green,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10.0,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'List Telah Selesai (${widget.subject.subMateri.where((i) => i.progress == 'selesai').length})',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                _showFinishedItems
                                                    ? Icons
                                                          .keyboard_arrow_down_rounded
                                                    : Icons
                                                          .keyboard_arrow_right_rounded,
                                                size: 18,
                                                color: Colors.green,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Expanded(
                                          child: Divider(
                                            thickness: 1.5,
                                            color: Colors.green,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            if (!hideFinishedItems && _showFinishedItems)
                              ...List.generate(
                                widget.subject.subMateri.length,
                                (index) {
                                  final item = widget.subject.subMateri[index];
                                  if (item.progress != 'selesai')
                                    return const SizedBox.shrink();
                                  return ChecklistTreeView(
                                    item: item,
                                    depth: 0,
                                    isEditMode: isEditMode,
                                    selectedItems: selectedItems,
                                    highlightedItem: highlightedItem,
                                    isFirst: index == 0,
                                    isLast:
                                        index ==
                                        widget.subject.subMateri.length - 1,
                                    resolvePrerequisitePercentage:
                                        _resolvePrerequisitePercentage,
                                    onSelectItem: (target, add) => setState(
                                      () => add
                                          ? selectedItems.add(target)
                                          : selectedItems.remove(target),
                                    ),
                                    onMoveOrder: moveItemOrder,
                                    onEditName: (targetItem) =>
                                        showEditNameDialogView(targetItem),
                                    onLongPressToggle: () => setState(() {
                                      isEditMode = !isEditMode;
                                      selectedItems.clear();
                                    }),
                                    onCheckStatusChanged:
                                        handleCheckStatusChanged,
                                    onTapToggleStatus:
                                        handleTapToggleStatusView,
                                    onAddChild: (targetItem) =>
                                        addChildSubMateriDialogView(targetItem),
                                    onDeleteItem: (targetItem) =>
                                        deleteSingleSubMateriView(targetItem),
                                    onToggleItemType: handleToggleItemTypeView,
            onResetScheduleChanged: (_) {
              setState(() {});
              widget.onDataChanged();
            },
                                    onUpdateProgressValue:
                                        showUpdateProgressValueDialogView,
                                    sessionFilledProgressValues:
                                        _sessionFilledProgressValues,
                                    onToggleDisable: handleToggleDisableItem,
                                    onToggleExpansion: toggleItemExpansion,
                                    resolveExternalAccumulationText:
                                        _resolveExternalAccumulationText,
                                  );
                                },
                              ),
                          ],
                        ))),
          ),
        ],
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (isEditMode) ...[
              Text(
                '${selectedItems.length} Terpilih',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
              Row(
                children: [
                  ButtonTheme(
                    child: ElevatedButton.icon(
                      onPressed: selectedItems.isEmpty
                          ? null
                          : () => showMoveSelectedItemsDialogView(allFlattened),
                      icon: const Icon(
                        Icons.drive_file_move,
                        color: Colors.white,
                        size: 16,
                      ),
                      label: const Text(
                        'Pindah',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue[700],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton.icon(
                    onPressed: selectedItems.isEmpty
                        ? null
                        : () async {
                            bool confirm = await showConfirmDialogView(
                              title: 'Hapus Masal',
                              content: 'Hapus seluruh item terpilih?',
                            );
                            if (confirm) {
                              setState(() {
                                for (var i in selectedItems) {
                                  deleteItemFromTree(
                                    widget.subject.subMateri,
                                    i,
                                  );
                                }
                                selectedItems.clear();
                              });
                              updateSubjectOverallProgress();
                              widget.onDataChanged();
                            }
                          },
                    icon: const Icon(
                      Icons.delete_sweep,
                      color: Colors.white,
                      size: 16,
                    ),
                    label: const Text(
                      'Hapus Masal',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  if (undoStack.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.undo, color: Colors.blueGrey),
                      onPressed: executeUndo,
                    ),
                  if (redoStack.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.redo, color: Colors.blueGrey),
                      onPressed: executeRedo,
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      bool confirm = await showConfirmDialogView(
                        title: 'Reset Progress',
                        content:
                            'Reset semua progress menjadi Belum Selesai? (List nonaktif akan diabaikan)',
                        themeColor: Colors.amber.shade700,
                      );
                      if (confirm) resetProgressData(false);
                    },
                    onLongPress: () async {
                      bool confirm = await showConfirmDialogView(
                        title: 'Reset Total Checklist',
                        content:
                            'Apakah Anda yakin ingin mereset seluruh progress DAN mengaktifkan kembali semua list yang dinonaktifkan (tanda silang)?',
                        themeColor: Colors.amber.shade700,
                      );
                      if (confirm) {
                        resetProgressData(true);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Seluruh list dan status dinonaktifkan berhasil di-reset total!',
                              ),
                              backgroundColor: Colors.deepOrange,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.0,
                        vertical: 8.0,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh, color: Colors.red, size: 18),
                          SizedBox(width: 4),
                          Text(
                            'Reset',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.subject.type == 'note' &&
                      widget.subject.linkedNoteId == null)
                    IconButton(
                      icon: Icon(
                        Icons.link,
                        color: Color(widget.subject.backgroundColor),
                        size: 20,
                      ),
                      tooltip: 'Hubungkan dengan Note',
                      onPressed: linkToNote,
                    ),
                  // TOMBOL PINDAH HALAMAN: Hanya dirender apabila total halaman > 1
                  if ((widget.subject.type == 'note' &&
                          notePages.length > 1) ||
                      (widget.subject.type != 'note' &&
                          itemPages.length > 1)) ...[
                    IconButton(
                      icon: Icon(
                        Icons.chevron_left,
                        color: Color(widget.subject.backgroundColor),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: widget.subject.type == 'note'
                          ? (currentNotePage > 0
                                ? () => switchNotePage(currentNotePage - 1)
                                : null)
                          : (currentItemPage > 0
                                ? () => switchItemPage(currentItemPage - 1)
                                : null),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0),
                      child: Text(
                        widget.subject.type == 'note'
                            ? '${currentNotePage + 1} / ${notePages.length}'
                            : '${currentItemPage + 1} / ${itemPages.length}',
                        style: TextStyle(
                          color: Color(widget.subject.backgroundColor),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.chevron_right,
                        color: Color(widget.subject.backgroundColor),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: widget.subject.type == 'note'
                          ? (currentNotePage < notePages.length - 1
                                ? () => switchNotePage(currentNotePage + 1)
                                : null)
                          : (currentItemPage < itemPages.length - 1
                                ? () => switchItemPage(currentItemPage + 1)
                                : null),
                    ),
                    const SizedBox(width: 10),
                  ],
                  ElevatedButton(
                    onPressed: () {
                      if (widget.onCustomClosePressed != null) {
                        widget.onCustomClosePressed!();
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(widget.subject.backgroundColor),
                    ),
                    child: Text(
                      'Tutup',
                      style: TextStyle(color: Color(widget.subject.textColor)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

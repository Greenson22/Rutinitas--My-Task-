import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/checklist/data/services/checklist_item_storage_service.dart';
import 'package:rutinitasku/features/checklist/presentation/checklist_detail_screen/widgets/folder_subject_picker_dialog.dart';
import '../../../data/models/daily_model.dart';

class MoveSelectedItemsDialog extends StatefulWidget {
  final List<SubSubjectItem> allFlattened;
  final List<SubSubjectItem> selectedItems;
  final DailySubject currentSubject;
  final List<DailySubject> allAvailableSubjects;
  final List<ChecklistSection>? sections;
  final Function({SubSubjectItem? targetParent}) onMoveToTarget;
  final void Function(MonitorItemRef? targetParent)? onMoveMonitorToTarget;
  final Function(DailySubject targetSubject) onMoveToOtherSubject;

  const MoveSelectedItemsDialog({
    super.key,
    required this.allFlattened,
    required this.selectedItems,
    required this.currentSubject,
    required this.allAvailableSubjects,
    this.sections,
    required this.onMoveToTarget,
    this.onMoveMonitorToTarget,
    required this.onMoveToOtherSubject,
  });

  @override
  State<MoveSelectedItemsDialog> createState() =>
      _MoveSelectedItemsDialogState();
}

class _MoveSelectedItemsDialogState extends State<MoveSelectedItemsDialog> {
  bool _isInternalMenuExpanded = false;
  ChecklistSection? _selectedSection;

  int _getItemDepth(SubSubjectItem target) {
    int findDepth(List<SubSubjectItem> list, int currentDepth) {
      for (final item in list) {
        if (item == target) return currentDepth;
        final found = findDepth(item.subMateri, currentDepth + 1);
        if (found != -1) return found;
      }
      return -1;
    }

    final d = findDepth(widget.currentSubject.subMateri, 0);
    return d < 0 ? 0 : d;
  }

  @override
  Widget build(BuildContext context) {
    final List<SubSubjectItem> validTargets = widget.allFlattened.where((item) {
      if (widget.selectedItems.contains(item)) return false;
      return !widget.selectedItems.any((selected) {
        bool isDescendant(SubSubjectItem parent, SubSubjectItem target) {
          if (parent.subMateri.contains(target)) return true;
          for (var child in parent.subMateri) {
            if (isDescendant(child, target)) return true;
          }
          return false;
        }

        return isDescendant(selected, item);
      });
    }).toList();

    final otherSubjects = widget.allAvailableSubjects
        .where(
          (s) =>
              s != widget.currentSubject &&
              (!widget.currentSubject.isMonitorMode || s.isMonitorMode),
        )
        .toList();

    final List<({MonitorItemRef ref, int depth})> monitorParentTargets = [];
    if (widget.currentSubject.isMonitorMode) {
      void collectMonitorParents(List<MonitorItemRef> list, int depth) {
        for (final ref in list) {
          if (ref.isGroupParent) {
            monitorParentTargets.add((ref: ref, depth: depth));
            collectMonitorParents(ref.children, depth + 1);
          }
        }
      }

      collectMonitorParents(widget.currentSubject.monitorItems, 0);
    }

    return BasePopupDialog(
      title: const Text(
        'Pindahkan Item Terpilih ke...',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
      themeColor: Colors.indigo,
      titleColor: Colors.white,
      content: Padding(
        padding: const EdgeInsets.all(14.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    _isInternalMenuExpanded = !_isInternalMenuExpanded;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8.0,
                    horizontal: 4.0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pindah Posisi (Internal List Saat Ini)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                          fontSize: 13,
                        ),
                      ),
                      Icon(
                        _isInternalMenuExpanded
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.keyboard_arrow_right_rounded,
                        color: Colors.indigo,
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: !_isInternalMenuExpanded
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 6),
                          _buildOptionCard(
                            leading: const Icon(
                              Icons.vertical_align_top_rounded,
                              color: Colors.indigo,
                              size: 20,
                            ),
                            title: 'Jadikan Item Utama (Root)',
                            trailing: const Icon(
                              Icons.drive_file_move_rounded,
                              color: Colors.indigo,
                              size: 20,
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              if (widget.currentSubject.isMonitorMode &&
                                  widget.onMoveMonitorToTarget != null) {
                                widget.onMoveMonitorToTarget!(null);
                              } else {
                                widget.onMoveToTarget(targetParent: null);
                              }
                            },
                          ),
                          if (widget.currentSubject.isMonitorMode)
                            for (final entry in monitorParentTargets) ...[
                              const SizedBox(height: 6),
                              Padding(
                                padding: EdgeInsets.only(
                                  left: entry.depth * 16.0,
                                ),
                                child: _buildOptionCard(
                                  leading: Icon(
                                    Icons.folder_outlined,
                                    color: entry.depth > 0
                                        ? Colors.indigo.shade300
                                        : Colors.indigo,
                                    size: 20,
                                  ),
                                  title: (entry.ref.parentTitle ?? '').isNotEmpty
                                      ? entry.ref.parentTitle!
                                      : 'Parent',
                                  trailing: const Icon(
                                    Icons.drive_file_move_rounded,
                                    color: Colors.indigo,
                                    size: 20,
                                  ),
                                  onTap: () {
                                    Navigator.pop(context);
                                    widget.onMoveMonitorToTarget?.call(
                                      entry.ref,
                                    );
                                  },
                                ),
                              ),
                            ]
                          else
                            for (final target in validTargets) ...[
                            const SizedBox(height: 6),
                            Padding(
                              padding: EdgeInsets.only(
                                left: _getItemDepth(target) * 16.0,
                              ),
                              child: _buildOptionCard(
                                leading: Icon(
                                  Icons.subdirectory_arrow_right_rounded,
                                  color: _getItemDepth(target) > 0
                                      ? Colors.indigo.shade300
                                      : Colors.indigo,
                                  size: 20,
                                ),
                                title: target.subjectName,
                                trailing: const Icon(
                                  Icons.drive_file_move_rounded,
                                  color: Colors.indigo,
                                  size: 20,
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  widget.onMoveToTarget(targetParent: target);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text(
                'Pindahkan ke Kotak List Lain:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.teal,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _pickTargetGroupAndSubject(context),
                icon: const Icon(Icons.drive_file_move_outlined, size: 18),
                label: const Text('Pilih Kotak Checklist (Group / Folder)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.teal[700],
                  side: BorderSide(color: Colors.teal[700]!),
                ),
              ),
              const SizedBox(height: 8),
              if (widget.sections != null && widget.sections!.isNotEmpty) ...[
                if (_selectedSection != null) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _selectedSection = null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 14,
                            color: Colors.teal,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Seksi: ${_selectedSection!.sectionName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final subj
                      in _selectedSection!.items
                          .where(
                            (s) =>
                                s != widget.currentSubject &&
                                (!widget.currentSubject.isMonitorMode ||
                                    s.isMonitorMode),
                          )
                          .toList()) ...[
                    _buildOptionCard(
                      leading: Text(
                        subj.icon.isEmpty ? '📁' : subj.icon,
                        style: const TextStyle(fontSize: 18),
                      ),
                      title: subj.subjectName,
                      trailing: const Icon(
                        Icons.drive_file_move_rounded,
                        color: Colors.teal,
                        size: 20,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onMoveToOtherSubject(subj);
                      },
                    ),
                    const SizedBox(height: 6),
                  ],
                ] else ...[
                  for (final sec in widget.sections!.where(
                    (s) => s.items.any(
                      (item) =>
                          item != widget.currentSubject &&
                          (!widget.currentSubject.isMonitorMode ||
                              item.isMonitorMode),
                    ),
                  )) ...[
                    _buildOptionCard(
                      leading: const Icon(
                        Icons.folder_copy_rounded,
                        color: Colors.teal,
                        size: 20,
                      ),
                      title: sec.sectionName,
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.teal,
                      ),
                      onTap: () => setState(() => _selectedSection = sec),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ] else if (otherSubjects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Tidak ada kotak list lain yang tersedia.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                )
              else
                for (int i = 0; i < otherSubjects.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _buildOptionCard(
                    leading: Text(
                      otherSubjects[i].icon.isEmpty
                          ? '📁'
                          : otherSubjects[i].icon,
                      style: const TextStyle(fontSize: 18),
                    ),
                    title: otherSubjects[i].subjectName,
                    trailing: const Icon(
                      Icons.drive_file_move_rounded,
                      color: Colors.teal,
                      size: 20,
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onMoveToOtherSubject(otherSubjects[i]);
                    },
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required Widget leading,
    required String title,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: leading,
        title: Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  Future<void> _pickTargetGroupAndSubject(BuildContext context) async {
    final storage = StorageService();
    final itemStorage = ChecklistItemStorageService();
    final baseDirSetting = await storage.getBaseDirSetting();
    final files = await storage.getAllChecklistGroups(baseDirSetting);

    final List<ChecklistGroup> allGroups = [];
    for (final file in files) {
      try {
        final raw = await storage.loadOrInitializeJson(file);
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          allGroups.add(ChecklistGroup.fromJson(decoded));
        } else if (decoded is Map) {
          allGroups.add(
            ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded)),
          );
        }
      } catch (_) {}
    }

    if (!context.mounted) return;
    if (allGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada Group Checklist tersedia.')),
      );
      return;
    }

    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Pilih Tujuan Pemindahan'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'same'),
            child: const ListTile(
              leading: Icon(Icons.folder_open_rounded, color: Colors.teal),
              title: Text('Group Checklist yang Sama'),
              subtitle: Text('Pilih folder / kotak checklist di group ini'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'other'),
            child: const ListTile(
              leading: Icon(Icons.drive_file_move_rounded, color: Colors.indigo),
              title: Text('Group Checklist Lain'),
              subtitle: Text('Pilih Section → Group → Folder → Kotak Checklist'),
            ),
          ),
        ],
      ),
    );

    if (mode == null || !context.mounted) return;

    ChecklistGroup? selectedGroup;
    if (mode == 'same') {
      final idx = allGroups.indexWhere(
        (g) => g.itemIds.contains(widget.currentSubject.id),
      );
      selectedGroup = idx != -1 ? allGroups[idx] : allGroups.first;
    } else {
      await MoveTargetPickerDialog.showGrouped<ChecklistGroup>(
        context: context,
        title: 'Pilih Group Checklist',
        themeColor: Colors.teal[700]!,
        items: allGroups,
        sectionOf: (g) => g.sectionCategory.trim().isEmpty
            ? 'Lainnya'
            : g.sectionCategory.trim(),
        itemTitle: (g) => g.groupName,
        itemSubtitle: (g) => '${g.itemIds.length} checklist',
        onSelect: (g) async {
          selectedGroup = g;
        },
      );
    }

    if (selectedGroup == null || !context.mounted) return;

    await itemStorage.migrateGroupIfNeeded(selectedGroup!);
    final subjects = await itemStorage.loadSubjectsForGroup(selectedGroup!);
    if (!context.mounted) return;

    final targetSubject = await FolderSubjectPickerDialog.show(
      context: context,
      group: selectedGroup!,
      subjects: subjects,
      excludeSubjectId: widget.currentSubject.id,
    );

    if (targetSubject == null || !context.mounted) return;
    widget.onMoveToOtherSubject(targetSubject);
    await itemStorage.saveSubject(selectedGroup!, targetSubject);
    if (context.mounted) {
      Navigator.pop(context);
    }
  }
}

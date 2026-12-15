import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/checklist/data/services/checklist_item_storage_service.dart';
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
  String? _moveScope; // null | 'same' | 'other'
  bool _isLoadingGroups = false;
  List<ChecklistGroup> _allGroups = [];
  String? _selectedSectionCategory;
  ChecklistGroup? _selectedTargetGroup;
  List<DailySubject> _targetGroupSubjects = [];
  String? _targetFolderId;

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
              _buildInlineCrossBoxMover(),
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

  Future<void> _loadGroupsForScope(String scope) async {
    setState(() {
      _moveScope = scope;
      _isLoadingGroups = true;
      _selectedSectionCategory = null;
      _selectedTargetGroup = null;
      _targetGroupSubjects = [];
      _targetFolderId = null;
    });

    final storage = StorageService();
    final itemStorage = ChecklistItemStorageService();
    final baseDirSetting = await storage.getBaseDirSetting();
    final files = await storage.getAllChecklistGroups(baseDirSetting);

    final List<ChecklistGroup> loaded = [];
    for (final file in files) {
      try {
        final raw = await storage.loadOrInitializeJson(file);
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          loaded.add(ChecklistGroup.fromJson(decoded));
        } else if (decoded is Map) {
          loaded.add(ChecklistGroup.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {}
    }

    if (!mounted) return;

    if (scope == 'same') {
      final idx = loaded.indexWhere(
        (g) => g.itemIds.contains(widget.currentSubject.id),
      );
      final sameGroup = idx != -1 ? loaded[idx] : (loaded.isNotEmpty ? loaded.first : null);
      if (sameGroup != null) {
        await itemStorage.migrateGroupIfNeeded(sameGroup);
        final subjects = await itemStorage.loadSubjectsForGroup(sameGroup);
        if (!mounted) return;
        setState(() {
          _allGroups = loaded;
          _selectedTargetGroup = sameGroup;
          _targetGroupSubjects = subjects;
          _isLoadingGroups = false;
        });
        return;
      }
    }

    setState(() {
      _allGroups = loaded;
      _isLoadingGroups = false;
    });
  }

  Future<void> _selectOtherGroup(ChecklistGroup group) async {
    setState(() => _isLoadingGroups = true);
    final itemStorage = ChecklistItemStorageService();
    await itemStorage.migrateGroupIfNeeded(group);
    final subjects = await itemStorage.loadSubjectsForGroup(group);
    if (!mounted) return;
    setState(() {
      _selectedTargetGroup = group;
      _targetGroupSubjects = subjects;
      _targetFolderId = null;
      _isLoadingGroups = false;
    });
  }

  Widget _buildInlineCrossBoxMover() {
    if (_isLoadingGroups) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_moveScope == null) {
      return Column(
        children: [
          _buildOptionCard(
            leading: const Icon(Icons.swap_vert_rounded, color: Colors.teal),
            title: 'Pindah Posisi (Internal List Saat Ini)',
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
            onTap: () => setState(() => _moveScope = 'internal'),
          ),
          const SizedBox(height: 6),
          _buildOptionCard(
            leading: const Icon(Icons.folder_open_rounded, color: Colors.teal),
            title: 'Group Checklist yang Sama',
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
            onTap: () => _loadGroupsForScope('same'),
          ),
          const SizedBox(height: 6),
          _buildOptionCard(
            leading: const Icon(Icons.drive_file_move_rounded, color: Colors.indigo),
            title: 'Group Checklist Lain',
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.indigo),
            onTap: () => _loadGroupsForScope('other'),
          ),
        ],
      );
    }

    if (_moveScope == 'internal') {
      final selectedIds = widget.selectedItems.map((e) => e.id).toSet();
      final targets = widget.allFlattened
          .where((e) => !selectedIds.contains(e.id))
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBackLink(
            label: 'Kembali (Pilih Tujuan)',
            onTap: () => setState(() => _moveScope = null),
          ),
          const SizedBox(height: 6),
          _buildOptionCard(
            leading: const Icon(Icons.vertical_align_top_rounded, color: Colors.teal),
            title: 'Root (Level Teratas)',
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
            onTap: () {
              Navigator.pop(context);
              widget.onMoveToTarget(targetParent: null);
            },
          ),
          const SizedBox(height: 6),
          for (final target in targets) ...[
            _buildOptionCard(
              leading: const Icon(Icons.subdirectory_arrow_right_rounded, color: Colors.teal),
              title: 'Di dalam "${target.subjectName}"',
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
              onTap: () {
                Navigator.pop(context);
                widget.onMoveToTarget(targetParent: target);
              },
            ),
            const SizedBox(height: 6),
          ],
        ],
      );
    }

    if (_moveScope == 'other' &&
        _selectedTargetGroup == null &&
        _selectedSectionCategory == null) {
      final sections = _allGroups
          .map(
            (g) => g.sectionCategory.trim().isEmpty
                ? 'Lainnya'
                : g.sectionCategory.trim(),
          )
          .toSet()
          .toList()
        ..sort();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBackLink(
            label: 'Kembali (Pilih Jenis Group)',
            onTap: () => setState(() => _moveScope = null),
          ),
          const SizedBox(height: 6),
          for (final sec in sections) ...[
            _buildOptionCard(
              leading: const Icon(Icons.category_rounded, color: Colors.teal),
              title: sec,
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
              onTap: () => setState(() => _selectedSectionCategory = sec),
            ),
            const SizedBox(height: 6),
          ],
        ],
      );
    }

    if (_moveScope == 'other' && _selectedTargetGroup == null) {
      final groupsInSec = _allGroups.where((g) {
        final cat = g.sectionCategory.trim().isEmpty
            ? 'Lainnya'
            : g.sectionCategory.trim();
        return cat == _selectedSectionCategory;
      }).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBackLink(
            label: 'Section: ',
            onTap: () => setState(() => _selectedSectionCategory = null),
          ),
          const SizedBox(height: 6),
          for (final grp in groupsInSec) ...[
            _buildOptionCard(
              leading: Text(grp.icon, style: const TextStyle(fontSize: 18)),
              title: grp.groupName,
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
              onTap: () => _selectOtherGroup(grp),
            ),
            const SizedBox(height: 6),
          ],
        ],
      );
    }

    final group = _selectedTargetGroup!;
    final foldersHere = group.subFolders
        .where((f) => f.parentId == _targetFolderId)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final subjectsHere = _targetGroupSubjects
        .where(
          (s) => s.folderId == _targetFolderId && s.id != widget.currentSubject.id,
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBackLink(
          label: _targetFolderId != null
              ? 'Kembali ke Folder Induk'
              : (_moveScope == 'same'
                  ? 'Kembali (Pilih Jenis Group)'
                  : 'Group: ${group.groupName}'),
          onTap: () {
            if (_targetFolderId != null) {
              final idx = group.subFolders.indexWhere((f) => f.id == _targetFolderId);
              setState(() {
                _targetFolderId = idx != -1 ? group.subFolders[idx].parentId : null;
              });
            } else if (_moveScope == 'same') {
              setState(() {
                _moveScope = null;
                _selectedTargetGroup = null;
              });
            } else {
              setState(() {
                _selectedTargetGroup = null;
                _targetGroupSubjects = [];
              });
            }
          },
        ),
        const SizedBox(height: 6),
        if (foldersHere.isEmpty && subjectsHere.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Tidak ada folder atau kotak checklist di sini.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          )
        else ...[
          for (final folder in foldersHere) ...[
            _buildOptionCard(
              leading: Text(folder.icon, style: const TextStyle(fontSize: 18)),
              title: folder.name,
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.teal),
              onTap: () => setState(() => _targetFolderId = folder.id),
            ),
            const SizedBox(height: 6),
          ],
          for (final subj in subjectsHere) ...[
            _buildOptionCard(
              leading: Text(
                subj.icon.isEmpty ? '📝' : subj.icon,
                style: const TextStyle(fontSize: 18),
              ),
              title: subj.subjectName,
              trailing: const Icon(
                Icons.drive_file_move_rounded,
                color: Colors.teal,
                size: 20,
              ),
              onTap: () async {
                widget.onMoveToOtherSubject(subj);
                await ChecklistItemStorageService().saveSubject(group, subj);
                if (mounted) Navigator.pop(context);
              },
            ),
            const SizedBox(height: 6),
          ],
        ],
      ],
    );
  }

  Widget _buildBackLink({required String label, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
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
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Colors.teal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

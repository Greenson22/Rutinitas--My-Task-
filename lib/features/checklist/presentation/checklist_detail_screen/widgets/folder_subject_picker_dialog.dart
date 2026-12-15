import 'package:flutter/material.dart';
import 'package:rutinitasku/features/checklist/data/models/daily_model.dart';

/// Dialog pemilih Card Checklist (`DailySubject`) dengan navigasi folder bercabang.
class FolderSubjectPickerDialog extends StatefulWidget {
  final ChecklistGroup group;
  final List<DailySubject> subjects;
  final String? excludeSubjectId;

  const FolderSubjectPickerDialog({
    super.key,
    required this.group,
    required this.subjects,
    this.excludeSubjectId,
  });

  static Future<DailySubject?> show({
    required BuildContext context,
    required ChecklistGroup group,
    required List<DailySubject> subjects,
    String? excludeSubjectId,
  }) {
    return showDialog<DailySubject>(
      context: context,
      builder: (_) => FolderSubjectPickerDialog(
        group: group,
        subjects: subjects,
        excludeSubjectId: excludeSubjectId,
      ),
    );
  }

  @override
  State<FolderSubjectPickerDialog> createState() =>
      _FolderSubjectPickerDialogState();
}

class _FolderSubjectPickerDialogState extends State<FolderSubjectPickerDialog> {
  String? _currentFolderId;

  List<ChecklistSubFolder> _getBreadcrumbs() {
    final List<ChecklistSubFolder> trail = [];
    String? cursor = _currentFolderId;
    while (cursor != null) {
      final idx = widget.group.subFolders.indexWhere((f) => f.id == cursor);
      if (idx == -1) break;
      final folder = widget.group.subFolders[idx];
      trail.insert(0, folder);
      cursor = folder.parentId;
    }
    return trail;
  }

  @override
  Widget build(BuildContext context) {
    final foldersHere = widget.group.subFolders
        .where((f) => f.parentId == _currentFolderId)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final subjectsHere = widget.subjects
        .where(
          (s) =>
              s.folderId == _currentFolderId && s.id != widget.excludeSubjectId,
        )
        .toList();

    final breadcrumbs = _getBreadcrumbs();

    return AlertDialog(
      title: Text('${widget.group.icon} ${widget.group.groupName}'),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Breadcrumb
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => setState(() => _currentFolderId = null),
                      child: Row(
                        children: [
                          Icon(
                            Icons.home_rounded,
                            size: 16,
                            color: Colors.teal[700],
                          ),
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
                        onTap: () =>
                            setState(() => _currentFolderId = folder.id),
                        child: Text(
                          '${folder.icon} ${folder.name}',
                          style: TextStyle(
                            fontWeight: folder.id == _currentFolderId
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: Colors.teal[800],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: (foldersHere.isEmpty && subjectsHere.isEmpty)
                  ? const Center(
                      child: Text(
                        'Tidak ada folder atau checklist di sini.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final folder in foldersHere)
                          ListTile(
                            leading: Text(
                              folder.icon,
                              style: const TextStyle(fontSize: 20),
                            ),
                            title: Text(
                              folder.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                setState(() => _currentFolderId = folder.id),
                          ),
                        for (final subj in subjectsHere)
                          ListTile(
                            leading: Text(
                              subj.icon,
                              style: const TextStyle(fontSize: 20),
                            ),
                            title: Text(subj.subjectName),
                            subtitle: Text('${subj.subMateri.length} item'),
                            onTap: () => Navigator.pop(context, subj),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
      ],
    );
  }
}

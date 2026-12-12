import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import '../../data/models/quiz_folder_model.dart';

class QuizTargetPickerDialog extends StatefulWidget {
  final String? defaultItemName;

  const QuizTargetPickerDialog({super.key, this.defaultItemName});

  static Future<QuizItem?> show(
    BuildContext context, {
    String? defaultItemName,
  }) {
    return showDialog<QuizItem>(
      context: context,
      builder: (_) => QuizTargetPickerDialog(defaultItemName: defaultItemName),
    );
  }

  /// Mencari QuizItem dengan prioritas:
  /// 1. Berdasarkan path (groupId + folderId + id).
  /// 2. Fallback berdasarkan ID unik kuis di seluruh grup MyQuiz.
  static Future<QuizItem?> findLinkedQuiz({
    required String quizId,
    String? groupId,
    String? folderId,
  }) async {
    final storage = MyQuizStorageService();

    // 1. Prioritas: cari berdasarkan path (groupId + folderId + id)
    if (groupId != null && groupId.isNotEmpty) {
      final items = await storage.loadQuizItems(groupId);
      for (final item in items) {
        if (item.id == quizId && item.folderId == folderId) {
          return item;
        }
      }
      // Masih di grup yang sama tapi folderId berubah
      for (final item in items) {
        if (item.id == quizId) {
          return item;
        }
      }
    }

    // 2. Fallback: cari di seluruh grup berdasarkan ID unik kuis
    final folders = await storage.loadFolders();
    for (final folder in folders) {
      if (folder.id == groupId) continue;
      final items = await storage.loadQuizItems(folder.id);
      for (final item in items) {
        if (item.id == quizId) {
          return item;
        }
      }
    }

    return null;
  }

  @override
  State<QuizTargetPickerDialog> createState() => _QuizTargetPickerDialogState();
}

class _QuizTargetPickerDialogState extends State<QuizTargetPickerDialog> {
  final MyQuizStorageService _storage = MyQuizStorageService();
  final Color _themeColor = Colors.indigo;

  bool _isLoading = true;
  List<QuizFolder> _folders = [];
  String? _selectedSection;
  QuizFolder? _selectedGroup;
  List<QuizSubFolder> _subFolders = [];
  List<QuizItem> _quizItems = [];
  final List<QuizSubFolder> _folderStack = [];

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    setState(() => _isLoading = true);
    final folders = await _storage.loadFolders();
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _isLoading = false;
    });
  }

  Future<void> _openGroup(QuizFolder group) async {
    setState(() {
      _selectedGroup = group;
      _folderStack.clear();
      _isLoading = true;
    });
    final subs = await _storage.loadSubFolders(group.id);
    final items = await _storage.loadQuizItems(group.id);
    if (!mounted) return;
    setState(() {
      _subFolders = subs;
      _quizItems = items;
      _isLoading = false;
    });
  }

  void _goBack() {
    if (_folderStack.isNotEmpty) {
      setState(() => _folderStack.removeLast());
    } else if (_selectedGroup != null) {
      setState(() {
        _selectedGroup = null;
        _subFolders = [];
        _quizItems = [];
      });
    } else if (_selectedSection != null) {
      setState(() => _selectedSection = null);
    }
  }

  String _sectionOf(QuizFolder folder) {
    final s = folder.sectionCategory.trim();
    return s.isEmpty ? 'Umum' : s;
  }

  Future<void> _showCreateFolderDialog() async {
    final group = _selectedGroup;
    if (group == null) return;
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final folderName = await showDialog<String>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: _themeColor,
        titleColor: Colors.white,
        title: const Text(
          'Buat Folder Baru',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nama Folder',
                border: OutlineInputBorder(),
              ),
              validator: (val) =>
                  (val == null || val.trim().isEmpty) ? 'Wajib diisi' : null,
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
                  backgroundColor: _themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(ctx, controller.text.trim());
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );

    if (folderName == null || !mounted) return;

    final currentFolderId = _folderStack.isEmpty ? null : _folderStack.last.id;
    final newFolder = QuizSubFolder(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      groupId: group.id,
      parentId: currentFolderId,
      name: folderName,
      icon: '📁',
    );

    final existing = await _storage.loadSubFolders(group.id);
    existing.add(newFolder);
    await _storage.saveSubFolders(group.id, existing);

    if (!mounted) return;
    setState(() {
      _subFolders = existing;
    });
  }

  Future<void> _showCreateQuizDialog() async {
    final group = _selectedGroup;
    if (group == null) return;
    final hasDefaultName =
        widget.defaultItemName != null && widget.defaultItemName!.isNotEmpty;
    bool useItemName = hasDefaultName;
    final controller = TextEditingController(
      text: useItemName ? widget.defaultItemName! : '',
    );
    final formKey = GlobalKey<FormState>();

    final createdTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => BasePopupDialog(
          themeColor: _themeColor,
          titleColor: Colors.white,
          title: const Text(
            'Buat Kuis Baru',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasDefaultName) ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Nama Item'),
                          selected: useItemName,
                          onSelected: (selected) {
                            if (!selected) return;
                            setDialogState(() {
                              useItemName = true;
                              controller.text = widget.defaultItemName!;
                            });
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Manual'),
                          selected: !useItemName,
                          onSelected: (selected) {
                            if (!selected) return;
                            setDialogState(() {
                              useItemName = false;
                              controller.clear();
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: controller,
                    autofocus: !useItemName,
                    readOnly: useItemName,
                    decoration: const InputDecoration(
                      labelText: 'Nama Kuis',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) =>
                        (val == null || val.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                  ),
                ],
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
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    Navigator.pop(ctx, controller.text.trim());
                  },
                  child: const Text('Simpan & Pilih'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (createdTitle == null || !mounted) return;

    final currentFolderId = _folderStack.isEmpty ? null : _folderStack.last.id;
    final newQuiz = QuizItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      groupId: group.id,
      folderId: currentFolderId,
      title: createdTitle,
      createdAt: DateTime.now().toIso8601String(),
    );

    final existing = await _storage.loadQuizItems(group.id);
    existing.add(newQuiz);
    await _storage.saveQuizItems(group.id, existing);

    if (!mounted) return;
    Navigator.pop(context, newQuiz);
  }

  @override
  Widget build(BuildContext context) {
    final String? currentFolderId =
        _folderStack.isEmpty ? null : _folderStack.last.id;

    final visibleSubFolders = _subFolders
        .where((f) => f.parentId == currentFolderId)
        .toList();
    final visibleQuizzes = _quizItems
        .where((q) => q.folderId == currentFolderId)
        .toList();

    final sections = _folders.map(_sectionOf).toSet().toList()..sort();
    final sectionGroups = _selectedSection == null
        ? <QuizFolder>[]
        : _folders
            .where((f) => _sectionOf(f) == _selectedSection)
            .toList();

    return BasePopupDialog(
      themeColor: _themeColor,
      titleColor: Colors.white,
      title: Row(
        children: [
          if (_selectedSection != null)
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _goBack,
            ),
          if (_selectedSection != null) const SizedBox(width: 8),
          const Icon(Icons.quiz_outlined, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _folderStack.isNotEmpty
                  ? _folderStack.last.name
                  : (_selectedGroup?.name ??
                      (_selectedSection ?? 'Pilih Seksi MyQuiz')),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _selectedSection == null
                ? sections.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada seksi MyQuiz.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: sections.length,
                        itemBuilder: (context, index) {
                          final section = sections[index];
                          final count = _folders
                              .where((f) => _sectionOf(f) == section)
                              .length;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  _themeColor.withValues(alpha: 0.12),
                              child: Icon(
                                Icons.folder_special_outlined,
                                color: _themeColor,
                              ),
                            ),
                            title: Text(section),
                            subtitle: Text('$count Grup Kuis'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                setState(() => _selectedSection = section),
                          );
                        },
                      )
                : _selectedGroup == null
                    ? sectionGroups.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada grup di seksi ini.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(8),
                            itemCount: sectionGroups.length,
                            itemBuilder: (context, index) {
                              final group = sectionGroups[index];
                              return ListTile(
                                leading: Text(
                                  group.icon,
                                  style: const TextStyle(fontSize: 24),
                                ),
                                title: Text(group.name),
                                subtitle: Text(group.sectionCategory),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _openGroup(group),
                              );
                            },
                          )
                    : (visibleSubFolders.isEmpty && visibleQuizzes.isEmpty)
                        ? const Center(
                            child: Text(
                              'Folder ini kosong.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(8),
                            children: [
                              ...visibleSubFolders.map(
                                (folder) => ListTile(
                                  leading: Text(
                                    folder.icon,
                                    style: const TextStyle(fontSize: 24),
                                  ),
                                  title: Text(folder.name),
                                  subtitle: const Text('Folder'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () =>
                                      setState(() => _folderStack.add(folder)),
                                ),
                              ),
                              ...visibleQuizzes.map(
                                (quiz) => ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        _themeColor.withValues(alpha: 0.12),
                                    child: Icon(
                                      Icons.quiz_outlined,
                                      color: _themeColor,
                                    ),
                                  ),
                                  title: Text(quiz.title),
                                  onTap: () => Navigator.pop(context, quiz),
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
            if (_selectedGroup != null) ...[
              IconButton(
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'Buat Folder Baru',
                color: _themeColor,
                onPressed: _showCreateFolderDialog,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Buat Kuis'),
                onPressed: _showCreateQuizDialog,
              ),
              const Spacer(),
            ],
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: _themeColor),
              child: const Text('Tutup', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

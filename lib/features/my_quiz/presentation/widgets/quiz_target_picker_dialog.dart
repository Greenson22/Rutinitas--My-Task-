import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import '../../data/models/quiz_folder_model.dart';

class QuizTargetPickerDialog extends StatefulWidget {
  const QuizTargetPickerDialog({super.key});

  static Future<QuizItem?> show(BuildContext context) {
    return showDialog<QuizItem>(
      context: context,
      builder: (_) => const QuizTargetPickerDialog(),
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
    }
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

    return BasePopupDialog(
      themeColor: _themeColor,
      titleColor: Colors.white,
      title: Row(
        children: [
          if (_selectedGroup != null)
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _goBack,
            ),
          if (_selectedGroup != null) const SizedBox(width: 8),
          const Icon(Icons.quiz_outlined, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _folderStack.isNotEmpty
                  ? _folderStack.last.name
                  : (_selectedGroup?.name ?? 'Pilih Kuis MyQuiz'),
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
            : _selectedGroup == null
                ? _folders.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada grup MyQuiz.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _folders.length,
                        itemBuilder: (context, index) {
                          final group = _folders[index];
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
    );
  }
}

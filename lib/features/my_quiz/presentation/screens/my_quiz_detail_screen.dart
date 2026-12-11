import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/universal_empty_state.dart';
import '../../data/models/quiz_folder_model.dart';
import '../../data/models/quiz_play_model.dart';
import 'my_quiz_edit_screen.dart';
import 'my_quiz_play_screen.dart';

class MyQuizDetailScreen extends StatefulWidget {
  final QuizFolder group;

  const MyQuizDetailScreen({super.key, required this.group});

  @override
  State<MyQuizDetailScreen> createState() => _MyQuizDetailScreenState();
}

class _MyQuizDetailScreenState extends State<MyQuizDetailScreen> {
  final MyQuizStorageService _storage = MyQuizStorageService();
  final QuizJsonFileService _quizFileService = QuizJsonFileService();
  final Color _themeColor = Colors.indigo;

  List<QuizSubFolder> _allSubFolders = [];
  List<QuizItem> _allQuizItems = [];
  final Map<String, QuizData> _quizDataMap = {};
  final List<QuizSubFolder> _folderStack = [];
  bool _isLoading = true;

  String? get _currentFolderId =>
      _folderStack.isEmpty ? null : _folderStack.last.id;

  List<QuizSubFolder> get _currentSubFolders => _allSubFolders
      .where((f) => f.parentId == _currentFolderId)
      .toList();

  List<QuizItem> get _currentQuizItems =>
      _allQuizItems.where((q) => q.folderId == _currentFolderId).toList();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final folders = await _storage.loadSubFolders(widget.group.id);
    final items = await _storage.loadQuizItems(widget.group.id);
    final Map<String, QuizData> loadedMap = {};
    for (final item in items) {
      loadedMap[item.id] = await _quizFileService.loadOrCreateDummyQuiz(
        quizId: item.id,
        title: item.title,
        createdAt: item.createdAt,
      );
    }
    if (!mounted) return;
    setState(() {
      _allSubFolders = folders;
      _allQuizItems = items;
      _quizDataMap
        ..clear()
        ..addAll(loadedMap);
      _isLoading = false;
    });
  }

  Future<void> _saveSubFolders() async {
    await _storage.saveSubFolders(widget.group.id, _allSubFolders);
  }

  Future<void> _saveQuizItems() async {
    await _storage.saveQuizItems(widget.group.id, _allQuizItems);
  }

  void _showCreateOptionsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: _themeColor.withValues(alpha: 0.12),
                  child: Icon(Icons.create_new_folder, color: _themeColor),
                ),
                title: const Text(
                  'Buat Folder Baru',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Tambahkan sub-folder bercabang'),
                onTap: () {
                  Navigator.pop(context);
                  _showAddSubFolderDialog();
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.teal.withValues(alpha: 0.12),
                  child: const Icon(Icons.quiz_outlined, color: Colors.teal),
                ),
                title: const Text(
                  'Buat Quiz Baru',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Tambahkan item quiz baru di folder ini'),
                onTap: () {
                  Navigator.pop(context);
                  _showAddQuizDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddSubFolderDialog() {
    final controller = TextEditingController();
    final iconController = TextEditingController(text: '📁');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        title: const Row(
          children: [
            Icon(Icons.create_new_folder_outlined, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Buat Folder Baru',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        themeColor: _themeColor,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Folder',
                    hintText: 'Contoh: Bab 1, Latihan Dasar',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Nama folder wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: iconController,
                  decoration: const InputDecoration(
                    labelText: 'Ikon / Emoji',
                    hintText: 'Contoh: 📁, 📚, 🧠',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: _themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final iconText = iconController.text.trim();
                  final newFolder = QuizSubFolder(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    groupId: widget.group.id,
                    parentId: _currentFolderId,
                    name: controller.text.trim(),
                    icon: iconText.isEmpty ? '📁' : iconText,
                    orderIndex: _allSubFolders.length,
                  );
                  setState(() {
                    _allSubFolders.add(newFolder);
                  });
                  await _saveSubFolders();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddQuizDialog() {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        title: const Row(
          children: [
            Icon(Icons.quiz_outlined, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Buat Quiz Baru',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        themeColor: _themeColor,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Judul Quiz',
                hintText: 'Contoh: Kuis Kosakata Harian',
                border: OutlineInputBorder(),
              ),
              validator: (val) => val == null || val.trim().isEmpty
                  ? 'Judul quiz wajib diisi'
                  : null,
            ),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: _themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final newQuiz = QuizItem(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    groupId: widget.group.id,
                    folderId: _currentFolderId,
                    title: controller.text.trim(),
                    createdAt: DateTime.now().toIso8601String(),
                  );
                  setState(() {
                    _allQuizItems.add(newQuiz);
                  });
                  await _saveQuizItems();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameSubFolderDialog(QuizSubFolder folder) {
    final controller = TextEditingController(text: folder.name);
    final iconController = TextEditingController(text: folder.icon);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        title: const Row(
          children: [
            Icon(Icons.edit, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Ubah Nama Folder',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        themeColor: _themeColor,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Folder',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Nama folder wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: iconController,
                  decoration: const InputDecoration(
                    labelText: 'Ikon / Emoji',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: _themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final iconText = iconController.text.trim();
                  setState(() {
                    folder.name = controller.text.trim();
                    folder.icon = iconText.isEmpty ? '📁' : iconText;
                  });
                  await _saveSubFolders();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSubFolder(QuizSubFolder folder) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Folder',
      message:
          'Yakin ingin menghapus folder "${folder.name}" beserta seluruh sub-folder dan quiz di dalamnya?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    final idsToDelete = <String>{folder.id};
    bool added = true;
    while (added) {
      added = false;
      for (final f in _allSubFolders) {
        if (f.parentId != null &&
            idsToDelete.contains(f.parentId) &&
            !idsToDelete.contains(f.id)) {
          idsToDelete.add(f.id);
          added = true;
        }
      }
    }

    setState(() {
      _allSubFolders.removeWhere((f) => idsToDelete.contains(f.id));
      _allQuizItems.removeWhere(
        (q) => q.folderId != null && idsToDelete.contains(q.folderId),
      );
    });
    await _saveSubFolders();
    await _saveQuizItems();
  }

  void _showRenameQuizDialog(QuizItem item) {
    final controller = TextEditingController(text: item.title);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => BasePopupDialog(
        title: const Row(
          children: [
            Icon(Icons.edit, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Ubah Judul Quiz',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        themeColor: _themeColor,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Judul Quiz',
                border: OutlineInputBorder(),
              ),
              validator: (val) => val == null || val.trim().isEmpty
                  ? 'Judul quiz wajib diisi'
                  : null,
            ),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: _themeColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  setState(() {
                    item.title = controller.text.trim();
                  });
                  await _saveQuizItems();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteQuiz(QuizItem item) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Quiz',
      message: 'Yakin ingin menghapus quiz "${item.title}"?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      _allQuizItems.removeWhere((q) => q.id == item.id);
    });
    await _saveQuizItems();
  }

  Widget _buildColoredDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) {
      return Text(
        'Dibuat: $iso',
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      );
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        children: [
          TextSpan(
            text: 'Dibuat: ',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          TextSpan(
            text: two(dt.day),
            style: const TextStyle(color: Colors.blue),
          ),
          const TextSpan(
            text: '/',
            style: TextStyle(color: Colors.grey),
          ),
          TextSpan(
            text: two(dt.month),
            style: const TextStyle(color: Colors.purple),
          ),
          const TextSpan(
            text: '/',
            style: TextStyle(color: Colors.grey),
          ),
          TextSpan(
            text: '${dt.year}',
            style: const TextStyle(color: Colors.teal),
          ),
          const TextSpan(text: ' '),
          TextSpan(
            text: '${two(dt.hour)}:${two(dt.minute)}',
            style: const TextStyle(color: Colors.deepOrange),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumb() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: _themeColor.withValues(alpha: 0.06),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            InkWell(
              onTap: _folderStack.isEmpty
                  ? null
                  : () => setState(() => _folderStack.clear()),
              child: Text(
                '${widget.group.icon} ${widget.group.name}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _folderStack.isEmpty ? Colors.black87 : _themeColor,
                ),
              ),
            ),
            for (int i = 0; i < _folderStack.length; i++) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.chevron_right, size: 18, color: Colors.grey),
              ),
              InkWell(
                onTap: i == _folderStack.length - 1
                    ? null
                    : () => setState(
                          () => _folderStack.removeRange(
                            i + 1,
                            _folderStack.length,
                          ),
                        ),
                child: Text(
                  '${_folderStack[i].icon} ${_folderStack[i].name}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: i == _folderStack.length - 1
                        ? Colors.black87
                        : _themeColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subFolders = _currentSubFolders;
    final quizItems = _currentQuizItems;
    final isEmpty = subFolders.isEmpty && quizItems.isEmpty;

    return PopScope(
      canPop: _folderStack.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _folderStack.isNotEmpty) {
          setState(() => _folderStack.removeLast());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _folderStack.isEmpty
                ? widget.group.name
                : _folderStack.last.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _themeColor,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: 'Buat Folder Baru',
              onPressed: _showAddSubFolderDialog,
            ),
            IconButton(
              icon: const Icon(Icons.add_box_outlined),
              tooltip: 'Buat Quiz Baru',
              onPressed: _showAddQuizDialog,
            ),
          ],
        ),
        body: Column(
          children: [
            _buildBreadcrumb(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : isEmpty
                      ? UniversalEmptyState(
                          icon: Icons.folder_open_outlined,
                          title: 'Folder ini masih kosong',
                          description:
                              'Tambahkan sub-folder bercabang atau buat quiz baru di dalam folder ini.',
                          buttonLabel: 'Buat Folder / Quiz',
                          themeColor: _themeColor,
                          onPressed: _showCreateOptionsSheet,
                        )
                      : ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            ...subFolders.map(
                              (folder) => Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: Text(
                                    folder.icon,
                                    style: const TextStyle(fontSize: 26),
                                  ),
                                  title: Text(
                                    folder.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: const Text('Folder'),
                                  onTap: () =>
                                      setState(() => _folderStack.add(folder)),
                                  trailing: AppPopupMenuButton<String>(
                                    items: const [
                                      AppPopupMenuItemData<String>(
                                        value: 'rename',
                                        label: 'Ubah Nama',
                                        icon: Icons.edit,
                                        color: Colors.teal,
                                      ),
                                      AppPopupMenuItemData<String>(
                                        value: 'delete',
                                        label: 'Hapus Folder',
                                        icon: Icons.delete_outline,
                                        isDestructive: true,
                                        showDividerBefore: true,
                                      ),
                                    ],
                                    onSelected: (val) {
                                      if (val == 'rename') {
                                        _showRenameSubFolderDialog(folder);
                                      } else if (val == 'delete') {
                                        _confirmDeleteSubFolder(folder);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            ...quizItems.map((quiz) {
                              final data = _quizDataMap[quiz.id];
                              final createdAt = data?.createdAt ?? quiz.createdAt;
                              int earnedPoints = 0;
                              int totalPoints = 0;
                              if (data != null) {
                                for (final part in data.parts) {
                                  totalPoints += part.questions.length;
                                  if (part.isCompleted) {
                                    earnedPoints += part.lastScore ?? 0;
                                  }
                                }
                              }
                              final isAllCorrect =
                                  totalPoints > 0 && earnedPoints == totalPoints;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        _themeColor.withValues(alpha: 0.12),
                                    child: Icon(
                                      Icons.quiz_outlined,
                                      color: _themeColor,
                                    ),
                                  ),
                                  title: Text(
                                    quiz.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 2),
                                      _buildColoredDateTime(createdAt),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Poin: $earnedPoints / $totalPoints',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isAllCorrect
                                              ? Colors.green.shade700
                                              : _themeColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            MyQuizPlayScreen(quizItem: quiz),
                                      ),
                                    ).then((_) => _loadData());
                                  },
                                  trailing: AppPopupMenuButton<String>(
                                    items: const [
                                      AppPopupMenuItemData<String>(
                                        value: 'edit_quiz',
                                        label: 'Edit Quiz',
                                        icon: Icons.tune,
                                        color: Colors.indigo,
                                      ),
                                      AppPopupMenuItemData<String>(
                                        value: 'rename',
                                        label: 'Ubah Judul',
                                        icon: Icons.edit,
                                        color: Colors.teal,
                                      ),
                                      AppPopupMenuItemData<String>(
                                        value: 'delete',
                                        label: 'Hapus Quiz',
                                        icon: Icons.delete_outline,
                                        isDestructive: true,
                                        showDividerBefore: true,
                                      ),
                                    ],
                                    onSelected: (val) {
                                      if (val == 'edit_quiz') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                MyQuizEditScreen(
                                                  quizItem: quiz,
                                                ),
                                          ),
                                        ).then((_) => _loadData());
                                      } else if (val == 'rename') {
                                        _showRenameQuizDialog(quiz);
                                      } else if (val == 'delete') {
                                        _confirmDeleteQuiz(quiz);
                                      }
                                    },
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

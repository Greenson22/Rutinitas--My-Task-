import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import '../../../../core/utils/crypto_helper.dart';
import '../../data/models/quiz_folder_model.dart';
import '../../data/models/quiz_play_model.dart';
import '../widgets/quiz_password_dialog.dart';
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
  final Map<String, bool> _lockedQuizMap = {};
  final Map<String, bool> _rememberedQuizMap = {};
  final Set<String> _dismissedExpiryNoticeIds = {};
  final List<QuizSubFolder> _folderStack = [];
  bool _isLoading = true;
  bool _isSelectMode = false;
  bool _showSearchAddBar = false;
  String _searchQuery = '';
  late String _sortType;
  final Set<String> _selectedQuizIds = {};

  String? get _currentFolderId =>
      _folderStack.isEmpty ? null : _folderStack.last.id;

  List<QuizSubFolder> get _currentSubFolders {
    final query = _searchQuery.trim().toLowerCase();
    return _allSubFolders.where((f) {
      if (f.parentId != _currentFolderId) return false;
      if (query.isNotEmpty && !f.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  List<QuizItem> get _currentQuizItems {
    final query = _searchQuery.trim().toLowerCase();
    final items = _allQuizItems.where((q) {
      if (q.folderId != _currentFolderId) return false;
      if (query.isNotEmpty && !q.title.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    if (_sortType == 'az') {
      items.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    } else if (_sortType == 'za') {
      items.sort(
        (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
      );
    }
    return items;
  }

  @override
  void initState() {
    super.initState();
    _sortType = widget.group.sortType;
    _loadData();
  }

  Future<void> _updateSortType(String newSortType) async {
    setState(() {
      _sortType = newSortType;
      widget.group.sortType = newSortType;
    });
    final allGroups = await _storage.loadFolders();
    for (final g in allGroups) {
      if (g.id == widget.group.id) {
        g.sortType = newSortType;
        break;
      }
    }
    await _storage.saveFolders(allGroups);
  }

  Future<void> _loadData() async {
    final folders = await _storage.loadSubFolders(widget.group.id);
    final items = await _storage.loadQuizItems(widget.group.id);
    final Map<String, QuizData> loadedMap = {};
    final Map<String, bool> lockedMap = {};
    final Map<String, bool> rememberedMap = {};
    for (final item in items) {
      final isLocked = await _quizFileService.isQuizEncrypted(item.id);
      lockedMap[item.id] = isLocked;
      if (!isLocked) {
        rememberedMap[item.id] = false;
        loadedMap[item.id] = await _quizFileService.loadOrCreateDummyQuiz(
          quizId: item.id,
          title: item.title,
          createdAt: item.createdAt,
        );
      } else {
        final savedPwd = await _quizFileService.getSavedPassword(item.id);
        final savedEditPwd =
            await _quizFileService.getSavedEditPassword(item.id);
        rememberedMap[item.id] = (savedPwd != null && savedPwd.isNotEmpty) ||
            (savedEditPwd != null && savedEditPwd.isNotEmpty);
        if (savedPwd != null &&
            savedPwd.isNotEmpty &&
            await _quizFileService.verifyQuizPassword(item.id, savedPwd)) {
          loadedMap[item.id] = await _quizFileService.loadOrCreateDummyQuiz(
            quizId: item.id,
            title: item.title,
            createdAt: item.createdAt,
            password: savedPwd,
          );
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _allSubFolders = folders;
      _allQuizItems = items;
      _quizDataMap
        ..clear()
        ..addAll(loadedMap);
      _lockedQuizMap
        ..clear()
        ..addAll(lockedMap);
      _rememberedQuizMap
        ..clear()
        ..addAll(rememberedMap);
      _isLoading = false;
    });
  }

  Future<void> _saveSubFolders() async {
    await _storage.saveSubFolders(widget.group.id, _allSubFolders);
  }

  Future<void> _saveQuizItems() async {
    await _storage.saveQuizItems(widget.group.id, _allQuizItems);
  }

  Future<void> _exportQuizFile(
    QuizItem quiz, {
    BuildContext? anchorContext,
  }) async {
    final isLocked = _lockedQuizMap[quiz.id] ?? false;
    String? pwd;
    if (isLocked) {
      pwd = await _quizFileService.getSavedPassword(quiz.id) ??
          await _quizFileService.getSavedEditPassword(quiz.id);
      if ((pwd == null || pwd.isEmpty) && mounted) {
        final res = await QuizPasswordDialog.show(
          context,
          title: 'Verifikasi Bagikan Quiz',
          fileName: '${quiz.id}.json',
          confirmLabel: 'Lanjutkan',
          showRememberCheckbox: false,
          onVerifyPassword: (p) =>
              _quizFileService.verifyQuizPassword(quiz.id, p),
        );
        if (res == null || !mounted) return;
        pwd = res.password;
      }
    }
    QuizData? data = _quizDataMap[quiz.id];
    if (data == null) {
      data = await _quizFileService.loadOrCreateDummyQuiz(
        quizId: quiz.id,
        title: quiz.title,
        createdAt: quiz.createdAt,
        password: pwd,
      );
    }
    if (!mounted) return;

    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final RelativeRect menuPosition;
    final anchorBox = anchorContext?.findRenderObject() as RenderBox?;
    if (anchorBox != null && anchorBox.hasSize) {
      final offset = anchorBox.localToGlobal(Offset.zero, ancestor: overlay);
      menuPosition = RelativeRect.fromRect(
        Rect.fromLTWH(
          offset.dx,
          offset.dy,
          anchorBox.size.width,
          anchorBox.size.height,
        ),
        Offset.zero & overlay.size,
      );
    } else {
      final center = overlay.size.center(Offset.zero);
      menuPosition = RelativeRect.fromLTRB(
        center.dx - 120,
        center.dy - 60,
        center.dx + 120,
        center.dy + 60,
      );
    }
    final choice = await showMenu<String>(
      context: context,
      position: menuPosition,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: AppPopupMenuHelper.buildEntries<String>(
        [
          const AppPopupMenuItemData<String>(
            value: 'without_user',
            label: 'Tanpa Data Pengguna (Reset)',
            icon: Icons.restart_alt,
            color: Colors.teal,
          ),
          AppPopupMenuItemData<String>(
            value: 'with_user',
            label: 'Dengan Data Pengguna',
            icon: Icons.person_outline,
            color: _themeColor,
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;

    QuizData exportData = data;
    if (choice == 'without_user') {
      exportData = QuizData(
        id: data.id,
        title: data.title,
        createdAt: data.createdAt,
        shuffleQuestions: data.shuffleQuestions,
        shuffleOptions: data.shuffleOptions,
        allowRetryPart: data.allowRetryPart,
        showResultAfterAllAnswered: data.showResultAfterAllAnswered,
        unlockPartsSequentially: data.unlockPartsSequentially,
        sequentialDelaySeconds: data.sequentialDelaySeconds,
        requireParticipantName: data.requireParticipantName,
        expiresAt: data.expiresAt,
        expiryWarningSeconds: data.expiryWarningSeconds,
        participantName: '',
        parts: data.parts
            .map(
              (p) => QuizPart(
                id: p.id,
                title: p.title,
                questions: p.questions,
                isCompleted: false,
                completedAt: null,
                lastScore: null,
                shuffleQuestions: p.shuffleQuestions,
                durationSeconds: p.durationSeconds,
                startedAt: null,
                lastAnswers: const {},
              ),
            )
            .toList(),
      );
    } else {
      final confirmed = await ConfirmDialog.show(
        context: context,
        title: 'Bagikan Dengan Data Pengguna',
        message:
            'File yang dibagikan akan menyertakan nama peserta, progres bagian, skor, dan riwayat jawaban Anda. Lanjutkan?',
        confirmText: 'Bagikan',
      );
      if (!confirmed || !mounted) return;
    }

    final jsonStr = const JsonEncoder.withIndent('  ').convert(exportData.toJson());
    final outputStr = (isLocked && pwd != null && pwd.isNotEmpty)
        ? CryptoHelper.encrypt(jsonStr, pwd)
        : jsonStr;
    final tempDir = await getTemporaryDirectory();
    final fileName = '${quiz.id}.json';
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsString(outputStr);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(tempFile.path)],
        text: quiz.title,
      ),
    );
  }

  Future<void> _importQuizFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null || !mounted) return;

    try {
      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final newId = 'quiz_${DateTime.now().millisecondsSinceEpoch}';
      final nowIso = DateTime.now().toIso8601String();
      String quizTitle;

      if (!content.trimLeft().startsWith('{')) {
        // File terenkripsi: langsung salin apa adanya agar terkunci dan minta password saat dibuka
        await _quizFileService.saveRawQuizContent(newId, content);
        final rawName = result.files.single.name
            .replaceAll(RegExp(r'\.json$', caseSensitive: false), '')
            .trim();
        quizTitle = rawName.isEmpty ? 'Quiz Terenkripsi' : rawName;
      } else {
        final decoded = jsonDecode(content) as Map<String, dynamic>;
        final parsed = QuizData.fromJson(decoded);
        quizTitle = parsed.title.isEmpty ? 'Quiz Import' : parsed.title;
        final newQuizData = QuizData(
          id: newId,
          title: quizTitle,
          createdAt: nowIso,
          shuffleQuestions: parsed.shuffleQuestions,
          shuffleOptions: parsed.shuffleOptions,
          allowRetryPart: parsed.allowRetryPart,
          showResultAfterAllAnswered: parsed.showResultAfterAllAnswered,
          unlockPartsSequentially: parsed.unlockPartsSequentially,
          sequentialDelaySeconds: parsed.sequentialDelaySeconds,
          requireParticipantName: parsed.requireParticipantName,
          expiresAt: parsed.expiresAt,
          expiryWarningSeconds: parsed.expiryWarningSeconds,
          participantName: parsed.participantName,
          parts: parsed.parts,
        );
        await _quizFileService.saveQuiz(newQuizData);
      }

      final newItem = QuizItem(
        id: newId,
        groupId: widget.group.id,
        folderId: null,
        title: quizTitle,
        createdAt: nowIso,
      );
      _allQuizItems.add(newItem);
      await _saveQuizItems();
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Quiz "$quizTitle" berhasil diimport')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengimport quiz: $e')),
      );
    }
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

  void _exitSelectMode() {
    setState(() {
      _isSelectMode = false;
      _selectedQuizIds.clear();
    });
  }

  Future<void> _handleBulkMoveOrCopy({required bool isCopy}) async {
    if (_selectedQuizIds.isEmpty) return;

    final allGroups = await _storage.loadFolders();
    if (!mounted) return;
    if (allGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada grup kuis yang tersedia.')),
      );
      return;
    }

    final sections = allGroups
        .map((g) => g.sectionCategory.isEmpty ? 'Umum' : g.sectionCategory)
        .toSet()
        .toList();

    await MoveTargetPickerDialog.showSingleLevel<String>(
      context: context,
      title: isCopy ? 'Salin Masal - Pilih Seksi' : 'Pindahkan Masal - Pilih Seksi',
      subtitleLabel: 'Pilih seksi tujuan:',
      themeColor: _themeColor,
      items: sections,
      itemTitle: (s) => s,
      itemSubtitle: (s) {
        final count = allGroups
            .where((g) => (g.sectionCategory.isEmpty ? 'Umum' : g.sectionCategory) == s)
            .length;
        return '$count grup kuis';
      },
      itemIcon: Icons.folder_special_outlined,
      onSelect: (selectedSection) async {
        final groupsInSection = allGroups
            .where(
              (g) =>
                  (g.sectionCategory.isEmpty ? 'Umum' : g.sectionCategory) ==
                  selectedSection,
            )
            .toList();

        if (!mounted) return;
        await MoveTargetPickerDialog.showSingleLevel<QuizFolder>(
          context: context,
          title: isCopy
              ? 'Salin Masal - Pilih Grup'
              : 'Pindahkan Masal - Pilih Grup',
          subtitleLabel: 'Pilih grup di seksi "$selectedSection":',
          themeColor: _themeColor,
          items: groupsInSection,
          itemTitle: (g) => '${g.icon} ${g.name}',
          itemSubtitle: (_) => selectedSection,
          itemIcon: Icons.quiz_outlined,
          onSelect: (targetGroup) async {
            final targetSubFolders = targetGroup.id == widget.group.id
                ? _allSubFolders
                : await _storage.loadSubFolders(targetGroup.id);

            final targets = <String?>[
              if (isCopy ||
                  targetGroup.id != widget.group.id ||
                  _currentFolderId != null)
                null,
              ...targetSubFolders
                  .where(
                    (f) =>
                        isCopy ||
                        targetGroup.id != widget.group.id ||
                        f.id != _currentFolderId,
                  )
                  .map((f) => f.id),
            ];

            if (!mounted) return;
            if (targets.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Belum ada folder tujuan lain yang tersedia.'),
                ),
              );
              return;
            }

            String targetName(String? folderId) {
              if (folderId == null) return '${targetGroup.name} (Utama)';
              final found = targetSubFolders.where((f) => f.id == folderId);
              return found.isEmpty
                  ? 'Folder'
                  : '${found.first.icon} ${found.first.name}';
            }

            await MoveTargetPickerDialog.showSingleLevel<String?>(
              context: context,
              title: isCopy
                  ? 'Salin Masal - Pilih Folder'
                  : 'Pindahkan Masal - Pilih Folder',
              subtitleLabel:
                  '${isCopy ? "Salin" : "Pindahkan"} ${_selectedQuizIds.length} quiz ke:',
              themeColor: _themeColor,
              items: targets,
              itemTitle: targetName,
              itemSubtitle: (_) => 'Folder di ${targetGroup.name}',
              itemIcon: Icons.folder_outlined,
              onSelect: (targetFolderId) async {
                final selectedItems = _allQuizItems
                    .where((q) => _selectedQuizIds.contains(q.id))
                    .toList();

                final isSameGroup = targetGroup.id == widget.group.id;
                final targetItems = isSameGroup
                    ? _allQuizItems
                    : await _storage.loadQuizItems(targetGroup.id);

                if (isCopy) {
                  final baseTs = DateTime.now().millisecondsSinceEpoch;
                  for (int i = 0; i < selectedItems.length; i++) {
                    final src = selectedItems[i];
                    final newId = '${baseTs}_$i';
                    final copiedItem = QuizItem(
                      id: newId,
                      groupId: targetGroup.id,
                      folderId: targetFolderId,
                      title: '${src.title} (Salinan)',
                      createdAt: DateTime.now().toIso8601String(),
                    );
                    targetItems.add(copiedItem);
                    final srcData = _quizDataMap[src.id];
                    if (srcData != null) {
                      await _quizFileService.saveQuiz(
                        QuizData(
                          id: newId,
                          title: copiedItem.title,
                          createdAt: copiedItem.createdAt,
                          shuffleQuestions: srcData.shuffleQuestions,
                          shuffleOptions: srcData.shuffleOptions,
                          parts: srcData.parts,
                        ),
                      );
                    }
                  }
                  await _storage.saveQuizItems(targetGroup.id, targetItems);
                } else {
                  if (isSameGroup) {
                    for (final item in selectedItems) {
                      item.folderId = targetFolderId;
                    }
                    await _saveQuizItems();
                  } else {
                    _allQuizItems.removeWhere(
                      (q) => _selectedQuizIds.contains(q.id),
                    );
                    for (final item in selectedItems) {
                      item.groupId = targetGroup.id;
                      item.folderId = targetFolderId;
                      targetItems.add(item);
                    }
                    await _saveQuizItems();
                    await _storage.saveQuizItems(targetGroup.id, targetItems);
                  }
                }

                _exitSelectMode();
                await _loadData();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${selectedItems.length} quiz berhasil ${isCopy ? "disalin" : "dipindahkan"} ke ${targetGroup.name}.',
                    ),
                    backgroundColor: _themeColor,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _handleBulkDelete() async {
    if (_selectedQuizIds.isEmpty) return;
    final count = _selectedQuizIds.length;
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Masal Quiz',
      message: 'Yakin ingin menghapus $count quiz yang dipilih?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      _allQuizItems.removeWhere((q) => _selectedQuizIds.contains(q.id));
    });
    await _saveQuizItems();
    _exitSelectMode();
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
      canPop: !_isSelectMode && _folderStack.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_isSelectMode) {
            _exitSelectMode();
          } else if (_folderStack.isNotEmpty) {
            setState(() => _folderStack.removeLast());
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isSelectMode
                ? '${_selectedQuizIds.length} dipilih'
                : _folderStack.isEmpty
                    ? widget.group.name
                    : _folderStack.last.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _themeColor,
          foregroundColor: Colors.white,
          leading: _isSelectMode
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _exitSelectMode,
                )
              : null,
          actions: _isSelectMode
              ? [
                  AppPopupMenuButton<String>(
                    icon: Icons.more_vert,
                    iconColor: Colors.white,
                    tooltip: 'Opsi Masal',
                    items: const [
                      AppPopupMenuItemData<String>(
                        value: 'copy_bulk',
                        label: 'Salin Masal',
                        icon: Icons.copy_all,
                        color: Colors.teal,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'move_bulk',
                        label: 'Pindahkan Masal',
                        icon: Icons.drive_file_move_outlined,
                        color: Colors.indigo,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'delete_bulk',
                        label: 'Hapus Masal',
                        icon: Icons.delete_outline,
                        isDestructive: true,
                        showDividerBefore: true,
                      ),
                    ],
                    onSelected: (val) {
                      if (val == 'copy_bulk') {
                        _handleBulkMoveOrCopy(isCopy: true);
                      } else if (val == 'move_bulk') {
                        _handleBulkMoveOrCopy(isCopy: false);
                      } else if (val == 'delete_bulk') {
                        _handleBulkDelete();
                      }
                    },
                  ),
                ]
              : [
                  AppPopupMenuButton<String>(
                    icon: Icons.sort,
                    iconColor: Colors.white,
                    tooltip: 'Urutkan File',
                    items: [
                      AppPopupMenuItemData<String>(
                        value: 'manual',
                        label: 'Urutan Manual (Waktu)',
                        icon: Icons.access_time,
                        color: _sortType == 'manual'
                            ? Colors.indigo
                            : Colors.grey,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'az',
                        label: 'Abjad: A -> Z',
                        icon: Icons.sort_by_alpha,
                        color: _sortType == 'az' ? Colors.teal : Colors.grey,
                      ),
                      AppPopupMenuItemData<String>(
                        value: 'za',
                        label: 'Abjad: Z -> A',
                        icon: Icons.sort_by_alpha,
                        color: _sortType == 'za' ? Colors.orange : Colors.grey,
                      ),
                    ],
                    onSelected: _updateSortType,
                  ),
                  IconButton(
                    icon: Icon(
                      _showSearchAddBar
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                    ),
                    tooltip: 'Cari & Tambah',
                    onPressed: () {
                      setState(() {
                        _showSearchAddBar = !_showSearchAddBar;
                        if (!_showSearchAddBar) {
                          _searchQuery = '';
                        }
                      });
                    },
                  ),
                ],
        ),
        body: Column(
          children: [
            if (_showSearchAddBar && !_isSelectMode)
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                color: _themeColor.withValues(alpha: 0.08),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Cari folder atau quiz...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: _themeColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: AppPopupMenuButton<String>(
                        icon: Icons.add_box_outlined,
                        iconColor: Colors.white,
                        tooltip: 'Tambah',
                        items: const [
                          AppPopupMenuItemData<String>(
                            value: 'quiz',
                            label: 'Buat Quiz Baru',
                            icon: Icons.quiz_outlined,
                            color: Colors.indigo,
                          ),
                          AppPopupMenuItemData<String>(
                            value: 'import_quiz',
                            label: 'Import Quiz',
                            icon: Icons.file_download_outlined,
                            color: Colors.deepPurple,
                          ),
                          AppPopupMenuItemData<String>(
                            value: 'folder',
                            label: 'Buat Folder Baru',
                            icon: Icons.create_new_folder_outlined,
                            color: Colors.teal,
                          ),
                        ],
                        onSelected: (val) {
                          if (val == 'quiz') {
                            _showAddQuizDialog();
                          } else if (val == 'import_quiz') {
                            _importQuizFile();
                          } else if (val == 'folder') {
                            _showAddSubFolderDialog();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            _buildBreadcrumb(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.folder_open_outlined,
                                  size: 64,
                                  color: _themeColor.withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Folder ini masih kosong',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Untuk menambah folder atau quiz baru, gunakan tombol (+) di pojok kanan atas.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            ...subFolders.map((folder) {
                              final childFolders = _allSubFolders
                                  .where((f) => f.parentId == folder.id)
                                  .length;
                              final childFiles = _allQuizItems
                                  .where((q) => q.folderId == folder.id)
                                  .length;
                              final infoParts = <String>[
                                if (childFolders > 0) '$childFolders Folder',
                                if (childFiles > 0) '$childFiles Quiz',
                              ];
                              return Card(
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
                                  subtitle: infoParts.isEmpty
                                      ? null
                                      : Text(infoParts.join(' • ')),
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
                              );
                            }),
                            ...quizItems.map((quiz) {
                              final data = _quizDataMap[quiz.id];
                              final createdAt = data?.createdAt ?? quiz.createdAt;
                              int earnedPoints = 0;
                              int totalPoints = 0;
                              int completedTotalPoints = 0;
                              if (data != null) {
                                for (final part in data.parts) {
                                  totalPoints += part.totalWeight;
                                  if (part.isCompleted) {
                                    earnedPoints += part.lastScore ?? 0;
                                    completedTotalPoints += part.totalWeight;
                                  }
                                }
                              }
                              final gradeValue = completedTotalPoints <= 0
                                  ? 0
                                  : ((earnedPoints / completedTotalPoints) * 100)
                                      .round()
                                      .clamp(0, 100);
                              final gradeColor = completedTotalPoints <= 0
                                  ? Colors.grey.shade700
                                  : ((earnedPoints / completedTotalPoints) >= 0.5
                                      ? (Color.lerp(Colors.orange.shade800, Colors.green.shade700, ((earnedPoints / completedTotalPoints) - 0.5) * 2) ?? Colors.green.shade700)
                                      : (Color.lerp(Colors.red.shade700, Colors.orange.shade800, (earnedPoints / completedTotalPoints) * 2) ?? Colors.red.shade700));
                              final isAllCorrect =
                                  totalPoints > 0 && earnedPoints == totalPoints;

                              final isSelected = _selectedQuizIds.contains(quiz.id);
                              final isLocked = _lockedQuizMap[quiz.id] ?? false;
                              final isInfoHidden =
                                  isLocked && !_quizDataMap.containsKey(quiz.id);

                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                color: isSelected
                                    ? _themeColor.withValues(alpha: 0.1)
                                    : null,
                                child: ListTile(
                                  leading: _isSelectMode
                                      ? Checkbox(
                                          value: isSelected,
                                          activeColor: _themeColor,
                                          onChanged: (_) {
                                            setState(() {
                                              if (isSelected) {
                                                _selectedQuizIds.remove(quiz.id);
                                                if (_selectedQuizIds.isEmpty) {
                                                  _isSelectMode = false;
                                                }
                                              } else {
                                                _selectedQuizIds.add(quiz.id);
                                              }
                                            });
                                          },
                                        )
                                      : CircleAvatar(
                                          backgroundColor: isLocked
                                              ? Colors.amber.withValues(alpha: 0.16)
                                              : _themeColor
                                                  .withValues(alpha: 0.12),
                                          child: Icon(
                                            isLocked
                                                ? Icons.lock
                                                : Icons.quiz_outlined,
                                            color: isLocked
                                                ? Colors.amber.shade800
                                                : _themeColor,
                                          ),
                                        ),
                                  title: Text(
                                    isInfoHidden ? '${quiz.id}.json' : quiz.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: isInfoHidden
                                      ? Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.lock_outline,
                                                size: 15,
                                                color: Colors.amber.shade700,
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.vpn_key_outlined,
                                                size: 15,
                                                color: Colors.grey.shade600,
                                              ),
                                            ],
                                          ),
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const SizedBox(height: 2),
                                            _buildColoredDateTime(createdAt),
                                            if (data?.expiresAt != null &&
                                                !(data!.isExpired &&
                                                    _dismissedExpiryNoticeIds
                                                        .contains(quiz.id))) ...[
                                              const SizedBox(height: 2),
                                              Builder(
                                                builder: (context) {
                                                  final expDt = DateTime.tryParse(
                                                          data.expiresAt!)
                                                      ?.toLocal();
                                                  final isExp = data.isExpired;
                                                  String expText =
                                                      data.expiresAt!;
                                                  if (expDt != null) {
                                                    String two(int n) => n
                                                        .toString()
                                                        .padLeft(2, '0');
                                                    expText =
                                                        '${two(expDt.day)}/${two(expDt.month)}/${expDt.year} ${two(expDt.hour)}:${two(expDt.minute)}';
                                                  }
                                                  return Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        isExp
                                                            ? Icons
                                                                .event_busy_rounded
                                                            : Icons
                                                                .event_available_rounded,
                                                        size: 13,
                                                        color: isExp
                                                            ? Colors.red.shade700
                                                            : Colors
                                                                .orange.shade800,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Flexible(
                                                        child: Text(
                                                          isExp
                                                              ? 'Masa berlaku habis ($expText)'
                                                              : 'Berlaku s/d $expText',
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isExp
                                                                ? Colors.red
                                                                    .shade700
                                                                : Colors.orange
                                                                    .shade800,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      if (isExp) ...[
                                                        const SizedBox(width: 4),
                                                        InkWell(
                                                          onTap: () {
                                                            setState(() {
                                                              _dismissedExpiryNoticeIds
                                                                  .add(quiz.id);
                                                            });
                                                          },
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                          child: Icon(
                                                            Icons.close,
                                                            size: 14,
                                                            color: Colors
                                                                .red.shade700,
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  );
                                                },
                                              ),
                                            ],
                                            const SizedBox(height: 2),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: gradeColor.withValues(
                                                    alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Poin: $earnedPoints / $totalPoints  •  Nilai: $gradeValue',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: gradeColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                  onTap: () async {
                                    if (_isSelectMode) {
                                      setState(() {
                                        if (isSelected) {
                                          _selectedQuizIds.remove(quiz.id);
                                          if (_selectedQuizIds.isEmpty) {
                                            _isSelectMode = false;
                                          }
                                        } else {
                                          _selectedQuizIds.add(quiz.id);
                                        }
                                      });
                                      return;
                                    }
                                    String? playPassword;
                                    if (isLocked) {
                                      final savedPwd = await _quizFileService
                                          .getSavedPassword(quiz.id);
                                      if (savedPwd != null &&
                                          savedPwd.isNotEmpty &&
                                          await _quizFileService
                                              .verifyQuizPassword(
                                                  quiz.id, savedPwd)) {
                                        playPassword = savedPwd;
                                      } else {
                                        if (savedPwd != null) {
                                          await _quizFileService
                                              .clearSavedPassword(quiz.id);
                                        }
                                        if (!context.mounted) return;
                                        final res =
                                            await QuizPasswordDialog.show(
                                          context,
                                          title: 'Buka File Terkunci',
                                          fileName: '${quiz.id}.json',
                                          confirmLabel: 'Buka',
                                          showRememberCheckbox: true,
                                          onVerifyPassword: (pwd) =>
                                              _quizFileService
                                                  .verifyQuizPassword(
                                                      quiz.id, pwd),
                                        );
                                        if (res == null) return;
                                        if (res.remember) {
                                          await _quizFileService.savePassword(
                                              quiz.id, res.password);
                                        }
                                        playPassword = res.password;
                                        final unlockedData =
                                            await _quizFileService
                                                .loadOrCreateDummyQuiz(
                                          quizId: quiz.id,
                                          title: quiz.title,
                                          createdAt: quiz.createdAt,
                                          password: playPassword,
                                        );
                                        if (unlockedData.title.isNotEmpty &&
                                            unlockedData.title != quiz.title) {
                                          quiz.title = unlockedData.title;
                                          await _saveQuizItems();
                                        }
                                      }
                                    }
                                    if (!context.mounted) return;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => MyQuizPlayScreen(
                                          quizItem: quiz,
                                          encryptionPassword: playPassword,
                                        ),
                                      ),
                                    ).then((_) => _loadData());
                                  },
                                  onLongPress: () {
                                    setState(() {
                                      _isSelectMode = true;
                                      _selectedQuizIds.add(quiz.id);
                                    });
                                  },
                                  trailing: _isSelectMode
                                      ? null
                                      : Builder(
                                          builder: (menuContext) =>
                                              AppPopupMenuButton<String>(
                                    items: [
                                      const AppPopupMenuItemData<String>(
                                        value: 'edit_quiz',
                                        label: 'Edit Quiz',
                                        icon: Icons.tune,
                                        color: Colors.indigo,
                                      ),
                                      const AppPopupMenuItemData<String>(
                                        value: 'rename',
                                        label: 'Ubah Judul',
                                        icon: Icons.edit,
                                        color: Colors.teal,
                                      ),
                                      const AppPopupMenuItemData<String>(
                                        value: 'export',
                                        label: 'Bagikan File Kuis',
                                        icon: Icons.share_outlined,
                                        color: Colors.deepPurple,
                                      ),
                                      AppPopupMenuItemData<String>(
                                        value: isLocked
                                            ? 'remove_password'
                                            : 'set_password',
                                        label: isLocked
                                            ? 'Hapus Kunci Password'
                                            : 'Kunci dengan Password',
                                        icon: isLocked
                                            ? Icons.lock_open
                                            : Icons.lock_outline,
                                        color: Colors.amber.shade800,
                                      ),
                                      if (isLocked &&
                                          (_rememberedQuizMap[quiz.id] ?? false))
                                        const AppPopupMenuItemData<String>(
                                          value: 'clear_remembered_password',
                                          label: 'Hapus Ingatan Password',
                                          icon: Icons.key_off_outlined,
                                          color: Colors.deepOrange,
                                        ),
                                      const AppPopupMenuItemData<String>(
                                        value: 'delete',
                                        label: 'Hapus Quiz',
                                        icon: Icons.delete_outline,
                                        isDestructive: true,
                                        showDividerBefore: true,
                                      ),
                                    ],
                                    onSelected: (val) async {
                                      if (val == 'export') {
                                        await _exportQuizFile(
                                          quiz,
                                          anchorContext: menuContext,
                                        );
                                      } else if (val == 'edit_quiz') {
                                        String? editPassword;
                                        if (isLocked) {
                                          final savedEditPwd =
                                              await _quizFileService
                                                  .getSavedEditPassword(quiz.id);
                                          if (savedEditPwd != null &&
                                              savedEditPwd.isNotEmpty &&
                                              await _quizFileService
                                                  .verifyQuizPassword(
                                                      quiz.id, savedEditPwd)) {
                                            editPassword = savedEditPwd;
                                          } else {
                                            if (savedEditPwd != null) {
                                              await _quizFileService
                                                  .clearSavedEditPassword(
                                                      quiz.id);
                                            }
                                            if (!context.mounted) return;
                                            final res =
                                                await QuizPasswordDialog.show(
                                              context,
                                              title: 'Verifikasi Edit Quiz',
                                              fileName: '${quiz.id}.json',
                                              confirmLabel: 'Buka Editor',
                                              showRememberCheckbox: true,
                                              onVerifyPassword: (pwd) =>
                                                  _quizFileService
                                                      .verifyQuizPassword(
                                                          quiz.id, pwd),
                                            );
                                            if (res == null) return;
                                            if (res.remember) {
                                              await _quizFileService
                                                  .saveEditPassword(
                                                      quiz.id, res.password);
                                            }
                                            editPassword = res.password;
                                          }
                                        }
                                        if (!context.mounted) return;
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                MyQuizEditScreen(
                                              quizItem: quiz,
                                              encryptionPassword: editPassword,
                                            ),
                                          ),
                                        ).then((_) => _loadData());
                                      } else if (val == 'rename') {
                                        _showRenameQuizDialog(quiz);
                                      } else if (val == 'set_password') {
                                        final res =
                                            await QuizPasswordDialog.show(
                                          context,
                                          title: 'Kunci File dengan Password',
                                          fileName: '${quiz.id}.json',
                                          confirmLabel: 'Kunci',
                                          showRememberCheckbox: false,
                                        );
                                        if (res != null) {
                                          await _quizFileService
                                              .encryptQuizFile(
                                                  quiz.id, res.password);
                                          _loadData();
                                        }
                                      } else if (val == 'remove_password') {
                                        final res =
                                            await QuizPasswordDialog.show(
                                          context,
                                          title: 'Hapus Kunci Password',
                                          fileName: '${quiz.id}.json',
                                          confirmLabel: 'Hapus Kunci',
                                          showRememberCheckbox: false,
                                          onVerifyPassword: (pwd) =>
                                              _quizFileService
                                                  .verifyQuizPassword(
                                                      quiz.id, pwd),
                                        );
                                        if (res != null) {
                                          await _quizFileService
                                              .decryptQuizFile(
                                                  quiz.id, res.password);
                                          _loadData();
                                        }
                                      } else if (val ==
                                          'clear_remembered_password') {
                                        await _quizFileService
                                            .clearSavedPassword(quiz.id);
                                        await _quizFileService
                                            .clearSavedEditPassword(quiz.id);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Ingatan password dihapus.',
                                              ),
                                            ),
                                          );
                                        }
                                        _loadData();
                                      } else if (val == 'delete') {
                                        _confirmDeleteQuiz(quiz);
                                      }
                                    },
                                  ),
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

import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/drawer_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/grouped_section_layout.dart';
import 'package:rutinitasku/core/presentation/widgets/interactive_grid_card.dart';
import 'package:rutinitasku/core/presentation/widgets/interactive_section_header.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/universal_empty_state.dart';
import '../../data/models/quiz_folder_model.dart';
import 'my_quiz_detail_screen.dart';

class MyQuizScreen extends StatefulWidget {
  const MyQuizScreen({super.key});

  @override
  State<MyQuizScreen> createState() => _MyQuizScreenState();
}

class _MyQuizScreenState extends State<MyQuizScreen> {
  final MyQuizStorageService _storage = MyQuizStorageService();
  final Color _themeColor = Colors.indigo;

  List<QuizFolder> _folders = [];
  final Set<String> _collapsedSections = {};
  bool _isLoading = true;
  bool _isSectionEditMode = false;
  bool _isPageEditMode = false;
  bool _showHiddenGroups = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final loaded = await _storage.loadFolders();
    if (!mounted) return;
    setState(() {
      _folders = loaded;
      _isLoading = false;
    });
  }

  Future<void> _saveData() async {
    await _storage.saveFolders(_folders);
  }

  Map<String, List<QuizFolder>> get _groupedFolders {
    final Map<String, List<QuizFolder>> grouped = {};
    final query = _searchQuery.trim().toLowerCase();
    for (final folder in _folders) {
      if (!_showHiddenGroups && folder.isHidden) {
        continue;
      }
      if (query.isNotEmpty &&
          !folder.name.toLowerCase().contains(query) &&
          !folder.sectionCategory.toLowerCase().contains(query)) {
        continue;
      }
      final section = folder.sectionCategory.isEmpty
          ? 'Umum'
          : folder.sectionCategory;
      grouped.putIfAbsent(section, () => []).add(folder);
    }
    return grouped;
  }

  void _showSequentialAddDialog() {
    final sectionController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Langkah 1: Buat Seksi Kategori'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: sectionController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama Seksi',
              hintText: 'Contoh: Pemrograman, Bahasa, Umum',
              border: OutlineInputBorder(),
            ),
            validator: (val) => val == null || val.trim().isEmpty
                ? 'Nama seksi wajib diisi'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _themeColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              final sectionName = sectionController.text.trim();
              Navigator.pop(context);
              _showAddFolderDialog(sectionName);
            },
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
  }

  void _showAddFolderDialog(String sectionName) {
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String selectedIcon = '📁';
    const icons = ['📁', '📚', '🧠', '📝', '🎯', '💡', '🔬', '🗂️'];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Buat Folder di "$sectionName"'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Ikon:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: icons.map((emoji) {
                    final isSelected = selectedIcon == emoji;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedIcon = emoji),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _themeColor.withValues(alpha: 0.15)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? _themeColor
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Folder',
                    hintText: 'Contoh: Soal Flutter Dasar',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Nama folder wajib diisi'
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _themeColor,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final newFolder = QuizFolder(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: nameController.text.trim(),
                  icon: selectedIcon,
                  sectionCategory: sectionName,
                  orderIndex: _folders.length,
                );
                setState(() {
                  _folders.add(newFolder);
                  _collapsedSections.remove(sectionName);
                });
                await _saveData();
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRenameFolderDialog(QuizFolder folder) {
    final nameController = TextEditingController(text: folder.name);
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
              'Ubah Nama & Ikon',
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
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nama Grup',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Nama grup wajib diisi'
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
                    folder.name = nameController.text.trim();
                    folder.icon = iconText.isEmpty ? '📁' : iconText;
                  });
                  await _saveData();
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

  void _showMoveFolderSectionDialog(QuizFolder folder) {
    final availableSections = _groupedFolders.keys
        .where((s) => s != folder.sectionCategory)
        .toList();

    if (availableSections.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada seksi tujuan lain yang tersedia.'),
        ),
      );
      return;
    }

    MoveTargetPickerDialog.showSingleLevel<String>(
      context: context,
      title: 'Pindah Seksi',
      subtitleLabel: 'Pindahkan "${folder.name}" ke Seksi:',
      themeColor: _themeColor,
      items: availableSections,
      itemTitle: (sectionName) => sectionName,
      itemSubtitle: (_) => 'Seksi MyQuiz',
      itemIcon: Icons.folder_open,
      onSelect: (sectionName) async {
        setState(() {
          folder.sectionCategory = sectionName;
        });
        await _saveData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Folder "${folder.name}" dipindahkan ke seksi "$sectionName"',
            ),
            backgroundColor: _themeColor,
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteFolder(QuizFolder folder) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Folder',
      message: 'Yakin ingin menghapus folder "${folder.name}"?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      _folders.removeWhere((f) => f.id == folder.id);
    });
    await _saveData();
  }

  void _showRenameSectionDialog(String oldSectionName) {
    final controller = TextEditingController(text: oldSectionName);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubah Nama Seksi'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama Seksi',
              border: OutlineInputBorder(),
            ),
            validator: (val) => val == null || val.trim().isEmpty
                ? 'Nama seksi wajib diisi'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _themeColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final newName = controller.text.trim();
              setState(() {
                for (final f in _folders) {
                  if (f.sectionCategory == oldSectionName) {
                    f.sectionCategory = newName;
                  }
                }
                if (_collapsedSections.remove(oldSectionName)) {
                  _collapsedSections.add(newName);
                }
              });
              await _saveData();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSection(String sectionName) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Seksi',
      message:
          'Yakin ingin menghapus seksi "$sectionName" beserta semua folder di dalamnya?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      _folders.removeWhere((f) => f.sectionCategory == sectionName);
      _collapsedSections.remove(sectionName);
    });
    await _saveData();
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _groupedFolders;
    final sectionKeys = grouped.keys.toList();

    return GroupedSectionLayout<QuizFolder>(
      title: 'MyQuiz',
      drawer: const DrawerMenu(isMyQuizActive: true),
      isLoading: _isLoading,
      isEmpty: _folders.isEmpty,
      sectionKeys: sectionKeys,
      groupedItems: grouped,
      isSectionCollapsed: (key) => _collapsedSections.contains(key),
      isSelectMode: false,
      selectedItemsCount: 0,
      onClearSelection: () {},
      enableSearch: true,
      enableMultiSelect: false,
      onSearchChanged: (val) => setState(() => _searchQuery = val),
      onAddPressed: _showSequentialAddDialog,
      additionalAction: IconButton(
        icon: Icon(
          _showHiddenGroups ? Icons.visibility : Icons.visibility_off,
          color: Colors.white,
        ),
        tooltip: _showHiddenGroups
            ? 'Sembunyikan Grup Nonaktif'
            : 'Tampilkan Grup Tersembunyi',
        onPressed: () => setState(() => _showHiddenGroups = !_showHiddenGroups),
      ),
      emptyStateView: UniversalEmptyState(
        icon: Icons.quiz_outlined,
        title: 'Belum ada seksi & folder MyQuiz',
        description:
            'Buat seksi kategori terlebih dahulu, lalu tambahkan folder kuis di dalamnya.',
        buttonLabel: 'Buat Seksi & Folder',
        themeColor: _themeColor,
        onPressed: _showSequentialAddDialog,
      ),
      sectionHeaderBuilder: (context, index, sectionKey, isLayoutEditMode) {
        final isCollapsed = _collapsedSections.contains(sectionKey);
        return InteractiveSectionHeader(
          sectionName: sectionKey,
          itemCount: grouped[sectionKey]?.length ?? 0,
          themeColor: _themeColor,
          isEditMode: isLayoutEditMode ? true : _isSectionEditMode,
          isCollapsed: isCollapsed,
          isUpperCase: true,
          isFirst: index == 0,
          isLast: index == sectionKeys.length - 1,
          onToggleCollapse: () {
            setState(() {
              if (isCollapsed) {
                _collapsedSections.remove(sectionKey);
              } else {
                _collapsedSections.add(sectionKey);
              }
            });
          },
          onToggleEdit: () =>
              setState(() => _isSectionEditMode = !_isSectionEditMode),
          onEditName: () => _showRenameSectionDialog(sectionKey),
          onDelete: () => _confirmDeleteSection(sectionKey),
          onAddItem: () => _showAddFolderDialog(sectionKey),
        );
      },
      gridItemBuilder:
          (context, folder, index, sectionItems, isLayoutEditMode) {
            return InteractiveGridCard(
              themeColor: _themeColor,
              isEditMode: isLayoutEditMode ? true : _isPageEditMode,
              isHiddenStyle: folder.isHidden,
              isFirst: index == 0,
              isLast: index == sectionItems.length - 1,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MyQuizDetailScreen(group: folder),
                  ),
                );
              },
              onLongPress: () =>
                  setState(() => _isPageEditMode = !_isPageEditMode),
              popupMenuItems: AppPopupMenuHelper.buildEntries<String>([
                const AppPopupMenuItemData<String>(
                  value: 'edit',
                  label: 'Ubah Nama & Ikon',
                  icon: Icons.edit,
                  color: Colors.teal,
                ),
                const AppPopupMenuItemData<String>(
                  value: 'move_section',
                  label: 'Pindahkan Seksi',
                  icon: Icons.drive_file_move_outlined,
                  color: Colors.indigo,
                ),
                AppPopupMenuItemData<String>(
                  value: 'toggle_visibility',
                  label: folder.isHidden ? 'Tampilkan Grup' : 'Sembunyikan Grup',
                  icon: folder.isHidden
                      ? Icons.visibility
                      : Icons.visibility_off,
                  color: Colors.blueGrey,
                ),
                const AppPopupMenuItemData<String>(
                  value: 'delete',
                  label: 'Hapus Grup',
                  icon: Icons.delete_outline,
                  isDestructive: true,
                  showDividerBefore: true,
                ),
              ]),
              onPopupSelected: (value) async {
                if (value == 'edit') {
                  _showRenameFolderDialog(folder);
                } else if (value == 'move_section') {
                  _showMoveFolderSectionDialog(folder);
                } else if (value == 'toggle_visibility') {
                  setState(() {
                    folder.isHidden = !folder.isHidden;
                  });
                  await _saveData();
                } else if (value == 'delete') {
                  _confirmDeleteFolder(folder);
                }
              },
              content: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(folder.icon, style: const TextStyle(fontSize: 34)),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      folder.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
    );
  }
}

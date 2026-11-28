import 'dart:io';

import 'package:flutter/material.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/documents/data/models/document_model.dart';
import 'package:rutinitasku/features/documents/data/services/document_file_service.dart';
import 'package:rutinitasku/features/documents/presentation/controllers/documents_controller.dart';
import 'base_popup_dialog.dart';

typedef DocumentFileSelection = ({
  String groupId,
  String relativePath,
  String fileName,
});

/// Dialog penjelajah hierarkis Group -> Folder -> Berkas yang reusable
/// untuk memilih satu Group, Folder, atau Berkas dari My Documents.
class DocumentTargetPickerDialog extends StatefulWidget {
  final String? baseDirOverride;

  const DocumentTargetPickerDialog({super.key, this.baseDirOverride});

  static Future<DocumentFileSelection?> show(
    BuildContext context, {
    String? baseDirOverride,
  }) {
    return showDialog<DocumentFileSelection>(
      context: context,
      builder: (_) =>
          DocumentTargetPickerDialog(baseDirOverride: baseDirOverride),
    );
  }

  @override
  State<DocumentTargetPickerDialog> createState() =>
      _DocumentTargetPickerDialogState();
}

class _DocumentTargetPickerDialogState
    extends State<DocumentTargetPickerDialog> {
  final DocumentsController _documentsController = DocumentsController();
  late DocumentFileService _fileService;

  bool _isLoading = true;
  DocumentGroup? _selectedGroup;
  String? _currentFolderId;
  List<DocumentFolder> _childFolders = [];
  List<File> _files = [];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initAndLoad() async {
    final baseDir =
        widget.baseDirOverride ?? await StorageService().getBaseDirSetting();
    _fileService = DocumentFileService(baseDir: baseDir);
    await _documentsController.loadGroupsData();
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Future<void> _openGroup(DocumentGroup group) async {
    _selectedGroup = group;
    _currentFolderId = null;
    await _loadCurrentDirectory();
  }

  Future<void> _openFolder(String? folderId) async {
    _currentFolderId = folderId;
    await _loadCurrentDirectory();
  }

  Future<void> _loadCurrentDirectory() async {
    final group = _selectedGroup;
    if (group == null) return;
    setState(() => _isLoading = true);

    final relPath = _documentsController.folderRelativePath(
      group,
      _currentFolderId,
    );
    final listing = await _fileService.listDirectory(
      group.id,
      relativePath: relPath,
    );
    final folders = _documentsController.getChildFolders(
      group,
      _currentFolderId,
    );

    if (!mounted) return;
    setState(() {
      _childFolders = folders;
      _files = listing.files;
      _isLoading = false;
    });
  }

  void _goBackOneLevel() {
    if (_selectedGroup == null) return;
    if (_currentFolderId == null) {
      setState(() {
        _selectedGroup = null;
        _childFolders = [];
        _files = [];
      });
      return;
    }
    final current = _selectedGroup!.folders
        .where((f) => f.id == _currentFolderId)
        .firstOrNull;
    _openFolder(current?.parentId);
  }

  String _breadcrumbText() {
    if (_selectedGroup == null) return 'Pilih Group Dokumen';
    if (_currentFolderId == null) return _selectedGroup!.groupName;
    final byId = {for (final f in _selectedGroup!.folders) f.id: f};
    final chain = <DocumentFolder>[];
    String? current = _currentFolderId;
    final visited = <String>{};
    while (current != null && current.isNotEmpty && visited.add(current)) {
      final folder = byId[current];
      if (folder == null) break;
      chain.add(folder);
      current = folder.parentId;
    }
    return '${_selectedGroup!.groupName} / ${chain.reversed.map((f) => f.name).join(' / ')}';
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    return BasePopupDialog(
      title: const Row(
        children: [
          Icon(Icons.folder_special_rounded, color: Colors.white, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Pilih Target My Documents',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      themeColor: Colors.teal,
      titleColor: Colors.white,
      content: SizedBox(
        width: double.maxFinite,
        height: 440,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.teal.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: Colors.teal,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tap baris untuk membuka isi, atau tekan ikon ✓ untuk memilih Group/Folder langsung.',
                        style: TextStyle(fontSize: 11.5, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (_selectedGroup != null) ...[
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _goBackOneLevel,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 14,
                              color: Colors.teal,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Kembali',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.teal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _breadcrumbText(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: _selectedGroup == null
                      ? 'Cari group dokumen...'
                      : 'Cari folder atau berkas...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.teal),
                      )
                    : _selectedGroup == null
                    ? _buildGroupList(q)
                    : _buildDirectoryList(q),
              ),
            ],
          ),
        ),
      ),
      footer: TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('Batal', style: TextStyle(color: Colors.grey.shade700)),
      ),
    );
  }

  Widget _buildGroupList(String query) {
    final groups = _documentsController.allGroupRaw
        .where(
          (g) => query.isEmpty || g.groupName.toLowerCase().contains(query),
        )
        .toList();
    if (groups.isEmpty) {
      return const Center(
        child: Text(
          'Tidak ada group dokumen.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView.separated(
      itemCount: groups.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (ctx, i) {
        final g = groups[i];
        return _buildCardTile(
          leading: Text(
            g.icon.isEmpty ? '📁' : g.icon,
            style: const TextStyle(fontSize: 20),
          ),
          title: g.groupName,
          subtitle: '${g.folders.length} Folder',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.teal,
                  size: 20,
                ),
                tooltip: 'Pilih Group Ini',
                onPressed: () {
                  Navigator.pop<DocumentFileSelection>(context, (
                    groupId: g.id,
                    relativePath: '',
                    fileName: '${g.icon.isEmpty ? '📁' : g.icon} ${g.groupName}',
                  ));
                },
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.teal),
            ],
          ),
          onTap: () => _openGroup(g),
        );
      },
    );
  }

  Widget _buildDirectoryList(String query) {
    final folders = _childFolders
        .where((f) => query.isEmpty || f.name.toLowerCase().contains(query))
        .toList();
    final files = _files
        .where(
          (f) =>
              query.isEmpty ||
              _fileService.fileName(f).toLowerCase().contains(query),
        )
        .toList();

    if (folders.isEmpty && files.isEmpty) {
      return const Center(
        child: Text('Folder kosong.', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView(
      children: [
        for (int i = 0; i < folders.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _buildCardTile(
            leading: Text(
              folders[i].icon.isEmpty ? '📁' : folders[i].icon,
              style: const TextStyle(fontSize: 20),
            ),
            title: folders[i].name,
            subtitle: 'Folder',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Colors.teal,
                    size: 20,
                  ),
                  tooltip: 'Pilih Folder Ini',
                  onPressed: () {
                    final relPath = _documentsController.folderRelativePath(
                      _selectedGroup!,
                      folders[i].id,
                    );
                    Navigator.pop<DocumentFileSelection>(context, (
                      groupId: _selectedGroup!.id,
                      relativePath: relPath,
                      fileName: '📁 ${folders[i].name}',
                    ));
                  },
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.teal),
              ],
            ),
            onTap: () => _openFolder(folders[i].id),
          ),
        ],
        if (folders.isNotEmpty && files.isNotEmpty) const SizedBox(height: 6),
        for (int i = 0; i < files.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _buildCardTile(
            leading: const Icon(
              Icons.insert_drive_file_rounded,
              color: Colors.blueGrey,
              size: 20,
            ),
            title: _fileService.fileName(files[i]),
            subtitle: 'Berkas',
            trailing: const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.teal,
              size: 20,
            ),
            onTap: () {
              final relPath = _fileService.relativePath(
                _selectedGroup!.id,
                files[i],
              );
              Navigator.pop<DocumentFileSelection>(context, (
                groupId: _selectedGroup!.id,
                relativePath: relPath,
                fileName: _fileService.fileName(files[i]),
              ));
            },
          ),
        ],
      ],
    );
  }

  Widget _buildCardTile({
    required Widget leading,
    required String title,
    String? subtitle,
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              )
            : null,
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}

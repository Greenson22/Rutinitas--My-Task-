// lib/features/prompt/presentation/screens/prompt_detail_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import '../../../../core/services/assistive_ball_service.dart';
import 'package:flutter/services.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/adaptive_banner_ad.dart'; // <--- IMPORT WIDGET ADMOB BARU DARI CORE[cite: 2]
import '../../../../core/presentation/widgets/base_detail_list_screen.dart';
import '../../../../core/presentation/widgets/universal_empty_state.dart';
import '../../data/models/prompt_model.dart';
import '../controllers/prompt_controller.dart';
import '../widgets/prompt_detail_screen/add_prompt_item_dialog.dart';

class PromptDetailScreen extends StatefulWidget {
  final PromptGroup promptGroup;

  const PromptDetailScreen({super.key, required this.promptGroup});

  @override
  State<PromptDetailScreen> createState() => _PromptDetailScreenState();
}

class _PromptDetailScreenState extends State<PromptDetailScreen> {
  late PromptGroup _currentGroup;
  final PromptController _controller = PromptController();

  @override
  void initState() {
    super.initState();
    // Langsung gunakan data group yang dioper dari halaman utama
    _currentGroup = widget.promptGroup;

    // Pastikan controller memuat data seluruh group di background
    // karena fungsi riwayat versi di PromptController mengandalkan list internal '_promptGroups'.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AssistiveBallService.instance.setCurrentPage(
          PinnedPageItem(
            id: 'prompt_detail_${widget.promptGroup.id}',
            title: widget.promptGroup.title,
            subtitle: 'Prompt Detail',
            routeType: 'prompt_detail',
            payload: widget.promptGroup.id,
          ),
        );
        _controller.loadAllPrompts(context);
      }
    });
  }

  @override
  void dispose() {
    _controller.clearSelectedPrompts();
    super.dispose();
  }

  void _openAddPromptDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AddPromptItemDialog(
        currentGroup: _currentGroup,
        controller: _controller,
        onPromptAdded: (updatedGroup) {
          setState(() {
            _currentGroup = updatedGroup;
          });
        },
      ),
    );
  }

  void _openEditPromptDialog(PromptItem item) {
    final titleController = TextEditingController(text: item.actAs);
    final descController = TextEditingController(text: item.description ?? '');
    final contentController = TextEditingController(
      text: item.activeVersion.content,
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        title: Row(
          children: const [
            Icon(Icons.edit_note, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text('Edit Data Prompt', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Bertindak Sebagai (Act As)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Judul act as wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi Singkat',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: contentController,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Isi Perintah Konten Utama Prompt',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Isi prompt wajib diisi'
                      : null,
                ),
              ],
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Batal',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                onPressed: () async {
                  if (formKey.currentState!.validate()) {
                    final res = await _controller.editPromptItem(
                      group: _currentGroup,
                      itemId: item.id,
                      newActAs: titleController.text,
                      newDescription: descController.text,
                      newContent: contentController.text,
                      context: context,
                    );
                    if (res != null && mounted) {
                      setState(() {
                        _currentGroup = res;
                      });
                    }
                    if (context.mounted) Navigator.pop(ctx);
                  }
                },
                child: const Text(
                  'Simpan',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openManualReorderDialog() async {
    final reordered = List<PromptItem>.from(_currentGroup.prompts);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => BasePopupDialog(
          themeColor: Colors.indigo,
          titleColor: Colors.white,
          title: const Row(
            children: [
              Icon(Icons.drag_indicator_rounded, color: Colors.white, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Atur Urutan Manual',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Padding(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                itemCount: reordered.length,
                onReorder: (oldIndex, newIndex) {
                  setDialogState(() {
                    if (newIndex > oldIndex) newIndex -= 1;
                    final item = reordered.removeAt(oldIndex);
                    reordered.insert(newIndex, item);
                  });
                },
                itemBuilder: (context, index) {
                  final item = reordered[index];
                  return Card(
                    key: ValueKey(item.id),
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 6),
                    color: Colors.grey.shade50,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 13,
                        backgroundColor: Colors.indigo.withValues(alpha: 0.12),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                      ),
                      title: Text(
                        item.actAs,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.drag_handle_rounded,
                        color: Colors.grey,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    'Simpan Urutan',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      await _controller.reorderPromptItems(
        group: _currentGroup,
        reorderedPrompts: reordered,
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> _showDeleteSingleDialog(PromptItem item) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Prompt?',
      message:
          'Apakah Anda yakin ingin menghapus prompt "${item.actAs}" secara permanen?',
      confirmText: 'Hapus',
      themeColor: Colors.redAccent,
    );
    if (!confirmed || !mounted) return;
    final res = await _controller.deletePromptItem(
      group: _currentGroup,
      itemId: item.id,
      context: context,
    );
    if (res != null && mounted) {
      setState(() {
        _currentGroup = res;
      });
    }
  }

  Future<void> _showMoveOrCopyBoxPicker(
    PromptItem item, {
    required bool isCopy,
  }) async {
    if (_controller.promptGroups.isEmpty) {
      await _controller.loadAllPrompts(context);
    }
    if (!mounted) return;

    final targetGroups = _controller.promptGroups.where((g) {
      if (g.id.startsWith("CORRUPTED_")) return false;
      if (!isCopy && g.id == _currentGroup.id) return false;
      return true;
    }).toList();

    if (targetGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada box tujuan yang tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await MoveTargetPickerDialog.showGrouped<PromptGroup>(
      context: context,
      title: isCopy
          ? 'Salin "${item.actAs}" ke Box'
          : 'Pindahkan "${item.actAs}" ke Box',
      themeColor: isCopy ? Colors.teal : Colors.indigo,
      items: targetGroups,
      sectionOf: (g) => g.sectionName.isEmpty ? 'GENERAL' : g.sectionName,
      itemTitle: (g) => g.title,
      itemIconEmoji: (g) => g.icon,
      onSelect: (targetG) async {
        final res = await _controller.moveOrCopyPromptItem(
          sourceGroup: _currentGroup,
          targetGroup: targetG,
          item: item,
          isCopy: isCopy,
          context: context,
        );
        if (res != null && mounted) {
          setState(() {
            _currentGroup = res;
          });
        }
      },
    );
  }

  void _showMassMoveDialog(
    List<PromptItem> selectedItems, {
    bool isCopy = false,
  }) {
    final targetGroups = _controller.promptGroups.where((g) {
      if (g.id.startsWith("CORRUPTED_")) return false;
      if (!isCopy && g.id == _currentGroup.id) return false;
      return true;
    }).toList();

    if (targetGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada box tujuan yang tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    MoveTargetPickerDialog.showGrouped<PromptGroup>(
      context: context,
      title: isCopy
          ? 'Salin ${selectedItems.length} Prompt'
          : 'Pindahkan ${selectedItems.length} Prompt',
      themeColor: isCopy ? Colors.teal : Colors.indigo,
      items: targetGroups,
      sectionOf: (g) => g.sectionName.isEmpty ? 'GENERAL' : g.sectionName,
      itemTitle: (g) => g.title,
      itemIconEmoji: (g) => g.icon,
      onSelect: (targetG) async {
        if (isCopy) {
          PromptGroup? updated = _currentGroup;
          for (var item in selectedItems) {
            if (!mounted) return;
            final res = await _controller.moveOrCopyPromptItem(
              sourceGroup: updated ?? _currentGroup,
              targetGroup: targetG,
              item: item,
              isCopy: true,
              context: context,
            );
            if (res != null) updated = res;
          }
          if (updated != null && mounted) {
            setState(() {
              _currentGroup = updated!;
            });
          }
          return;
        }

        _controller.clearSelectedPrompts();
        for (var item in selectedItems) {
          _controller.toggleSelectPromptItem(item.id);
        }
        final res = await _controller.moveSelectedPromptItems(
          sourceGroup: _currentGroup,
          targetGroup: targetG,
          context: context,
        );
        if (res != null && mounted) {
          setState(() {
            _currentGroup = res;
          });
        }
      },
    );
  }

  void _openVersionSelectorDialog(PromptItem item) {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return BasePopupDialog(
              themeColor: Colors.indigo,
              titleColor: Colors.white,
              title: Row(
                children: [
                  const Icon(
                    Icons.history_toggle_off_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Versi: ${item.actAs}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
              content: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: item.versions.length,
                        itemBuilder: (c, idx) {
                          final version = item.versions[idx];
                          final bool isActive =
                              item.activeVersionId == version.id;
                          return Card(
                            elevation: 0,
                            color: isActive
                                ? Colors.indigo.withOpacity(0.06)
                                : Colors.grey.shade50,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: isActive
                                    ? Colors.indigo.withOpacity(0.3)
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              title: Text(
                                version.versionName,
                                style: TextStyle(
                                  fontWeight: isActive
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isActive
                                      ? Colors.indigo
                                      : Colors.black87,
                                ),
                              ),
                              subtitle: Text(
                                version.content,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                      color: Colors.indigo,
                                    ),
                                    onPressed: () {
                                      _openEditVersionNameDialog(
                                        item,
                                        version,
                                        () {
                                          setModalState(() {});
                                          setState(() {});
                                        },
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 16,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: item.versions.length <= 1
                                        ? null
                                        : () async {
                                            final confirmed =
                                                await ConfirmDialog.show(
                                                  context: context,
                                                  title: 'Hapus Versi?',
                                                  message:
                                                      'Apakah Anda yakin ingin menghapus versi "${version.versionName}"?',
                                                  confirmText: 'Hapus',
                                                  themeColor: Colors.redAccent,
                                                );
                                            if (!confirmed || !context.mounted) {
                                              return;
                                            }
                                            if (_controller
                                                .promptGroups
                                                .isEmpty) {
                                              await _controller.loadAllPrompts(
                                                context,
                                              );
                                            }
                                            if (!context.mounted) return;
                                            await _controller
                                                .deletePromptVersion(
                                                  group: _currentGroup,
                                                  itemId: item.id,
                                                  versionId: version.id,
                                                  context: context,
                                                );
                                            final updatedGroup = _controller
                                                .promptGroups
                                                .firstWhere(
                                                  (g) =>
                                                      g.id == _currentGroup.id,
                                                  orElse: () => _currentGroup,
                                                );
                                            setModalState(() {
                                              item = updatedGroup.prompts
                                                  .firstWhere(
                                                    (p) => p.id == item.id,
                                                  );
                                            });
                                            setState(() {
                                              _currentGroup = updatedGroup;
                                            });
                                          },
                                  ),
                                  if (!isActive)
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.indigo,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () async {
                                        if (_controller.promptGroups.isEmpty) {
                                          await _controller.loadAllPrompts(
                                            context,
                                          );
                                        }
                                        await _controller.switchPromptVersion(
                                          group: _currentGroup,
                                          itemId: item.id,
                                          versionId: version.id,
                                          context: context,
                                        );
                                        final updatedGroup = _controller
                                            .promptGroups
                                            .firstWhere(
                                              (g) => g.id == _currentGroup.id,
                                              orElse: () => _currentGroup,
                                            );
                                        setModalState(() {
                                          item = updatedGroup.prompts
                                              .firstWhere(
                                                (p) => p.id == item.id,
                                              );
                                        });
                                        setState(() {
                                          _currentGroup = updatedGroup;
                                        });
                                      },
                                      child: const Text(
                                        'Gunakan',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                        ),
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.check_circle,
                                      color: Colors.teal,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                        ),
                        icon: const Icon(
                          Icons.add,
                          color: Colors.white,
                          size: 16,
                        ),
                        label: const Text(
                          'Buat Duplikat Versi Baru',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: () {
                          _openCreateNewVersionDialog(item, () {
                            final updatedGroup = _controller.promptGroups
                                .firstWhere(
                                  (g) => g.id == _currentGroup.id,
                                  orElse: () => _currentGroup,
                                );

                            setModalState(() {
                              item = updatedGroup.prompts.firstWhere(
                                (p) => p.id == item.id,
                              );
                            });

                            setState(() {
                              _currentGroup = updatedGroup;
                            });
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openEditVersionNameDialog(
    PromptItem item,
    PromptVersion version,
    VoidCallback onUpdated,
  ) {
    final nameController = TextEditingController(text: version.versionName);
    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.edit_outlined, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ubah Nama Versi',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Tag Penanda Versi',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                onPressed: () async {
                  if (nameController.text.trim().isNotEmpty) {
                    if (_controller.promptGroups.isEmpty) {
                      await _controller.loadAllPrompts(context);
                    }
                    if (!context.mounted) return;
                    await _controller.editPromptVersionName(
                      group: _currentGroup,
                      itemId: item.id,
                      versionId: version.id,
                      newVersionName: nameController.text,
                      context: context,
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                    }
                    onUpdated();
                  }
                },
                child: const Text(
                  'Simpan',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCreateNewVersionDialog(PromptItem item, VoidCallback onUpdated) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => BasePopupDialog(
        themeColor: Colors.teal,
        titleColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.add_circle_outline, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Buat Versi Baru',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: nameController,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nama Versi Baru',
              hintText: 'Misal: v${item.versions.length + 1}.0 (Optimasi)',
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                onPressed: () async {
                  if (_controller.promptGroups.isEmpty) {
                    await _controller.loadAllPrompts(context);
                  }
                  if (!context.mounted) return;

                  await _controller.createNewPromptVersion(
                    group: _currentGroup,
                    itemId: item.id,
                    versionName: nameController.text,
                    context: context,
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                  }
                  onUpdated();
                },
                child: const Text(
                  'Duplikat',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ================= TANGANI KEADAAN AWAL KOSONG DI SINI =================
    if (_currentGroup.prompts.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppBar(
          title: Text(
            _currentGroup.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          backgroundColor: const Color(0xFF3F51B5),
          elevation: 2,
        ),
        body: UniversalEmptyState(
          icon: Icons.playlist_add_rounded,
          title: 'Grup Prompt Kosong',
          description:
              'Grup ini belum memiliki item perintah kecerdasan buatan AI.\nSilakan ketuk tombol di bawah untuk menyusun instruksi pertamamu!',
          buttonLabel: 'Tambah Item Prompt Baru',
          themeColor: const Color(0xFF3F51B5),
          onPressed: _openAddPromptDialog,
        ),
        // MENGGUNAKAN WIDGET KUSTOM ADMOB YANG BARU DAN MODULAR PADA FOOTER LAYOUT KONDISI KOSONG[cite: 2]
        bottomNavigationBar: const AdaptiveBannerAd(
          adKey: 'prompt_detail_banner',
        ),
      );
    }

    return Scaffold(
      body: ListBehaviorBuilder(
        controller: _controller,
        builder: (context) {
          // ================= TAMPILKAN LIST UTAMA JIKA DATA TERSEDIA =================
          return BaseDetailListScreen<PromptItem>(
            pageTitle: _currentGroup.title,
            items: _currentGroup.prompts,
            enableSearch: true,
            enableMultiSelect: true,
            enableAddButton: true,
            enableFavoriteSort: true,
            itemTitle: (item) => item.actAs,

            // =========================================================================
            // FITUR BARU: UTILITY SORT DROPDOWN PADA KANAN APPBAR
            // =========================================================================
            additionalAction: AppPopupMenuButton<String>(
              icon: Icons.sort_rounded,
              iconColor: Colors.white,
              tooltip: 'Urutkan Prompt',
              onSelected: (String sortType) async {
                if (sortType == 'manual') {
                  await _openManualReorderDialog();
                  return;
                }
                final sortLabel = sortType == 'az'
                    ? 'Abjad: A ➔ Z'
                    : 'Abjad: Z ➔ A';
                final confirmed = await ConfirmDialog.show(
                  context: context,
                  title: 'Urutkan Prompt?',
                  message:
                      'Urutan prompt pada grup "${_currentGroup.title}" akan diubah menjadi "$sortLabel" dan disimpan permanen.',
                  confirmText: 'Urutkan',
                  themeColor: Colors.indigo,
                  icon: Icons.sort_rounded,
                );
                if (!confirmed || !mounted) return;
                await _controller.sortPromptItems(
                  group: _currentGroup,
                  sortType: sortType,
                  context: context,
                );
                if (mounted) setState(() {});
              },
              items: [
                AppPopupMenuItemData<String>(
                  value: 'manual',
                  label: 'Urutan Manual (Atur Posisi)',
                  icon: Icons.tune_rounded,
                  color: _currentGroup.sortType == 'manual'
                      ? Colors.indigo
                      : Colors.grey,
                ),
                AppPopupMenuItemData<String>(
                  value: 'az',
                  label: 'Abjad: A ➔ Z',
                  icon: Icons.sort_by_alpha_rounded,
                  color: _currentGroup.sortType == 'az'
                      ? Colors.indigo
                      : Colors.grey,
                ),
                AppPopupMenuItemData<String>(
                  value: 'za',
                  label: 'Abjad: Z ➔ A',
                  icon: Icons.sort_by_alpha_rounded,
                  color: _currentGroup.sortType == 'za'
                      ? Colors.indigo
                      : Colors.grey,
                ),
              ],
            ),

            itemSubtitle: (item) {
              final hasDesc =
                  item.description != null &&
                  item.description!.trim().isNotEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hasDesc ? item.description! : 'Tidak ada deskripsi',
                    style: TextStyle(
                      color: hasDesc ? Colors.blueGrey[700] : Colors.grey[400],
                      fontSize: 13,
                      fontStyle: hasDesc ? FontStyle.normal : FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.indigo.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Versi Aktif: ${item.activeVersion.versionName}',
                          style: const TextStyle(
                            color: Colors.indigo,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blueGrey.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Total: ${item.versions.length} Versi',
                          style: const TextStyle(
                            color: Colors.blueGrey,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },

            itemSearchString: (item) =>
                '${item.actAs} ${item.description ?? ''} ${item.activeVersion.content}',
            itemIsFavorite: (item) => item.isFavorite,
            onAddPressed: _openAddPromptDialog,

            onItemTap: (item) async {
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(
                ClipboardData(text: item.activeVersion.content),
              );
              scaffoldMessenger.clearSnackBars();
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Berhasil menyalin instruksi "${item.actAs}" ke papan klip!',
                  ),
                  backgroundColor: Colors.teal,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 1),
                ),
              );
            },

            itemMenuBuilder: (item) => AppPopupMenuHelper.buildEntries<String>([
              const AppPopupMenuItemData<String>(
                value: 'manage_versions',
                label: 'Kelola Riwayat Versi',
                icon: Icons.history_toggle_off_rounded,
                color: Colors.indigo,
              ),
              const AppPopupMenuItemData<String>(
                value: 'edit',
                label: 'Ubah Detail Informasi',
                icon: Icons.mode_edit_outline_outlined,
                color: Colors.teal,
              ),
              AppPopupMenuItemData<String>(
                value: 'toggle_favorite',
                label: item.isFavorite
                    ? 'Hilangkan dari Favorit'
                    : 'Jadikan Prompt Favorit',
                icon: item.isFavorite ? Icons.star_border_rounded : Icons.star,
                color: Colors.amber,
              ),
              const AppPopupMenuItemData<String>(
                value: 'copy_box',
                label: 'Salin ke Box Lain',
                icon: Icons.copy_all_rounded,
                color: Colors.teal,
              ),
              const AppPopupMenuItemData<String>(
                value: 'move_box',
                label: 'Pindahkan ke Box Lain',
                icon: Icons.drive_file_move_outlined,
                color: Colors.indigo,
              ),
              const AppPopupMenuItemData<String>(
                value: 'delete',
                label: 'Hapus Prompt',
                icon: Icons.delete_outline_rounded,
                isDestructive: true,
                showDividerBefore: true,
              ),
            ]),

            onItemMenuSelected: (value, item) async {
              if (value == 'manage_versions') {
                _openVersionSelectorDialog(item);
              } else if (value == 'edit') {
                _openEditPromptDialog(item);
              } else if (value == 'toggle_favorite') {
                final res = await _controller.toggleFavoritePromptItem(
                  group: _currentGroup,
                  itemId: item.id,
                  context: context,
                );
                if (res != null) {
                  setState(() {
                    _currentGroup = res;
                  });
                }
              } else if (value == 'copy_box') {
                _showMoveOrCopyBoxPicker(item, isCopy: true);
              } else if (value == 'move_box') {
                _showMoveOrCopyBoxPicker(item, isCopy: false);
              } else if (value == 'delete') {
                _showDeleteSingleDialog(item);
              }
            },

            onDeleteMassive: (selectedItems) async {
              final confirmed = await ConfirmDialog.show(
                context: context,
                title: 'Hapus ${selectedItems.length} Prompt?',
                message:
                    'Apakah Anda yakin ingin menghapus ${selectedItems.length} prompt yang dipilih secara permanen?',
                confirmText: 'Hapus',
                themeColor: Colors.redAccent,
              );
              if (!confirmed || !mounted) return;
              _controller.clearSelectedPrompts();
              for (var item in selectedItems) {
                _controller.toggleSelectPromptItem(item.id);
              }
              final res = await _controller.deleteSelectedPromptItems(
                group: _currentGroup,
                context: context,
              );
              if (res != null && mounted) {
                setState(() {
                  _currentGroup = res;
                });
              }
            },
            onCopyMassive: (selectedItems) async {
              if (_controller.promptGroups.isEmpty) {
                await _controller.loadAllPrompts(context);
              }
              if (!mounted) return;
              _showMassMoveDialog(selectedItems, isCopy: true);
            },
            onMoveMassive: (selectedItems) async {
              if (_controller.promptGroups.isEmpty) {
                await _controller.loadAllPrompts(context);
              }
              if (!mounted) return;
              _showMassMoveDialog(selectedItems, isCopy: false);
            },
          );
        },
      ),

      // MENGGUNAKAN WIDGET KUSTOM ADMOB YANG BARU DAN MODULAR PADA FOOTER LAYOUT DATA UTAMA[cite: 2]
      bottomNavigationBar: const AdaptiveBannerAd(
        adKey: 'prompt_detail_banner',
      ),
    );
  }
}

class ListBehaviorBuilder extends StatelessWidget {
  final PromptController controller;
  final WidgetBuilder builder;

  const ListBehaviorBuilder({
    super.key,
    required this.controller,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (ctx, _) => builder(context),
    );
  }
}

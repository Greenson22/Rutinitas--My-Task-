import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/core/utils/crypto_helper.dart';
import 'package:rutinitasku/features/notes/models/note_model.dart';

class NoteLinkSelection {
  final NoteGroup group;
  final NoteModel note;

  const NoteLinkSelection({
    required this.group,
    required this.note,
  });
}

class NoteTargetPickerDialog {
  static Future<NoteLinkSelection?> show(BuildContext context) async {
    final storageService = StorageService();
    final baseDir = await storageService.getBaseDirSetting();
    final files = await storageService.getAllNoteGroups(baseDir);
    final bool isEncrypted = await storageService.isEncryptionEnabled();
    final String? password = await storageService.getEncryptionPassword();

    final List<NoteGroup> allGroups = [];
    for (final file in files) {
      try {
        if (!await file.exists()) continue;
        String content = await file.readAsString();
        if (isEncrypted && password != null && content.contains(':')) {
          content = CryptoHelper.decrypt(content, password);
        }
        final jsonMap = jsonDecode(content) as Map<String, dynamic>;
        allGroups.add(NoteGroup.fromJson(jsonMap));
      } catch (e) {
        debugPrint('NoteTargetPickerDialog: gagal parse file ${file.path}: $e');
      }
    }

    if (!context.mounted) return null;

    if (allGroups.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Catatan Kosong'),
          content: const Text('Tidak ada grup catatan yang tersedia di MyNotes.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return null;
    }

    // Kelompokkan grup root berdasarkan sectionName
    final rootGroups = allGroups
        .where((g) => g.parentId == null || g.parentId!.isEmpty)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final targetGroups = rootGroups.isNotEmpty ? rootGroups : allGroups;
    final completer = Completer<NoteLinkSelection?>();
    final themeColor = Theme.of(context).colorScheme.primary;
    bool hasSelected = false;

    await MoveTargetPickerDialog.showGrouped<NoteGroup>(
      context: context,
      title: 'Pilih Grup Note',
      themeColor: themeColor,
      items: targetGroups,
      sectionOf: (g) => g.sectionName.isNotEmpty ? g.sectionName : 'Catatan Utama',
      itemTitle: (g) => g.groupName,
      itemIconEmoji: (g) => g.icon.isNotEmpty ? g.icon : '📝',
      itemSubtitle: (g) {
        final subCount = allGroups.where((c) => c.parentId == g.id).length;
        return subCount > 0
            ? '${g.notes.length} catatan • $subCount folder'
            : '${g.notes.length} catatan';
      },
      onSelect: (selectedGroup) async {
        hasSelected = true;
        final result = await _pickFromGroupOrFolder(
          context: context,
          currentGroup: selectedGroup,
          allGroups: allGroups,
          themeColor: themeColor,
        );
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      },
    );

    if (!hasSelected && !completer.isCompleted) {
      completer.complete(null);
    }
    return completer.future;
  }

  static Future<NoteLinkSelection?> _pickFromGroupOrFolder({
    required BuildContext context,
    required NoteGroup currentGroup,
    required List<NoteGroup> allGroups,
    required Color themeColor,
  }) async {
    if (!context.mounted) return null;

    final subFolders = allGroups
        .where((g) => g.parentId == currentGroup.id)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final notes = currentGroup.notes;

    // Jika ada sub-folder, tampilkan folder dulu lalu catatan di dalam grup ini
    final List<dynamic> combinedItems = [...subFolders, ...notes];

    if (combinedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tidak ada folder atau catatan di "${currentGroup.groupName}".'),
        ),
      );
      return null;
    }

    final completer = Completer<NoteLinkSelection?>();
    bool hasSelected = false;

    await MoveTargetPickerDialog.showSingleLevel<dynamic>(
      context: context,
      title: currentGroup.groupName,
      subtitleLabel: subFolders.isNotEmpty
          ? 'Pilih Folder atau Catatan:'
          : 'Pilih Catatan:',
      themeColor: themeColor,
      items: combinedItems,
      itemTitle: (item) {
        if (item is NoteGroup) {
          return '📁 ${item.groupName}';
        }
        final note = item as NoteModel;
        return note.title.isNotEmpty ? note.title : '(Tanpa Judul)';
      },
      itemSubtitle: (item) {
        if (item is NoteGroup) {
          return 'Folder • ${item.notes.length} catatan';
        }
        return '';
      },
      itemIcon: Icons.description_outlined,
      trailingIcon: Icons.chevron_right,
      onSelect: (item) async {
        hasSelected = true;
        if (item is NoteGroup) {
          final nested = await _pickFromGroupOrFolder(
            context: context,
            currentGroup: item,
            allGroups: allGroups,
            themeColor: themeColor,
          );
          if (!completer.isCompleted) {
            completer.complete(nested);
          }
        } else if (item is NoteModel) {
          if (!completer.isCompleted) {
            completer.complete(
              NoteLinkSelection(group: currentGroup, note: item),
            );
          }
        }
      },
    );

    if (!hasSelected && !completer.isCompleted) {
      completer.complete(null);
    }
    return completer.future;
  }
}

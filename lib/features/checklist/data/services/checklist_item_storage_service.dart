import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/checklist/data/models/daily_model.dart';

/// Layanan penyimpanan 1 file JSON per card checklist (`checklist_items/<id>.json`)
/// serta migrasi otomatis dari struktur section lama (`allList`) ke folder bercabang.
class ChecklistItemStorageService {
  Future<Directory> _getItemsDir() async {
    final baseSetting = await StorageService().getBaseDirSetting();
    final base = (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
    final itemsDir = Directory('${base.path}/checklist_items');
    if (!await itemsDir.exists()) {
      await itemsDir.create(recursive: true);
    }
    return itemsDir;
  }

  Future<File> _getItemFile(String subjectId) async {
    final dir = await _getItemsDir();
    return File('${dir.path}/$subjectId.json');
  }

  Future<void> saveSubject(DailySubject subject) async {
    final file = await _getItemFile(subject.id);
    await file.writeAsString(jsonEncode(subject.toJson()));
  }

  Future<DailySubject?> loadSubject(String subjectId) async {
    final file = await _getItemFile(subjectId);
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DailySubject.fromJson(decoded);
      }
      if (decoded is Map) {
        return DailySubject.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  Future<List<DailySubject>> loadSubjectsForGroup(ChecklistGroup group) async {
    final List<DailySubject> result = [];
    for (final id in group.itemIds) {
      final item = await loadSubject(id);
      if (item != null) {
        result.add(item);
      }
    }
    return result;
  }

  Future<void> deleteSubject(String subjectId) async {
    final file = await _getItemFile(subjectId);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Memigrasikan `ChecklistGroup` lama yang masih menyimpan `allList` (`ChecklistSection`)
  /// menjadi `subFolders` + `itemIds` dengan 1 file `.json` per `DailySubject`.
  /// Mengembalikan `true` jika terjadi migrasi.
  Future<bool> migrateGroupIfNeeded(ChecklistGroup group) async {
    if (group.allList.isEmpty) return false;

    int folderOrder = group.subFolders.length;
    for (final section in group.allList) {
      final folderId =
          'folder_${DateTime.now().microsecondsSinceEpoch}_${section.sectionName.hashCode.abs()}';
      group.subFolders.add(
        ChecklistSubFolder(
          id: folderId,
          parentId: null,
          name: section.sectionName,
          icon: '📁',
          orderIndex: folderOrder++,
        ),
      );

      for (final subject in section.items) {
        subject.folderId = folderId;
        await saveSubject(subject);
        if (!group.itemIds.contains(subject.id)) {
          group.itemIds.add(subject.id);
        }
      }
    }

    group.allList.clear();
    return true;
  }
}

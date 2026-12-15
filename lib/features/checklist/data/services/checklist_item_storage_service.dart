import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/checklist/data/models/daily_model.dart';

class ChecklistMigrationResult {
  final bool migrated;
  final int folderCount;
  final int itemCount;
  final List<String> folderNames;

  const ChecklistMigrationResult({
    required this.migrated,
    this.folderCount = 0,
    this.itemCount = 0,
    this.folderNames = const [],
  });
}

/// Layanan penyimpanan 1 file JSON per card checklist (`checklist_items/<id>.json`)
/// serta migrasi otomatis dari struktur section lama (`allList`) ke folder bercabang.
class ChecklistItemStorageService {
  String _sanitizeFolderName(ChecklistGroup group) {
    final cleaned = group.groupName
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return cleaned.isNotEmpty ? cleaned : group.id;
  }

  Future<Directory> _getItemsDir(ChecklistGroup group) async {
    final baseSetting = await StorageService().getBaseDirSetting();
    final base = (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
    final itemsDir = Directory('${base.path}/my_checklist/checklist_details');
    if (!await itemsDir.exists()) {
      await itemsDir.create(recursive: true);
    }
    return itemsDir;
  }

  Future<File> _getItemFile(ChecklistGroup group, String subjectId) async {
    final dir = await _getItemsDir(group);
    return File('${dir.path}/$subjectId.json');
  }

  Future<void> saveSubject(ChecklistGroup group, DailySubject subject) async {
    final file = await _getItemFile(group, subject.id);
    await file.writeAsString(jsonEncode(subject.toJson()));
  }

  Future<DailySubject?> loadSubject(
    ChecklistGroup group,
    String subjectId,
  ) async {
    final file = await _getItemFile(group, subjectId);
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
      final item = await loadSubject(group, id);
      if (item != null) {
        result.add(item);
      }
    }
    return result;
  }

  Future<void> deleteSubject(ChecklistGroup group, String subjectId) async {
    final file = await _getItemFile(group, subjectId);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Memigrasikan `ChecklistGroup` lama yang masih menyimpan `allList` (`ChecklistSection`)
  /// menjadi `subFolders` + `itemIds` dengan 1 file `.json` per `DailySubject`.
  Future<ChecklistMigrationResult> migrateGroupIfNeeded(
    ChecklistGroup group, {
    void Function(String message, int current, int total)? onProgress,
  }) async {
    if (group.allList.isEmpty) {
      return const ChecklistMigrationResult(migrated: false);
    }

    final int totalItems = group.allList.fold<int>(
      0,
      (sum, section) => sum + section.items.length,
    );
    int processedItems = 0;
    int createdFolders = 0;
    final List<String> folderNames = [];

    int folderOrder = group.subFolders.length;
    for (final section in group.allList) {
      onProgress?.call(
        'Membuat folder "${section.sectionName}"...',
        processedItems,
        totalItems,
      );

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
      createdFolders++;
      folderNames.add('${section.sectionName} (${section.items.length} item)');

      for (final subject in section.items) {
        subject.folderId = folderId;
        processedItems++;
        onProgress?.call(
          'Menyimpan "${subject.subjectName}" ke ${subject.id}.json ($processedItems/$totalItems)',
          processedItems,
          totalItems,
        );
        await saveSubject(group, subject);
        if (!group.itemIds.contains(subject.id)) {
          group.itemIds.add(subject.id);
        }
      }
    }

    group.allList.clear();
    return ChecklistMigrationResult(
      migrated: true,
      folderCount: createdFolders,
      itemCount: processedItems,
      folderNames: folderNames,
    );
  }
}

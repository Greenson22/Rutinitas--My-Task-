import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MyQuizBackupService {
  Future<Directory> _getBaseDir() async {
    final baseSetting = await StorageService().getBaseDirSetting();
    return (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
  }
  static const String _foldersKey = 'my_quiz_folders_v1';
  static const String _hiddenSectionsKey = 'my_quiz_hidden_sections_v1';
  static const String _subFoldersPrefix = 'my_quiz_subfolders_v1_';
  static const String _quizItemsPrefix = 'my_quiz_items_v1_';

  Future<Map<String, dynamic>> exportAll() async {
    final prefs = await SharedPreferences.getInstance();
    final foldersRaw = prefs.getString(_foldersKey);
    final folders = foldersRaw != null && foldersRaw.isNotEmpty
        ? jsonDecode(foldersRaw) as List<dynamic>
        : <dynamic>[];
    final hiddenSections = prefs.getStringList(_hiddenSectionsKey) ?? <String>[];

    final Map<String, dynamic> subFoldersByGroup = {};
    final Map<String, dynamic> itemsByGroup = {};

    final dir = await _getBaseDir();
    final groupsDir = Directory('${dir.path}/my_quiz_groups');
    if (await groupsDir.exists()) {
      for (final entity in groupsDir.listSync()) {
        if (entity is File && entity.path.endsWith('.json')) {
          final fileName = entity.uri.pathSegments.last;
          final groupId = fileName.substring(0, fileName.length - 5);
          final content = await entity.readAsString();
          if (content.isNotEmpty) {
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            if (decoded['subFolders'] != null) {
              subFoldersByGroup[groupId] = decoded['subFolders'];
            }
            if (decoded['items'] != null) {
              itemsByGroup[groupId] = decoded['items'];
            }
          }
        }
      }
    }

    // Fallback for any unmigrated SharedPreferences keys.
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_subFoldersPrefix)) {
        final groupId = key.substring(_subFoldersPrefix.length);
        if (!subFoldersByGroup.containsKey(groupId)) {
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            subFoldersByGroup[groupId] = jsonDecode(raw);
          }
        }
      } else if (key.startsWith(_quizItemsPrefix)) {
        final groupId = key.substring(_quizItemsPrefix.length);
        if (!itemsByGroup.containsKey(groupId)) {
          final raw = prefs.getString(key);
          if (raw != null && raw.isNotEmpty) {
            itemsByGroup[groupId] = jsonDecode(raw);
          }
        }
      }
    }

    final Map<String, dynamic> quizFiles = {};
    final quizDir = Directory('${dir.path}/my_quiz');
    if (await quizDir.exists()) {
      for (final entity in quizDir.listSync()) {
        if (entity is File && entity.path.endsWith('.json')) {
          final fileName = entity.uri.pathSegments.last;
          final quizId = fileName.substring(0, fileName.length - 5);
          final content = await entity.readAsString();
          if (content.isNotEmpty) {
            if (content.trimLeft().startsWith('{')) {
              quizFiles[quizId] = jsonDecode(content);
            } else {
              // File terenkripsi (AES-256), simpan apa adanya sebagai String
              quizFiles[quizId] = content;
            }
          }
        }
      }
    }

    return {
      'folders': folders,
      'hiddenSections': hiddenSections,
      'subFoldersByGroup': subFoldersByGroup,
      'itemsByGroup': itemsByGroup,
      'quizFiles': quizFiles,
    };
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_foldersKey);
    await prefs.remove(_hiddenSectionsKey);
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(_subFoldersPrefix) || key.startsWith(_quizItemsPrefix)) {
        await prefs.remove(key);
      }
    }
  }

  Future<void> importAll(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();

    if (data['folders'] != null) {
      await prefs.setString(_foldersKey, jsonEncode(data['folders']));
    }
    if (data['hiddenSections'] != null) {
      await prefs.setStringList(
        _hiddenSectionsKey,
        List<String>.from(data['hiddenSections'] as List<dynamic>),
      );
    }

    final dir = await _getBaseDir();

    final subFoldersByGroup =
        data['subFoldersByGroup'] as Map<String, dynamic>? ?? {};
    final itemsByGroup = data['itemsByGroup'] as Map<String, dynamic>? ?? {};
    final allGroupIds = <String>{
      ...subFoldersByGroup.keys,
      ...itemsByGroup.keys,
    };

    if (allGroupIds.isNotEmpty) {
      final groupsDir = Directory('${dir.path}/my_quiz_groups');
      if (!await groupsDir.exists()) {
        await groupsDir.create(recursive: true);
      }
      for (final groupId in allGroupIds) {
        final file = File('${groupsDir.path}/$groupId.json');
        final groupData = <String, dynamic>{
          'subFolders': subFoldersByGroup[groupId] ?? <dynamic>[],
          'items': itemsByGroup[groupId] ?? <dynamic>[],
        };
        await file.writeAsString(jsonEncode(groupData));
      }
    }

    final quizFiles = data['quizFiles'] as Map<String, dynamic>? ?? {};
    if (quizFiles.isNotEmpty) {
      final quizDir = Directory('${dir.path}/my_quiz');
      if (!await quizDir.exists()) {
        await quizDir.create(recursive: true);
      }
      for (final entry in quizFiles.entries) {
        final file = File('${quizDir.path}/${entry.key}.json');
        if (entry.value is String) {
          await file.writeAsString(entry.value as String);
        } else {
          await file.writeAsString(jsonEncode(entry.value));
        }
      }
    }
  }
}

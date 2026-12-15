import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QuizFolder {
  String id;
  String name;
  String icon;
  String sectionCategory;
  bool isHidden;
  int orderIndex;
  String sortType;

  QuizFolder({
    required this.id,
    required this.name,
    this.icon = '📁',
    this.sectionCategory = 'Umum',
    this.isHidden = false,
    this.orderIndex = 0,
    this.sortType = 'manual',
  });

  factory QuizFolder.fromJson(Map<String, dynamic> json) {
    return QuizFolder(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Folder Baru',
      icon: json['icon'] ?? '📁',
      sectionCategory: json['sectionCategory'] ?? 'Umum',
      isHidden: json['isHidden'] ?? false,
      orderIndex: json['orderIndex'] ?? 0,
      sortType: json['sortType'] ?? 'manual',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'sectionCategory': sectionCategory,
      'isHidden': isHidden,
      'orderIndex': orderIndex,
      'sortType': sortType,
    };
  }
}

class QuizSubFolder {
  String id;
  String groupId;
  String? parentId;
  String name;
  String icon;
  int orderIndex;

  QuizSubFolder({
    required this.id,
    required this.groupId,
    this.parentId,
    required this.name,
    this.icon = '📁',
    this.orderIndex = 0,
  });

  factory QuizSubFolder.fromJson(Map<String, dynamic> json) {
    final rawParent = json['parentId'];
    return QuizSubFolder(
      id: json['id'] ?? '',
      groupId: json['groupId'] ?? '',
      parentId: rawParent is String && rawParent.isNotEmpty ? rawParent : null,
      name: json['name'] ?? 'Sub Folder',
      icon: json['icon'] ?? '📁',
      orderIndex: json['orderIndex'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'parentId': parentId,
      'name': name,
      'icon': icon,
      'orderIndex': orderIndex,
    };
  }
}

class QuizItem {
  String id;
  String groupId;
  String? folderId;
  String title;
  String createdAt;

  QuizItem({
    required this.id,
    required this.groupId,
    this.folderId,
    required this.title,
    required this.createdAt,
  });

  factory QuizItem.fromJson(Map<String, dynamic> json) {
    final rawFolder = json['folderId'];
    return QuizItem(
      id: json['id'] ?? '',
      groupId: json['groupId'] ?? '',
      folderId: rawFolder is String && rawFolder.isNotEmpty ? rawFolder : null,
      title: json['title'] ?? 'Quiz Baru',
      createdAt: json['createdAt'] ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'folderId': folderId,
      'title': title,
      'createdAt': createdAt,
    };
  }
}

class MyQuizStorageService {
  static const String _storageKey = 'my_quiz_folders_v1';
  static const String _subFoldersPrefix = 'my_quiz_subfolders_v1_';
  static const String _quizItemsPrefix = 'my_quiz_items_v1_';
  static const String _groupsDirName = 'my_quiz_groups';

  Future<Directory> _getGroupsDir() async {
    final baseSetting = await StorageService().getBaseDirSetting();
    final dir = (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
    final groupsDir = Directory('${dir.path}/$_groupsDirName');
    if (!await groupsDir.exists()) {
      await groupsDir.create(recursive: true);
    }
    return groupsDir;
  }

  Future<File> _getGroupFile(String groupId) async {
    final groupsDir = await _getGroupsDir();
    return File('${groupsDir.path}/$groupId.json');
  }

  Future<Map<String, dynamic>> _readGroupData(String groupId) async {
    final file = await _getGroupFile(groupId);
    if (await file.exists()) {
      final content = await file.readAsString();
      if (content.isNotEmpty) {
        return jsonDecode(content) as Map<String, dynamic>;
      }
      return {'subFolders': <dynamic>[], 'items': <dynamic>[]};
    }

    // Migrate legacy SharedPreferences data for this group if present.
    final prefs = await SharedPreferences.getInstance();
    final subRaw = prefs.getString('$_subFoldersPrefix$groupId');
    final itemsRaw = prefs.getString('$_quizItemsPrefix$groupId');

    final List<dynamic> subFolders =
        subRaw != null && subRaw.isNotEmpty ? jsonDecode(subRaw) : <dynamic>[];
    final List<dynamic> items =
        itemsRaw != null && itemsRaw.isNotEmpty ? jsonDecode(itemsRaw) : <dynamic>[];

    final data = <String, dynamic>{
      'subFolders': subFolders,
      'items': items,
    };

    if (subRaw != null || itemsRaw != null) {
      await file.writeAsString(jsonEncode(data));
      if (subRaw != null) await prefs.remove('$_subFoldersPrefix$groupId');
      if (itemsRaw != null) await prefs.remove('$_quizItemsPrefix$groupId');
    }

    return data;
  }

  Future<void> _writeGroupData(
    String groupId,
    Map<String, dynamic> data,
  ) async {
    final file = await _getGroupFile(groupId);
    await file.writeAsString(jsonEncode(data));
  }

  Future<List<QuizFolder>> loadFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded
        .map((e) => QuizFolder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveFolders(List<QuizFolder> folders) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(folders.map((f) => f.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<List<QuizSubFolder>> loadSubFolders(String groupId) async {
    final data = await _readGroupData(groupId);
    final List<dynamic> decoded =
        (data['subFolders'] as List<dynamic>?) ?? <dynamic>[];
    return decoded
        .map((e) => QuizSubFolder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveSubFolders(
    String groupId,
    List<QuizSubFolder> subFolders,
  ) async {
    final data = await _readGroupData(groupId);
    data['subFolders'] = subFolders.map((f) => f.toJson()).toList();
    await _writeGroupData(groupId, data);
  }

  Future<List<QuizItem>> loadQuizItems(String groupId) async {
    final data = await _readGroupData(groupId);
    final List<dynamic> decoded =
        (data['items'] as List<dynamic>?) ?? <dynamic>[];
    return decoded
        .map((e) => QuizItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveQuizItems(String groupId, List<QuizItem> items) async {
    final data = await _readGroupData(groupId);
    data['items'] = items.map((i) => i.toJson()).toList();
    await _writeGroupData(groupId, data);
  }

  Future<void> deleteGroupFile(String groupId) async {
    final file = await _getGroupFile(groupId);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

import 'dart:convert';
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
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_subFoldersPrefix$groupId');
    if (raw == null || raw.isEmpty) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded
        .map((e) => QuizSubFolder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveSubFolders(
    String groupId,
    List<QuizSubFolder> subFolders,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(subFolders.map((f) => f.toJson()).toList());
    await prefs.setString('$_subFoldersPrefix$groupId', encoded);
  }

  Future<List<QuizItem>> loadQuizItems(String groupId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_quizItemsPrefix$groupId');
    if (raw == null || raw.isEmpty) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded
        .map((e) => QuizItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveQuizItems(String groupId, List<QuizItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((i) => i.toJson()).toList());
    await prefs.setString('$_quizItemsPrefix$groupId', encoded);
  }
}

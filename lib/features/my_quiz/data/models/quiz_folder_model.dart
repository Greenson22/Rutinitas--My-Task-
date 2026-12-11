import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class QuizFolder {
  String id;
  String name;
  String icon;
  String sectionCategory;
  int orderIndex;

  QuizFolder({
    required this.id,
    required this.name,
    this.icon = '📁',
    this.sectionCategory = 'Umum',
    this.orderIndex = 0,
  });

  factory QuizFolder.fromJson(Map<String, dynamic> json) {
    return QuizFolder(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Folder Baru',
      icon: json['icon'] ?? '📁',
      sectionCategory: json['sectionCategory'] ?? 'Umum',
      orderIndex: json['orderIndex'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'sectionCategory': sectionCategory,
      'orderIndex': orderIndex,
    };
  }
}

class MyQuizStorageService {
  static const String _storageKey = 'my_quiz_folders_v1';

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
}

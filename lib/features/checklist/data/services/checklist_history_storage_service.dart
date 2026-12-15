import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/checklist/data/models/daily_model.dart';

class ChecklistHistoryFile {
  String id;
  String name;
  Map<String, List<DailyLogEntry>> logs;

  ChecklistHistoryFile({
    required this.id,
    required this.name,
    Map<String, List<DailyLogEntry>>? logs,
  }) : logs = logs ?? {};

  factory ChecklistHistoryFile.fromJson(Map<String, dynamic> json) {
    final Map<String, List<DailyLogEntry>> parsedLogs = {};
    if (json['logs'] is Map) {
      (json['logs'] as Map).forEach((key, value) {
        if (value is List) {
          parsedLogs[key.toString()] = value
              .map(
                (e) => DailyLogEntry.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
        }
      });
    }
    return ChecklistHistoryFile(
      id: json['id'] ?? '',
      name: json['name'] ?? 'History',
      logs: parsedLogs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'logs': logs.map(
        (key, value) => MapEntry(key, value.map((e) => e.toJson()).toList()),
      ),
    };
  }
}

/// Layanan penyimpanan file history di `<baseDir>/my_checklist/checklist_histories/<historyId>.json`.
class ChecklistHistoryStorageService {
  Future<Directory> _getHistoriesDir() async {
    final baseSetting = await StorageService().getBaseDirSetting();
    final base = (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/my_checklist/checklist_histories');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _getHistoryFile(String historyId) async {
    final dir = await _getHistoriesDir();
    return File('${dir.path}/$historyId.json');
  }

  Future<void> saveHistory(ChecklistHistoryFile history) async {
    final file = await _getHistoryFile(history.id);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(history.toJson()),
    );
  }

  Future<ChecklistHistoryFile?> loadHistory(String historyId) async {
    final file = await _getHistoryFile(historyId);
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ChecklistHistoryFile.fromJson(decoded);
      }
      if (decoded is Map) {
        return ChecklistHistoryFile.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<List<ChecklistHistoryFile>> listAllHistories() async {
    final dir = await _getHistoriesDir();
    final List<ChecklistHistoryFile> result = [];
    for (final entity in dir.listSync()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          final raw = await entity.readAsString();
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            result.add(
              ChecklistHistoryFile.fromJson(
                Map<String, dynamic>.from(decoded),
              ),
            );
          }
        } catch (_) {}
      }
    }
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  Future<ChecklistHistoryFile?> migrateLegacyLogsIfNeeded(
    DailySubject subject, {
    void Function(String message)? onProgress,
  }) async {
    if (subject.linkedHistoryId != null || subject.dailyLogs.isEmpty) {
      return null;
    }

    onProgress?.call(
      'Membuat file history untuk "${subject.subjectName}"...',
    );

    final historyId = 'hist_${DateTime.now().microsecondsSinceEpoch}';
    final history = ChecklistHistoryFile(
      id: historyId,
      name: 'History ${subject.subjectName}',
      logs: Map<String, List<DailyLogEntry>>.from(subject.dailyLogs),
    );

    onProgress?.call(
      'Menyimpan ${subject.dailyLogs.length} hari log ke $historyId.json...',
    );
    await saveHistory(history);

    subject.linkedHistoryId = history.id;
    subject.linkedHistoryName = history.name;
    subject.dailyLogs.clear();
    return history;
  }
}

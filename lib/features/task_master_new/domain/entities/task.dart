import 'daily_progress.dart';
import 'task_kind.dart';
import 'today_visibility.dart';

/// Tugas yang dilacak oleh Task Master.
class Task {
  Task({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.kind,
    required this.isActive,
    required this.sortOrder,
    required this.targetDaily,
    required this.targetTotal,
    required this.totalCount,
    required this.createdAt,
    required this.updatedAt,
    this.note = '',
    this.titleColorValue,
    this.todayVisibility = TodayVisibility.auto,
    Map<String, DailyProgress> history = const {},
  }) : history = Map.unmodifiable(history);

  final String id;
  final String categoryId;
  final String name;
  final TaskKind kind;
  final bool isActive;
  final int sortOrder;

  /// Pengaturan apakah tugas tampil di daftar Hari Ini.
  final TodayVisibility todayVisibility;

  /// Target harian; `0` berarti tidak ada target.
  final int targetDaily;

  /// Target total; hanya bermakna untuk [TaskKind.progress].
  final int targetTotal;
  final int totalCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String note;
  final int? titleColorValue;

  /// Riwayat sparse dengan kunci `YYYY-MM-DD`.
  final Map<String, DailyProgress> history;

  int countOn(String date) => history[date]?.count ?? 0;

  /// Proyeksi `countToday` dari riwayat untuk tanggal yang diberikan.
  int countTodayFor(DateTime today) => countOn(DailyProgress.dateKey(today));

  bool get isProgressComplete =>
      kind == TaskKind.progress && targetTotal > 0 && totalCount >= targetTotal;

  /// Aturan berhasil harian yang dipakai untuk streak.
  ///
  /// Bila target harian tersedia, hari berhasil hanya ketika hitungan
  /// mencapai target. Tanpa target harian, hari dianggap aktif bila ada
  /// hitungan.
  bool isDailyGoalMetOn(String dateKey) {
    final count = countOn(dateKey);
    if (targetDaily > 0) return count >= targetDaily;
    return count > 0;
  }

  /// Definisi "selesai" yang konsisten untuk setiap jenis tugas.
  ///
  /// `habit` selesai bila target harian tercapai, `progress` selesai bila
  /// total mencapai target total, dan `counter` tidak memiliki status selesai.
  bool isCompleteOn(String dateKey) {
    switch (kind) {
      case TaskKind.habit:
        return targetDaily > 0 && countOn(dateKey) >= targetDaily;
      case TaskKind.counter:
        return false;
      case TaskKind.progress:
        return isProgressComplete;
    }
  }

  double get progressFraction {
    if (kind != TaskKind.progress || targetTotal <= 0) return 0;
    final fraction = totalCount / targetTotal;
    return fraction.clamp(0.0, 1.0).toDouble();
  }

  Task copyWith({
    String? id,
    String? categoryId,
    String? name,
    TaskKind? kind,
    bool? isActive,
    int? sortOrder,
    int? targetDaily,
    int? targetTotal,
    int? totalCount,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? note,
    int? titleColorValue,
    bool clearTitleColor = false,
    TodayVisibility? todayVisibility,
    Map<String, DailyProgress>? history,
  }) {
    return Task(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
      targetDaily: targetDaily ?? this.targetDaily,
      targetTotal: targetTotal ?? this.targetTotal,
      totalCount: totalCount ?? this.totalCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      note: note ?? this.note,
      titleColorValue:
          clearTitleColor ? null : (titleColorValue ?? this.titleColorValue),
      todayVisibility: todayVisibility ?? this.todayVisibility,
      history: history ?? this.history,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Task &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name &&
        other.kind == kind &&
        other.isActive == isActive &&
        other.sortOrder == sortOrder &&
        other.targetDaily == targetDaily &&
        other.targetTotal == targetTotal &&
        other.totalCount == totalCount &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.note == note &&
        other.titleColorValue == titleColorValue &&
        other.todayVisibility == todayVisibility;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      categoryId,
      name,
      kind,
      isActive,
      sortOrder,
      targetDaily,
      targetTotal,
      totalCount,
      createdAt,
      updatedAt,
      todayVisibility,
    );
  }
}

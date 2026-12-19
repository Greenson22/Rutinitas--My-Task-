import 'package:flutter/material.dart';

import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_kind.dart';
import '../../domain/entities/today_visibility.dart';
import '../../domain/operations/dashboard_summary.dart';
import '../../domain/operations/streak_calculator.dart';

enum TaskAction { edit, toggleActive, moveToCategory, delete }

/// Baris tugas dengan badge jenis, status, hitungan, dan progress bar.
///
/// Bila [onAction] diberikan, tombol menu untuk ubah, aktif/nonaktif, pindah
/// kategori, dan hapus ikut ditampilkan. Mode seleksi diaktifkan lewat
/// [selectionMode] dan long press pada baris.
class TaskTile extends StatefulWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.todayKey,
    this.onAction,
    this.onIncrement,
    this.onShowHistory,
    this.onLongPress,
    this.selectionMode = false,
    this.isSelected = false,
    this.onToggleSelection,
    this.dragHandle,
    this.onMoveUp,
    this.onMoveDown,
    this.onMoveToCategory,
    this.onChangeVisibility,
    this.showActiveStatus = true,
    this.isJournalLinked = false,
  });

  final Task task;
  final String todayKey;
  final void Function(TaskAction action)? onAction;

  /// Dipanggil saat pengguna menaikkan hitungan satu kali.
  final VoidCallback? onIncrement;

  /// Dipanggil saat pengguna ingin melihat riwayat harian tugas.
  final VoidCallback? onShowHistory;

  /// Long press membuka mode seleksi tugas.
  final VoidCallback? onLongPress;

  /// Mode seleksi aktif; ketukan pada baris menambah/menghapus pilihan.
  final bool selectionMode;
  final bool isSelected;
  final VoidCallback? onToggleSelection;

  /// Pegangan drag untuk mengubah urutan tugas.
  final Widget? dragHandle;

  /// Fallback aksesibilitas untuk mengubah urutan tanpa drag.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  /// Membuka pilihan kategori tujuan saat tugas dipindahkan.
  final VoidCallback? onMoveToCategory;

  /// Mengubah visibilitas tugas di daftar Hari Ini.
  final void Function(TodayVisibility visibility)? onChangeVisibility;

  /// Menampilkan badge "Aktif" juga, bukan hanya "Nonaktif".
  final bool showActiveStatus;

  /// Menandai tugas yang tertaut ke aktivitas Jurnal.
  final bool isJournalLinked;

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  bool _showMenu = false;

  Task get task => widget.task;

  DateTime? _latestCompletedAt() {
    final todayEntry = task.history[widget.todayKey];
    if (todayEntry != null && todayEntry.count > 0) {
      return todayEntry.updatedAt;
    }
    DateTime? latest;
    for (final entry in task.history.values) {
      if (entry.count <= 0) continue;
      if (latest == null || entry.updatedAt.isAfter(latest)) {
        latest = entry.updatedAt;
      }
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    final countToday = task.countOn(widget.todayKey);
    final lastUpdated = _latestCompletedAt();
    final isDoneToday = countToday > 0;
    final streak = _streakFor(widget.todayKey);
    final isInactive = !task.isActive;
    final targetMet = isTaskTargetMetToday(task, widget.todayKey);
    final kindColor = _iconColor(task.kind, widget.isJournalLinked);

    return Opacity(
      opacity: isInactive ? 0.62 : 1,
      child: Material(
        color: widget.isSelected
            ? Colors.indigo.withValues(alpha: 0.08)
            : Colors.transparent,
        child: InkWell(
          onLongPress: () => setState(() => _showMenu = !_showMenu),
          onTap: widget.selectionMode ? widget.onToggleSelection : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.dragHandle != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: widget.dragHandle,
                      ),
                    if (widget.selectionMode)
                      Icon(
                        widget.isSelected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        key: Key('taskSelectCheck_${task.id}'),
                        size: 20,
                        color:
                            widget.isSelected ? Colors.indigo : Colors.blueGrey,
                      )
                    else
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: kindColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          _kindIconData(task.kind),
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isInactive
                                  ? Colors.grey[700]
                                  : (task.titleColorValue != null
                                      ? Color(task.titleColorValue!)
                                      : Colors.black87),
                            ),
                          ),
                          const SizedBox(height: 2),
                          _buildSubtitle(countToday, targetMet, kindColor),
                          if (lastUpdated != null) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 12,
                                  color: isDoneToday
                                      ? Colors.teal[600]
                                      : Colors.grey[500],
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: _formatDate(lastUpdated),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isDoneToday
                                                ? Colors.teal[700]
                                                : Colors.grey[600],
                                          ),
                                        ),
                                        const TextSpan(text: '  '),
                                        TextSpan(
                                          text: _formatTime(lastUpdated),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isDoneToday
                                                ? Colors.indigo[700]
                                                : Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                    key: Key('taskTileLastUpdated_${task.id}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (task.note.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              task.note.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.blueGrey[500],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (streak > 0) ...[
                      const SizedBox(width: 8),
                      _buildStreakBadge(streak),
                    ],
                    if (widget.onIncrement != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Semantics(
                          label: 'Tambah hitungan ${task.name}',
                          child: IconButton(
                            key: Key('incrementTask_${task.id}'),
                            tooltip: 'Tambah hitungan ${task.name}',
                            onPressed: widget.onIncrement,
                            style: IconButton.styleFrom(
                              backgroundColor: kindColor.withValues(alpha: 0.12),
                              foregroundColor: kindColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              minimumSize: const Size(38, 38),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 20),
                          ),
                        ),
                      ),
                    if (widget.onAction != null && _showMenu)
                      AppPopupMenuButton<String>(
                        key: Key('taskMenu_${task.id}'),
                        tooltip: 'Aksi tugas ${task.name}',
                        icon: Icons.more_vert,
                        iconColor: Colors.blueGrey,
                        onSelected: (value) {
                          if (value == 'history') {
                            widget.onShowHistory?.call();
                          } else if (value == 'edit') {
                            widget.onAction!(TaskAction.edit);
                          } else if (value == 'toggleActive') {
                            widget.onAction!(TaskAction.toggleActive);
                          } else if (value == 'moveToCategory') {
                            widget.onAction!(TaskAction.moveToCategory);
                          } else if (value == 'delete') {
                            widget.onAction!(TaskAction.delete);
                          }
                        },
                        items: [
                          if (widget.onShowHistory != null)
                            const AppPopupMenuItemData<String>(
                              value: 'history',
                              label: 'Riwayat',
                              icon: Icons.history_rounded,
                              color: Colors.blueGrey,
                            ),
                          const AppPopupMenuItemData<String>(
                            value: 'edit',
                            label: 'Ubah',
                            icon: Icons.edit_outlined,
                          ),
                          AppPopupMenuItemData<String>(
                            value: 'toggleActive',
                            label: task.isActive ? 'Nonaktifkan' : 'Aktifkan',
                            icon: task.isActive
                                ? Icons.pause_circle_outline
                                : Icons.play_circle_outline,
                          ),
                          if (widget.onMoveToCategory != null)
                            const AppPopupMenuItemData<String>(
                              value: 'moveToCategory',
                              label: 'Pindahkan',
                              icon: Icons.drive_file_move_outline,
                            ),
                          const AppPopupMenuItemData<String>(
                            value: 'delete',
                            label: 'Hapus',
                            icon: Icons.delete_outline,
                            isDestructive: true,
                            showDividerBefore: true,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              if (task.kind == TaskKind.progress && task.targetTotal > 0)
                Semantics(
                  label:
                      'Progres ${task.name}: ${task.totalCount} dari '
                      '${task.targetTotal}',
                  value: '${(task.progressFraction * 100).round()} persen',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: task.progressFraction,
                      minHeight: 3.5,
                      backgroundColor: Colors.grey.withValues(alpha: 0.15),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _progressColor(
                          task.progressFraction,
                          isOverTarget: task.totalCount > task.targetTotal,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle(int countToday, bool targetMet, Color kindColor) {
    final dailyColor = targetMet ? Colors.green[700]! : kindColor;
    final dailyText = _dailyText(countToday);
    final totalTarget = task.targetTotal > 0 ? ' / ${task.targetTotal}' : '';

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: dailyText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: dailyColor,
            ),
          ),
          TextSpan(
            text: ' • ${task.totalCount}$totalTarget',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.amber[800],
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _dailyText(int countToday) {
    switch (task.kind) {
      case TaskKind.habit:
        final target = task.targetDaily > 0 ? '${task.targetDaily}' : '∞';
        return 'Hari ini $countToday / $target';
      case TaskKind.counter:
        return task.targetDaily > 0
            ? 'Hari ini $countToday / ${task.targetDaily}'
            : 'Hari ini $countToday';
      case TaskKind.progress:
        final daily = task.targetDaily > 0
            ? '$countToday / ${task.targetDaily}'
            : '$countToday';
        return 'Hari ini $daily';
    }
  }

  Color _progressColor(double fraction, {bool isOverTarget = false}) {
    if (isOverTarget) return Colors.deepPurple.shade500;
    if (fraction >= 1.0) return Colors.green.shade600;
    if (fraction < 0.5) {
      return Color.lerp(
        Colors.red.shade400,
        Colors.orange.shade500,
        fraction * 2,
      )!;
    }
    return Color.lerp(
      Colors.orange.shade500,
      Colors.amber.shade600,
      (fraction - 0.5) * 2,
    )!;
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}';
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }

  Widget _buildStreakBadge(int streak) {
    return Container(
      key: Key('taskTileStreak_${task.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 16,
            color: Colors.orange,
            semanticLabel: 'Streak',
          ),
          const SizedBox(width: 3),
          Text(
            '$streak',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.orange[800],
            ),
          ),
        ],
      ),
    );
  }

  int _streakFor(String todayKey) {
    final today = DateTime.tryParse(todayKey);
    if (today == null) return 0;
    return calculateStreak(task, today);
  }

  Color _iconColor(TaskKind kind, bool isJournalLinked) {
    if (isJournalLinked) return Colors.deepPurple;
    switch (kind) {
      case TaskKind.habit:
        return Colors.teal;
      case TaskKind.counter:
        return Colors.blueGrey;
      case TaskKind.progress:
        return Colors.indigo;
    }
  }

  IconData _kindIconData(TaskKind kind) {
    switch (kind) {
      case TaskKind.habit:
        return Icons.repeat_rounded;
      case TaskKind.counter:
        return Icons.add_circle_outline_rounded;
      case TaskKind.progress:
        return Icons.trending_up_rounded;
    }
  }
}

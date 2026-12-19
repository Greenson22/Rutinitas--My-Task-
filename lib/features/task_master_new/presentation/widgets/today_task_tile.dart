import 'package:flutter/material.dart';

import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_kind.dart';
import '../../domain/entities/today_visibility.dart';
import '../../domain/operations/dashboard_summary.dart';
import '../../domain/operations/streak_calculator.dart';
import 'task_kind_label.dart';

/// Baris tugas pada daftar "Hari Ini" di dashboard.
///
/// Menampilkan nama tugas, kategori, progres harian, status target, tombol
/// increment, dan pintasan riwayat/streak.
class TodayTaskTile extends StatefulWidget {
  const TodayTaskTile({
    super.key,
    required this.entry,
    required this.todayKey,
    required this.onIncrement,
    this.onShowHistory,
    this.onChangeVisibility,
    this.isJournalLinked = false,
    this.isReorderMode = false,
    this.isFirst = false,
    this.dragHandle,
    this.onMoveUp,
    this.onMoveDown,
  });

  final TodayTaskEntry entry;
  final String todayKey;
  final VoidCallback onIncrement;
  final VoidCallback? onShowHistory;
  final void Function(TodayVisibility visibility)? onChangeVisibility;
  final bool isJournalLinked;
  final bool isReorderMode;
  final bool isFirst;
  final Widget? dragHandle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  State<TodayTaskTile> createState() => _TodayTaskTileState();
}

class _TodayTaskTileState extends State<TodayTaskTile> {
  bool _showMenu = false;

  Task get task => widget.entry.task;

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
    final targetMet = isTaskTargetMetToday(task, widget.todayKey);
    final kindColor = _iconColor(task.kind, widget.isJournalLinked);

    return Material(
      color: targetMet ? const Color(0xFFE8F5E9) : Colors.transparent,
      borderRadius: widget.isFirst
          ? const BorderRadius.vertical(top: Radius.circular(14))
          : null,
      clipBehavior: widget.isFirst ? Clip.antiAlias : Clip.none,
      child: InkWell(
        key: Key('todayTask_${task.id}'),
        onTap: () {},
        onLongPress: widget.isReorderMode
            ? null
            : () => setState(() => _showMenu = !_showMenu),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.dragHandle != null) ...[
                    widget.dragHandle!,
                    const SizedBox(width: 4),
                  ],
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
                            color: task.titleColorValue != null
                                ? Color(task.titleColorValue!)
                                : Colors.black87,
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
                                  key: Key('todayTaskLastUpdated_${task.id}'),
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
                  if (!widget.isReorderMode) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      label: 'Tambah hitungan ${task.name}',
                      child: IconButton(
                        key: Key('dashboardIncrement_${task.id}'),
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
                    if (_showMenu) _buildMoreMenu(streak, targetMet, kindColor),
                  ],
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

  Widget _buildMoreMenu(int streak, bool targetMet, Color kindColor) {
    final menuItems = <AppPopupMenuItemData<String>>[
      if (widget.onShowHistory != null)
        const AppPopupMenuItemData<String>(
          value: 'history',
          label: 'Riwayat',
          icon: Icons.history_rounded,
          color: Colors.blueGrey,
          showDividerBefore: true,
        ),
      if (widget.onChangeVisibility != null) ...[
        AppPopupMenuItemData<String>(
          value: 'vis_auto',
          label: 'Otomatis',
          icon: task.todayVisibility == TodayVisibility.auto
              ? Icons.check_circle_rounded
              : Icons.auto_awesome_rounded,
          color: task.todayVisibility == TodayVisibility.auto
              ? Colors.indigo
              : Colors.blueGrey,
          showDividerBefore: widget.onShowHistory != null,
        ),
        AppPopupMenuItemData<String>(
          value: 'vis_always',
          label: 'Selalu',
          icon: task.todayVisibility == TodayVisibility.always
              ? Icons.check_circle_rounded
              : Icons.visibility_rounded,
          color: task.todayVisibility == TodayVisibility.always
              ? Colors.indigo
              : Colors.blueGrey,
        ),
        AppPopupMenuItemData<String>(
          value: 'vis_never',
          label: 'Sembunyikan',
          icon: task.todayVisibility == TodayVisibility.never
              ? Icons.check_circle_rounded
              : Icons.visibility_off_rounded,
          color: task.todayVisibility == TodayVisibility.never
              ? Colors.indigo
              : Colors.blueGrey,
        ),
      ],
    ];

    return PopupMenuButton<String>(
      key: Key('todayTaskMenu_${task.id}'),
      tooltip: 'Opsi ${task.name}',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 6,
      onSelected: (value) {
        if (value == 'history') {
          widget.onShowHistory?.call();
        } else if (value == 'vis_auto') {
          widget.onChangeVisibility?.call(TodayVisibility.auto);
        } else if (value == 'vis_always') {
          widget.onChangeVisibility?.call(TodayVisibility.always);
        } else if (value == 'vis_never') {
          widget.onChangeVisibility?.call(TodayVisibility.never);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${widget.entry.category.icon} ${widget.entry.category.name}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.blueGrey[700],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Pill(label: taskKindLabel(task.kind), color: kindColor),
                  if (widget.isJournalLinked)
                    _Pill(
                      key: Key('journalLinkBadge_${task.id}'),
                      label: 'Jurnal',
                      color: Colors.deepPurple,
                    ),
                  if (streak > 0)
                    _Pill(
                      key: Key('taskStreak_${task.id}'),
                      label: '🔥 $streak hari',
                      color: Colors.orange,
                    ),
                  if (targetMet)
                    _Pill(
                      label: 'Target tercapai',
                      color: Colors.green[700]!,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (menuItems.isNotEmpty) const PopupMenuDivider(height: 1),
        ...AppPopupMenuHelper.buildEntries<String>(menuItems),
      ],
      icon: const Icon(Icons.more_vert, size: 20, color: Colors.blueGrey),
    );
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
      key: Key('todayTaskStreak_${task.id}'),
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

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

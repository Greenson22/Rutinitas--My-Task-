import 'package:flutter/material.dart';

import '../../domain/entities/task.dart';
import '../../domain/entities/task_kind.dart';
import '../../domain/entities/today_visibility.dart';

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

  @override
  Widget build(BuildContext context) {
    final countToday = task.countOn(widget.todayKey);
    final isInactive = !task.isActive;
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
                                  : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          _buildSubtitle(countToday, kindColor),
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
                    if (widget.onShowHistory != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Semantics(
                          label: 'Riwayat ${task.name}',
                          child: IconButton(
                            key: Key('taskHistory_${task.id}'),
                            tooltip: 'Riwayat ${task.name}',
                            onPressed: widget.onShowHistory,
                            style: IconButton.styleFrom(
                              foregroundColor: Colors.blueGrey,
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            icon: const Icon(Icons.history_rounded, size: 20),
                          ),
                        ),
                      ),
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
                      PopupMenuButton<dynamic>(
                        key: Key('taskMenu_${task.id}'),
                        tooltip: 'Aksi tugas ${task.name}',
                        onSelected: (value) {
                          if (value is TaskAction) {
                            widget.onAction!(value);
                          } else if (value is TodayVisibility) {
                            widget.onChangeVisibility?.call(value);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: TaskAction.edit,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.edit_outlined),
                              title: Text('Ubah'),
                            ),
                          ),
                          if (widget.onChangeVisibility != null)
                            PopupMenuItem<dynamic>(
                              enabled: false,
                              child: PopupMenuButton<TodayVisibility>(
                                tooltip: 'Pilih visibilitas',
                                onSelected: (visibility) {
                                  Navigator.of(context).pop();
                                  widget.onChangeVisibility?.call(visibility);
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    key: Key('visibilityOption_auto_${task.id}'),
                                    value: TodayVisibility.auto,
                                    child: Row(
                                      children: [
                                        if (task.todayVisibility == TodayVisibility.auto)
                                          const Icon(Icons.check, size: 18, color: Colors.indigo)
                                        else
                                          const SizedBox(width: 18),
                                        const SizedBox(width: 8),
                                        const Text('Otomatis'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    key: Key('visibilityOption_always_${task.id}'),
                                    value: TodayVisibility.always,
                                    child: Row(
                                      children: [
                                        if (task.todayVisibility == TodayVisibility.always)
                                          const Icon(Icons.check, size: 18, color: Colors.indigo)
                                        else
                                          const SizedBox(width: 18),
                                        const SizedBox(width: 8),
                                        const Text('Selalu'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    key: Key('visibilityOption_never_${task.id}'),
                                    value: TodayVisibility.never,
                                    child: Row(
                                      children: [
                                        if (task.todayVisibility == TodayVisibility.never)
                                          const Icon(Icons.check, size: 18, color: Colors.indigo)
                                        else
                                          const SizedBox(width: 18),
                                        const SizedBox(width: 8),
                                        const Text('Sembunyikan'),
                                      ],
                                    ),
                                  ),
                                ],
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.visibility_outlined),
                                  title: const Text('Tampil di Hari Ini'),
                                  trailing: const Icon(Icons.arrow_right, size: 20),
                                ),
                              ),
                            ),
                          PopupMenuItem(
                            value: TaskAction.toggleActive,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                task.isActive
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                              ),
                              title: Text(
                                task.isActive ? 'Nonaktifkan' : 'Aktifkan',
                              ),
                            ),
                          ),
                          if (widget.onMoveToCategory != null)
                            const PopupMenuItem(
                              value: TaskAction.moveToCategory,
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.drive_file_move_outline),
                                title: Text('Pindahkan'),
                              ),
                            ),
                          const PopupMenuItem(
                            value: TaskAction.delete,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              title: Text(
                                'Hapus',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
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
                        _progressColor(task.progressFraction),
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

  Widget _buildSubtitle(int countToday, Color kindColor) {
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
              color: kindColor,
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

  Color _progressColor(double fraction) {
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

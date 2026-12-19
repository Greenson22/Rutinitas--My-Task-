import 'package:flutter/material.dart';
import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../core/presentation/widgets/confirm_dialog.dart';
import '../../data/models/daily_model.dart';
import '../../utils/checklist_calculation_helper.dart';
import 'widgets/edit_history_entry_sheet.dart';
import 'widgets/history_bar_chart.dart';
import 'widgets/history_color_legend.dart';
import 'widgets/history_filter_chips.dart';
import 'widgets/history_item_line_chart.dart';

class DailyTrackerHistoryScreen extends StatefulWidget {
  final DailySubject subject;
  final Future<void> Function()? onDeleteAll;
  final Future<void> Function(String yearMonth)? onDeleteByMonth;
  final Future<void> Function(String dateKey, List<DailyLogEntry> updated)? onEditEntry;
  final Future<void> Function(String dateKey)? onDeleteEntry;
  final Future<void> Function(String newName)? onRenameHistory;

  const DailyTrackerHistoryScreen({
    super.key,
    required this.subject,
    this.onDeleteAll,
    this.onDeleteByMonth,
    this.onEditEntry,
    this.onDeleteEntry,
    this.onRenameHistory,
  });

  @override
  State<DailyTrackerHistoryScreen> createState() =>
      _DailyTrackerHistoryScreenState();
}

class _DailyTrackerHistoryScreenState extends State<DailyTrackerHistoryScreen> {
  HistoryFilterPreset _selectedPreset = HistoryFilterPreset.thisMonth;
  DateTimeRange? _customRange;
  String? _selectedLegendItem;

  double _countTotal(List<DailyLogEntry> entries) =>
      ChecklistCalculationHelper.countTotalFromLog(entries);

  double _countFinished(List<DailyLogEntry> entries) =>
      ChecklistCalculationHelper.countFinishedFromLog(entries);

  String _formatDisplayDate(String dateKey) {
    try {
      final parts = dateKey.split('-');
      if (parts.length == 3) {
        final year = parts[0];
        final monthNum = int.tryParse(parts[1]) ?? 1;
        final day = int.tryParse(parts[2]) ?? 1;
        const monthNames = [
          'Januari',
          'Februari',
          'Maret',
          'April',
          'Mei',
          'Juni',
          'Juli',
          'Agustus',
          'September',
          'Oktober',
          'November',
          'Desember',
        ];
        final monthStr =
            (monthNum >= 1 && monthNum <= 12) ? monthNames[monthNum - 1] : parts[1];
        return '$day $monthStr $year';
      }
    } catch (_) {}
    return dateKey;
  }

  /// Memfilter keys dari subject.dailyLogs berdasarkan preset atau custom range
  List<String> get _filteredKeys {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final allKeys = widget.subject.dailyLogs.keys.toList();

    return allKeys.where((key) {
      DateTime? startDate;
      DateTime? endDate;
      if (key.contains('..')) {
        final parts = key.split('..');
        if (parts.length == 2) {
          startDate = DateTime.tryParse(parts[0]);
          endDate = DateTime.tryParse(parts[1]);
        }
      } else {
        startDate = DateTime.tryParse(key);
        endDate = startDate;
      }
      if (startDate == null || endDate == null) return false;

      final rangeStart = DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
      );
      final rangeEnd = DateTime(endDate.year, endDate.month, endDate.day);

      switch (_selectedPreset) {
        case HistoryFilterPreset.thisMonth:
          final monthStart = DateTime(today.year, today.month, 1);
          final monthEnd = DateTime(today.year, today.month + 1, 0);
          return !rangeEnd.isBefore(monthStart) &&
              !rangeStart.isAfter(monthEnd);
        case HistoryFilterPreset.last7Days:
          final start7 = today.subtract(const Duration(days: 6));
          return !rangeEnd.isBefore(start7) && !rangeStart.isAfter(today);
        case HistoryFilterPreset.last30Days:
          final start30 = today.subtract(const Duration(days: 29));
          return !rangeEnd.isBefore(start30) && !rangeStart.isAfter(today);
        case HistoryFilterPreset.custom:
          if (_customRange == null) return true;
          final start = DateTime(
            _customRange!.start.year,
            _customRange!.start.month,
            _customRange!.start.day,
          );
          final end = DateTime(
            _customRange!.end.year,
            _customRange!.end.month,
            _customRange!.end.day,
          );
          return !rangeEnd.isBefore(start) && !rangeStart.isAfter(end);
      }
    }).toList();
  }

  void _showDetailSnapshot(String dateKey, List<DailyLogEntry> entries) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.event_note_rounded, color: Colors.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _formatDisplayDate(dateKey),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: StatefulBuilder(
                      builder: (ctx, setModalState) {
                        final Set<String> struckItems = {};
                        return StatefulBuilder(
                          builder: (ctx2, setListState) => ListView(
                            controller: scrollController,
                            children: _buildRecursiveEntries(
                              entries,
                              0,
                              struckItems: struckItems,
                              onToggleStrike: (key) {
                                setListState(() {
                                  if (struckItems.contains(key)) {
                                    struckItems.remove(key);
                                  } else {
                                    struckItems.add(key);
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildRecursiveEntries(
    List<DailyLogEntry> entries,
    int depth, {
    Set<String>? struckItems,
    void Function(String key)? onToggleStrike,
  }) {
    final List<Widget> widgets = [];
    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry.isDisabled) continue;
      final isDone = entry.progress == 'selesai';
      final isProgressOrCountdown =
          entry.itemType == 'progress' || entry.itemType == 'countdown';
      final entryKey = '${depth}_${i}_${entry.itemName}';
      final isStruck = struckItems?.contains(entryKey) ?? false;

      widgets.add(
        InkWell(
          onTap: onToggleStrike != null
              ? () => onToggleStrike(entryKey)
              : null,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: EdgeInsets.only(left: depth * 16.0, top: 4, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isDone
                      ? Icons.check_circle_rounded
                      : (entry.progress == 'sementara'
                          ? Icons.timelapse_rounded
                          : Icons.radio_button_unchecked_rounded),
                  key: Key(isDone ? 'status_icon_done' : 'status_icon_not_done'),
                  color: isDone
                      ? Colors.teal
                      : (entry.progress == 'sementara'
                          ? Colors.amber.shade700
                          : Colors.grey),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.itemName,
                          style: TextStyle(
                            fontSize: 14,
                            color: isStruck
                                ? Colors.grey
                                : (isDone
                                      ? Colors.black87
                                      : Colors.grey.shade700),
                            decoration: (isDone || isStruck)
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    if (isProgressOrCountdown) ...[
                      const SizedBox(width: 6),
                      Text(
                        '(${entry.currentValue}/${entry.targetValue})',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDone ? Colors.teal : Colors.blueGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      );
      if (entry.children.isNotEmpty) {
        widgets.addAll(
          _buildRecursiveEntries(
            entry.children,
            depth + 1,
            struckItems: struckItems,
            onToggleStrike: onToggleStrike,
          ),
        );
      }
    }
    return widgets;
  }

  Future<void> _showEntryContextMenu(
    String dateKey,
    List<DailyLogEntry> entries,
    Offset globalPosition,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<String>(
      context: context,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: AppPopupMenuHelper.buildEntries<String>([
        const AppPopupMenuItemData<String>(
          value: 'edit',
          label: 'Edit Entry',
          icon: Icons.edit_calendar_rounded,
          color: Colors.teal,
        ),
        const AppPopupMenuItemData<String>(
          value: 'delete',
          label: 'Hapus Entry',
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
      ]),
    );
    if (!mounted) return;
    if (selected == 'edit') {
      _openEditSheet(dateKey, entries);
    } else if (selected == 'delete') {
      _handleDeleteEntry(dateKey);
    }
  }

  Future<void> _openEditSheet(String dateKey, List<DailyLogEntry> entries) async {
    await EditHistoryEntrySheet.show(
      context: context,
      dateKey: dateKey,
      entries: entries,
      onSave: (updated) async {
        if (widget.onEditEntry != null) {
          await widget.onEditEntry!(dateKey, updated);
        } else {
          widget.subject.dailyLogs[dateKey] = updated;
        }
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _handleDeleteEntry(String dateKey) async {
    final confirm = await ConfirmDialog.show(
      context: context,
      title: 'Konfirmasi Hapus Entry',
      message:
          'Apakah Anda yakin ingin menghapus data riwayat tanggal "${_formatDisplayDate(dateKey)}"?',
      confirmText: 'Hapus',
    );

    if (confirm) {
      if (widget.onDeleteEntry != null) {
        await widget.onDeleteEntry!(dateKey);
      } else {
        widget.subject.dailyLogs.remove(dateKey);
      }
      if (mounted) setState(() {});
    }
  }

  Future<void> _handleDeleteAll() async {
    final confirm = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Semua Riwayat?',
      message:
          'Semua riwayat harian untuk "${widget.subject.subjectName}" akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
      confirmText: 'Hapus',
    );

    if (confirm) {
      if (widget.onDeleteAll != null) {
        await widget.onDeleteAll!();
      } else {
        setState(() {
          widget.subject.dailyLogs.clear();
        });
      }
      setState(() {});
    }
  }

  String _formatDisplayMonth(String yearMonth) {
    try {
      final parts = yearMonth.split('-');
      if (parts.length >= 2) {
        final year = parts[0];
        final monthNum = int.tryParse(parts[1]) ?? 1;
        const monthNames = [
          'Januari',
          'Februari',
          'Maret',
          'April',
          'Mei',
          'Juni',
          'Juli',
          'Agustus',
          'September',
          'Oktober',
          'November',
          'Desember',
        ];
        final monthStr =
            (monthNum >= 1 && monthNum <= 12) ? monthNames[monthNum - 1] : parts[1];
        return '$monthStr $year';
      }
    } catch (_) {}
    return yearMonth;
  }

  Future<void> _handleDeleteByMonth() async {
    final months = widget.subject.dailyLogs.keys
        .map((k) => k.length >= 7 ? k.substring(0, 7) : '')
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (months.isEmpty) return;

    final selectedMonth = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Pilih Bulan yang Dihapus'),
        children: months.map((month) {
          return SimpleDialogOption(
            key: Key('month_option_$month'),
            onPressed: () => Navigator.pop(ctx, month),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${_formatDisplayMonth(month)} ($month)',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          );
        }).toList(),
      ),
    );

    if (selectedMonth == null || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Hapus Bulan'),
        content: Text(
          'Apakah Anda yakin ingin menghapus seluruh riwayat untuk bulan "${_formatDisplayMonth(selectedMonth)}" ($selectedMonth)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('btn_confirm_delete_month'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (widget.onDeleteByMonth != null) {
        await widget.onDeleteByMonth!(selectedMonth);
      } else {
        setState(() {
          widget.subject.dailyLogs.removeWhere((k, _) => k.startsWith(selectedMonth));
        });
      }
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAnyData = widget.subject.dailyLogs.isNotEmpty;

    // Keys terfilter
    final filtered = _filteredKeys;
    // Untuk grafik: urutkan ascending
    final chartDateKeys = List<String>.from(filtered)..sort((a, b) => a.compareTo(b));
    // Untuk list: urutkan descending
    final listDateKeys = List<String>.from(filtered)..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subject.subjectName),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          if (hasAnyData || widget.onRenameHistory != null)
            AppPopupMenuButton<String>(
              key: const Key('btn_history_menu'),
              iconColor: Colors.white,
              items: [
                if (widget.onRenameHistory != null)
                  const AppPopupMenuItemData<String>(
                    value: 'RENAME_HISTORY',
                    label: 'Ubah Nama History',
                    icon: Icons.edit_outlined,
                    color: Colors.teal,
                  ),
                if (hasAnyData) ...[
                  const AppPopupMenuItemData<String>(
                    value: 'DELETE_MONTH',
                    label: 'Hapus per bulan',
                    icon: Icons.calendar_month_rounded,
                    color: Colors.blueGrey,
                  ),
                  const AppPopupMenuItemData<String>(
                    value: 'DELETE_ALL',
                    label: 'Hapus semua history',
                    icon: Icons.delete_sweep_rounded,
                    isDestructive: true,
                  ),
                ],
              ],
              onSelected: (val) async {
                if (val == 'RENAME_HISTORY') {
                  final controller = TextEditingController(
                    text: widget.subject.linkedHistoryName ??
                        'History ${widget.subject.subjectName}',
                  );
                  final newName = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Ubah Nama History'),
                      content: TextField(
                        controller: controller,
                        autofocus: true,
                        decoration:
                            const InputDecoration(hintText: 'Nama history'),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              Navigator.pop(ctx, controller.text.trim()),
                          child: const Text('Simpan'),
                        ),
                      ],
                    ),
                  );
                  if (newName != null && newName.isNotEmpty) {
                    await widget.onRenameHistory?.call(newName);
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Nama history diubah menjadi "$newName".'),
                        ),
                      );
                    }
                  }
                } else if (val == 'DELETE_ALL') {
                  _handleDeleteAll();
                } else if (val == 'DELETE_MONTH') {
                  _handleDeleteByMonth();
                }
              },
            ),
        ],
      ),
      body: !hasAnyData
          ? Center(
              key: const Key('daily_tracker_history_empty'),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 64,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Belum Ada Riwayat',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada data tersimpan. Gunakan tombol \'Simpan Hari Ini\' untuk mulai melacak.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HistoryFilterChips(
                        selected: _selectedPreset,
                        customRange: _customRange,
                        onPresetChanged: (preset) {
                          setState(() {
                            _selectedPreset = preset;
                          });
                        },
                        onCustomRangeChanged: (range) {
                          setState(() {
                            _selectedPreset = HistoryFilterPreset.custom;
                            _customRange = range;
                          });
                        },
                      ),
                      HistoryBarChart(
                        dateKeys: chartDateKeys,
                        dailyLogs: widget.subject.dailyLogs,
                        countTotal: _countTotal,
                        countFinished: _countFinished,
                        selectedItemName: _selectedLegendItem,
                      ),
                      HistoryColorLegend(
                        dateKeys: chartDateKeys,
                        dailyLogs: widget.subject.dailyLogs,
                        selectedItemName: _selectedLegendItem,
                        onItemSelected: (name) {
                          setState(() {
                            _selectedLegendItem =
                                _selectedLegendItem == name ? null : name;
                          });
                        },
                      ),
                      if (_selectedLegendItem != null)
                        (() {
                          final childNames = <String>{};
                          if (_selectedLegendItem !=
                                  HistoryColorLegend.allItemsKey &&
                              _selectedLegendItem !=
                                  HistoryColorLegend.fullCompleteKey) {
                            void collectChildren(
                              List<DailyLogEntry> list,
                              bool insideParent,
                            ) {
                              for (final e in list) {
                                if (e.isDisabled) continue;
                                final bool match = insideParent ||
                                    e.itemName == _selectedLegendItem;
                                if (e.children.isNotEmpty) {
                                  collectChildren(e.children, match);
                                } else if (insideParent) {
                                  childNames.add(e.itemName);
                                }
                              }
                            }
                            for (final key in chartDateKeys) {
                              final entries = widget.subject.dailyLogs[key];
                              if (entries != null) {
                                collectChildren(entries, false);
                              }
                            }
                          }
                          final sortedChildren = childNames.toList()
                            ..sort(
                              (a, b) =>
                                  a.toLowerCase().compareTo(b.toLowerCase()),
                            );
                          return HistoryItemLineChart(
                            dateKeys: chartDateKeys,
                            dailyLogs: widget.subject.dailyLogs,
                            itemName: _selectedLegendItem!,
                            extraItemNames: sortedChildren,
                          );
                        })(),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                if (listDateKeys.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          'Tidak ada entri riwayat pada rentang waktu ini.',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final dateKey = listDateKeys[index];
                          final entries = widget.subject.dailyLogs[dateKey] ?? [];
                          final total = _countTotal(entries);
                          final finished = _countFinished(entries);

                          final String finishedText = finished % 1 == 0
                              ? finished.toInt().toString()
                              : finished.toStringAsFixed(1);
                          final String totalText = total % 1 == 0
                              ? total.toInt().toString()
                              : total.toStringAsFixed(1);

                          return Card(
                            key: Key('history_date_tile_$dateKey'),
                            elevation: 1,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: GestureDetector(
                              onLongPressStart: (details) =>
                                  _showEntryContextMenu(
                                dateKey,
                                entries,
                                details.globalPosition,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    _showDetailSnapshot(dateKey, entries),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: finished == total && total > 0
                                          ? Colors.teal.shade50
                                          : Colors.grey.shade100,
                                      child: Icon(
                                        finished == total && total > 0
                                            ? Icons.check_circle_rounded
                                            : Icons.calendar_today_rounded,
                                        color: finished == total && total > 0
                                            ? Colors.teal
                                            : Colors.blueGrey,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _formatDisplayDate(dateKey),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            dateKey,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: finished == total && total > 0
                                            ? Colors.teal.shade100
                                            : Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '$finishedText / $totalText Selesai',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: finished == total && total > 0
                                              ? Colors.teal.shade800
                                              : Colors.grey.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          );
                        },
                        childCount: listDateKeys.length,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

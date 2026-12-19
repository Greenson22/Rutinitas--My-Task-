// lib/features/jurnal_aktivitas/presentation/widgets/jurnal_statistik_dialog.dart

import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../checklist/utils/item_color_helper.dart';
import '../../data/models/time_log_model.dart';

class JurnalStatistikDialog extends StatefulWidget {
  final List<TimeLogEntry> logs;

  const JurnalStatistikDialog({super.key, required this.logs});

  @override
  State<JurnalStatistikDialog> createState() => _JurnalStatistikDialogState();
}

class _JurnalStatistikDialogState extends State<JurnalStatistikDialog> {
  String _selectedFilter = 'Minggu Ini';
  String? _selectedTaskName;
  bool _isLineChartScrollable = true;
  final List<String> _filters = [
    'Minggu Ini',
    'Bulan Ini',
    'Tahun Ini',
    'Semua Waktu',
    'Pilih Rentang',
  ];

  DateTimeRange? _customRange;

  final List<Color> _barColors = [
    Colors.teal,
    Colors.indigo,
    Colors.amber.shade700,
    Colors.pink.shade600,
    Colors.purple.shade600,
    Colors.orange.shade700,
    Colors.cyan.shade700,
    Colors.redAccent,
    Colors.lightGreen.shade700,
    Colors.blue.shade700,
  ];

  DateTime _stripTime(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _isDateInRange(DateTime date) {
    final now = _stripTime(DateTime.now());
    final target = _stripTime(date);

    switch (_selectedFilter) {
      case 'Minggu Ini':
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final endOfWeek = startOfWeek.add(const Duration(days: 6));
        return target.isAfter(startOfWeek.subtract(const Duration(days: 1))) &&
            target.isBefore(endOfWeek.add(const Duration(days: 1)));
      case 'Bulan Ini':
        return target.year == now.year && target.month == now.month;
      case 'Tahun Ini':
        return target.year == now.year;
      case 'Pilih Rentang':
        if (_customRange == null) return true;
        final start = _stripTime(_customRange!.start);
        final end = _stripTime(_customRange!.end);
        return target.isAfter(start.subtract(const Duration(days: 1))) &&
            target.isBefore(end.add(const Duration(days: 1)));
      case 'Semua Waktu':
      default:
        return true;
    }
  }

  Future<void> _selectCustomRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      initialDateRange:
          _customRange ??
          DateTimeRange(start: DateTime.now(), end: DateTime.now()),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.indigo[700]!,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customRange = picked;
        _selectedFilter = 'Pilih Rentang';
      });
    }
  }

  String _formatDuration(int minutes) {
    if (minutes == 0) return '0m';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    if (h > 0 && m > 0) return '${h}j ${m}m';
    if (h > 0) return '${h}j';
    return '${m}m';
  }

  List<DateTime> _getDaysInRange(DateTime start, DateTime end) {
    List<DateTime> days = [];
    for (int i = 0; i <= end.difference(start).inDays; i++) {
      days.add(start.add(Duration(days: i)));
    }
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final now = _stripTime(DateTime.now());

    Map<String, int> taskDurations = {};
    Map<String, int> dailyTotals = {};
    Map<String, Map<String, int>> dailyTaskBreakdown =
        {}; // <--- Struktur Data Baru untuk Bar Bertumpuk

    List<Map<String, dynamic>> dailyChartData = [];
    int totalMinutesAll = 0;

    for (var entry in widget.logs) {
      try {
        DateTime date = DateTime.parse(entry.tanggal);
        if (_isDateInRange(date)) {
          String dateKey = entry.tanggal;
          dailyTaskBreakdown.putIfAbsent(dateKey, () => {});

          for (var task in entry.tasks) {
            if (task.durasiMenit > 0) {
              taskDurations[task.nama] =
                  (taskDurations[task.nama] ?? 0) + task.durasiMenit;
              dailyTotals[dateKey] =
                  (dailyTotals[dateKey] ?? 0) + task.durasiMenit;

              // Simpan detail breakdown tugas per hari
              dailyTaskBreakdown[dateKey]![task.nama] =
                  (dailyTaskBreakdown[dateKey]![task.nama] ?? 0) +
                  task.durasiMenit;

              totalMinutesAll += task.durasiMenit;
            }
          }
        }
      } catch (_) {}
    }

    var sortedTaskEntries = taskDurations.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    int maxTaskMinutes = sortedTaskEntries.isNotEmpty
        ? sortedTaskEntries.first.value
        : 1;

    // SINKRONISASI WARNA: Warna deterministik dari kombinasi huruf nama tugas
    Map<String, Color> taskColorMap = {};
    for (int i = 0; i < sortedTaskEntries.length; i++) {
      final name = sortedTaskEntries[i].key;
      taskColorMap[name] = colorFromItemName(name);
    }

    if (_selectedFilter == 'Minggu Ini') {
      final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
      final endOfWeek = startOfWeek.add(const Duration(days: 6));
      // Jika akhir minggu melebihi hari ini, batasi sampai hari ini saja
      final maxDay = endOfWeek.isAfter(now) ? now : endOfWeek;

      final days = _getDaysInRange(startOfWeek, maxDay);
      for (var day in days) {
        String key = DateFormat('yyyy-MM-dd').format(day);
        dailyChartData.add({
          'label': DateFormat('E').format(day),
          'subLabel': DateFormat('dd/MM').format(day),
          'lineLabel': DateFormat('dd/MM').format(day),
          'minutes': dailyTotals[key] ?? 0,
          'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
        });
      }
    } else if (_selectedFilter == 'Bulan Ini') {
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0);
      // Jika akhir bulan melebihi hari ini, batasi sampai hari ini saja
      final maxDay = endOfMonth.isAfter(now) ? now : endOfMonth;

      final days = _getDaysInRange(startOfMonth, maxDay);
      for (var day in days) {
        String key = DateFormat('yyyy-MM-dd').format(day);
        dailyChartData.add({
          'label': DateFormat('dd').format(day),
          'subLabel': DateFormat('MMM').format(day),
          'lineLabel': DateFormat('dd/MM').format(day),
          'minutes': dailyTotals[key] ?? 0,
          'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
        });
      }
    } else if (_selectedFilter == 'Tahun Ini') {
      final startOfYear = DateTime(now.year, 1, 1);
      final endOfYear = DateTime(now.year, 12, 31);
      // Jika akhir tahun melebihi hari ini, batasi sampai hari ini saja
      final maxDay = endOfYear.isAfter(now) ? now : endOfYear;

      final days = _getDaysInRange(startOfYear, maxDay);
      for (var day in days) {
        String key = DateFormat('yyyy-MM-dd').format(day);
        dailyChartData.add({
          'label': DateFormat('dd/MM').format(day),
          'subLabel': DateFormat('yy').format(day),
          'lineLabel': DateFormat('dd/MM').format(day),
          'minutes': dailyTotals[key] ?? 0,
          'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
        });
      }
    } else if (_selectedFilter == 'Pilih Rentang' && _customRange != null) {
      final startRange = _stripTime(_customRange!.start);
      final endRange = _stripTime(_customRange!.end);
      // Jika rentang kustom yang dipilih melebihi hari ini, batasi sampai hari ini saja
      final maxDay = endRange.isAfter(now) ? now : endRange;

      final days = _getDaysInRange(startRange, maxDay);
      for (var day in days) {
        String key = DateFormat('yyyy-MM-dd').format(day);
        dailyChartData.add({
          'label': DateFormat('dd').format(day),
          'subLabel': DateFormat('MM').format(day),
          'lineLabel': DateFormat('dd/MM/yy').format(day),
          'minutes': dailyTotals[key] ?? 0,
          'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
        });
      }
    } else {
      // Filter: 'Semua Waktu'
      var sortedKeys = dailyTotals.keys.toList()..sort();
      if (sortedKeys.isNotEmpty) {
        try {
          DateTime minDate = DateTime.parse(sortedKeys.first);
          DateTime maxDate = DateTime.parse(sortedKeys.last);
          // Batasi maksimal adalah hari ini jika log ada yang tercatat di masa depan
          final maxDay = maxDate.isAfter(now) ? now : maxDate;

          final days = _getDaysInRange(minDate, maxDay);
          for (var day in days) {
            String key = DateFormat('yyyy-MM-dd').format(day);
            dailyChartData.add({
              'label': DateFormat('dd/MM').format(day),
              'subLabel': DateFormat('yy').format(day),
              'lineLabel': DateFormat('dd/MM/yy').format(day),
              'minutes': dailyTotals[key] ?? 0,
              'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
            });
          }
        } catch (_) {
          for (var key in sortedKeys) {
            try {
              DateTime day = DateTime.parse(key);
              // Filter fallback untuk memastikan tidak memasukkan tanggal setelah hari ini
              if (day.isAfter(now)) continue;

              dailyChartData.add({
                'label': DateFormat('dd/MM').format(day),
                'subLabel': DateFormat('yy').format(day),
                'lineLabel': DateFormat('dd/MM/yy').format(day),
                'minutes': dailyTotals[key] ?? 0,
                'tasks': dailyTaskBreakdown[key] ?? <String, int>{},
              });
            } catch (_) {}
          }
        }
      }
    }

    int maxDailyMinutes = 0;
    for (var data in dailyChartData) {
      if (data['minutes'] > maxDailyMinutes) {
        maxDailyMinutes = data['minutes'];
      }
    }
    if (maxDailyMinutes == 0) maxDailyMinutes = 1;

    return DefaultTabController(
      length: 2,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              decoration: BoxDecoration(
                color: Colors.indigo[700],
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.analytics,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Statistik & Analitik',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const TabBar(
                    indicatorColor: Colors.amberAccent,
                    indicatorWeight: 3,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    unselectedLabelStyle: TextStyle(
                      fontWeight: FontWeight.normal,
                    ),
                    tabs: [
                      Tab(
                        text: 'Distribusi Tugas',
                        icon: Icon(Icons.pie_chart_outline, size: 20),
                      ),
                      Tab(
                        text: 'Tren Harian',
                        icon: Icon(Icons.stacked_bar_chart, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedFilter,
                    icon: const Icon(
                      Icons.calendar_month,
                      color: Colors.indigo,
                    ),
                    items: _filters.map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(
                          value,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val == 'Pilih Rentang') {
                        _selectCustomRange();
                      } else if (val != null) {
                        setState(() {
                          _selectedFilter = val;
                          _customRange = null;
                        });
                      }
                    },
                  ),
                ),
              ),
            ),

            if (_selectedFilter == 'Pilih Rentang' && _customRange != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 2.0,
                ),
                child: Row(
                  children: [
                    Icon(Icons.date_range, size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text(
                      'Rentang: ${DateFormat('dd MMM yyyy').format(_customRange!.start)} - ${DateFormat('dd MMM yyyy').format(_customRange!.end)}',
                      style: TextStyle(
                        color: Colors.grey[700],
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _selectCustomRange,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 0),
                      ),
                      child: const Text('Ubah'),
                    ),
                  ],
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 6.0,
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.teal[600]!, Colors.teal[400]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.access_time_filled,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Durasi Produktif',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        Text(
                          _formatDuration(totalMinutesAll),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 16),

            Expanded(
              child: TabBarView(
                children: [
                  // TAB 1: DISTRIBUSI TUGAS
                  sortedTaskEntries.isEmpty
                      ? const Center(
                          child: Text(
                            'Tidak ada data aktivitas.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          itemCount: sortedTaskEntries.length,
                          itemBuilder: (context, index) {
                            final item = sortedTaskEntries[index];
                            final double percentage =
                                item.value / maxTaskMinutes;
                            final double percentageTotal =
                                item.value / totalMinutesAll;
                            final Color barColor =
                                taskColorMap[item.key] ?? Colors.grey;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.key,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        _formatDuration(item.value),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: barColor,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      return Stack(
                                        children: [
                                          Container(
                                            height: 10,
                                            width: constraints.maxWidth,
                                            decoration: BoxDecoration(
                                              color: Colors.grey[200],
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                          ),
                                          AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 600,
                                            ),
                                            height: 10,
                                            width:
                                                constraints.maxWidth *
                                                percentage,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  barColor.withOpacity(0.7),
                                                  barColor,
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${(percentageTotal * 100).toStringAsFixed(1)}% dari total',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                  // TAB 2: GRAFIK TREN HARIAN (BERTUMPUK / STACKED BAR)
                  dailyChartData.isEmpty
                      ? const Center(
                          child: Text(
                            'Tidak ada tren data harian.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                                vertical: 4.0,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.stacked_bar_chart,
                                    size: 16,
                                    color: Colors.indigo[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Tap batang grafik untuk melihat detail tugas',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                      color: Colors.indigo[400],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (taskColorMap.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                  vertical: 6.0,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Wrap(
                                    spacing: 8.0,
                                    runSpacing: 6.0,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _selectedTaskName =
                                                _selectedTaskName == '__ALL__'
                                                    ? null
                                                    : '__ALL__';
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                _selectedTaskName == '__ALL__'
                                                    ? Colors.teal
                                                        .withValues(alpha: 0.15)
                                                    : Colors.grey.shade100,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color:
                                                  _selectedTaskName == '__ALL__'
                                                      ? Colors.teal
                                                      : Colors.grey.shade300,
                                            ),
                                          ),
                                          child: Text(
                                            'All',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  _selectedTaskName == '__ALL__'
                                                      ? Colors.teal
                                                      : Colors.grey.shade700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      ...taskColorMap.entries.map((entry) {
                                        final bool isAllSelected =
                                            _selectedTaskName == '__ALL__';
                                        final bool isSelected =
                                            _selectedTaskName == entry.key;
                                        final bool isDimmed =
                                            _selectedTaskName != null &&
                                                !isAllSelected &&
                                                !isSelected;
                                        return GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              _selectedTaskName = isSelected
                                                  ? null
                                                  : entry.key;
                                            });
                                          },
                                          child: Opacity(
                                            opacity: isDimmed ? 0.35 : 1.0,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isSelected
                                                    ? entry.value.withValues(
                                                        alpha: 0.12,
                                                      )
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: isSelected
                                                    ? Border.all(
                                                        color: entry.value
                                                            .withValues(
                                                          alpha: 0.5,
                                                        ),
                                                      )
                                                    : null,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 12,
                                                    height: 12,
                                                    decoration: BoxDecoration(
                                                      color: entry.value,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        3,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    entry.key,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: isSelected
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 230,
                              child: Builder(
                                builder: (context) {
                                  // Inisialisasi ScrollController baru setiap kali build dipanggil
                                  final scrollController = ScrollController();

                                  // Otomatis geser ke ujung paling kanan setelah layout selesai dirender
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (scrollController.hasClients) {
                                      scrollController.jumpTo(
                                        scrollController
                                            .position
                                            .maxScrollExtent,
                                      );
                                    }
                                  });

                                  return SingleChildScrollView(
                                    controller:
                                        scrollController, // Pasangkan controller di sini
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: dailyChartData.map((data) {
                                        final int minutes = data['minutes'];
                                        final Map<String, int> dailyTasks =
                                            data['tasks'];

                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6.0,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              Text(
                                                minutes > 0
                                                    ? _formatDuration(minutes)
                                                    : '',
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Container(
                                                height: 160,
                                                width: 24,
                                                decoration: BoxDecoration(
                                                  color: Colors.grey[100],
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                alignment:
                                                    Alignment.bottomCenter,
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: dailyTasks.entries
                                                        .map((taskEntry) {
                                                          final double
                                                          segmentHeight =
                                                              (taskEntry.value /
                                                                  maxDailyMinutes) *
                                                              160;
                                                          final Color segColor =
                                                              taskColorMap[taskEntry
                                                                  .key] ??
                                                              Colors.indigo;

                                                          return Tooltip(
                                                            message:
                                                                '${taskEntry.key}\n${_formatDuration(taskEntry.value)}',
                                                            triggerMode:
                                                                TooltipTriggerMode
                                                                    .tap,
                                                            preferBelow: false,
                                                            decoration:
                                                                BoxDecoration(
                                                                  color: Colors
                                                                      .black87,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            child: AnimatedContainer(
                                                              duration:
                                                                  const Duration(
                                                                    milliseconds:
                                                                        500,
                                                                  ),
                                                              height:
                                                                  segmentHeight,
                                                              width: 24,
                                                              decoration: BoxDecoration(
                                                                color: (_selectedTaskName !=
                                                                            null &&
                                                                        _selectedTaskName !=
                                                                            '__ALL__' &&
                                                                        taskEntry.key !=
                                                                            _selectedTaskName)
                                                                    ? segColor
                                                                        .withValues(
                                                                          alpha:
                                                                              0.18,
                                                                        )
                                                                    : segColor,
                                                                border: Border(
                                                                  top: BorderSide(
                                                                    color: Colors
                                                                        .white
                                                                        .withOpacity(
                                                                          0.5,
                                                                        ),
                                                                    width: 0.5,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        })
                                                        .toList()
                                                        .reversed
                                                        .toList(),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                data['label'],
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              Text(
                                                data['subLabel'],
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  );
                                },
                              ),
                            ),
                            if (_selectedTaskName != null &&
                                dailyChartData.isNotEmpty)
                              _buildTaskLineChart(
                                dailyChartData,
                                taskColorMap,
                              ),
                          ],
                          ),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskLineChart(
    List<Map<String, dynamic>> dailyChartData,
    Map<String, Color> taskColorMap,
  ) {
    final bool isAll = _selectedTaskName == '__ALL__';
    final List<String> targetNames = isAll
        ? taskColorMap.keys.toList()
        : (_selectedTaskName != null ? [_selectedTaskName!] : []);
    if (targetNames.isEmpty) return const SizedBox.shrink();

    double maxVal = 0.0;
    int presentDays = 0;
    final lineBarsData = <LineChartBarData>[];

    for (final name in targetNames) {
      final spots = <FlSpot>[];
      int daysForThis = 0;
      for (int i = 0; i < dailyChartData.length; i++) {
        final tasks =
            (dailyChartData[i]['tasks'] as Map<String, int>?) ?? {};
        final double val = (tasks[name] ?? 0).toDouble();
        if (val > 0) daysForThis++;
        if (val > maxVal) maxVal = val;
        spots.add(FlSpot(i.toDouble(), val));
      }
      if (!isAll) presentDays = daysForThis;
      final Color lineColor = taskColorMap[name] ?? colorFromItemName(name);
      lineBarsData.add(
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: lineColor,
          barWidth: isAll ? 2.0 : 2.5,
          dotData: FlDotData(
            show: _isLineChartScrollable || dailyChartData.length <= 14,
          ),
          belowBarData: BarAreaData(
            show: !isAll,
            color: lineColor.withValues(alpha: 0.15),
          ),
        ),
      );
    }

    final double chartMaxY = maxVal > 0 ? maxVal : 1.0;
    final double presencePercent =
        (presentDays / dailyChartData.length) * 100.0;
    final Color headerColor = isAll
        ? Colors.teal
        : (taskColorMap[_selectedTaskName] ??
            colorFromItemName(_selectedTaskName!));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: headerColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isAll
                      ? 'Semua Tugas (${targetNames.length})'
                      : _selectedTaskName!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isAll)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: headerColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${presencePercent.toStringAsFixed(0)}% ($presentDays/${dailyChartData.length} hari)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: headerColor,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    _isLineChartScrollable = !_isLineChartScrollable;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isLineChartScrollable
                            ? Icons.swap_horiz_rounded
                            : Icons.fit_screen_rounded,
                        size: 13,
                        color: Colors.teal[800],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isLineChartScrollable ? 'Scroll' : 'Semua',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.teal[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 135,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool hasYear = _selectedFilter == 'Pilih Rentang' ||
                    _selectedFilter == 'Semua Waktu';
                final double perPointWidth = hasYear ? 54.0 : 44.0;
                final double chartWidth = _isLineChartScrollable
                    ? math.max(
                        constraints.maxWidth,
                        dailyChartData.length * perPointWidth,
                      )
                    : constraints.maxWidth;

                final chartWidget = Container(
                  width: chartWidth,
                  height: 135,
                  padding: const EdgeInsets.only(top: 10, right: 8),
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: chartMaxY,
                      minX: 0,
                      maxX: (dailyChartData.length - 1)
                          .toDouble()
                          .clamp(0, double.infinity),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: chartMaxY / 2,
                        checkToShowHorizontalLine: (_) => true,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: Colors.grey.shade200,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(
                        show: true,
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                          left: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 38,
                            interval: chartMaxY / 2,
                            getTitlesWidget: (value, meta) {
                              if (value == 0) {
                                return const Text(
                                  '0m',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                );
                              }
                              final midY = chartMaxY / 2;
                              if ((value - midY).abs() < 0.01) {
                                return Text(
                                  _formatDuration(midY.round()),
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                );
                              }
                              if ((value - chartMaxY).abs() < 0.01) {
                                return Text(
                                  _formatDuration(chartMaxY.round()),
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 22,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= dailyChartData.length) {
                                return const SizedBox.shrink();
                              }
                              if (!_isLineChartScrollable &&
                                  dailyChartData.length > 10) {
                                final step = (dailyChartData.length / 6).ceil();
                                if (idx % step != 0 &&
                                    idx != dailyChartData.length - 1) {
                                  return const SizedBox.shrink();
                                }
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  dailyChartData[idx]['lineLabel']
                                          ?.toString() ??
                                      dailyChartData[idx]['subLabel']
                                          ?.toString() ??
                                      '',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.black87,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: lineBarsData,
                    ),
                  ),
                );

                if (_isLineChartScrollable) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: chartWidget,
                  );
                }
                return chartWidget;
              },
            ),
          ),
        ],
      ),
    );
  }
}

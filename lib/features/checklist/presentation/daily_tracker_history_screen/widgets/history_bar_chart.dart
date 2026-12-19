import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/models/daily_model.dart';
import '../../../utils/item_color_helper.dart';

class HistoryBarChart extends StatefulWidget {
  final List<String> dateKeys; // sorted ascending, 'yyyy-MM-dd'
  final Map<String, List<DailyLogEntry>> dailyLogs;
  final double Function(List<DailyLogEntry>) countTotal;
  final double Function(List<DailyLogEntry>) countFinished;
  final String? selectedItemName;

  const HistoryBarChart({
    super.key,
    required this.dateKeys,
    required this.dailyLogs,
    required this.countTotal,
    required this.countFinished,
    this.selectedItemName,
  });

  @override
  State<HistoryBarChart> createState() => _HistoryBarChartState();
}

class _HistoryBarChartState extends State<HistoryBarChart>
    with SingleTickerProviderStateMixin {
  static final Set<String> _seenDateKeys = {};
  final Set<String> _animatingKeys = {};
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _seenDateKeys.addAll(_animatingKeys);
        _animatingKeys.clear();
      }
    });
    _triggerAnimationForNewKeys(widget.dateKeys);
  }

  @override
  void didUpdateWidget(covariant HistoryBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dateKeys != widget.dateKeys) {
      _triggerAnimationForNewKeys(widget.dateKeys);
    }
  }

  void _triggerAnimationForNewKeys(List<String> keys) {
    final newKeys = keys.where((k) => !_seenDateKeys.contains(k)).toList();
    if (newKeys.isEmpty) return;
    _animatingKeys.addAll(newKeys);
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _seenDateKeys.addAll(_animatingKeys);
    _controller.dispose();
    super.dispose();
  }

  String _formatBottomTitle(String dateKey, bool showMonth) {
    try {
      final parsed = DateTime.parse(dateKey);
      if (showMonth) {
        return '${parsed.day}/${parsed.month}';
      }
      return '${parsed.day}';
    } catch (_) {
      return dateKey;
    }
  }

  String _formatTooltipDate(String dateKey) {
    try {
      final parsed = DateTime.parse(dateKey);
      return DateFormat('d MMM').format(parsed);
    } catch (_) {
      return dateKey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateKeys = widget.dateKeys;
    final dailyLogs = widget.dailyLogs;
    final countTotal = widget.countTotal;
    final countFinished = widget.countFinished;
    final selectedItemName = widget.selectedItemName;

    if (dateKeys.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bar_chart_rounded, size: 36, color: Colors.grey.shade400),
              const SizedBox(height: 6),
              Text(
                'Tidak ada data untuk grafik pada rentang ini',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bool showMonth = dateKeys.length > 14;

    final barGroups = <BarChartGroupData>[];
    for (int i = 0; i < dateKeys.length; i++) {
      final key = dateKeys[i];
      final double animFactor =
          _animatingKeys.contains(key) ? _animation.value : 1.0;
      final entries = dailyLogs[key] ?? [];
      final total = countTotal(entries);
      final finished = countFinished(entries);
      final double percentage =
          (total > 0 ? (finished / total) * 100 : 0.0) * animFactor;

      final contributingEntries = <({dynamic entry, double weight})>[];
      void collectContributing(List<dynamic> list) {
        final sorted = List<dynamic>.from(list)
          ..sort(
            (a, b) => a.itemName.toString().toLowerCase().compareTo(
                  b.itemName.toString().toLowerCase(),
                ),
          );
        for (final e in sorted) {
          if (e.isDisabled) continue;
          if (e.children.isEmpty) {
            if (e.progress == 'selesai') {
              contributingEntries.add((entry: e, weight: 1.0));
            } else if (e.itemType == 'progress' && e.targetValue > 0) {
              final double ratio =
                  (e.currentValue / e.targetValue).clamp(0.0, 1.0).toDouble();
              if (ratio > 0) {
                contributingEntries.add((entry: e, weight: ratio));
              }
            } else if (e.itemType == 'countdown' && e.targetValue > 0) {
              final double ratio =
                  ((e.targetValue - e.currentValue) / e.targetValue)
                      .clamp(0.0, 1.0)
                      .toDouble();
              if (ratio > 0) {
                contributingEntries.add((entry: e, weight: ratio));
              }
            }
          } else {
            collectContributing(e.children);
          }
        }
      }
      collectContributing(entries);

      final List<BarChartRodStackItem> stackItems = [];
      if (contributingEntries.isNotEmpty && percentage > 0) {
        final double totalWeight = contributingEntries.fold<double>(
          0.0,
          (sum, item) => sum + item.weight,
        );
        if (totalWeight > 0) {
          double currentY = 0;
          for (final item in contributingEntries) {
            final double segmentHeight =
                percentage * (item.weight / totalWeight);
            final Color baseColor = colorFromItemName(item.entry.itemName);
            final Color effectiveColor =
                selectedItemName != null &&
                        selectedItemName != '__ALL__' &&
                        item.entry.itemName != selectedItemName
                    ? baseColor.withValues(alpha: 0.18)
                    : baseColor;
            stackItems.add(
              BarChartRodStackItem(
                currentY,
                currentY + segmentHeight,
                effectiveColor,
              ),
            );
            currentY += segmentHeight;
          }
        }
      }

      final bool isZero = stackItems.isEmpty;

      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: isZero ? 5.0 : percentage,
              color: isZero ? Colors.grey.shade200 : Colors.transparent,
              rodStackItems: stackItems,
              width: dateKeys.length > 20
                  ? 6
                  : dateKeys.length > 10
                      ? 10
                      : 16,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: 100,
                color: Colors.grey.shade100,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 180,
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: 100,
          minY: 0,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                if (groupIndex < 0 || groupIndex >= dateKeys.length) return null;
                final dateKey = dateKeys[groupIndex];
                final entries = dailyLogs[dateKey] ?? [];
                final total = countTotal(entries);
                final finished = countFinished(entries);
                final percent = total > 0 ? ((finished / total) * 100).round() : 0;
                final formattedDate = _formatTooltipDate(dateKey);

                final String finishedText = finished % 1 == 0
                    ? finished.toInt().toString()
                    : finished.toStringAsFixed(1);
                final String totalText = total % 1 == 0
                    ? total.toInt().toString()
                    : total.toStringAsFixed(1);

                return BarTooltipItem(
                  '$formattedDate\n$percent%\n($finishedText/$totalText)',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: 50,
                getTitlesWidget: (value, meta) {
                  if (value == 0) {
                    return const Text('0%', style: TextStyle(fontSize: 10, color: Colors.grey));
                  } else if (value == 50) {
                    return const Text('50%', style: TextStyle(fontSize: 10, color: Colors.grey));
                  } else if (value == 100) {
                    return const Text('100%', style: TextStyle(fontSize: 10, color: Colors.grey));
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= dateKeys.length) {
                    return const SizedBox.shrink();
                  }

                  // Hindari tumpang tindih label jika jumlah bar banyak
                  if (dateKeys.length > 20 && index % 3 != 0 && index != dateKeys.length - 1) {
                    return const SizedBox.shrink();
                  } else if (dateKeys.length > 10 && dateKeys.length <= 20 && index % 2 != 0 && index != dateKeys.length - 1) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      _formatBottomTitle(dateKeys[index], showMonth),
                      style: const TextStyle(fontSize: 10, color: Colors.black87),
                    ),
                  );
                },
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 50,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.grey.shade200,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade300, width: 1),
              left: BorderSide(color: Colors.grey.shade300, width: 1),
            ),
          ),
          barGroups: barGroups,
        ),
      ),
    );
  }
}

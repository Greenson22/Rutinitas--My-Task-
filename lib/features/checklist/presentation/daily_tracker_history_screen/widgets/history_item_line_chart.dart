import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../data/models/daily_model.dart';
import '../../../utils/checklist_calculation_helper.dart';
import '../../../utils/item_color_helper.dart';

/// Menampilkan grafik garis kehadiran dan nilai item checklist terpilih
/// sepanjang rentang tanggal aktif.
class HistoryItemLineChart extends StatelessWidget {
  final List<String> dateKeys;
  final Map<String, List<DailyLogEntry>> dailyLogs;
  final String itemName;
  final List<String> extraItemNames;

  const HistoryItemLineChart({
    super.key,
    required this.dateKeys,
    required this.dailyLogs,
    required this.itemName,
    this.extraItemNames = const [],
  });

  double _getItemValueForDay(List<DailyLogEntry> entries, String targetName) {
    double maxVal = 0.0;
    void search(List<DailyLogEntry> list) {
      for (final e in list) {
        if (e.isDisabled) continue;
        if (e.itemName == targetName) {
          if (e.itemType == 'progress' && e.targetValue > 0) {
            final double pct = (e.currentValue / e.targetValue) * 100.0;
            if (pct > maxVal) maxVal = pct;
          } else if (e.itemType == 'countdown' && e.targetValue > 0) {
            final double pct =
                ((e.targetValue - e.currentValue) / e.targetValue) * 100.0;
            final double clampedLow = pct < 0 ? 0.0 : pct;
            if (clampedLow > maxVal) maxVal = clampedLow;
          } else if (e.progress == 'selesai') {
            if (100.0 > maxVal) maxVal = 100.0;
          }
        }
        if (e.children.isNotEmpty) {
          search(e.children);
        }
      }
    }

    search(entries);
    return maxVal;
  }

  List<String> _collectAllItemNames() {
    final names = <String>{};
    void collect(List<DailyLogEntry> entries) {
      for (final entry in entries) {
        if (entry.isDisabled) continue;
        final bool hasPartialProgress =
            (entry.itemType == 'progress' || entry.itemType == 'countdown') &&
            entry.targetValue > 0 &&
            entry.currentValue > 0;
        if (entry.progress == 'selesai' || hasPartialProgress) {
          names.add(entry.itemName);
        }
        if (entry.children.isNotEmpty) {
          collect(entry.children);
        }
      }
    }

    for (final key in dateKeys) {
      final entries = dailyLogs[key];
      if (entries != null) collect(entries);
    }
    return names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    if (dateKeys.isEmpty) return const SizedBox.shrink();

    final bool isAll = itemName == '__ALL__';
    final bool isFullComplete = itemName == '__FULL_COMPLETE__';
    final List<String> targetNames =
        isAll ? _collectAllItemNames() : [itemName, ...extraItemNames];
    final bool isMultiLine = targetNames.length > 1;
    if (targetNames.isEmpty) return const SizedBox.shrink();

    final Color itemColor = isFullComplete
        ? Colors.green.shade700
        : isAll
            ? Colors.teal
            : colorFromItemName(itemName);
    final lineBarsData = <LineChartBarData>[];
    int presentDays = 0;

    if (isFullComplete) {
      final spots = <FlSpot>[];
      for (int i = 0; i < dateKeys.length; i++) {
        final entries = dailyLogs[dateKeys[i]] ?? [];
        final double total =
            ChecklistCalculationHelper.countTotalFromLog(entries);
        final double finished =
            ChecklistCalculationHelper.countFinishedFromLog(entries);
        final double pct =
            total > 0 ? (finished / total).clamp(0.0, 1.0) * 100.0 : 0.0;
        if (total > 0 && finished >= total) presentDays++;
        spots.add(FlSpot(i.toDouble(), pct));
      }
      lineBarsData.add(
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: itemColor,
          barWidth: 2.5,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: itemColor.withValues(alpha: 0.12),
          ),
        ),
      );
    } else {
      for (final name in targetNames) {
        final spots = <FlSpot>[];
        int daysForThis = 0;
        for (int i = 0; i < dateKeys.length; i++) {
          final entries = dailyLogs[dateKeys[i]] ?? [];
          final double val = _getItemValueForDay(entries, name);
          if (val > 0) daysForThis++;
          spots.add(FlSpot(i.toDouble(), val));
        }
        if (!isAll && name == itemName) presentDays = daysForThis;
        final Color lineColor = colorFromItemName(name);
        lineBarsData.add(
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
          color: lineColor,
          barWidth: isMultiLine ? 2.0 : 2.5,
          dotData: FlDotData(show: dateKeys.length <= 14),
          belowBarData: BarAreaData(
            show: !isMultiLine,
            color: lineColor.withValues(alpha: 0.15),
          ),
          ),
        );
      }
    }

    final double presencePercent = (presentDays / dateKeys.length) * 100.0;
    final bool showMonth = dateKeys.length > 14;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
                  color: itemColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isFullComplete
                      ? 'Selesai 100% (Penuh)'
                      : isAll
                          ? 'Semua Item (${targetNames.length})'
                          : itemName,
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
                    color: itemColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${presencePercent.toStringAsFixed(0)}% ($presentDays/${dateKeys.length} hari)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: itemColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: (() {
              double peakY = 100.0;
              if (!isAll && !isFullComplete) {
                for (final bar in lineBarsData) {
                  for (final spot in bar.spots) {
                    if (spot.y > peakY) peakY = spot.y;
                  }
                }
              }
              final double chartMaxY = peakY > 100.0
                  ? (peakY / 50.0).ceil() * 50.0
                  : 100.0;
              const double yInterval = 50.0;

              return LineChart(
                LineChartData(
                  minY: 0,
                  maxY: chartMaxY,
                  minX: 0,
                  maxX: (dateKeys.length - 1)
                      .toDouble()
                      .clamp(0, double.infinity),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: value == 100
                          ? Colors.grey.shade400
                          : Colors.grey.shade200,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border(
                      bottom:
                          BorderSide(color: Colors.grey.shade300, width: 1),
                      left: BorderSide(color: Colors.grey.shade300, width: 1),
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
                        reservedSize: 40,
                        interval: yInterval,
                        getTitlesWidget: (value, meta) {
                          if (value >= 0 &&
                              value <= chartMaxY &&
                              (value % 50).abs() < 0.01) {
                            return Text(
                              '${value.round()}%',
                              style: TextStyle(
                                fontSize: 10,
                                color: value == 100
                                    ? Colors.grey.shade700
                                    : Colors.grey,
                                fontWeight: value == 100
                                    ? FontWeight.w600
                                    : FontWeight.normal,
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
                        if (idx < 0 || idx >= dateKeys.length) {
                          return const SizedBox.shrink();
                        }
                        if (dateKeys.length > 10 &&
                            idx % (dateKeys.length > 20 ? 5 : 2) != 0 &&
                            idx != dateKeys.length - 1) {
                          return const SizedBox.shrink();
                        }
                        final parts = dateKeys[idx].split('-');
                        final label = parts.length == 3
                            ? (showMonth
                                ? '${parts[2]}/${parts[1]}'
                                : parts[2])
                            : dateKeys[idx];
                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 10,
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
              );
            })(),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../data/models/daily_model.dart';
import '../../../utils/item_color_helper.dart';

/// Menampilkan legenda warna untuk item checklist yang selesai pada rentang
/// tanggal aktif di [DailyTrackerHistoryScreen].
class HistoryColorLegend extends StatelessWidget {
  static const String allItemsKey = '__ALL__';

  final List<String> dateKeys;
  final Map<String, List<DailyLogEntry>> dailyLogs;
  final String? selectedItemName;
  final ValueChanged<String>? onItemSelected;

  const HistoryColorLegend({
    super.key,
    required this.dateKeys,
    required this.dailyLogs,
    this.selectedItemName,
    this.onItemSelected,
  });

  List<String> _collectCompletedItemNames() {
    final names = <String>{};

    void collectFromEntries(List<DailyLogEntry> entries) {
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
          collectFromEntries(entry.children);
        }
      }
    }

    for (final key in dateKeys) {
      final entries = dailyLogs[key];
      if (entries != null) {
        collectFromEntries(entries);
      }
    }

    final sorted = names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final itemNames = _collectCompletedItemNames();
    if (itemNames.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_outlined,
                size: 16,
                color: Colors.grey.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                'Keterangan Warna',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => onItemSelected?.call(allItemsKey),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selectedItemName == allItemsKey
                        ? Colors.teal.withValues(alpha: 0.15)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selectedItemName == allItemsKey
                          ? Colors.teal
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Text(
                    'All',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selectedItemName == allItemsKey
                          ? Colors.teal
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: itemNames.map((name) {
                  final bool isAllSelected = selectedItemName == allItemsKey;
                  final bool isSelected = selectedItemName == name;
                  final bool isDimmed =
                      selectedItemName != null && !isAllSelected && !isSelected;
                  final Color itemColor = colorFromItemName(name);
                  return GestureDetector(
                    onTap: () => onItemSelected?.call(name),
                    child: Opacity(
                      opacity: isDimmed ? 0.35 : 1.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? itemColor.withValues(alpha: 0.12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: isSelected
                              ? Border.all(
                                  color: itemColor.withValues(alpha: 0.5),
                                )
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              key: Key('legend_color_$name'),
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: itemColor,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

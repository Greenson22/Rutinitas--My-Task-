import 'package:flutter/material.dart';
import '../../../data/models/daily_model.dart';
import '../../../utils/item_color_helper.dart';

/// Menampilkan legenda warna untuk item checklist yang selesai pada rentang
/// tanggal aktif di [DailyTrackerHistoryScreen].
class HistoryColorLegend extends StatelessWidget {
  static const String allItemsKey = '__ALL__';
  static const String fullCompleteKey = '__FULL_COMPLETE__';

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

  ({
    List<String> standaloneNames,
    Map<String, List<String>> parentGroups,
  }) _collectLegendData() {
    final standaloneNames = <String>{};
    final parentGroups = <String, Set<String>>{};

    bool hasContribution(DailyLogEntry entry) {
      final bool hasPartialProgress =
          (entry.itemType == 'progress' || entry.itemType == 'countdown') &&
          entry.targetValue > 0 &&
          entry.currentValue > 0;
      return entry.progress == 'selesai' || hasPartialProgress;
    }

    void collectLeafNames(List<DailyLogEntry> entries, Set<String> target) {
      for (final entry in entries) {
        if (entry.isDisabled) continue;
        if (entry.children.isNotEmpty) {
          collectLeafNames(entry.children, target);
        } else if (hasContribution(entry)) {
          target.add(entry.itemName);
        }
      }
    }

    for (final key in dateKeys) {
      final entries = dailyLogs[key];
      if (entries == null) continue;
      for (final entry in entries) {
        if (entry.isDisabled) continue;
        if (entry.children.isNotEmpty) {
          final childNames = <String>{};
          collectLeafNames(entry.children, childNames);
          if (childNames.isNotEmpty) {
            parentGroups
                .putIfAbsent(entry.itemName, () => <String>{})
                .addAll(childNames);
          }
        } else if (hasContribution(entry)) {
          standaloneNames.add(entry.itemName);
        }
      }
    }

    final sortedStandalone = standaloneNames.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final sortedGroups = <String, List<String>>{};
    final sortedParentKeys = parentGroups.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    for (final pKey in sortedParentKeys) {
      final children = parentGroups[pKey]!.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      sortedGroups[pKey] = children;
    }

    return (
      standaloneNames: sortedStandalone,
      parentGroups: sortedGroups,
    );
  }

  Widget _buildItemChip({
    required String name,
    required bool isSelected,
    required bool isDimmed,
  }) {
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
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final legendData = _collectLegendData();
    if (legendData.standaloneNames.isEmpty && legendData.parentGroups.isEmpty) {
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
                onTap: () => onItemSelected?.call(fullCompleteKey),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selectedItemName == fullCompleteKey
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selectedItemName == fullCompleteKey
                          ? Colors.green.shade700
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Text(
                    '100%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selectedItemName == fullCompleteKey
                          ? Colors.green.shade700
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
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
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...legendData.standaloneNames.map((name) {
                    final bool isAllSelected = selectedItemName == allItemsKey;
                    final bool isSelected = selectedItemName == name;
                    final bool isDimmed = selectedItemName != null &&
                        !isAllSelected &&
                        !isSelected;
                    return _buildItemChip(
                      name: name,
                      isSelected: isSelected,
                      isDimmed: isDimmed,
                    );
                  }),
                  ...legendData.parentGroups.entries.map((group) {
                    final String parentName = group.key;
                    final List<String> children = group.value;
                    final bool isAllSelected = selectedItemName == allItemsKey;
                    final bool isParentSelected =
                        selectedItemName == parentName;
                    final bool isAnyChildSelected =
                        children.contains(selectedItemName);
                    final bool isGroupActive = isAllSelected ||
                        isParentSelected ||
                        isAnyChildSelected ||
                        selectedItemName == null;
                    final Color parentColor = colorFromItemName(parentName);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isParentSelected
                            ? parentColor.withValues(alpha: 0.1)
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isParentSelected
                              ? parentColor.withValues(alpha: 0.5)
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildItemChip(
                            name: parentName,
                            isSelected: isParentSelected,
                            isDimmed: !isGroupActive,
                          ),
                          Text(
                            '(',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          ...children.map((childName) {
                            final bool isChildSelected =
                                selectedItemName == childName;
                            final bool isChildDimmed =
                                selectedItemName != null &&
                                    !isAllSelected &&
                                    !isParentSelected &&
                                    !isChildSelected;
                            return _buildItemChip(
                              name: childName,
                              isSelected: isChildSelected,
                              isDimmed: isChildDimmed,
                            );
                          }),
                          Text(
                            ')',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

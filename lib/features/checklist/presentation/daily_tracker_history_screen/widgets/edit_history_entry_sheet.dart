import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../core/presentation/widgets/base_popup_dialog.dart';
import '../../../data/models/daily_model.dart';

class EditHistoryEntrySheet extends StatefulWidget {
  final String dateKey;
  final List<DailyLogEntry> entries;
  final Future<void> Function(List<DailyLogEntry> updated) onSave;

  const EditHistoryEntrySheet({
    super.key,
    required this.dateKey,
    required this.entries,
    required this.onSave,
  });

  static Future<void> show({
    required BuildContext context,
    required String dateKey,
    required List<DailyLogEntry> entries,
    required Future<void> Function(List<DailyLogEntry> updated) onSave,
  }) {
    return showDialog(
      context: context,
      builder: (context) => EditHistoryEntrySheet(
        dateKey: dateKey,
        entries: entries,
        onSave: onSave,
      ),
    );
  }

  @override
  State<EditHistoryEntrySheet> createState() => _EditHistoryEntrySheetState();
}

class _EditableEntry {
  final String itemName;
  String progress;
  final String itemType;
  int currentValue;
  final int targetValue;
  final bool isDisabled;
  final List<_EditableEntry> children;
  late final TextEditingController controller;

  _EditableEntry({
    required this.itemName,
    required this.progress,
    required this.itemType,
    required this.currentValue,
    required this.targetValue,
    this.isDisabled = false,
    required this.children,
  }) {
    controller = TextEditingController(text: currentValue.toString());
  }

  factory _EditableEntry.fromDailyLogEntry(DailyLogEntry entry) {
    return _EditableEntry(
      itemName: entry.itemName,
      progress: entry.progress,
      itemType: entry.itemType,
      currentValue: entry.currentValue,
      targetValue: entry.targetValue,
      isDisabled: entry.isDisabled,
      children: entry.children
          .map((child) => _EditableEntry.fromDailyLogEntry(child))
          .toList(),
    );
  }

  DailyLogEntry toDailyLogEntry() {
    int parsedValue = currentValue;
    if (itemType == 'progress' || itemType == 'countdown') {
      parsedValue = int.tryParse(controller.text) ?? currentValue;
    }

    return DailyLogEntry(
      itemName: itemName,
      progress: progress,
      itemType: itemType,
      currentValue: parsedValue,
      targetValue: targetValue,
      isDisabled: isDisabled,
      children: children.map((c) => c.toDailyLogEntry()).toList(),
    );
  }

  void dispose() {
    controller.dispose();
    for (var child in children) {
      child.dispose();
    }
  }
}

class _EditHistoryEntrySheetState extends State<EditHistoryEntrySheet> {
  late List<_EditableEntry> _editableEntries;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _editableEntries = widget.entries
        .map((e) => _EditableEntry.fromDailyLogEntry(e))
        .toList();
  }

  @override
  void dispose() {
    for (var entry in _editableEntries) {
      entry.dispose();
    }
    super.dispose();
  }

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

  Future<void> _handleSave() async {
    setState(() {
      _isSaving = true;
    });

    final updated = _editableEntries.map((e) => e.toDailyLogEntry()).toList();
    await widget.onSave(updated);

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BasePopupDialog(
      title: Row(
        children: [
          const Icon(Icons.edit_calendar_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _formatDisplayDate(widget.dateKey),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      themeColor: Colors.teal,
      titleColor: Colors.white,
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: _editableEntries
              .map((entry) => _buildEntryItem(entry, 0))
              .toList(),
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _isSaving ? null : () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _isSaving ? null : _handleSave,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntryItem(_EditableEntry entry, int depth) {
    final bool hasValueInput =
        entry.itemType == 'progress' || entry.itemType == 'countdown';

    return Padding(
      padding: EdgeInsets.only(left: depth * 14.0, top: 4, bottom: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: depth == 0 ? Colors.white : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: entry.progress == 'selesai'
                ? Colors.teal.withValues(alpha: 0.35)
                : Colors.grey.shade200,
          ),
          boxShadow: depth == 0
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildStatusSelector(entry),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.itemName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: entry.progress == 'selesai'
                              ? Colors.teal.shade800
                              : Colors.black87,
                        ),
                      ),
                      if (_buildTypeBadge(entry.itemType) case final badge?) ...[
                        const SizedBox(height: 4),
                        badge,
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (hasValueInput) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    entry.itemType == 'countdown' ? 'Sisa:' : 'Nilai saat ini:',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 70,
                    height: 36,
                    child: TextField(
                      controller: entry.controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '/ ${entry.targetValue}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
            if (entry.children.isNotEmpty) ...[
              const SizedBox(height: 6),
              ...entry.children.map((child) => _buildEntryItem(child, depth + 1)),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _buildTypeBadge(String itemType) {
    final (IconData icon, String label, Color bgColor, Color fgColor)? config =
        switch (itemType) {
      'progress' => (
          Icons.trending_up,
          'Progress',
          Colors.blue.shade100,
          Colors.blue.shade800,
        ),
      'countdown' => (
          Icons.timer_outlined,
          'Hitung Mundur',
          Colors.orange.shade100,
          Colors.orange.shade800,
        ),
      _ => null,
    };

    if (config == null) return null;

    final (icon, label, bgColor, fgColor) = config;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fgColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusSelector(_EditableEntry entry) {
    final bool isDone = entry.progress == 'selesai';
    return Checkbox(
      value: isDone,
      activeColor: Colors.teal,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onChanged: (checked) {
        setState(() {
          final bool isChecked = checked == true;
          entry.progress = isChecked ? 'selesai' : 'belum';
          if (entry.itemType == 'progress' || entry.itemType == 'countdown') {
            entry.currentValue = isChecked ? entry.targetValue : 0;
            entry.controller.text = entry.currentValue.toString();
          }
        });
      },
    );
  }
}

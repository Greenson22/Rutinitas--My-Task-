import 'package:flutter/material.dart';
import '../../../../../core/presentation/widgets/base_popup_dialog.dart';

class ResetScheduleDialog extends StatefulWidget {
  final String itemName;
  final Map<String, String>? initialSchedule;

  const ResetScheduleDialog({
    super.key,
    required this.itemName,
    this.initialSchedule,
  });

  static Future<Map<String, String>?> show({
    required BuildContext context,
    required String itemName,
    Map<String, String>? initialSchedule,
  }) {
    return showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ResetScheduleDialog(
        itemName: itemName,
        initialSchedule: initialSchedule,
      ),
    );
  }

  @override
  State<ResetScheduleDialog> createState() => _ResetScheduleDialogState();
}

class _ResetScheduleDialogState extends State<ResetScheduleDialog> {
  static const List<MapEntry<String, String>> _days = [
    MapEntry('1', 'Senin'),
    MapEntry('2', 'Selasa'),
    MapEntry('3', 'Rabu'),
    MapEntry('4', 'Kamis'),
    MapEntry('5', 'Jumat'),
    MapEntry('6', 'Sabtu'),
    MapEntry('7', 'Minggu'),
  ];

  static const List<MapEntry<String?, String>> _typeOptions = [
    MapEntry(null, 'Tetap'),
    MapEntry('normal', 'Biasa'),
    MapEntry('progress', 'Progress'),
    MapEntry('countdown', 'Countdown'),
    MapEntry('disabled', 'Nonaktif'),
  ];

  late final Map<String, String?> _schedule;

  @override
  void initState() {
    super.initState();
    _schedule = {
      for (final day in _days) day.key: widget.initialSchedule?[day.key],
    };
  }

  void _clearAll() {
    setState(() {
      for (final key in _schedule.keys) {
        _schedule[key] = null;
      }
    });
  }

  void _save() {
    final result = <String, String>{};
    _schedule.forEach((key, value) {
      if (value != null && value.isNotEmpty) {
        result[key] = value;
      }
    });
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = Colors.teal[700]!;

    return BasePopupDialog(
      title: const Row(
        children: [
          Icon(Icons.event_repeat_rounded, color: Colors.white, size: 22),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Jadwal Tipe Saat Reset',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      themeColor: themeColor,
      titleColor: Colors.white,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Atur perubahan tipe untuk "${widget.itemName}" saat direset pada hari tertentu:',
                style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
              ),
              const SizedBox(height: 10),
              ..._days.map((day) {
                final selectedVal = _schedule[day.key];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: Text(
                          day.value,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: selectedVal,
                          isDense: true,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(),
                          ),
                          items: _typeOptions
                              .map(
                                (opt) => DropdownMenuItem<String?>(
                                  value: opt.key,
                                  child: Text(
                                    opt.value,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              _schedule[day.key] = val;
                            });
                          },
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
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            TextButton(
              onPressed: _clearAll,
              child: const Text(
                'Hapus Semua',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            const SizedBox(width: 4),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: themeColor,
                foregroundColor: Colors.white,
              ),
              onPressed: _save,
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../core/presentation/widgets/base_popup_dialog.dart';

class ReminderPickerDialog extends StatefulWidget {
  final String title;
  final String? initialReminderIso;

  const ReminderPickerDialog({
    super.key,
    required this.title,
    this.initialReminderIso,
  });

  /// Mengembalikan:
  /// - `DateTime` jika pengguna menyimpan pengingat baru
  /// - `null` jika pengguna membatalkan
  /// Gunakan `showForResult` untuk membedakan antara batal dan hapus pengingat.
  static Future<ReminderPickerResult?> show({
    required BuildContext context,
    required String title,
    String? initialReminderIso,
  }) {
    return showDialog<ReminderPickerResult>(
      context: context,
      builder: (_) => ReminderPickerDialog(
        title: title,
        initialReminderIso: initialReminderIso,
      ),
    );
  }

  @override
  State<ReminderPickerDialog> createState() => _ReminderPickerDialogState();
}

class ReminderPickerResult {
  final DateTime? dateTime;
  final bool removed;

  const ReminderPickerResult({this.dateTime, this.removed = false});
}

class _ReminderPickerDialogState extends State<ReminderPickerDialog> {
  late DateTime _selectedDateTime;
  bool _hasInitial = false;

  @override
  void initState() {
    super.initState();
    final parsed = widget.initialReminderIso != null
        ? DateTime.tryParse(widget.initialReminderIso!)
        : null;
    if (parsed != null) {
      _selectedDateTime = parsed;
      _hasInitial = true;
    } else {
      final now = DateTime.now().add(const Duration(minutes: 10));
      _selectedDateTime = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute,
      );
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day);
    final initialDate = _selectedDateTime.isBefore(firstDate)
        ? firstDate
        : _selectedDateTime;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _save() {
    if (_selectedDateTime.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waktu pengingat harus di masa mendatang.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      ReminderPickerResult(dateTime: _selectedDateTime),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = Colors.teal[700]!;
    final dateLabel = DateFormat('EEEE, dd MMM yyyy').format(_selectedDateTime);
    final timeLabel = DateFormat('HH:mm').format(_selectedDateTime);

    return BasePopupDialog(
      title: const Row(
        children: [
          Icon(Icons.notifications_active_rounded, color: Colors.white, size: 22),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Atur Pengingat',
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
      content: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pengingat untuk "${widget.title}":',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              leading: Icon(Icons.calendar_today_rounded, color: themeColor),
              title: const Text('Tanggal', style: TextStyle(fontSize: 12)),
              subtitle: Text(
                dateLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              onTap: _pickDate,
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              leading: Icon(Icons.access_time_rounded, color: themeColor),
              title: const Text('Jam', style: TextStyle(fontSize: 12)),
              subtitle: Text(
                timeLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              onTap: _pickTime,
            ),
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            if (_hasInitial)
              TextButton(
                onPressed: () => Navigator.pop(
                  context,
                  const ReminderPickerResult(removed: true),
                ),
                child: const Text(
                  'Hapus',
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

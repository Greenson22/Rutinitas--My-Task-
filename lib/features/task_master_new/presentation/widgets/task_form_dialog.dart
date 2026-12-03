import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../../../core/presentation/widgets/base_popup_dialog.dart';
import '../../domain/entities/daily_progress.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_kind.dart';
import '../../domain/entities/today_visibility.dart';
import '../../domain/operations/task_operations.dart';
import 'task_kind_label.dart';

/// Dialog tambah/edit tugas dengan validasi nama, target, dan status aktif.
class TaskFormDialog extends StatefulWidget {
  const TaskFormDialog({
    super.key,
    this.task,
    this.todayKey,
    required this.onValidateName,
    required this.onSave,
    this.failureMessage,
  });

  /// `null` berarti mode tambah.
  final Task? task;
  final String? todayKey;
  final String? Function(String name) onValidateName;
  final String? Function()? failureMessage;
  final Future<bool> Function({
    required String name,
    required TaskKind kind,
    required int targetDaily,
    required int targetTotal,
    required bool isActive,
    required TodayVisibility todayVisibility,
    String note,
    int? titleColorValue,
    bool clearTitleColor,
    int? countToday,
    String? countDate,
    int? totalCount,
  })
  onSave;

  @override
  State<TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _noteController;
  late final TextEditingController _targetDailyController;
  late final TextEditingController _targetTotalController;
  late final TextEditingController _countTodayController;
  late final TextEditingController _totalCountController;
  late final String _effectiveTodayKey;
  late TaskKind _kind;
  late bool _isActive;
  late TodayVisibility _todayVisibility;
  Color? _selectedTitleColor;
  bool _submitting = false;
  String? _submitError;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _kind = task?.kind ?? TaskKind.habit;
    _isActive = task?.isActive ?? true;
    _todayVisibility = task?.todayVisibility ?? TodayVisibility.auto;
    _selectedTitleColor =
        task?.titleColorValue != null ? Color(task!.titleColorValue!) : null;
    _nameController = TextEditingController(text: task?.name ?? '');
    _noteController = TextEditingController(text: task?.note ?? '');
    _targetDailyController = TextEditingController(
      text: '${task?.targetDaily ?? 0}',
    );
    _targetTotalController = TextEditingController(
      text: (task?.targetTotal ?? 0) > 0 ? '${task!.targetTotal}' : '',
    );
    _effectiveTodayKey =
        widget.todayKey ?? DailyProgress.dateKey(DateTime.now());
    _countTodayController = TextEditingController(
      text: task != null ? '${task.countOn(_effectiveTodayKey)}' : '',
    );
    _totalCountController = TextEditingController(
      text: task != null ? '${task.totalCount}' : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    _targetDailyController.dispose();
    _targetTotalController.dispose();
    _countTodayController.dispose();
    _totalCountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showTotal = _kind == TaskKind.progress;

    return BasePopupDialog(
      title: Row(
        children: [
          Icon(
            _isEditing ? Icons.edit_rounded : Icons.add_task_rounded,
            color: Colors.white,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isEditing ? 'Ubah Tugas' : 'Tambah Tugas Baru',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      themeColor: Colors.indigo,
      titleColor: Colors.white,
      content: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: SingleChildScrollView(
          child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                key: const Key('taskNameField'),
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama Tugas',
                  labelStyle: TextStyle(
                    color: Colors.indigo[700],
                    fontWeight: FontWeight.w600,
                  ),
                  hintText: 'Contoh: Push up',
                  filled: true,
                  fillColor: Colors.indigo.withValues(alpha: 0.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: Colors.indigo.withValues(alpha: 0.25),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: Colors.indigo.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                maxLength: maxTaskNameLength,
                validator: (value) => widget.onValidateName(value ?? ''),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('taskNoteField'),
                controller: _noteController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Catatan (opsional)',
                  labelStyle: TextStyle(
                    color: Colors.amber[800],
                    fontWeight: FontWeight.w600,
                  ),
                  hintText: 'Contoh: Minimal 15 menit setelah subuh',
                  filled: true,
                  fillColor: Colors.amber.withValues(alpha: 0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: Colors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: Colors.amber.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              _buildTitleColorSection(),
              const SizedBox(height: 8),
              DropdownButtonFormField<TaskKind>(
                key: const Key('taskKindField'),
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Jenis Tugas'),
                items: [
                  for (final kind in TaskKind.values)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(taskKindLabel(kind)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _kind = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('taskTargetDailyField'),
                controller: _targetDailyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Target Harian',
                  helperText: 'Isi 0 bila tidak ada target harian',
                ),
                validator: _validateDaily,
              ),
              if (showTotal) ...[
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('taskTargetTotalField'),
                  controller: _targetTotalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Target Total',
                    helperText: 'Wajib lebih dari 0 untuk tugas Progres',
                  ),
                  validator: _validateTotal,
                ),
              ],
              const SizedBox(height: 4),
              DropdownButtonFormField<TodayVisibility>(
                key: const Key('taskTodayVisibilityField'),
                initialValue: _todayVisibility,
                decoration: InputDecoration(
                  labelText: 'Tampil di Hari Ini',
                  helperText: _todayVisibilityHelperText(_todayVisibility),
                  helperMaxLines: 2,
                ),
                items: const [
                  DropdownMenuItem(
                    value: TodayVisibility.auto,
                    child: Text('Otomatis'),
                  ),
                  DropdownMenuItem(
                    value: TodayVisibility.always,
                    child: Text('Selalu'),
                  ),
                  DropdownMenuItem(
                    value: TodayVisibility.never,
                    child: Text('Sembunyikan'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _todayVisibility = value);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('taskActiveSwitch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Tugas aktif'),
                subtitle: Text(
                  _isActive
                      ? 'Tugas dihitung dalam ringkasan harian'
                      : 'Riwayat tetap tersimpan, tugas tidak dihitung',
                ),
                value: _isActive,
                onChanged: (value) => setState(() => _isActive = value),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _submitError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
              if (_isEditing) ...[
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('taskCountTodayField'),
                  controller: _countTodayController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Hitungan Hari Ini',
                    hintText: '0',
                  ),
                  validator: _validateCountToday,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('taskTotalCountField'),
                  controller: _totalCountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Total Hitungan',
                    hintText: '0',
                  ),
                  validator: _validateCountToday,
                ),
              ],
            ],
          ),
        ),
      ),
      ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
        TextButton(
          key: const Key('taskCancelButton'),
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('taskSaveButton'),
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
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

  String? _validateDaily(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Masukkan angka bulat';
    return validateTaskDailyTarget(parsed);
  }

  String? _validateTotal(String? value) {
    if (_kind != TaskKind.progress) return null;
    final trimmed = value?.trim() ?? '';
    final parsed = trimmed.isEmpty ? 0 : int.tryParse(trimmed);
    if (parsed == null) return 'Masukkan angka bulat';
    return validateTaskTotalTarget(kind: _kind, targetTotal: parsed);
  }

  String? _validateCountToday(String? value) {
    if (!_isEditing) return null;
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Hitungan tidak boleh kosong';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Masukkan angka bulat';
    if (parsed < 0) return 'Hitungan tidak boleh negatif';
    return null;
  }

  int get _parsedDaily {
    final trimmed = _targetDailyController.text.trim();
    if (trimmed.isEmpty) return 0;
    return int.tryParse(trimmed) ?? 0;
  }

  int get _parsedTotal {
    final trimmed = _targetTotalController.text.trim();
    if (trimmed.isEmpty) return 0;
    return int.tryParse(trimmed) ?? 0;
  }

  Widget _buildTitleColorSection() {
    final palette = <Color>[
      Colors.black87,
      Colors.indigo,
      Colors.teal,
      Colors.deepPurple,
      Colors.blue[700]!,
      Colors.green[700]!,
      Colors.amber[800]!,
      Colors.redAccent,
      Colors.brown,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Warna Tulisan Tugas',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.blueGrey[700],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final color in palette)
              GestureDetector(
                onTap: () => setState(
                  () => _selectedTitleColor =
                      color == Colors.black87 ? null : color,
                ),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (_selectedTitleColor == null &&
                                  color == Colors.black87) ||
                              _selectedTitleColor?.toARGB32() ==
                                  color.toARGB32()
                          ? Colors.indigo
                          : Colors.grey.shade300,
                      width: 2.5,
                    ),
                  ),
                ),
              ),
            ActionChip(
              avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Otomatis', style: TextStyle(fontSize: 12)),
              onPressed: () {
                setState(() {
                  _selectedTitleColor = _autoColorFromName(
                    _nameController.text.trim(),
                  );
                });
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.color_lens_rounded, size: 16),
              label: const Text('Bola Warna', style: TextStyle(fontSize: 12)),
              onPressed: _openColorWheelPicker,
            ),
          ],
        ),
      ],
    );
  }

  Color _autoColorFromName(String name) {
    final source = name.isEmpty ? 'Tugas' : name.toUpperCase();
    var hash = 0;
    for (final code in source.codeUnits) {
      hash = (hash * 31 + code) & 0x7FFFFFFF;
    }
    final hue = (hash % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.65, 0.38).toColor();
  }

  Future<void> _openColorWheelPicker() async {
    var tempColor = _selectedTitleColor ?? Colors.indigo;
    final picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => BasePopupDialog(
        title: const Text(
          'Pilih Warna Tulisan',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        themeColor: Colors.indigo,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: tempColor,
              onColorChanged: (color) => tempColor = color,
              enableAlpha: false,
              pickerAreaHeightPercent: 0.7,
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(tempColor),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Pilih'),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedTitleColor = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });

    int? countToday;
    String? countDate;
    int? totalCount;
    if (_isEditing) {
      final parsedCount = int.tryParse(_countTodayController.text.trim());
      final oldCount = widget.task!.countOn(_effectiveTodayKey);
      if (parsedCount != null && parsedCount != oldCount) {
        countToday = parsedCount;
        countDate = _effectiveTodayKey;
      }
      final parsedTotalCount = int.tryParse(_totalCountController.text.trim());
      if (parsedTotalCount != null &&
          parsedTotalCount != widget.task!.totalCount) {
        totalCount = parsedTotalCount;
      }
    }

    final saved = await widget.onSave(
      name: _nameController.text.trim(),
      kind: _kind,
      targetDaily: _parsedDaily,
      targetTotal: _parsedTotal,
      isActive: _isActive,
      todayVisibility: _todayVisibility,
      note: _noteController.text.trim(),
      titleColorValue: _selectedTitleColor?.toARGB32(),
      clearTitleColor: _selectedTitleColor == null,
      countToday: countToday,
      countDate: countDate,
      totalCount: totalCount,
    );

    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _submitting = false;
        _submitError =
            widget.failureMessage?.call() ??
            'Perubahan belum tersimpan. Silakan coba lagi.';
      });
    }
  }

  String _todayVisibilityHelperText(TodayVisibility visibility) {
    switch (visibility) {
      case TodayVisibility.auto:
        return 'Tampil bila punya target harian, target total, atau ada aktivitas hari ini';
      case TodayVisibility.always:
        return 'Selalu tampil di daftar Hari Ini';
      case TodayVisibility.never:
        return 'Jangan pernah tampil di daftar Hari Ini';
    }
  }
}

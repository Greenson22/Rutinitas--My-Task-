import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import '../../../data/models/daily_model.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/document_target_picker_dialog.dart';
import 'package:rutinitasku/features/my_quiz/data/models/quiz_folder_model.dart';
import 'package:rutinitasku/features/my_quiz/presentation/widgets/quiz_target_picker_dialog.dart';

class EditItemRelationsDialog extends StatefulWidget {
  final SubSubjectItem item;
  final DailySubject currentSubject;
  final List<DailySubject> allAvailableSubjects;
  final List<ChecklistGroup>? allAvailableGroups;
  final Function(List<SubSubjectItem> source, List<SubSubjectItem> destination)
  getAllItemsFlattened;
  final Function({
    required SubSubjectItem item,
    required String newName,
    required String? linkedSubjectId,
    required String? linkedSubjectName,
    required String? accumulatorItemId,
    required String? accumulatorItemName,
    required String? linkedExternalCardName,
    required String? linkedExternalItemId,
    required String? linkedExternalItemName,
    required int parsedCurrent,
    required int parsedTarget,
    required DailySubject? selectedExternalCard,
    required int? textColor,
  })
  onConfirm;

  const EditItemRelationsDialog({
    super.key,
    required this.item,
    required this.currentSubject,
    required this.allAvailableSubjects,
    required this.allAvailableGroups,
    required this.getAllItemsFlattened,
    required this.onConfirm,
  });

  @override
  State<EditItemRelationsDialog> createState() =>
      _EditItemRelationsDialogState();
}

class _EditItemRelationsDialogState extends State<EditItemRelationsDialog> {
  late final TextEditingController _editController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _currentValController;
  late final TextEditingController _targetValController;
  late final TextEditingController _stepValController;
  late final TextEditingController _extIncrementController;

  String? _selectedGroupCategory;
  ChecklistGroup? _selectedGroupTarget;
  String? _selectedPrasyaratSection;
  List<DailySubject> _filteredCardTargets = [];
  String? _localLinkedTargetId;
  String? _localLinkedTarget;

  List<SubSubjectItem> _progressOptions = [];
  String? _localAccumulatorTargetId;
  String? _localAccumulatorTarget;
  DailySubject? _selectedExternalCard;
  List<SubSubjectItem> _externalCardProgressItems = [];
  String? _localExternalCardName;
  String? _localExternalItemId;
  String? _localExternalItemName;
  String? _selectedExternalSection;

  String? _localDocGroupId;
  String? _localDocRelativePath;
  String? _localDocName;

  String? _localQuizId;
  String? _localQuizGroupId;
  String? _localQuizFolderId;
  String? _localQuizTitle;

  late final List<ChecklistGroup> _validGroupsList;

  int? _selectedTextColor;
  late bool _stepOnCheckboxTap;

  static const List<int?> _presetTextColors = [
    null, // Default
    0xFFD32F2F, // Merah
    0xFFE65100, // Oranye
    0xFFF57F17, // Kuning Gelap
    0xFF2E7D32, // Hijau
    0xFF00796B, // Teal
    0xFF1565C0, // Biru
    0xFF283593, // Indigo
    0xFF6A1B9A, // Ungu
    0xFFAD1457, // Pink
  ];

  int _colorFromText(String text) {
    int hash = 0;
    for (final unit in text.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    final double hue = (hash % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.72, 0.36).toColor().value;
  }

  Future<void> _showCustomColorPickerDialog() async {
    Color tempColor = _selectedTextColor != null
        ? Color(_selectedTextColor!)
        : Colors.black87;
    final hexController = TextEditingController(
      text: tempColor.value
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase(),
    );

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) => AlertDialog(
          title: const Text(
            'Pilih Warna Teks',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ColorPicker(
                  pickerColor: tempColor,
                  onColorChanged: (color) {
                    setPickerState(() {
                      tempColor = color;
                      hexController.text = color.value
                          .toRadixString(16)
                          .padLeft(8, '0')
                          .substring(2)
                          .toUpperCase();
                    });
                  },
                  enableAlpha: false,
                  displayThumbColor: true,
                  pickerAreaHeightPercent: 0.7,
                  hexInputBar: false,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hexController,
                  decoration: const InputDecoration(
                    labelText: 'Kode Hex (contoh: FF5722)',
                    prefixText: '#',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  maxLength: 6,
                  onChanged: (val) {
                    final clean = val.replaceAll('#', '').trim();
                    if (clean.length == 6) {
                      final parsed = int.tryParse('FF$clean', radix: 16);
                      if (parsed != null) {
                        setPickerState(() => tempColor = Color(parsed));
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() => _selectedTextColor = tempColor.value);
                Navigator.pop(ctx);
              },
              child: const Text('Pilih'),
            ),
          ],
        ),
      ),
    );
    hexController.dispose();
  }

  @override
  void initState() {
    super.initState();
    _selectedTextColor = widget.item.textColor;
    _stepOnCheckboxTap = widget.item.stepOnCheckboxTap;
    _stepValController = TextEditingController(
      text: widget.item.checkboxStepValue.toString(),
    );
    _editController = TextEditingController(text: widget.item.subjectName);
    _descriptionController = TextEditingController(
      text: widget.item.description ?? '',
    );
    _currentValController = TextEditingController(
      text: widget.item.currentValue.toString(),
    );
    _targetValController = TextEditingController(
      text: widget.item.targetValue.toString(),
    );
    _extIncrementController = TextEditingController(
      text: widget.item.externalIncrementAmount.toString(),
    );

    _localLinkedTargetId = widget.item.linkedSubjectId;
    _localLinkedTarget = widget.item.linkedSubjectName;
    _localAccumulatorTargetId = widget.item.accumulatorItemId;
    _localAccumulatorTarget = widget.item.accumulatorItemName;
    _localExternalCardName = widget.item.linkedExternalCardName;
    _localExternalItemId = widget.item.linkedExternalItemId;
    _localExternalItemName = widget.item.linkedExternalItemName;
    _localDocGroupId = widget.item.linkedDocumentGroupId;
    _localDocRelativePath = widget.item.linkedDocumentRelativePath;
    _localDocName = widget.item.linkedDocumentName;
    _localQuizId = widget.item.linkedQuizId;
    _localQuizGroupId = widget.item.linkedQuizGroupId;
    _localQuizFolderId = widget.item.linkedQuizFolderId;
    _localQuizTitle = widget.item.linkedQuizTitle;

    if (_localLinkedTarget != null && _localLinkedTarget!.isNotEmpty) {
      for (var group in widget.allAvailableGroups ?? <ChecklistGroup>[]) {
        for (var section in group.allList) {
          if (section.items.any(
            (sub) => sub.subjectName == _localLinkedTarget,
          )) {
            _selectedGroupCategory = group.sectionCategory.trim().isEmpty
                ? 'Lainnya'
                : group.sectionCategory;
            _selectedGroupTarget = group;
            _selectedPrasyaratSection = section.sectionName;
            _filteredCardTargets.addAll(section.items);
            break;
          }
        }
        if (_selectedGroupTarget != null) break;
      }
    }

    _validGroupsList = (widget.allAvailableGroups ?? <ChecklistGroup>[])
        .where((g) => !g.id.startsWith("CORRUPTED_"))
        .toList();

    List<SubSubjectItem> allFlattenedItems = [];
    widget.getAllItemsFlattened(
      widget.currentSubject.subMateri,
      allFlattenedItems,
    );
    _progressOptions = allFlattenedItems
        .where(
          (e) =>
              (e.itemType == 'progress' || e.itemType == 'countdown') &&
              e.id != widget.item.id,
        )
        .toList();

    if (_localAccumulatorTargetId != null) {
      final accItem = _progressOptions.firstWhere(
        (el) => el.id == _localAccumulatorTargetId,
        orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
      );
      if (accItem.subjectName.isNotEmpty) {
        _localAccumulatorTarget = accItem.subjectName;
      }
    }

    if (_localExternalCardName != null) {
      _selectedExternalCard = widget.allAvailableSubjects.firstWhere(
        (sub) => sub.subjectName == _localExternalCardName,
        orElse: () =>
            DailySubject(subjectName: '', progress: 'belum', subMateri: []),
      );
      if (_selectedExternalCard!.subjectName.isNotEmpty) {
        widget.getAllItemsFlattened(
          _selectedExternalCard!.subMateri,
          _externalCardProgressItems,
        );
        _externalCardProgressItems = _externalCardProgressItems
            .where(
              (el) => el.itemType == 'progress' || el.itemType == 'countdown',
            )
            .toList();

        if (_localExternalItemId != null) {
          final extItem = _externalCardProgressItems.firstWhere(
            (el) => el.id == _localExternalItemId,
            orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
          );
          if (extItem.subjectName.isNotEmpty) {
            _localExternalItemName = extItem.subjectName;
          }
        }
      } else {
        _selectedExternalCard = null;
      }
    }
  }

  @override
  void dispose() {
    _editController.dispose();
    _descriptionController.dispose();
    _currentValController.dispose();
    _targetValController.dispose();
    _stepValController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = Theme.of(context).colorScheme.primary;
    return BasePopupDialog(
      themeColor: themeColor,
      titleColor: Colors.white,
      title: const Text(
        'Ubah Item & Hubungan Lintas Data',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      content: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _editController,
              decoration: const InputDecoration(
                labelText: 'Nama Sub-Materi',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Keterangan (Opsional)',
                hintText: 'Tambahkan sub teks keterangan item...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.item.subMateri.isNotEmpty
                    ? 'Warna Teks Item (otomatis diterapkan ke semua child):'
                    : 'Warna Teks Item:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ..._presetTextColors.map((colorVal) {
                    final bool isSelected = _selectedTextColor == colorVal;
                    final Color displayColor = colorVal == null
                        ? Colors.black87
                        : Color(colorVal);
                    return GestureDetector(
                      onTap: () =>
                          setState(() => _selectedTextColor = colorVal),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: displayColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? Colors.amber.shade700
                                : Colors.grey.shade300,
                            width: isSelected ? 2.5 : 1,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }),
                  GestureDetector(
                    onTap: _showCustomColorPickerDialog,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const SweepGradient(
                          colors: [
                            Colors.red,
                            Colors.yellow,
                            Colors.green,
                            Colors.cyan,
                            Colors.blue,
                            Colors.purple,
                            Colors.red,
                          ],
                        ),
                        border: Border.all(
                          color:
                              _selectedTextColor != null &&
                                  !_presetTextColors.contains(
                                    _selectedTextColor,
                                  )
                              ? Colors.amber.shade700
                              : Colors.grey.shade400,
                          width:
                              _selectedTextColor != null &&
                                  !_presetTextColors.contains(
                                    _selectedTextColor,
                                  )
                              ? 2.5
                              : 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.colorize_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Warna Otomatis dari Huruf Item',
                    child: GestureDetector(
                      onTap: () {
                        final text = _editController.text.trim();
                        final colorVal = _colorFromText(
                          text.isEmpty ? widget.item.subjectName : text,
                        );
                        setState(() => _selectedTextColor = colorVal);
                      },
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(
                            _colorFromText(
                              _editController.text.trim().isEmpty
                                  ? widget.item.subjectName
                                  : _editController.text.trim(),
                            ),
                          ),
                          border: Border.all(
                            color: Colors.grey.shade400,
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.item.itemType == 'progress' ||
                widget.item.itemType == 'countdown') ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _currentValController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: widget.item.itemType == 'countdown'
                            ? 'Sisa Nilai'
                            : 'Nilai Sekarang',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '/',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _targetValController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: widget.item.itemType == 'countdown'
                            ? 'Nilai Awal'
                            : 'Target Nilai',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  widget.item.itemType == 'countdown'
                      ? 'Tekan kotak untuk kurangi 1'
                      : 'Tekan kotak untuk tambah 1',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Ubah nilai langsung saat kotak centang di kiri ditekan',
                  style: TextStyle(fontSize: 11),
                ),
                value: _stepOnCheckboxTap,
                activeThumbColor: Colors.deepOrange,
                onChanged: (val) {
                  setState(() => _stepOnCheckboxTap = val);
                },
              ),
              if (_stepOnCheckboxTap)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: TextField(
                    controller: _stepValController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: widget.item.itemType == 'countdown'
                          ? 'Jumlah pengurangan per tekan'
                          : 'Jumlah penambahan per tekan',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            const Divider(),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '🔗 Kaitan Akumulasi Lintas Card Checklist',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              value: _selectedExternalSection,
              isExpanded: true,
              menuMaxHeight: 350,
              decoration: const InputDecoration(
                labelText: 'Kategori / Seksi Card Target',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.folder_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Tidak Dikaitkan Ke Card Lain'),
                ),
                ...widget.allAvailableSubjects
                    .where(
                      (sub) =>
                          sub.subjectName != widget.currentSubject.subjectName,
                    )
                    .map(
                      (sub) =>
                          (sub.section == 'focus' || sub.section.trim().isEmpty)
                          ? 'Seksi Utama'
                          : sub.section,
                    )
                    .toSet()
                    .map(
                      (sec) => DropdownMenuItem<String?>(
                        value: sec,
                        child: Text(sec.toUpperCase()),
                      ),
                    ),
              ],
              onChanged: (String? sec) {
                setState(() {
                  _selectedExternalSection = sec;
                  _selectedExternalCard = null;
                  _externalCardProgressItems.clear();
                  _localExternalCardName = null;
                  _localExternalItemId = null;
                  _localExternalItemName = null;
                });
              },
            ),
            if (_selectedExternalSection != null) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<DailySubject>(
                value: _selectedExternalCard,
                isExpanded: true,
                menuMaxHeight: 350,
                decoration: const InputDecoration(
                  labelText: 'Pilih Card Checklist Target',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.credit_card_rounded),
                ),
                hint: const Text('Pilih Card Target'),
                items: widget.allAvailableSubjects
                    .where((sub) {
                      if (sub.subjectName == widget.currentSubject.subjectName) {
                        return false;
                      }
                      final sec =
                          (sub.section == 'focus' || sub.section.trim().isEmpty)
                          ? 'Seksi Utama'
                          : sub.section;
                      return sec == _selectedExternalSection;
                    })
                    .map(
                      (sub) => DropdownMenuItem<DailySubject>(
                        value: sub,
                        child: Text('${sub.icon} ${sub.subjectName}'),
                      ),
                    )
                    .toList(),
                onChanged: (DailySubject? targetCard) {
                  setState(() {
                    _selectedExternalCard = targetCard;
                    _externalCardProgressItems.clear();
                    _localExternalCardName = targetCard?.subjectName;
                    _localExternalItemName = null;
                    if (targetCard != null) {
                      widget.getAllItemsFlattened(
                        targetCard.subMateri,
                        _externalCardProgressItems,
                      );
                      _externalCardProgressItems = _externalCardProgressItems
                          .where(
                            (el) =>
                                el.itemType == 'progress' ||
                                el.itemType == 'countdown',
                          )
                          .toList();
                    }
                  });
                },
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              menuMaxHeight: 350,
              value: _localExternalItemId ??
                  (_externalCardProgressItems.any((el) => el.subjectName == _localExternalItemName)
                      ? _externalCardProgressItems
                          .firstWhere((el) => el.subjectName == _localExternalItemName)
                          .id
                      : null),
              disabledHint: const Text('Pilih Card target terlebih dahulu...'),
              decoration: InputDecoration(
                labelText: 'Pilih Item Angka Target',
                border: const OutlineInputBorder(),
                enabled:
                    _selectedExternalCard != null &&
                    _externalCardProgressItems.isNotEmpty,
                prefixIcon: const Icon(Icons.bar_chart_rounded),
              ),
              hint: Text(
                _selectedExternalCard == null
                    ? 'Pilih Card dulu'
                    : (_externalCardProgressItems.isEmpty
                          ? 'Tidak ada item progress/countdown'
                          : 'Pilih Item Target'),
              ),
              items: _selectedExternalCard == null
                  ? null
                  : [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Tidak Dikaitkan Ke Item Tertentu'),
                      ),
                      ..._externalCardProgressItems.map(
                        (el) => DropdownMenuItem<String>(
                          value: el.id,
                          child: Text('Item: ${el.subjectName}'),
                        ),
                      ),
                    ],
              onChanged: _selectedExternalCard == null
                  ? null
                  : (String? val) {
                      setState(() {
                        _localExternalItemId = val;
                        if (val != null) {
                          final match = _externalCardProgressItems.firstWhere(
                            (el) => el.id == val,
                            orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
                          );
                          _localExternalItemName = match.subjectName.isNotEmpty ? match.subjectName : null;
                        } else {
                          _localExternalItemName = null;
                        }
                      });
                    },
            ),
            const SizedBox(height: 16),
            const Divider(),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '⚙️ Pengaturan Kaitan Internal & Prasyarat Kunci',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              menuMaxHeight: 350,
              value: _localAccumulatorTargetId ??
                  (_progressOptions.any((opt) => opt.subjectName == _localAccumulatorTarget)
                      ? _progressOptions
                          .firstWhere((opt) => opt.subjectName == _localAccumulatorTarget)
                          .id
                      : null),
              decoration: const InputDecoration(
                labelText: 'Kaitkan Akumulasi Nilai Ke:',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.auto_graph_rounded),
              ),
              hint: const Text('Pilih List Pengumpul (Opsional)'),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Tidak Dikaitkan (Berdiri Sendiri)'),
                ),
                ..._progressOptions.map(
                  (opt) => DropdownMenuItem<String>(
                    value: opt.id,
                    child: Text('Kumpul ke: ${opt.subjectName}'),
                  ),
                ),
              ],
              onChanged: (String? val) {
                setState(() {
                  _localAccumulatorTargetId = val;
                  if (val != null) {
                    final match = _progressOptions.firstWhere(
                      (opt) => opt.id == val,
                      orElse: () => SubSubjectItem(subjectName: '', progress: 'belum'),
                    );
                    _localAccumulatorTarget = match.subjectName.isNotEmpty ? match.subjectName : null;
                  } else {
                    _localAccumulatorTarget = null;
                  }
                });
              },
            ),
            const SizedBox(height: 16),
            const Divider(),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '🔒 Prasyarat Kunci (Kunci Penyelesaian Card)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              value: _selectedGroupCategory,
              isExpanded: true,
              menuMaxHeight: 350,
              decoration: const InputDecoration(
                labelText: '1. Pilih Seksi Grup',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category_outlined),
              ),
              hint: const Text('Pilih Seksi Grup (Opsional)'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Tidak Dikaitkan (Bebas Klik)'),
                ),
                ..._validGroupsList
                    .map(
                      (g) => g.sectionCategory.trim().isEmpty
                          ? 'Lainnya'
                          : g.sectionCategory,
                    )
                    .toSet()
                    .map(
                      (cat) => DropdownMenuItem<String?>(
                        value: cat,
                        child: Text(cat),
                      ),
                    ),
              ],
              onChanged: (String? cat) {
                setState(() {
                  _selectedGroupCategory = cat;
                  _selectedGroupTarget = null;
                  _selectedPrasyaratSection = null;
                  _filteredCardTargets.clear();
                  _localLinkedTargetId = null;
                  _localLinkedTarget = null;
                });
              },
            ),
            if (_selectedGroupCategory != null) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<ChecklistGroup>(
                value: _selectedGroupTarget,
                isExpanded: true,
                menuMaxHeight: 350,
                decoration: const InputDecoration(
                  labelText: '2. Pilih Kelompok Grup',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.group_work_outlined),
                ),
                hint: const Text('Pilih Grup Asal Card'),
                items: _validGroupsList
                    .where((g) {
                      final cat = g.sectionCategory.trim().isEmpty
                          ? 'Lainnya'
                          : g.sectionCategory;
                      return cat == _selectedGroupCategory;
                    })
                    .map(
                      (group) => DropdownMenuItem(
                        value: group,
                        child: Text('${group.icon} ${group.groupName}'),
                      ),
                    )
                    .toList(),
                onChanged: (ChecklistGroup? targetGroup) {
                  setState(() {
                    _selectedGroupTarget = targetGroup;
                    _selectedPrasyaratSection = null;
                    _filteredCardTargets.clear();
                    _localLinkedTargetId = null;
                    _localLinkedTarget = null;
                  });
                },
              ),
            ],
            if (_selectedGroupTarget != null) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedPrasyaratSection,
                isExpanded: true,
                menuMaxHeight: 350,
                decoration: const InputDecoration(
                  labelText: '3. Pilih Seksi Card',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.folder_outlined),
                ),
                hint: const Text('Pilih Seksi Card'),
                items: _selectedGroupTarget!.allList
                    .where(
                      (sec) => sec.items.any(
                        (sub) =>
                            sub.subjectName != widget.currentSubject.subjectName,
                      ),
                    )
                    .map(
                      (sec) => DropdownMenuItem<String>(
                        value: sec.sectionName,
                        child: Text(
                          sec.sectionName.trim().isEmpty
                              ? 'Seksi Utama'
                              : sec.sectionName.toUpperCase(),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (String? secTitle) {
                  setState(() {
                    _selectedPrasyaratSection = secTitle;
                    _filteredCardTargets.clear();
                    _localLinkedTargetId = null;
                    _localLinkedTarget = null;
                    if (secTitle != null) {
                      final matchingSec = _selectedGroupTarget!.allList
                          .where((s) => s.sectionName == secTitle)
                          .expand((s) => s.items)
                          .where(
                            (sub) =>
                                sub.subjectName !=
                                widget.currentSubject.subjectName,
                          );
                      _filteredCardTargets.addAll(matchingSec);
                    }
                  });
                },
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _localLinkedTarget,
              isExpanded: true,
              menuMaxHeight: 350,
              disabledHint: const Text(
                'Pilih grup dan seksi terlebih dahulu...',
              ),
              decoration: InputDecoration(
                labelText: '4. Pilih Card Prasyarat',
                border: const OutlineInputBorder(),
                enabled:
                    _selectedGroupTarget != null &&
                    _selectedPrasyaratSection != null &&
                    _filteredCardTargets.isNotEmpty,
                prefixIcon: const Icon(Icons.credit_card_rounded),
              ),
              hint: Text(
                _filteredCardTargets.isEmpty
                    ? 'Tidak ada card tersedia'
                    : 'Pilih Card Prasyarat',
              ),
              items: _selectedGroupTarget == null
                  ? null
                  : _filteredCardTargets
                        .map(
                          (sub) => DropdownMenuItem<String>(
                            value: sub.subjectName,
                            child: Text('Card: ${sub.subjectName}'),
                          ),
                        )
                        .toList(),
              onChanged: _selectedGroupTarget == null
                  ? null
                  : (String? val) => setState(() {
                        _localLinkedTarget = val;
                        // Catatan: DailySubject saat ini belum memiliki id, linkedSubjectId disimpan sama dengan val jika di-set
                        _localLinkedTargetId = val;
                      }),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const Text(
              'Berkas My Documents Tertaut',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (_localDocGroupId != null && _localDocRelativePath != null)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📎 ${_localDocName ?? _localDocRelativePath}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      _localDocRelativePath!,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              )
            else
              const Text(
                'Belum ada berkas tertaut.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file, size: 18),
                  label: Text(
                    _localDocRelativePath == null ? 'Pilih Berkas' : 'Ganti Berkas',
                  ),
                  onPressed: () async {
                    final selected = await DocumentTargetPickerDialog.show(
                      context,
                    );
                    if (selected != null && mounted) {
                      setState(() {
                        _localDocGroupId = selected.groupId;
                        _localDocRelativePath = selected.relativePath;
                        _localDocName = selected.fileName;
                      });
                    }
                  },
                ),
                if (_localDocGroupId != null && _localDocRelativePath != null)
                  TextButton.icon(
                    icon: const Icon(Icons.link_off, size: 18, color: Colors.red),
                    label: const Text(
                      'Hapus Kaitan',
                      style: TextStyle(color: Colors.red),
                    ),
                    onPressed: () async {
                      final confirm = await ConfirmDialog.show(
                        context: context,
                        title: 'Lepas Kaitan Berkas?',
                        message:
                            'Tautan ke berkas My Documents ini akan dilepas.',
                        confirmText: 'Lepas',
                      );
                      if (confirm && mounted) {
                        setState(() {
                          _localDocGroupId = null;
                          _localDocRelativePath = null;
                          _localDocName = null;
                        });
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Tautan Kuis MyQuiz (Opsional):',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            if (_localQuizId != null && _localQuizId!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🧩 ${_localQuizTitle ?? 'Kuis Tertaut'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'ID: $_localQuizId',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              )
            else
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Belum ada kuis tertaut.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: Text(
                    _localQuizId == null ? 'Pilih Kuis' : 'Ganti Kuis',
                  ),
                  onPressed: () async {
                    final selected = await QuizTargetPickerDialog.show(
                      context,
                      defaultItemName: _editController.text.trim(),
                    );
                    if (selected != null && mounted) {
                      setState(() {
                        _localQuizId = selected.id;
                        _localQuizGroupId = selected.groupId;
                        _localQuizFolderId = selected.folderId;
                        _localQuizTitle = selected.title;
                      });
                    }
                  },
                ),
                if (_localQuizId != null && _localQuizId!.isNotEmpty) ...[
                  TextButton.icon(
                    icon: const Icon(Icons.link_off, size: 18, color: Colors.red),
                    label: const Text(
                      'Hapus Kaitan',
                      style: TextStyle(color: Colors.red),
                    ),
                    onPressed: () async {
                      final confirm = await ConfirmDialog.show(
                        context: context,
                        title: 'Lepas Kaitan Kuis?',
                        message: 'Tautan ke kuis MyQuiz ini akan dilepas.',
                        confirmText: 'Lepas',
                      );
                      if (confirm && mounted) {
                        setState(() {
                          _localQuizId = null;
                          _localQuizGroupId = null;
                          _localQuizFolderId = null;
                          _localQuizTitle = null;
                        });
                      }
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(
                      Icons.delete_forever_outlined,
                      size: 18,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'Hapus Kuis',
                      style: TextStyle(color: Colors.red),
                    ),
                    onPressed: () async {
                      final confirm = await ConfirmDialog.show(
                        context: context,
                        title: 'Hapus Kuis & Kaitan?',
                        message:
                            'Kuis "${_localQuizTitle ?? 'ini'}" akan dihapus dari MyQuiz dan kaitannya dilepas.',
                        confirmText: 'Hapus',
                      );
                      if (!confirm || !mounted) return;

                      final prevQuizId = _localQuizId!;
                      final prevGroupId = _localQuizGroupId;
                      final prevFolderId = _localQuizFolderId;
                      final prevTitle = _localQuizTitle;

                      final storage = MyQuizStorageService();
                      QuizItem? deletedQuiz;
                      int? deletedIndex;
                      String? targetGroupId = prevGroupId;

                      if (targetGroupId != null && targetGroupId.isNotEmpty) {
                        final items = await storage.loadQuizItems(targetGroupId);
                        final idx = items.indexWhere((q) => q.id == prevQuizId);
                        if (idx != -1) {
                          deletedQuiz = items.removeAt(idx);
                          deletedIndex = idx;
                          await storage.saveQuizItems(targetGroupId, items);
                        }
                      }

                      if (!mounted) return;
                      setState(() {
                        _localQuizId = null;
                        _localQuizGroupId = null;
                        _localQuizFolderId = null;
                        _localQuizTitle = null;
                      });

                      late OverlayEntry overlayEntry;
                      Timer? dismissTimer;
                      overlayEntry = OverlayEntry(
                        builder: (overlayCtx) => Positioned(
                          left: 16,
                          right: 16,
                          bottom: MediaQuery.of(overlayCtx).viewInsets.bottom +
                              24,
                          child: Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(10),
                            color: Colors.grey.shade900,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Kuis "${prevTitle ?? 'MyQuiz'}" dihapus.',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      dismissTimer?.cancel();
                                      if (overlayEntry.mounted) {
                                        overlayEntry.remove();
                                      }
                                      if (deletedQuiz != null &&
                                          targetGroupId != null &&
                                          targetGroupId.isNotEmpty) {
                                        final items = await storage
                                            .loadQuizItems(targetGroupId);
                                        if (!items.any(
                                          (q) => q.id == deletedQuiz!.id,
                                        )) {
                                          final insertIdx =
                                              (deletedIndex ?? items.length)
                                                  .clamp(0, items.length);
                                          items.insert(insertIdx, deletedQuiz);
                                          await storage.saveQuizItems(
                                            targetGroupId,
                                            items,
                                          );
                                        }
                                      }
                                      if (mounted) {
                                        setState(() {
                                          _localQuizId = prevQuizId;
                                          _localQuizGroupId = prevGroupId;
                                          _localQuizFolderId = prevFolderId;
                                          _localQuizTitle = prevTitle;
                                        });
                                      }
                                    },
                                    child: const Text(
                                      'UNDO',
                                      style: TextStyle(
                                        color: Colors.amberAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                      Overlay.of(context, rootOverlay: true)
                          .insert(overlayEntry);
                      dismissTimer = Timer(const Duration(seconds: 4), () {
                        if (overlayEntry.mounted) {
                          overlayEntry.remove();
                        }
                      });
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final newName = _editController.text.trim();
            if (newName.isNotEmpty) {
              final int parsedCurrent =
                  int.tryParse(_currentValController.text) ??
                  widget.item.currentValue;
              final int parsedTarget =
                  int.tryParse(_targetValController.text) ??
                  widget.item.targetValue;

              final descText = _descriptionController.text.trim();
              widget.item.description = descText.isEmpty ? null : descText;
              widget.item.linkedDocumentGroupId = _localDocGroupId;
              widget.item.linkedDocumentRelativePath = _localDocRelativePath;
              widget.item.linkedDocumentName = _localDocName;
              widget.item.linkedQuizId = _localQuizId;
              widget.item.linkedQuizGroupId = _localQuizGroupId;
              widget.item.linkedQuizFolderId = _localQuizFolderId;
              widget.item.linkedQuizTitle = _localQuizTitle;
              widget.item.externalIncrementAmount =
                  (int.tryParse(_extIncrementController.text) ?? 1).clamp(
                    1,
                    999999999,
                  );

              Navigator.pop(context);
              widget.onConfirm(
                item: widget.item,
                newName: newName,
                linkedSubjectId: _selectedGroupTarget == null
                    ? null
                    : _localLinkedTargetId,
                linkedSubjectName: _selectedGroupTarget == null
                    ? null
                    : _localLinkedTarget,
                accumulatorItemId: _localAccumulatorTargetId,
                accumulatorItemName: _localAccumulatorTarget,
                linkedExternalCardName: _selectedExternalCard == null
                    ? null
                    : _localExternalCardName,
                linkedExternalItemId: _selectedExternalCard == null
                    ? null
                    : _localExternalItemId,
                linkedExternalItemName: _selectedExternalCard == null
                    ? null
                    : _localExternalItemName,
                parsedCurrent: parsedCurrent,
                parsedTarget: parsedTarget,
                selectedExternalCard: _selectedExternalCard,
                textColor: _selectedTextColor,
              );
              widget.item.stepOnCheckboxTap = _stepOnCheckboxTap;
              final parsedStep =
                  int.tryParse(_stepValController.text.trim()) ?? 1;
              widget.item.checkboxStepValue = parsedStep > 0 ? parsedStep : 1;
            }
          },
          child: const Text('Simpan'),
        ),
          ],
        ),
      ),
    );
  }
}

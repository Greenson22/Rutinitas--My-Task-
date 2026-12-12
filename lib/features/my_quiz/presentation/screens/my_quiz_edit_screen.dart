import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/raw_json_editor_dialog.dart';
import '../../data/models/quiz_folder_model.dart';
import '../../data/models/quiz_play_model.dart';

class MyQuizEditScreen extends StatefulWidget {
  final QuizItem quizItem;
  final String? encryptionPassword;

  const MyQuizEditScreen({
    super.key,
    required this.quizItem,
    this.encryptionPassword,
  });

  @override
  State<MyQuizEditScreen> createState() => _MyQuizEditScreenState();
}

class _MyQuizEditScreenState extends State<MyQuizEditScreen> {
  final QuizJsonFileService _fileService = QuizJsonFileService();
  final Color _themeColor = Colors.indigo;

  QuizData? _quizData;
  bool _isLoading = true;
  bool _hasRememberedEditPassword = false;
  int _savedCustomDurationSeconds = 0;
  static const String _customDurationPrefKey = 'my_quiz_custom_duration_sec';
  int? _selectedPartIndex;
  String? _activeActionPartId;
  String? _activeActionQuestionId;
  final Set<String> _highlightedIds = {};

  void _highlightTemporarily(Iterable<String> ids) {
    setState(() {
      _highlightedIds.addAll(ids);
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _highlightedIds.removeAll(ids);
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _loadQuiz();
  }

  Future<void> _loadQuiz() async {
    final data = await _fileService.loadOrCreateDummyQuiz(
      quizId: widget.quizItem.id,
      title: widget.quizItem.title,
      createdAt: widget.quizItem.createdAt,
      password: widget.encryptionPassword,
    );
    final savedEditPwd =
        await _fileService.getSavedEditPassword(widget.quizItem.id);
    final prefs = await SharedPreferences.getInstance();
    final savedCustomSec = prefs.getInt(_customDurationPrefKey) ?? 0;
    if (!mounted) return;
    setState(() {
      _quizData = data;
      _hasRememberedEditPassword =
          savedEditPwd != null && savedEditPwd.isNotEmpty;
      _savedCustomDurationSeconds = savedCustomSec;
      _isLoading = false;
    });
  }

  Future<void> _saveQuiz() async {
    if (_quizData == null) return;
    await _fileService.saveQuiz(
      _quizData!,
      password: widget.encryptionPassword,
    );
  }

  void _showPasswordQrDialog() {
    final pwd = widget.encryptionPassword;
    if (pwd == null || pwd.isEmpty) return;
    bool obscure = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return BasePopupDialog(
            themeColor: Colors.amber.shade700,
            titleColor: Colors.white,
            title: const Row(
              children: [
                Icon(Icons.qr_code_2, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'QR Code & Password Kuis',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: QrImageView(
                    data: pwd,
                    version: QrVersions.auto,
                    size: 180,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.key_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          obscure ? '••••••••••••' : pwd,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: obscure
                            ? 'Tampilkan password'
                            : 'Sembunyikan password',
                        icon: Icon(
                          obscure ? Icons.visibility_off : Icons.visibility,
                          size: 20,
                        ),
                        onPressed: () {
                          setDialogState(() {
                            obscure = !obscure;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _editCreatedAt() async {
    if (_quizData == null) return;
    final current = DateTime.tryParse(_quizData!.createdAt)?.toLocal() ??
        DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (pickedTime == null || !mounted) return;

    final updated = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    setState(() {
      _quizData!.createdAt = updated.toIso8601String();
    });
    await _saveQuiz();
  }

  String _formatExpiryText(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Widget _buildColoredDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) {
      return Text(iso, style: const TextStyle(fontSize: 13));
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        children: [
          TextSpan(
            text: two(dt.day),
            style: const TextStyle(color: Colors.blue),
          ),
          const TextSpan(
            text: '/',
            style: TextStyle(color: Colors.grey),
          ),
          TextSpan(
            text: two(dt.month),
            style: const TextStyle(color: Colors.purple),
          ),
          const TextSpan(
            text: '/',
            style: TextStyle(color: Colors.grey),
          ),
          TextSpan(
            text: '${dt.year}',
            style: const TextStyle(color: Colors.teal),
          ),
          const TextSpan(text: ' '),
          TextSpan(
            text: '${two(dt.hour)}:${two(dt.minute)}',
            style: const TextStyle(color: Colors.deepOrange),
          ),
        ],
      ),
    );
  }

  Future<void> _editPartRawJson(int partIndex) async {
    final part = _quizData!.parts[partIndex];
    final initialJson = const JsonEncoder.withIndent('  ').convert(
      part.toJson(),
    );
    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Edit Raw JSON Bagian',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as Map<String, dynamic>;
      final updatedPart = QuizPart.fromJson(decoded);
      setState(() {
        _quizData!.parts[partIndex] = updatedPart;
      });
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('JSON bagian kuis berhasil diperbarui.'),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Format JSON bagian tidak valid: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _openRawJsonEditor() async {
    if (_quizData == null) return;
    final initialJson = const JsonEncoder.withIndent('  ').convert(
      _quizData!.toJson(),
    );
    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Edit Raw JSON Quiz',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as Map<String, dynamic>;
      final updated = QuizData.fromJson(decoded);
      setState(() {
        _quizData = updated;
        _selectedPartIndex = null;
        _activeActionPartId = null;
        _activeActionQuestionId = null;
      });
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('File JSON quiz berhasil diperbarui.'),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses JSON: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _buildQuestionJsonTemplate() {
    final template = {
      'id': 'q_${DateTime.now().millisecondsSinceEpoch}',
      'question': 'Contoh pertanyaan: Apa ibu kota Indonesia?',
      'options': ['Bandung', 'Jakarta', 'Surabaya', 'Medan'],
      'correctIndex': 1,
      'weight': 10,
      'hint': 'Kota metropolitan terbesar di Pulau Jawa.',
      'explanation':
          'Jakarta adalah ibu kota negara Republik Indonesia saat ini.',
      'wrongExplanation':
          'Jawaban yang benar adalah Jakarta (indeks 1 pada array options).',
      'optionExplanations': [
        'Bandung adalah ibu kota Provinsi Jawa Barat, bukan ibu kota negara.',
        '',
        'Surabaya adalah ibu kota Provinsi Jawa Timur.',
        'Medan adalah ibu kota Provinsi Sumatera Utara.',
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(template);
  }

  Future<void> _addQuestionViaJson(QuizPart part) async {
    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: _buildQuestionJsonTemplate(),
      title: 'Tambah 1 Soal via JSON',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as Map<String, dynamic>;
      final rawQuestion = QuizQuestion.fromJson(decoded);
      final newQuestion = QuizQuestion(
        id: rawQuestion.id.isEmpty
            ? '${DateTime.now().millisecondsSinceEpoch}_q'
            : rawQuestion.id,
        question: rawQuestion.question,
        options: rawQuestion.options,
        correctIndex: rawQuestion.correctIndex,
        hint: rawQuestion.hint,
        explanation: rawQuestion.explanation,
        wrongExplanation: rawQuestion.wrongExplanation,
        optionExplanations: rawQuestion.optionExplanations,
        weight: rawQuestion.weight,
      );
      setState(() {
        part.questions.add(newQuestion);
      });
      _highlightTemporarily([newQuestion.id]);
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('1 soal berhasil ditambahkan dari JSON.'),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Format JSON soal tidak valid: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addBulkQuestionsViaJson(QuizPart part) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final template = [
      {
        'id': 'q_${now}_1',
        'question': 'Contoh Soal 1: Apa ibu kota Indonesia?',
        'options': ['Bandung', 'Jakarta', 'Surabaya', 'Medan'],
        'correctIndex': 1,
        'hint': 'Kota metropolitan terbesar di Pulau Jawa.',
        'explanation':
            'Jakarta adalah ibu kota negara Republik Indonesia saat ini.',
        'wrongExplanation':
            'Jawaban yang benar adalah Jakarta (indeks 1 pada array options).',
        'optionExplanations': [
          'Bandung adalah ibu kota Provinsi Jawa Barat, bukan ibu kota negara.',
          '',
          'Surabaya adalah ibu kota Provinsi Jawa Timur.',
          'Medan adalah ibu kota Provinsi Sumatera Utara.',
        ],
      },
      {
        'id': 'q_${now}_2',
        'question': 'Contoh Soal 2: Berapa hasil dari 5 × 6?',
        'options': ['25', '30', '35', '40'],
        'correctIndex': 1,
        'weight': 10,
        'hint': 'Penjumlahan berulang angka 6 sebanyak 5 kali.',
        'explanation': '5 × 6 = 30.',
        'wrongExplanation': 'Hasil perkalian 5 × 6 yang tepat adalah 30.',
        'optionExplanations': [
          '25 adalah hasil dari 5 × 5.',
          '',
          '35 adalah hasil dari 5 × 7.',
          '40 adalah hasil dari 5 × 8.',
        ],
      },
    ];
    final initialJson = const JsonEncoder.withIndent('  ').convert(template);
    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Import Masal Soal via JSON',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as List<dynamic>;
      final baseTs = DateTime.now().millisecondsSinceEpoch;
      final newQuestions = <QuizQuestion>[
        for (int i = 0; i < decoded.length; i++)
          () {
            final raw =
                QuizQuestion.fromJson(decoded[i] as Map<String, dynamic>);
            return QuizQuestion(
              id: raw.id.isEmpty ? '${baseTs}_q$i' : raw.id,
              question: raw.question,
              options: raw.options,
              correctIndex: raw.correctIndex,
              hint: raw.hint,
              explanation: raw.explanation,
              wrongExplanation: raw.wrongExplanation,
              optionExplanations: raw.optionExplanations,
              weight: raw.weight,
            );
          }(),
      ];
      setState(() {
        part.questions.addAll(newQuestions);
      });
      _highlightTemporarily(newQuestions.map((q) => q.id));
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${newQuestions.length} soal berhasil ditambahkan dari JSON.',
          ),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Format JSON masal tidak valid (harus array): $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addBulkPartsViaJson() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final template = [
      {
        'id': 'part_${now}_1',
        'title': 'Bagian Baru 1: Dasar',
        'shuffleQuestions': false,
        'questions': [
          {
            'id': 'q_${now}_1',
            'question': 'Contoh Soal 1: Apa ibu kota Indonesia?',
            'options': ['Bandung', 'Jakarta', 'Surabaya', 'Medan'],
            'correctIndex': 1,
            'weight': 10,
            'hint': 'Kota metropolitan terbesar di Pulau Jawa.',
            'explanation':
                'Jakarta adalah ibu kota negara Republik Indonesia saat ini.',
            'wrongExplanation':
                'Jawaban yang benar adalah Jakarta (indeks 1 pada array options).',
            'optionExplanations': [
              'Bandung adalah ibu kota Provinsi Jawa Barat.',
              '',
              'Surabaya adalah ibu kota Provinsi Jawa Timur.',
              'Medan adalah ibu kota Provinsi Sumatera Utara.',
            ],
          },
        ],
      },
      {
        'id': 'part_${now}_2',
        'title': 'Bagian Baru 2: Lanjutan',
        'shuffleQuestions': false,
        'questions': [
          {
            'id': 'q_${now}_2',
            'question': 'Contoh Soal 2: Berapa hasil dari 5 × 6?',
            'options': ['25', '30', '35', '40'],
            'correctIndex': 1,
            'weight': 5,
            'hint': 'Penjumlahan berulang angka 6 sebanyak 5 kali.',
            'explanation': '5 × 6 = 30.',
            'wrongExplanation': 'Hasil perkalian 5 × 6 yang tepat adalah 30.',
            'optionExplanations': [
              '25 adalah hasil dari 5 × 5.',
              '',
              '35 adalah hasil dari 5 × 7.',
              '40 adalah hasil dari 5 × 8.',
            ],
          },
        ],
      },
    ];
    final initialJson = const JsonEncoder.withIndent('  ').convert(template);
    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Import Masal Bagian & Soal via JSON',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as List<dynamic>;
      final baseTs = DateTime.now().millisecondsSinceEpoch;
      final newParts = <QuizPart>[
        for (int pIdx = 0; pIdx < decoded.length; pIdx++)
          () {
            final rawPart =
                QuizPart.fromJson(decoded[pIdx] as Map<String, dynamic>);
            final fixedQuestions = <QuizQuestion>[
              for (int qIdx = 0; qIdx < rawPart.questions.length; qIdx++)
                QuizQuestion(
                  id: rawPart.questions[qIdx].id.isEmpty
                      ? '${baseTs}_p${pIdx}_q$qIdx'
                      : rawPart.questions[qIdx].id,
                  question: rawPart.questions[qIdx].question,
                  options: rawPart.questions[qIdx].options,
                  correctIndex: rawPart.questions[qIdx].correctIndex,
                  hint: rawPart.questions[qIdx].hint,
                  explanation: rawPart.questions[qIdx].explanation,
                  wrongExplanation: rawPart.questions[qIdx].wrongExplanation,
                  optionExplanations:
                      rawPart.questions[qIdx].optionExplanations,
                  weight: rawPart.questions[qIdx].weight,
                ),
            ];
            return QuizPart(
              id: rawPart.id.isEmpty ? '${baseTs}_p$pIdx' : rawPart.id,
              title: rawPart.title,
              questions: fixedQuestions,
              isCompleted: rawPart.isCompleted,
              completedAt: rawPart.completedAt,
              lastScore: rawPart.lastScore,
              shuffleQuestions: rawPart.shuffleQuestions,
            );
          }(),
      ];
      setState(() {
        _quizData!.parts.addAll(newParts);
      });
      _highlightTemporarily(newParts.map((p) => p.id));
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${newParts.length} bagian kuis berhasil ditambahkan dari JSON.',
          ),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Format JSON bagian tidak valid (harus array): $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addSinglePartViaJson() async {
    final initialJson = const JsonEncoder.withIndent('  ').convert({
      'title': 'Bagian Baru',
      'questions': [
        {
          'question': 'Contoh pertanyaan pertama?',
          'options': ['Pilihan A', 'Pilihan B', 'Pilihan C', 'Pilihan D'],
          'correctIndex': 0,
          'weight': 10,
          'hint': 'Petunjuk singkat untuk membantu menjawab (opsional)',
          'explanation': 'Penjelasan singkat mengapa jawaban ini benar (opsional)',
          'wrongExplanation':
              'Penjelasan umum jika jawaban salah (opsional)',
          'optionExplanations': [
            'Penjelasan opsi A (benar)',
            'Penjelasan mengapa opsi B salah',
            'Penjelasan mengapa opsi C salah',
            'Penjelasan mengapa opsi D salah',
          ],
        },
      ],
    });

    final result = await RawJsonEditorDialog.show(
      context,
      initialJson: initialJson,
      title: 'Import Bagian & Soal via JSON',
      themeColor: _themeColor,
    );
    if (result == null) return;

    try {
      final decoded = jsonDecode(result) as Map<String, dynamic>;
      final rawPart = QuizPart.fromJson(decoded);
      final baseTs = DateTime.now().millisecondsSinceEpoch;
      final fixedQuestions = <QuizQuestion>[
        for (int i = 0; i < rawPart.questions.length; i++)
          QuizQuestion(
            id: rawPart.questions[i].id.isEmpty
                ? '${baseTs}_q$i'
                : rawPart.questions[i].id,
            question: rawPart.questions[i].question,
            options: rawPart.questions[i].options,
            correctIndex: rawPart.questions[i].correctIndex,
            hint: rawPart.questions[i].hint,
            explanation: rawPart.questions[i].explanation,
            wrongExplanation: rawPart.questions[i].wrongExplanation,
            optionExplanations: rawPart.questions[i].optionExplanations,
            weight: rawPart.questions[i].weight,
          ),
      ];
      final newPart = QuizPart(
        id: rawPart.id.isEmpty ? '${baseTs}_part' : rawPart.id,
        title: rawPart.title,
        questions: fixedQuestions,
        isCompleted: rawPart.isCompleted,
        completedAt: rawPart.completedAt,
        lastScore: rawPart.lastScore,
        shuffleQuestions: rawPart.shuffleQuestions,
      );
      setState(() {
        _quizData!.parts.add(newPart);
      });
      _highlightTemporarily([newPart.id]);
      await _saveQuiz();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bagian "${newPart.title}" berhasil ditambahkan dari JSON.',
          ),
          backgroundColor: _themeColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Format JSON bagian tidak valid (harus objek): $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatDurationBadge(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) {
      return 'Tanpa batas waktu';
    }
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    if (h > 0) {
      return '⏱ ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '⏱ ${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _buildWheelPicker({
    required FixedExtentScrollController controller,
    required int maxCount,
    required String label,
    required ValueChanged<int> onChanged,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 110,
            child: ListWheelScrollView.useDelegate(
              controller: controller,
              itemExtent: 34,
              perspective: 0.005,
              diameterRatio: 1.2,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: onChanged,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: maxCount,
                builder: (context, index) {
                  return Center(
                    child: Text(
                      index.toString().padLeft(2, '0'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPartDialog({QuizPart? existingPart}) {
    final controller = TextEditingController(text: existingPart?.title ?? '');
    final formKey = GlobalKey<FormState>();

    final initialTotal = existingPart?.durationSeconds ?? 0;
    int hours = initialTotal ~/ 3600;
    int minutes = (initialTotal % 3600) ~/ 60;
    int seconds = initialTotal % 60;

    final hourController = FixedExtentScrollController(initialItem: hours);
    final minController = FixedExtentScrollController(initialItem: minutes);
    final secController = FixedExtentScrollController(initialItem: seconds);

    String selectedPreset = 'custom';
    if (initialTotal == 0) {
      selectedPreset = '0';
    } else if (initialTotal == 5 * 60) {
      selectedPreset = '5';
    } else if (initialTotal == 15 * 60) {
      selectedPreset = '15';
    } else if (initialTotal == 30 * 60) {
      selectedPreset = '30';
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void applyPreset(String preset, int h, int m, int s) {
            setDialogState(() {
              selectedPreset = preset;
              hours = h;
              minutes = m;
              seconds = s;
            });
            hourController.jumpToItem(h);
            minController.jumpToItem(m);
            secController.jumpToItem(s);
          }

          return BasePopupDialog(
            title: Row(
              children: [
                Icon(
                  existingPart == null ? Icons.add_box_outlined : Icons.edit,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Text(
                  existingPart == null ? 'Tambah Bagian' : 'Ubah Bagian',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            themeColor: _themeColor,
            titleColor: Colors.white,
            content: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Judul Bagian',
                        hintText: 'Contoh: Bagian 4: Evaluasi',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Judul bagian wajib diisi'
                          : null,
                    ),
                    if (existingPart != null) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Waktu Pengerjaan',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Tanpa Batas'),
                            selected: selectedPreset == '0',
                            onSelected: (_) => applyPreset('0', 0, 0, 0),
                          ),
                          ChoiceChip(
                            label: const Text('5 mnt'),
                            selected: selectedPreset == '5',
                            onSelected: (_) => applyPreset('5', 0, 5, 0),
                          ),
                          ChoiceChip(
                            label: const Text('15 mnt'),
                            selected: selectedPreset == '15',
                            onSelected: (_) => applyPreset('15', 0, 15, 0),
                          ),
                          ChoiceChip(
                            label: const Text('30 mnt'),
                            selected: selectedPreset == '30',
                            onSelected: (_) => applyPreset('30', 0, 30, 0),
                          ),
                          ChoiceChip(
                            label: const Text('Custom'),
                            selected: selectedPreset == 'custom',
                            onSelected: (_) {
                              if (_savedCustomDurationSeconds > 0) {
                                applyPreset(
                                  'custom',
                                  _savedCustomDurationSeconds ~/ 3600,
                                  (_savedCustomDurationSeconds % 3600) ~/ 60,
                                  _savedCustomDurationSeconds % 60,
                                );
                              } else {
                                setDialogState(() => selectedPreset = 'custom');
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            _buildWheelPicker(
                              controller: hourController,
                              maxCount: 24,
                              label: 'Jam',
                              onChanged: (val) {
                                setDialogState(() {
                                  hours = val;
                                  selectedPreset = 'custom';
                                });
                              },
                            ),
                            const Text(
                              ':',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _buildWheelPicker(
                              controller: minController,
                              maxCount: 60,
                              label: 'Menit',
                              onChanged: (val) {
                                setDialogState(() {
                                  minutes = val;
                                  selectedPreset = 'custom';
                                });
                              },
                            ),
                            const Text(
                              ':',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _buildWheelPicker(
                              controller: secController,
                              maxCount: 60,
                              label: 'Detik',
                              onChanged: (val) {
                                setDialogState(() {
                                  seconds = val;
                                  selectedPreset = 'custom';
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final totalSec =
                          (hours * 3600) + (minutes * 60) + seconds;
                      final durationSeconds = totalSec > 0 ? totalSec : null;
                      if (selectedPreset == 'custom' && totalSec > 0) {
                        _savedCustomDurationSeconds = totalSec;
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt(_customDurationPrefKey, totalSec);
                      }
                      setState(() {
                        if (existingPart == null) {
                          final newPart = QuizPart(
                            id: 'part_${DateTime.now().millisecondsSinceEpoch}',
                            title: controller.text.trim(),
                            questions: [],
                          );
                          _quizData!.parts.add(newPart);
                          _highlightTemporarily([newPart.id]);
                        } else {
                          existingPart.title = controller.text.trim();
                          existingPart.durationSeconds = durationSeconds;
                        }
                      });
                      await _saveQuiz();
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showBulkDurationDialog() async {
    int hours = 0;
    int minutes = 15;
    int seconds = 0;
    final hourController = FixedExtentScrollController(initialItem: hours);
    final minController = FixedExtentScrollController(initialItem: minutes);
    final secController = FixedExtentScrollController(initialItem: seconds);
    String selectedPreset = '15';

    final int? chosenSeconds = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void applyPreset(String preset, int h, int m, int s) {
            setDialogState(() {
              selectedPreset = preset;
              hours = h;
              minutes = m;
              seconds = s;
            });
            hourController.jumpToItem(h);
            minController.jumpToItem(m);
            secController.jumpToItem(s);
          }

          return BasePopupDialog(
            title: const Row(
              children: [
                Icon(Icons.timer_outlined, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Atur Waktu Semua Bagian',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            themeColor: _themeColor,
            titleColor: Colors.white,
            content: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Tanpa Batas'),
                        selected: selectedPreset == '0',
                        onSelected: (_) => applyPreset('0', 0, 0, 0),
                      ),
                      ChoiceChip(
                        label: const Text('5 mnt'),
                        selected: selectedPreset == '5',
                        onSelected: (_) => applyPreset('5', 0, 5, 0),
                      ),
                      ChoiceChip(
                        label: const Text('15 mnt'),
                        selected: selectedPreset == '15',
                        onSelected: (_) => applyPreset('15', 0, 15, 0),
                      ),
                      ChoiceChip(
                        label: const Text('30 mnt'),
                        selected: selectedPreset == '30',
                        onSelected: (_) => applyPreset('30', 0, 30, 0),
                      ),
                      ChoiceChip(
                        label: const Text('Custom'),
                        selected: selectedPreset == 'custom',
                        onSelected: (_) {
                          setDialogState(() => selectedPreset = 'custom');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        _buildWheelPicker(
                          controller: hourController,
                          maxCount: 24,
                          label: 'Jam',
                          onChanged: (val) {
                            setDialogState(() {
                              hours = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                        const Text(
                          ':',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _buildWheelPicker(
                          controller: minController,
                          maxCount: 60,
                          label: 'Menit',
                          onChanged: (val) {
                            setDialogState(() {
                              minutes = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                        const Text(
                          ':',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _buildWheelPicker(
                          controller: secController,
                          maxCount: 60,
                          label: 'Detik',
                          onChanged: (val) {
                            setDialogState(() {
                              seconds = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final total = (hours * 3600) + (minutes * 60) + seconds;
                      if (selectedPreset == 'custom' && total > 0) {
                        _savedCustomDurationSeconds = total;
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt(_customDurationPrefKey, total);
                      }
                      if (context.mounted) Navigator.pop(context, total);
                    },
                    child: const Text('Terapkan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (chosenSeconds == null || !mounted) return;
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Konfirmasi Ubah Waktu',
      message:
          'Ubah waktu pengerjaan untuk seluruh bagian kuis (${_quizData!.parts.length} bagian) menjadi ${_formatDurationBadge(chosenSeconds)}?',
      confirmText: 'Ubah Semua',
      themeColor: _themeColor,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      for (final part in _quizData!.parts) {
        part.durationSeconds = chosenSeconds > 0 ? chosenSeconds : null;
      }
    });
    await _saveQuiz();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Waktu seluruh bagian kuis berhasil diperbarui.'),
      ),
    );
  }

  Future<void> _resetAllParts() async {
    if (_quizData == null) return;
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Reset Semua Bagian Kuis?',
      message:
          'Semua progres, skor, jawaban terakhir, dan waktu berjalan pada seluruh bagian kuis (${_quizData!.parts.length} bagian) akan dihapus.',
      confirmText: 'Reset Semua',
      themeColor: Colors.redAccent,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      for (final part in _quizData!.parts) {
        part.isCompleted = false;
        part.completedAt = null;
        part.lastScore = null;
        part.startedAt = null;
        part.lastAnswers = {};
      }
    });
    await _saveQuiz();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Semua bagian kuis berhasil direset.'),
      ),
    );
  }

  Future<void> _showSequentialDelayDialog() async {
    final initialTotal = _quizData?.sequentialDelaySeconds ?? 0;
    int hours = initialTotal ~/ 3600;
    int minutes = (initialTotal % 3600) ~/ 60;
    int seconds = initialTotal % 60;

    final hourController = FixedExtentScrollController(initialItem: hours);
    final minController = FixedExtentScrollController(initialItem: minutes);
    final secController = FixedExtentScrollController(initialItem: seconds);

    String selectedPreset = 'custom';
    if (initialTotal == 0) {
      selectedPreset = '0';
    } else if (initialTotal == 10) {
      selectedPreset = '10s';
    } else if (initialTotal == 30) {
      selectedPreset = '30s';
    } else if (initialTotal == 60) {
      selectedPreset = '1m';
    } else if (initialTotal == 300) {
      selectedPreset = '5m';
    }

    final int? chosenSeconds = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void applyPreset(String preset, int h, int m, int s) {
            setDialogState(() {
              selectedPreset = preset;
              hours = h;
              minutes = m;
              seconds = s;
            });
            hourController.jumpToItem(h);
            minController.jumpToItem(m);
            secController.jumpToItem(s);
          }

          return BasePopupDialog(
            title: const Row(
              children: [
                Icon(Icons.hourglass_bottom_outlined, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Jedah Waktu Antar Bagian',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            themeColor: _themeColor,
            titleColor: Colors.white,
            content: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Tanpa Jedah'),
                        selected: selectedPreset == '0',
                        onSelected: (_) => applyPreset('0', 0, 0, 0),
                      ),
                      ChoiceChip(
                        label: const Text('10 dtk'),
                        selected: selectedPreset == '10s',
                        onSelected: (_) => applyPreset('10s', 0, 0, 10),
                      ),
                      ChoiceChip(
                        label: const Text('30 dtk'),
                        selected: selectedPreset == '30s',
                        onSelected: (_) => applyPreset('30s', 0, 0, 30),
                      ),
                      ChoiceChip(
                        label: const Text('1 mnt'),
                        selected: selectedPreset == '1m',
                        onSelected: (_) => applyPreset('1m', 0, 1, 0),
                      ),
                      ChoiceChip(
                        label: const Text('5 mnt'),
                        selected: selectedPreset == '5m',
                        onSelected: (_) => applyPreset('5m', 0, 5, 0),
                      ),
                      ChoiceChip(
                        label: const Text('Custom'),
                        selected: selectedPreset == 'custom',
                        onSelected: (_) {
                          setDialogState(() => selectedPreset = 'custom');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        _buildWheelPicker(
                          controller: hourController,
                          maxCount: 24,
                          label: 'Jam',
                          onChanged: (val) {
                            setDialogState(() {
                              hours = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                        const Text(
                          ':',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _buildWheelPicker(
                          controller: minController,
                          maxCount: 60,
                          label: 'Menit',
                          onChanged: (val) {
                            setDialogState(() {
                              minutes = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                        const Text(
                          ':',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _buildWheelPicker(
                          controller: secController,
                          maxCount: 60,
                          label: 'Detik',
                          onChanged: (val) {
                            setDialogState(() {
                              seconds = val;
                              selectedPreset = 'custom';
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final total = (hours * 3600) + (minutes * 60) + seconds;
                      Navigator.pop(context, total);
                    },
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (chosenSeconds == null || !mounted) return;
    setState(() {
      _quizData!.sequentialDelaySeconds =
          chosenSeconds > 0 ? chosenSeconds : null;
    });
    await _saveQuiz();
  }

  void _showQuizSettingsDialog() {
    if (_quizData == null) return;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return BasePopupDialog(
            themeColor: _themeColor,
            titleColor: Colors.white,
            title: const Row(
              children: [
                Icon(Icons.tune, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pengaturan Kuis',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.65,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: Icon(Icons.calendar_today, color: _themeColor),
                      title: const Text(
                        'Tanggal & Waktu Pembuatan',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: _buildColoredDateTime(_quizData!.createdAt),
                      trailing: IconButton(
                        icon: Icon(Icons.edit_calendar, color: _themeColor),
                        tooltip: 'Ubah Tanggal & Waktu',
                        onPressed: () async {
                          await _editCreatedAt();
                          setDialogState(() {});
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.title_rounded, color: _themeColor),
                      title: const Text(
                        'Judul Kuis',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _quizData!.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () async {
                        final ctrl = TextEditingController(
                          text: _quizData!.title,
                        );
                        final newTitle = await showDialog<String>(
                          context: context,
                          builder: (ctx) => BasePopupDialog(
                            title: const Row(
                              children: [
                                Icon(Icons.title_rounded, color: Colors.white),
                                SizedBox(width: 8),
                                Text('Ubah Judul Kuis'),
                              ],
                            ),
                            titleColor: Colors.white,
                            themeColor: _themeColor,
                            content: Padding(
                              padding: const EdgeInsets.all(16),
                              child: TextField(
                                controller: ctrl,
                                autofocus: true,
                                decoration: const InputDecoration(
                                  labelText: 'Judul Kuis',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            footer: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Batal'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _themeColor,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () {
                                      final t = ctrl.text.trim();
                                      if (t.isNotEmpty) Navigator.pop(ctx, t);
                                    },
                                    child: const Text('Simpan'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                        if (newTitle == null) return;
                        setState(() {
                          _quizData!.title = newTitle;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Acak Urutan Soal (Semua Bagian)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Jika aktif, soal di setiap bagian akan diacak saat dimainkan',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.shuffleQuestions,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.shuffleQuestions = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Acak Urutan Pilihan/Opsi (Semua Bagian)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Jika aktif, urutan pilihan jawaban A-D akan diacak saat dimainkan',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.shuffleOptions,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.shuffleOptions = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Izinkan Mengulang Bagian',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Jika nonaktif, bagian yang sudah selesai dimainkan tidak bisa diulang lagi',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.allowRetryPart,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.allowRetryPart = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Tampilkan Benar/Salah Setelah Semua Dijawab',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Jika aktif, status benar/salah baru muncul setelah semua soal di bagian dijawab',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.showResultAfterAllAnswered,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.showResultAfterAllAnswered = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Jadwalkan Waktu Tinjau',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _quizData!.reviewAvailableAt == null
                            ? 'Tinjauan langsung tersedia setelah selesai'
                            : 'Dibuka: ${_formatExpiryText(_quizData!.reviewAvailableAt!)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.reviewAvailableAt != null,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        if (!val) {
                          setState(() {
                            _quizData!.reviewAvailableAt = null;
                          });
                          setDialogState(() {});
                          await _saveQuiz();
                          return;
                        }
                        final now = DateTime.now();
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: now.add(const Duration(days: 1)),
                          firstDate: now,
                          lastDate: DateTime(2100),
                        );
                        if (pickedDate == null || !context.mounted) return;
                        final pickedTime = await showTimePicker(
                          context: context,
                          initialTime: const TimeOfDay(hour: 12, minute: 0),
                        );
                        if (pickedTime == null || !context.mounted) return;
                        final reviewDt = DateTime(
                          pickedDate.year,
                          pickedDate.month,
                          pickedDate.day,
                          pickedTime.hour,
                          pickedTime.minute,
                        );
                        setState(() {
                          _quizData!.reviewAvailableAt =
                              reviewDt.toIso8601String();
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Wajib Isi Nama Sebelum Bermain',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Jika aktif, peserta wajib mengisi nama terlebih dahulu atau keluar dari kuis',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.requireParticipantName,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.requireParticipantName = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Masa Berlaku Kuis',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _quizData!.expiresAt == null
                            ? 'Tidak ada batas waktu (selalu bisa dikerjakan)'
                            : 'Berakhir: ${_formatExpiryText(_quizData!.expiresAt!)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.expiresAt != null,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        if (!val) {
                          setState(() {
                            _quizData!.expiresAt = null;
                          });
                          setDialogState(() {});
                          await _saveQuiz();
                          return;
                        }
                        final now = DateTime.now();
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: now.add(const Duration(days: 7)),
                          firstDate: now,
                          lastDate: DateTime(2100),
                        );
                        if (pickedDate == null || !context.mounted) return;
                        final pickedTime = await showTimePicker(
                          context: context,
                          initialTime: const TimeOfDay(hour: 23, minute: 59),
                        );
                        if (pickedTime == null || !context.mounted) return;
                        final expiry = DateTime(
                          pickedDate.year,
                          pickedDate.month,
                          pickedDate.day,
                          pickedTime.hour,
                          pickedTime.minute,
                        );
                        setState(() {
                          _quizData!.expiresAt = expiry.toIso8601String();
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    if (_quizData!.expiresAt != null) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.timer_outlined,
                          color: _themeColor,
                        ),
                        title: const Text(
                          'Peringatan Hitung Mundur',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          _quizData!.expiryWarningSeconds == null ||
                                  _quizData!.expiryWarningSeconds! <= 0
                              ? 'Nonaktif'
                              : 'Muncul ${_quizData!.expiryWarningSeconds! >= 60 ? '${_quizData!.expiryWarningSeconds! ~/ 60} menit' : '${_quizData!.expiryWarningSeconds!} detik'} sebelum berakhir',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final initialTotal =
                              _quizData!.expiryWarningSeconds ?? 60;
                          int hours = initialTotal ~/ 3600;
                          int minutes = (initialTotal % 3600) ~/ 60;
                          int seconds = initialTotal % 60;

                          final selected = await showDialog<int?>(
                            context: context,
                            builder: (ctx) => StatefulBuilder(
                              builder: (ctx, setPickerState) {
                                return BasePopupDialog(
                                  title: const Row(
                                    children: [
                                      Icon(
                                        Icons.timer_outlined,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 8),
                                      Text('Peringatan Hitung Mundur'),
                                    ],
                                  ),
                                  titleColor: Colors.white,
                                  themeColor: _themeColor,
                                  content: SingleChildScrollView(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Text(
                                          'Pilih cepat atau geser waktu manual:',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            ActionChip(
                                              label: const Text('Nonaktif'),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, 0),
                                            ),
                                            ActionChip(
                                              label: const Text('1 Menit'),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, 60),
                                            ),
                                            ActionChip(
                                              label: const Text('3 Menit'),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, 180),
                                            ),
                                            ActionChip(
                                              label: const Text('5 Menit'),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, 300),
                                            ),
                                            ActionChip(
                                              label: const Text('10 Menit'),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, 600),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        const Divider(),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Atur Manual (Jam : Menit : Detik)',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        SizedBox(
                                          height: 130,
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  children: [
                                                    const Text(
                                                      'Jam',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: CupertinoPicker(
                                                        scrollController:
                                                            FixedExtentScrollController(
                                                          initialItem: hours,
                                                        ),
                                                        itemExtent: 34,
                                                        onSelectedItemChanged:
                                                            (val) {
                                                          setPickerState(() {
                                                            hours = val;
                                                          });
                                                        },
                                                        children: List.generate(
                                                          24,
                                                          (i) => Center(
                                                            child: Text(
                                                              i
                                                                  .toString()
                                                                  .padLeft(
                                                                      2, '0'),
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  children: [
                                                    const Text(
                                                      'Menit',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: CupertinoPicker(
                                                        scrollController:
                                                            FixedExtentScrollController(
                                                          initialItem: minutes,
                                                        ),
                                                        itemExtent: 34,
                                                        onSelectedItemChanged:
                                                            (val) {
                                                          setPickerState(() {
                                                            minutes = val;
                                                          });
                                                        },
                                                        children: List.generate(
                                                          60,
                                                          (i) => Center(
                                                            child: Text(
                                                              i
                                                                  .toString()
                                                                  .padLeft(
                                                                      2, '0'),
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  children: [
                                                    const Text(
                                                      'Detik',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: CupertinoPicker(
                                                        scrollController:
                                                            FixedExtentScrollController(
                                                          initialItem: seconds,
                                                        ),
                                                        itemExtent: 34,
                                                        onSelectedItemChanged:
                                                            (val) {
                                                          setPickerState(() {
                                                            seconds = val;
                                                          });
                                                        },
                                                        children: List.generate(
                                                          60,
                                                          (i) => Center(
                                                            child: Text(
                                                              i
                                                                  .toString()
                                                                  .padLeft(
                                                                      2, '0'),
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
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
                                  footer: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Batal'),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: _themeColor,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () {
                                            final total = (hours * 3600) +
                                                (minutes * 60) +
                                                seconds;
                                            Navigator.pop(ctx, total);
                                          },
                                          child: const Text('Simpan'),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                          if (selected == null) return;
                          setState(() {
                            _quizData!.expiryWarningSeconds =
                                selected <= 0 ? null : selected;
                          });
                          setDialogState(() {});
                          await _saveQuiz();
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'Buka Bagian Secara Berurutan',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Jika aktif, bagian selanjutnya terkunci sampai bagian sebelumnya selesai dikerjakan',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _quizData!.unlockPartsSequentially,
                      activeThumbColor: _themeColor,
                      onChanged: (val) async {
                        setState(() {
                          _quizData!.unlockPartsSequentially = val;
                        });
                        setDialogState(() {});
                        await _saveQuiz();
                      },
                    ),
                    if (_quizData!.unlockPartsSequentially) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.hourglass_bottom_outlined,
                          color: _themeColor,
                        ),
                        title: const Text(
                          'Jedah Waktu Antar Bagian',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          (_quizData!.sequentialDelaySeconds != null &&
                                  _quizData!.sequentialDelaySeconds! > 0)
                              ? _formatDurationBadge(
                                  _quizData!.sequentialDelaySeconds,
                                )
                              : 'Tanpa jedah waktu',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await _showSequentialDelayDialog();
                          setDialogState(() {});
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.timer_outlined, color: _themeColor),
                      title: const Text(
                        'Atur Waktu Semua Bagian',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Ubah waktu pengerjaan untuk seluruh bagian sekaligus',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showBulkDurationDialog,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.restart_alt,
                        color: Colors.redAccent,
                      ),
                      title: const Text(
                        'Reset Semua Bagian Kuis',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Colors.redAccent,
                        ),
                      ),
                      subtitle: const Text(
                        'Hapus semua progres, skor, dan waktu berjalan',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: _resetAllParts,
                    ),
                    if (widget.encryptionPassword != null &&
                        widget.encryptionPassword!.isNotEmpty) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.qr_code_2,
                          color: Colors.amber.shade800,
                        ),
                        title: const Text(
                          'QR Code & Password Kuis',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: const Text(
                          'Lihat QR code dan password enkripsi kuis ini',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showPasswordQrDialog,
                      ),
                      if (_hasRememberedEditPassword) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.key_off_outlined,
                            color: Colors.deepOrange,
                          ),
                          title: const Text(
                            'Hapus Ingatan Password',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: const Text(
                            'Password edit tidak lagi diingat di perangkat ini',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () async {
                            await _fileService.clearSavedEditPassword(
                              widget.quizItem.id,
                            );
                            if (!mounted) return;
                            setState(() {
                              _hasRememberedEditPassword = false;
                            });
                            setDialogState(() {});
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Ingatan password edit dihapus.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _deletePart(int partIndex) async {
    final part = _quizData!.parts[partIndex];
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Bagian',
      message:
          'Yakin ingin menghapus "${part.title}" beserta seluruh soal di dalamnya?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      _quizData!.parts.removeAt(partIndex);
      if (_activeActionPartId == part.id) {
        _activeActionPartId = null;
      }
    });
    await _saveQuiz();
  }

  Future<void> _reorderParts(int oldIndex, int newIndex) async {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _quizData!.parts.removeAt(oldIndex);
      _quizData!.parts.insert(newIndex, item);
      _highlightTemporarily([item.id]);
    });
    await _saveQuiz();
  }

  void _showQuestionDialog(
    QuizPart part, {
    QuizQuestion? existingQuestion,
    int? questionIndex,
  }) {
    final questionCtrl = TextEditingController(
      text: existingQuestion?.question ?? '',
    );
    final optionCtrls = List.generate(
      4,
      (i) => TextEditingController(
        text: existingQuestion != null && i < existingQuestion.options.length
            ? existingQuestion.options[i]
            : '',
      ),
    );
    final optionExpCtrls = List.generate(
      4,
      (i) => TextEditingController(
        text: existingQuestion != null &&
                i < existingQuestion.optionExplanations.length
            ? existingQuestion.optionExplanations[i]
            : '',
      ),
    );
    final hintCtrl = TextEditingController(text: existingQuestion?.hint ?? '');
    final weightCtrl = TextEditingController(
      text: (existingQuestion?.weight ?? 1).toString(),
    );
    final explanationCtrl = TextEditingController(
      text: existingQuestion?.explanation ?? '',
    );
    final wrongExplanationCtrl = TextEditingController(
      text: existingQuestion?.wrongExplanation ?? '',
    );
    int correctIndex = existingQuestion?.correctIndex ?? 0;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => BasePopupDialog(
          title: Row(
            children: [
              Icon(
                existingQuestion == null ? Icons.add_circle_outline : Icons.edit,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  existingQuestion == null ? 'Tambah Soal' : 'Edit Soal',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              if (existingQuestion != null && questionIndex != null)
                IconButton(
                  icon: const Icon(Icons.code, color: Colors.white),
                  tooltip: 'Edit Soal via Raw JSON',
                  onPressed: () async {
                    final initialJson = const JsonEncoder.withIndent(
                      '  ',
                    ).convert(existingQuestion.toJson());
                    final result = await RawJsonEditorDialog.show(
                      context,
                      initialJson: initialJson,
                      title: 'Edit Soal via Raw JSON',
                      themeColor: _themeColor,
                    );
                    if (result == null) return;
                    try {
                      final decoded =
                          jsonDecode(result) as Map<String, dynamic>;
                      final updated = QuizQuestion.fromJson(decoded);
                      setState(() {
                        part.questions[questionIndex] = updated;
                      });
                      await _saveQuiz();
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Format JSON soal tidak valid: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
          themeColor: _themeColor,
          titleColor: Colors.white,
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.65,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: questionCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Pertanyaan',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'Pertanyaan wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Pilihan Jawaban (pilih yang benar):',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(4, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Radio<int>(
                            value: i,
                            groupValue: correctIndex,
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() => correctIndex = val);
                              }
                            },
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: optionCtrls[i],
                                  decoration: InputDecoration(
                                    labelText:
                                        'Opsi ${String.fromCharCode(65 + i)}',
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  validator: (val) =>
                                      val == null || val.trim().isEmpty
                                          ? 'Wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: optionExpCtrls[i],
                                  decoration: InputDecoration(
                                    labelText:
                                        'Penjelasan Opsi ${String.fromCharCode(65 + i)} (Opsional)',
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: weightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Bobot Nilai (Poin)',
                      helperText: 'Minimal 1 poin per soal',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) {
                      final parsed = int.tryParse(val?.trim() ?? '');
                      if (parsed == null || parsed < 1) {
                        return 'Bobot harus angka minimal 1';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: hintCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hint (Opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: explanationCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Penjelasan Singkat (Jika Benar)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: wrongExplanationCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Penjelasan Singkat (Jika Salah)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final newQuestion = QuizQuestion(
                      id: existingQuestion?.id ??
                          'q_${DateTime.now().millisecondsSinceEpoch}',
                      question: questionCtrl.text.trim(),
                      options: optionCtrls.map((c) => c.text.trim()).toList(),
                      correctIndex: correctIndex,
                      hint: hintCtrl.text.trim(),
                      explanation: explanationCtrl.text.trim(),
                      wrongExplanation: wrongExplanationCtrl.text.trim(),
                      optionExplanations:
                          optionExpCtrls.map((c) => c.text.trim()).toList(),
                      weight: int.tryParse(weightCtrl.text.trim()) ?? 1,
                    );
                    setState(() {
                      if (existingQuestion == null || questionIndex == null) {
                        part.questions.add(newQuestion);
                        _highlightTemporarily([newQuestion.id]);
                      } else {
                        part.questions[questionIndex] = newQuestion;
                      }
                    });
                    await _saveQuiz();
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteQuestion(QuizPart part, int questionIndex) async {
    final q = part.questions[questionIndex];
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Soal',
      message: 'Yakin ingin menghapus soal nomor ${questionIndex + 1}?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      part.questions.removeAt(questionIndex);
      if (_activeActionQuestionId == q.id) {
        _activeActionQuestionId = null;
      }
    });
    await _saveQuiz();
  }

  Future<void> _reorderQuestions(
    QuizPart part,
    int oldIndex,
    int newIndex,
  ) async {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = part.questions.removeAt(oldIndex);
      part.questions.insert(newIndex, item);
      _highlightTemporarily([item.id]);
    });
    await _saveQuiz();
  }

  @override
  Widget build(BuildContext context) {
    final isInsidePart =
        _selectedPartIndex != null &&
        _quizData != null &&
        _selectedPartIndex! < _quizData!.parts.length;
    final activePart = isInsidePart
        ? _quizData!.parts[_selectedPartIndex!]
        : null;

    return PopScope(
      canPop: !isInsidePart,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isInsidePart) {
          setState(() {
            _selectedPartIndex = null;
            _activeActionQuestionId = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isInsidePart ? activePart!.title : 'Edit: ${widget.quizItem.title}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _themeColor,
          foregroundColor: Colors.white,
          leading: isInsidePart
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() {
                    _selectedPartIndex = null;
                    _activeActionQuestionId = null;
                  }),
                )
              : null,
          actions: [
            if (!isInsidePart)
              AppPopupMenuButton<String>(
                icon: Icons.add_box_outlined,
                iconColor: Colors.white,
                tooltip: 'Opsi Bagian',
                items: const [
                  AppPopupMenuItemData<String>(
                    value: 'manual',
                    label: 'Tambah Bagian',
                    icon: Icons.add_box_outlined,
                    color: Colors.indigo,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'json_part',
                    label: 'Import Bagian dari JSON',
                    icon: Icons.data_object,
                    color: Colors.teal,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'json_bulk',
                    label: 'Import Masal dari JSON',
                    icon: Icons.library_add_outlined,
                    color: Colors.deepPurple,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'edit_raw_json',
                    label: 'Edit Raw JSON Quiz',
                    icon: Icons.code,
                    color: Colors.teal,
                    showDividerBefore: true,
                  ),
                ],
                onSelected: (value) {
                  if (value == 'manual') {
                    _showPartDialog();
                  } else if (value == 'json_part') {
                    _addSinglePartViaJson();
                  } else if (value == 'json_bulk') {
                    _addBulkPartsViaJson();
                  } else if (value == 'edit_raw_json') {
                    _openRawJsonEditor();
                  }
                },
              )
            else
              AppPopupMenuButton<String>(
                icon: Icons.add_box_outlined,
                iconColor: Colors.white,
                tooltip: 'Opsi Soal',
                items: const [
                  AppPopupMenuItemData<String>(
                    value: 'manual',
                    label: 'Tambah Manual',
                    icon: Icons.edit_note,
                    color: Colors.indigo,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'json',
                    label: 'Import dari JSON',
                    icon: Icons.data_object,
                    color: Colors.teal,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'json_bulk',
                    label: 'Import Masal dari JSON',
                    icon: Icons.library_add_outlined,
                    color: Colors.deepPurple,
                  ),
                  AppPopupMenuItemData<String>(
                    value: 'edit_part_json',
                    label: 'Edit Raw JSON Bagian',
                    icon: Icons.code,
                    color: Colors.orange,
                    showDividerBefore: true,
                  ),
                ],
                onSelected: (value) {
                  if (value == 'manual') {
                    _showQuestionDialog(activePart!);
                  } else if (value == 'json') {
                    _addQuestionViaJson(activePart!);
                  } else if (value == 'json_bulk') {
                    _addBulkQuestionsViaJson(activePart!);
                  } else if (value == 'edit_part_json') {
                    _editPartRawJson(_selectedPartIndex!);
                  }
                },
              ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : isInsidePart
                ? _buildQuestionsList(activePart!)
                : _buildPartsList(),
      ),
    );
  }

  Widget _buildPartsList() {
    final parts = _quizData!.parts;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(Icons.tune, color: _themeColor),
            title: const Text(
              'Pengaturan Kuis',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            subtitle: const Text(
              'Tanggal, acak soal, waktu & reset bagian',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showQuizSettingsDialog,
          ),
        ),
        const SizedBox(height: 8),
        if (parts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 64, left: 24, right: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.library_books_outlined,
                  size: 56,
                  color: _themeColor.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Belum ada bagian kuis',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tekan ikon tambah (+) di pojok kanan atas untuk membuat bagian kuis atau import masal dari JSON.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: parts.length,
            onReorder: _reorderParts,
            itemBuilder: (context, partIndex) {
              final part = parts[partIndex];
              final showActions = _activeActionPartId == part.id;
              final isHighlighted = _highlightedIds.contains(part.id);
              return AnimatedContainer(
                key: ValueKey(part.id),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeInOut,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? Colors.green.withValues(alpha: 0.18)
                      : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ListTile(
                  leading: showActions
                      ? ReorderableDragStartListener(
                          index: partIndex,
                          child: Icon(
                            Icons.drag_indicator,
                            color: _themeColor,
                          ),
                        )
                      : CircleAvatar(
                          backgroundColor: _themeColor.withValues(alpha: 0.12),
                          child: Text(
                            '${partIndex + 1}',
                            style: TextStyle(
                              color: _themeColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                  title: Text(
                    part.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${part.questions.length} Soal',
                          style: TextStyle(
                            color: _themeColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        TextSpan(
                          text: ' • ',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                        TextSpan(
                          text: _formatDurationBadge(part.durationSeconds),
                          style: TextStyle(
                            color: (part.durationSeconds != null &&
                                    part.durationSeconds! > 0)
                                ? Colors.amber.shade800
                                : Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  onTap: () {
                    setState(() {
                      _selectedPartIndex = partIndex;
                      _activeActionPartId = null;
                    });
                  },
                  onLongPress: () {
                    setState(() {
                      _activeActionPartId = showActions ? null : part.id;
                    });
                  },
                  trailing: showActions
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed: () =>
                                  _showPartDialog(existingPart: part),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.red,
                              ),
                              onPressed: () => _deletePart(partIndex),
                            ),
                          ],
                        )
                      : const Icon(Icons.chevron_right),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildQuestionsList(QuizPart part) {
    if (part.questions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.quiz_outlined,
                size: 56,
                color: _themeColor.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum ada soal di bagian ini',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Tekan ikon tambah (+) di pojok kanan atas untuk menambah soal secara manual atau import dari JSON.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.all(12),
      buildDefaultDragHandles: false,
      itemCount: part.questions.length,
      onReorder: (oldIndex, newIndex) =>
          _reorderQuestions(part, oldIndex, newIndex),
      itemBuilder: (context, qIndex) {
        final q = part.questions[qIndex];
        final showActions = _activeActionQuestionId == q.id;
        final isHighlighted = _highlightedIds.contains(q.id);
        return AnimatedContainer(
          key: ValueKey(q.id),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isHighlighted
                ? Colors.green.withValues(alpha: 0.18)
                : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            leading: showActions
                ? ReorderableDragStartListener(
                    index: qIndex,
                    child: Icon(Icons.drag_indicator, color: _themeColor),
                  )
                : CircleAvatar(
                    backgroundColor: _themeColor.withValues(alpha: 0.12),
                    child: Text(
                      '${qIndex + 1}',
                      style: TextStyle(
                        color: _themeColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
            title: Text(
              q.question,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 12),
                children: [
                  TextSpan(
                    text: 'Jawaban: ',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  TextSpan(
                    text: String.fromCharCode(65 + q.correctIndex),
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            onTap: () => _showQuestionDialog(
              part,
              existingQuestion: q,
              questionIndex: qIndex,
            ),
            onLongPress: () {
              setState(() {
                _activeActionQuestionId = showActions ? null : q.id;
              });
            },
            trailing: showActions
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        onPressed: () => _showQuestionDialog(
                          part,
                          existingQuestion: q,
                          questionIndex: qIndex,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Colors.red,
                        ),
                        onPressed: () => _deleteQuestion(part, qIndex),
                      ),
                    ],
                  )
                : null,
          ),
        );
      },
    );
  }
}

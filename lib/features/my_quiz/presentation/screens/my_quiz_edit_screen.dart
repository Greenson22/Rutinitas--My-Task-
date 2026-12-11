import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/raw_json_editor_dialog.dart';
import '../../data/models/quiz_folder_model.dart';
import '../../data/models/quiz_play_model.dart';

class MyQuizEditScreen extends StatefulWidget {
  final QuizItem quizItem;

  const MyQuizEditScreen({super.key, required this.quizItem});

  @override
  State<MyQuizEditScreen> createState() => _MyQuizEditScreenState();
}

class _MyQuizEditScreenState extends State<MyQuizEditScreen> {
  final QuizJsonFileService _fileService = QuizJsonFileService();
  final Color _themeColor = Colors.indigo;

  QuizData? _quizData;
  bool _isLoading = true;
  int? _selectedPartIndex;
  String? _activeActionPartId;
  String? _activeActionQuestionId;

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
    );
    if (!mounted) return;
    setState(() {
      _quizData = data;
      _isLoading = false;
    });
  }

  Future<void> _saveQuiz() async {
    if (_quizData == null) return;
    await _fileService.saveQuiz(_quizData!);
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
      final newQuestion = QuizQuestion.fromJson(decoded);
      setState(() {
        part.questions.add(newQuestion);
      });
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

  void _showPartDialog({QuizPart? existingPart}) {
    final controller = TextEditingController(text: existingPart?.title ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existingPart == null ? 'Tambah Bagian' : 'Ubah Bagian'),
        content: Form(
          key: formKey,
          child: TextFormField(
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
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _themeColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              setState(() {
                if (existingPart == null) {
                  _quizData!.parts.add(
                    QuizPart(
                      id: 'part_${DateTime.now().millisecondsSinceEpoch}',
                      title: controller.text.trim(),
                      questions: [],
                    ),
                  );
                } else {
                  existingPart.title = controller.text.trim();
                }
              });
              await _saveQuiz();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Simpan'),
          ),
        ],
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

  Future<void> _movePart(int index, int delta) async {
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= _quizData!.parts.length) return;
    setState(() {
      final item = _quizData!.parts.removeAt(index);
      _quizData!.parts.insert(newIndex, item);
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
                    );
                    setState(() {
                      if (existingQuestion == null || questionIndex == null) {
                        part.questions.add(newQuestion);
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

  Future<void> _moveQuestion(QuizPart part, int index, int delta) async {
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= part.questions.length) return;
    setState(() {
      final item = part.questions.removeAt(index);
      part.questions.insert(newIndex, item);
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
            if (!isInsidePart) ...[
              IconButton(
                icon: const Icon(Icons.code),
                tooltip: 'Edit Raw JSON',
                onPressed: _openRawJsonEditor,
              ),
              IconButton(
                icon: const Icon(Icons.add_box_outlined),
                tooltip: 'Tambah Bagian',
                onPressed: () => _showPartDialog(),
              ),
            ] else
              AppPopupMenuButton<String>(
                icon: Icons.add_box_outlined,
                iconColor: Colors.white,
                tooltip: 'Tambah Soal',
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
                ],
                onSelected: (value) {
                  if (value == 'manual') {
                    _showQuestionDialog(activePart!);
                  } else if (value == 'json') {
                    _addQuestionViaJson(activePart!);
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
          child: SwitchListTile(
            title: const Text(
              'Acak Urutan Soal (Semua Bagian)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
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
              await _saveQuiz();
            },
          ),
        ),
        const SizedBox(height: 8),
        if (parts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: ElevatedButton.icon(
                onPressed: () => _showPartDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah Bagian Kuis'),
              ),
            ),
          )
        else
          ...List.generate(parts.length, (partIndex) {
            final part = parts[partIndex];
            final showActions = _activeActionPartId == part.id;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: CircleAvatar(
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
                subtitle: Text('${part.questions.length} Soal'),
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
                            icon: const Icon(Icons.arrow_upward, size: 20),
                            onPressed: partIndex == 0
                                ? null
                                : () => _movePart(partIndex, -1),
                          ),
                          IconButton(
                            icon: const Icon(Icons.arrow_downward, size: 20),
                            onPressed: partIndex == parts.length - 1
                                ? null
                                : () => _movePart(partIndex, 1),
                          ),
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
          }),
      ],
    );
  }

  Widget _buildQuestionsList(QuizPart part) {
    if (part.questions.isEmpty) {
      return Center(
        child: ElevatedButton.icon(
          onPressed: () => _showQuestionDialog(part),
          icon: const Icon(Icons.add),
          label: const Text('Tambah Soal'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: part.questions.length,
      itemBuilder: (context, qIndex) {
        final q = part.questions[qIndex];
        final showActions = _activeActionQuestionId == q.id;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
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
            subtitle: Text(
              'Jawaban: ${String.fromCharCode(65 + q.correctIndex)}',
              style: const TextStyle(fontSize: 12),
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
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        onPressed: qIndex == 0
                            ? null
                            : () => _moveQuestion(part, qIndex, -1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward, size: 18),
                        onPressed: qIndex == part.questions.length - 1
                            ? null
                            : () => _moveQuestion(part, qIndex, 1),
                      ),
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

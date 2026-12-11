import 'dart:convert';
import 'package:flutter/material.dart';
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
    final hintCtrl = TextEditingController(text: existingQuestion?.hint ?? '');
    final explanationCtrl = TextEditingController(
      text: existingQuestion?.explanation ?? '',
    );
    int correctIndex = existingQuestion?.correctIndex ?? 0;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existingQuestion == null ? 'Tambah Soal' : 'Edit Soal'),
          content: SingleChildScrollView(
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
                            child: TextFormField(
                              controller: optionCtrls[i],
                              decoration: InputDecoration(
                                labelText: 'Opsi ${String.fromCharCode(65 + i)}',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (val) =>
                                  val == null || val.trim().isEmpty
                                      ? 'Wajib diisi'
                                      : null,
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
                      labelText: 'Penjelasan Singkat',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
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
                final newQuestion = QuizQuestion(
                  id: existingQuestion?.id ??
                      'q_${DateTime.now().millisecondsSinceEpoch}',
                  question: questionCtrl.text.trim(),
                  options: optionCtrls.map((c) => c.text.trim()).toList(),
                  correctIndex: correctIndex,
                  hint: hintCtrl.text.trim(),
                  explanation: explanationCtrl.text.trim(),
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
    );
  }

  Future<void> _deleteQuestion(QuizPart part, int questionIndex) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Soal',
      message: 'Yakin ingin menghapus soal nomor ${questionIndex + 1}?',
      confirmText: 'Hapus',
    );
    if (!confirmed) return;

    setState(() {
      part.questions.removeAt(questionIndex);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Edit: ${widget.quizItem.title}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _themeColor,
        foregroundColor: Colors.white,
        actions: [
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
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _quizData!.parts.isEmpty
              ? Center(
                  child: ElevatedButton.icon(
                    onPressed: () => _showPartDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Bagian Kuis'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _quizData!.parts.length,
                  itemBuilder: (context, partIndex) {
                    final part = _quizData!.parts[partIndex];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    part.title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_upward, size: 20),
                                  tooltip: 'Naikkan Bagian',
                                  onPressed: partIndex == 0
                                      ? null
                                      : () => _movePart(partIndex, -1),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_downward, size: 20),
                                  tooltip: 'Turunkan Bagian',
                                  onPressed:
                                      partIndex == _quizData!.parts.length - 1
                                          ? null
                                          : () => _movePart(partIndex, 1),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit, size: 20),
                                  tooltip: 'Ubah Judul Bagian',
                                  onPressed: () =>
                                      _showPartDialog(existingPart: part),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: Colors.red,
                                  ),
                                  tooltip: 'Hapus Bagian',
                                  onPressed: () => _deletePart(partIndex),
                                ),
                              ],
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text(
                                'Acak Urutan Soal',
                                style: TextStyle(fontSize: 13),
                              ),
                              value: part.shuffleQuestions,
                              activeThumbColor: _themeColor,
                              onChanged: (val) async {
                                setState(() {
                                  part.shuffleQuestions = val;
                                });
                                await _saveQuiz();
                              },
                            ),
                            const Divider(),
                            ...List.generate(part.questions.length, (qIndex) {
                              final q = part.questions[qIndex];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  radius: 14,
                                  backgroundColor:
                                      _themeColor.withValues(alpha: 0.12),
                                  child: Text(
                                    '${qIndex + 1}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _themeColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  q.question,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                subtitle: Text(
                                  'Jawaban: ${String.fromCharCode(65 + q.correctIndex)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.arrow_upward,
                                        size: 18,
                                      ),
                                      onPressed: qIndex == 0
                                          ? null
                                          : () => _moveQuestion(part, qIndex, -1),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.arrow_downward,
                                        size: 18,
                                      ),
                                      onPressed:
                                          qIndex == part.questions.length - 1
                                              ? null
                                              : () =>
                                                  _moveQuestion(part, qIndex, 1),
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
                                      onPressed: () =>
                                          _deleteQuestion(part, qIndex),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _showQuestionDialog(part),
                                icon: const Icon(Icons.add),
                                label: const Text('Tambah Soal'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

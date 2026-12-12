import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/presentation/widgets/base_popup_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import '../../../multimedia/presentation/dialogs/multimedia_image_dialog.dart';
import '../../data/models/quiz_folder_model.dart';
import '../../data/models/quiz_play_model.dart';
import '../widgets/quiz_password_dialog.dart';
import 'my_quiz_edit_screen.dart';

class MyQuizPlayScreen extends StatefulWidget {
  final QuizItem quizItem;
  final String? encryptionPassword;

  const MyQuizPlayScreen({
    super.key,
    required this.quizItem,
    this.encryptionPassword,
  });

  @override
  State<MyQuizPlayScreen> createState() => _MyQuizPlayScreenState();
}

class _MyQuizPlayScreenState extends State<MyQuizPlayScreen> {
  final QuizJsonFileService _fileService = QuizJsonFileService();
  final Color _themeColor = Colors.indigo;

  QuizData? _quizData;
  bool _isLoading = true;

  // State saat bermain satu bagian
  int? _activePartIndex;
  List<QuizQuestion> _activeQuestions = [];
  int _currentQuestionIndex = 0;
  int? _selectedOptionIndex;
  final Map<int, int> _answeredOptions = {};
  bool _showHint = false;
  int _partScore = 0;
  int _lastAddedScore = 0;
  int _scoreAnimKey = 0;
  bool _partFinished = false;
  bool _isReviewMode = false;
  Timer? _partTimer;
  Timer? _summaryTimer;
  int _remainingSeconds = 0;
  int _totalPartSeconds = 0;
  final Set<String> _expiredNoticePartIds = {};
  final Set<String> _dismissedExpiredPartIds = {};

  @override
  void dispose() {
    _partTimer?.cancel();
    _summaryTimer?.cancel();
    super.dispose();
  }

  static const List<String> _correctAppreciations = [
    'Luar biasa! Jawabanmu tepat! 🎉',
    'Keren banget! Kamu hebat! 🌟',
    'Mantap! Teruskan semangatmu! 🔥',
  ];

  static const List<String> _wrongAppreciations = [
    'Hampir! Tetap semangat, terus belajar! 💪',
    'Tidak apa-apa, kesalahan adalah bagian dari belajar! 🌱',
    'Bagus sudah mencoba! Yuk simak penjelasannya! 💡',
  ];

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
    if (!mounted) return;
    setState(() {
      _quizData = data;
      _isLoading = false;
    });
    _startSummaryTimer();
  }

  void _startSummaryTimer() {
    _summaryTimer?.cancel();
    _summaryTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _activePartIndex != null || _quizData == null) return;
      final hasRunning = _quizData!.parts.any(
        (p) =>
            !p.isCompleted &&
            p.startedAt != null &&
            p.durationSeconds != null &&
            p.durationSeconds! > 0,
      );
      final hasSequentialDelay = (_quizData!.unlockPartsSequentially &&
              (_quizData!.sequentialDelaySeconds ?? 0) > 0) &&
          _quizData!.parts.asMap().entries.any((e) {
            if (e.key == 0 || e.value.isCompleted) return false;
            final prev = _quizData!.parts[e.key - 1];
            if (!prev.isCompleted || prev.completedAt == null) return false;
            final completedAt = DateTime.tryParse(prev.completedAt!);
            if (completedAt == null) return false;
            final rem = (_quizData!.sequentialDelaySeconds ?? 0) -
                DateTime.now().difference(completedAt).inSeconds;
            return rem > -3;
          });
      final warningSec = _quizData!.expiryWarningSeconds ?? 0;
      final hasExpiryCountdown = _quizData!.expiresAt != null &&
          !_quizData!.isExpired &&
          warningSec > 0 &&
          (DateTime.tryParse(_quizData!.expiresAt!)
                      ?.difference(DateTime.now())
                      .inSeconds ??
                  999999) <=
              warningSec;
      if (hasRunning || hasSequentialDelay || hasExpiryCountdown) {
        setState(() {});
      }
    });

    if (_quizData != null &&
        _quizData!.requireParticipantName &&
        _quizData!.participantName.trim().isEmpty &&
        mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _showParticipantNameDialog();
        if (mounted && _quizData!.participantName.trim().isEmpty) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  String _formatDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  void _startPart(int partIndex) {
    if (_quizData!.isExpired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Masa berlaku habis. Kuis hanya dapat ditinjau.',
          ),
        ),
      );
      _startReviewPart(partIndex);
      return;
    }
    if (_quizData!.requireParticipantName &&
        _quizData!.participantName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wajib mengisi nama terlebih dahulu sebelum bermain.'),
        ),
      );
      return;
    }
    final part = _quizData!.parts[partIndex];
    var questions = List<QuizQuestion>.from(part.questions);
    if (_quizData!.shuffleQuestions || part.shuffleQuestions) {
      questions.shuffle();
    }
    if (_quizData!.shuffleOptions) {
      questions = questions.map((q) {
        final indices = List<int>.generate(q.options.length, (i) => i);
        indices.shuffle();
        final newOptions = indices.map((i) => q.options[i]).toList();
        final newCorrectIndex = indices.indexOf(q.correctIndex);
        final newOptionExplanations = indices
            .map(
              (i) => i < q.optionExplanations.length
                  ? q.optionExplanations[i]
                  : '',
            )
            .toList();
        return QuizQuestion(
          id: q.id,
          question: q.question,
          options: newOptions,
          correctIndex: newCorrectIndex,
          hint: q.hint,
          explanation: q.explanation,
          wrongExplanation: q.wrongExplanation,
          optionExplanations: newOptionExplanations,
          weight: q.weight,
        );
      }).toList();
    }
    int? initialRemaining;
    if (part.durationSeconds != null && part.durationSeconds! > 0) {
      if (part.startedAt != null && !part.isCompleted) {
        final parsedStart = DateTime.tryParse(part.startedAt!);
        if (parsedStart != null) {
          final elapsed = DateTime.now().difference(parsedStart).inSeconds;
          final remaining = part.durationSeconds! - elapsed;
          if (remaining <= 0) {
            setState(() {
              _activePartIndex = partIndex;
              _activeQuestions = questions;
              _currentQuestionIndex = 0;
              _selectedOptionIndex = null;
              _answeredOptions.clear();
              _showHint = false;
              _partScore = 0;
              _partFinished = false;
              _isReviewMode = false;
            });
            _finishPart(timedOut: true);
            return;
          }
          initialRemaining = remaining;
        }
      } else {
        part.startedAt = DateTime.now().toIso8601String();
        part.isCompleted = false;
        part.lastScore = null;
        part.completedAt = null;
        part.lastAnswers = {};
        _fileService.saveQuiz(
          _quizData!,
          password: widget.encryptionPassword,
        );
      }
    } else if (part.isCompleted) {
      part.isCompleted = false;
      part.lastScore = null;
      part.completedAt = null;
      part.lastAnswers = {};
      _fileService.saveQuiz(
        _quizData!,
        password: widget.encryptionPassword,
      );
    }

    setState(() {
      _activePartIndex = partIndex;
      _activeQuestions = questions;
      _currentQuestionIndex = 0;
      _selectedOptionIndex = null;
      _answeredOptions.clear();
      _showHint = false;
      _partScore = 0;
      _partFinished = false;
      _isReviewMode = false;
    });
    _startPartTimer(
      part.durationSeconds,
      initialRemainingSeconds: initialRemaining,
    );
  }

  void _startPartTimer(int? durationSeconds, {int? initialRemainingSeconds}) {
    _partTimer?.cancel();
    _partTimer = null;
    if (durationSeconds == null || durationSeconds <= 0) return;
    _totalPartSeconds = durationSeconds;
    _remainingSeconds = initialRemainingSeconds ?? durationSeconds;
    _partTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _partTimer = null;
        _finishPart(timedOut: true);
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  Future<void> _finishPart({bool timedOut = false}) async {
    _partTimer?.cancel();
    _partTimer = null;
    if (_activePartIndex == null || _quizData == null) return;
    final part = _quizData!.parts[_activePartIndex!];
    int computedScore = 0;
    _answeredOptions.forEach((qIdx, optIdx) {
      if (qIdx >= 0 &&
          qIdx < _activeQuestions.length &&
          optIdx == _activeQuestions[qIdx].correctIndex) {
        computedScore += _activeQuestions[qIdx].weight;
      }
    });
    _partScore = computedScore;
    part.isCompleted = true;
    // Pertahankan part.startedAt agar riwayat waktu mulai tetap tercatat di laporan.
    part.completedAt = DateTime.now().toIso8601String();
    part.lastScore = _partScore;
    final originalById = {for (final q in part.questions) q.id: q};
    part.lastAnswers = {
      for (int i = 0; i < _activeQuestions.length; i++)
        if (_answeredOptions.containsKey(i))
          _activeQuestions[i].id: () {
            final chosenText =
                _activeQuestions[i].options[_answeredOptions[i]!];
            final origIdx = originalById[_activeQuestions[i].id]
                ?.options
                .indexOf(chosenText);
            return (origIdx != null && origIdx >= 0)
                ? origIdx
                : _answeredOptions[i]!;
          }(),
    };
    await _fileService.saveQuiz(
      _quizData!,
      password: widget.encryptionPassword,
    );
    if (!mounted) return;
    setState(() {
      _partFinished = true;
    });
    if (timedOut) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waktu pengerjaan habis!'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  int _calculateGrade(int score, int total) {
    if (total <= 0) return 0;
    return ((score / total) * 100).round().clamp(0, 100);
  }

  Color _getScoreColor(int score, int total) {
    if (total <= 0) return Colors.green;
    final ratio = (score / total).clamp(0.0, 1.0);
    if (ratio >= 0.5) {
      return Color.lerp(Colors.orange, Colors.green, (ratio - 0.5) * 2) ??
          Colors.green;
    }
    return Color.lerp(Colors.red, Colors.orange, ratio * 2) ?? Colors.red;
  }

  Color _getSmoothTimerColor() {
    if (_totalPartSeconds <= 0) return Colors.green;
    final progress = (_remainingSeconds / _totalPartSeconds).clamp(0.0, 1.0);
    if (progress >= 0.5) {
      return Color.lerp(Colors.orange, Colors.green, (progress - 0.5) * 2) ??
          Colors.green;
    }
    return Color.lerp(Colors.redAccent, Colors.orange, progress * 2) ??
        Colors.redAccent;
  }

  String _formatRemainingTime(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _startReviewPart(int partIndex) {
    if (_quizData!.isReviewLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tinjauan belum dapat dibuka. Tersedia pada ${_formatDateTime(_quizData!.reviewAvailableAt!)}.',
          ),
        ),
      );
      return;
    }
    final part = _quizData!.parts[partIndex];
    if (part.questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bagian ini belum memiliki soal.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final restoredAnswers = <int, int>{};
    for (int i = 0; i < part.questions.length; i++) {
      final ans = part.lastAnswers[part.questions[i].id];
      if (ans != null) {
        restoredAnswers[i] = ans;
      }
    }

    setState(() {
      _activePartIndex = partIndex;
      _activeQuestions = List<QuizQuestion>.from(part.questions);
      _currentQuestionIndex = 0;
      _answeredOptions
        ..clear()
        ..addAll(restoredAnswers);
      _selectedOptionIndex = _answeredOptions[0];
      _showHint = false;
      _partScore = part.lastScore ?? 0;
      _partFinished = false;
      _isReviewMode = true;
    });
  }

  void _selectOption(int optionIndex) {
    if (_isReviewMode || _selectedOptionIndex != null) return;
    final question = _activeQuestions[_currentQuestionIndex];
    final isCorrect = optionIndex == question.correctIndex;

    setState(() {
      _selectedOptionIndex = optionIndex;
      _answeredOptions[_currentQuestionIndex] = optionIndex;
      if (isCorrect) {
        _partScore += question.weight;
        _lastAddedScore = question.weight;
        _scoreAnimKey++;
      } else {
        _lastAddedScore = 0;
      }
    });
  }

  Future<void> _nextQuestion() async {
    final part = _quizData!.parts[_activePartIndex!];
    if (_currentQuestionIndex < _activeQuestions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
        _selectedOptionIndex = _answeredOptions[_currentQuestionIndex];
        _showHint = false;
      });
    } else if (_isReviewMode) {
      setState(() {
        _activePartIndex = null;
        _isReviewMode = false;
      });
    } else {
      await _finishPart();
    }
  }

  Widget _buildColoredDateTime({
    required String prefix,
    required String iso,
    Color prefixColor = Colors.green,
    Color separatorColor = Colors.grey,
  }) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) {
      return Text(
        '$prefix$iso',
        style: TextStyle(fontSize: 12, color: prefixColor),
      );
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        children: [
          TextSpan(
            text: prefix,
            style: TextStyle(color: prefixColor),
          ),
          TextSpan(
            text: two(dt.day),
            style: const TextStyle(color: Colors.lightBlueAccent),
          ),
          TextSpan(
            text: '/',
            style: TextStyle(color: separatorColor),
          ),
          TextSpan(
            text: two(dt.month),
            style: const TextStyle(color: Colors.purpleAccent),
          ),
          TextSpan(
            text: '/',
            style: TextStyle(color: separatorColor),
          ),
          TextSpan(
            text: '${dt.year}',
            style: const TextStyle(color: Colors.tealAccent),
          ),
          const TextSpan(text: ' '),
          TextSpan(
            text: '${two(dt.hour)}:${two(dt.minute)}',
            style: const TextStyle(color: Colors.amberAccent),
          ),
        ],
      ),
    );
  }

  Widget _buildColoredCompletedDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) {
      return Text(
        'Selesai: $iso',
        style: const TextStyle(fontSize: 12, color: Colors.green),
      );
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        children: [
          const TextSpan(
            text: 'Selesai: ',
            style: TextStyle(color: Colors.green),
          ),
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

  void _backToParts() {
    setState(() {
      _activePartIndex = null;
      _partFinished = false;
    });
  }

  Future<void> _showParticipantNameDialog() async {
    if (_quizData == null) return;
    final hasExistingName = _quizData!.participantName.trim().isNotEmpty;
    if (hasExistingName) {
      final res = await QuizPasswordDialog.show(
        context,
        title: 'Verifikasi Ubah Nama',
        fileName: '${widget.quizItem.id}.json',
        confirmLabel: 'Lanjutkan',
        showRememberCheckbox: false,
        onVerifyPassword: (pwd) =>
            _fileService.verifyQuizPassword(widget.quizItem.id, pwd),
      );
      if (res == null || !mounted) return;
    }

    final nameCtrl = TextEditingController(
      text: _quizData!.participantName,
    );
    final formKey = GlobalKey<FormState>();

    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        title: Row(
          children: [
            const Icon(Icons.badge_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Text(hasExistingName ? 'Ubah Nama Peserta' : 'Tambah Nama Peserta'),
          ],
        ),
        titleColor: Colors.white,
        themeColor: _themeColor,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: Colors.amber.shade800,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Nama hanya dapat diisi sekali tanpa password. Untuk mengubah nama di kemudian hari, diperlukan verifikasi password seperti pada Verifikasi Edit Quiz.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama Peserta',
                    hintText: 'Masukkan nama Anda',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Nama tidak boleh kosong';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(ctx, nameCtrl.text.trim());
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );

    if (newName == null || !mounted) return;
    setState(() {
      _quizData!.participantName = newName;
    });
    await _fileService.saveQuiz(
      _quizData!,
      password: widget.encryptionPassword,
    );
  }

  Future<void> _confirmExitPart() async {
    if (_partFinished) {
      _backToParts();
      return;
    }
    if (_isReviewMode) {
      final confirmed = await ConfirmDialog.show(
        context: context,
        title: 'Keluar dari Tinjau Ulang?',
        message:
            'Peringatan: Anda sedang berada di halaman tinjau ulang. Yakin ingin kembali ke daftar bagian kuis?',
        confirmText: 'Keluar',
        themeColor: Colors.amber.shade700,
      );
      if (confirmed && mounted) {
        _backToParts();
      }
      return;
    }
    final activePart = _quizData!.parts[_activePartIndex!];
    final hasTimer =
        activePart.durationSeconds != null && activePart.durationSeconds! > 0;
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Keluar dari Bagian Kuis?',
      message: hasTimer
          ? 'Yakin ingin kembali ke daftar bagian kuis? Progres jawaban pada bagian ini tidak akan disimpan, dan waktu pengerjaan akan terus berjalan di latar belakang.'
          : 'Yakin ingin kembali ke daftar bagian kuis? Progres jawaban pada bagian ini tidak akan disimpan.',
      confirmText: 'Keluar',
    );
    if (confirmed && mounted) {
      _backToParts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPlayingPart = _activePartIndex != null;
    return PopScope(
      canPop: !isPlayingPart,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isPlayingPart) {
          _confirmExitPart();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _activePartIndex == null
                ? widget.quizItem.title
                : _quizData!.parts[_activePartIndex!].title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _themeColor,
          foregroundColor: Colors.white,
          leading: _activePartIndex != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _confirmExitPart,
                )
              : null,
          actions: [
            if (_activePartIndex == null && _quizData != null)
              IconButton(
                icon: const Icon(Icons.badge_outlined),
                tooltip: 'Nama Peserta',
                onPressed: _showParticipantNameDialog,
              ),
            if (_activePartIndex != null &&
                !_partFinished &&
                !_isReviewMode &&
                _partTimer != null)
              Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeInOut,
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getSmoothTimerColor(),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatRemainingTime(_remainingSeconds),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_activePartIndex == null && _quizData != null)
                    IconButton(
                    icon: const Icon(Icons.tune, size: 20),
                    tooltip: 'Edit Kuis',
                    onPressed: () async {
                      String? editPassword;
                      final isEncrypted = await _fileService.isQuizEncrypted(
                        widget.quizItem.id,
                      );
                      if (isEncrypted) {
                        final savedEditPwd = await _fileService
                            .getSavedEditPassword(widget.quizItem.id);
                        if (savedEditPwd != null &&
                            savedEditPwd.isNotEmpty &&
                            await _fileService.verifyQuizPassword(
                                widget.quizItem.id, savedEditPwd)) {
                          editPassword = savedEditPwd;
                        } else {
                          if (savedEditPwd != null) {
                            await _fileService
                                .clearSavedEditPassword(widget.quizItem.id);
                          }
                          if (!context.mounted) return;
                          final res = await QuizPasswordDialog.show(
                            context,
                            title: 'Verifikasi Edit Quiz',
                            fileName: '${widget.quizItem.id}.json',
                            confirmLabel: 'Buka Editor',
                            showRememberCheckbox: true,
                            onVerifyPassword: (pwd) =>
                                _fileService.verifyQuizPassword(
                              widget.quizItem.id,
                              pwd,
                            ),
                          );
                          if (res == null) return;
                          if (res.remember) {
                            await _fileService.saveEditPassword(
                                widget.quizItem.id, res.password);
                          }
                          editPassword = res.password;
                        }
                      }
                      if (!context.mounted) return;
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => MyQuizEditScreen(
                            quizItem: widget.quizItem,
                            encryptionPassword: editPassword,
                          ),
                        ),
                      );
                      if (mounted) {
                        _loadQuiz();
                      }
                    },
                  ),
                ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _activePartIndex == null
                ? _buildOverview()
                : _partFinished
                    ? _buildPartSummary()
                    : _buildQuestionView(),
      ),
    );
  }

  String _formatDurationLabel(Duration d) {
    final totalSec = d.inSeconds < 0 ? 0 : d.inSeconds;
    final days = totalSec ~/ 86400;
    final h = (totalSec % 86400) ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    if (days > 0) return '$days hari $h jam $m menit $s detik';
    if (h > 0) return '$h jam $m menit $s detik';
    if (m > 0) return '$m menit $s detik';
    return '$s detik';
  }

  Future<void> _showUserReportDialog(QuizData quiz) async {
    final completedParts = quiz.parts.where((p) => p.isCompleted).toList();
    int earnedPoints = 0;
    int totalPoints = 0;
    int completedTotalPoints = 0;
    DateTime? firstStart;
    DateTime? lastEnd;

    for (final part in quiz.parts) {
      totalPoints += part.totalWeight;
      if (part.startedAt != null) {
        final sDt = DateTime.tryParse(part.startedAt!);
        if (sDt != null && (firstStart == null || sDt.isBefore(firstStart))) {
          firstStart = sDt;
        }
      }
      if (part.completedAt != null) {
        final eDt = DateTime.tryParse(part.completedAt!);
        if (eDt != null) {
          if (lastEnd == null || eDt.isAfter(lastEnd)) {
            lastEnd = eDt;
          }
          if (firstStart == null || eDt.isBefore(firstStart)) {
            firstStart = eDt;
          }
        }
      }
      if (part.isCompleted) {
        earnedPoints += part.lastScore ?? 0;
        completedTotalPoints += part.totalWeight;
      }
    }
    final gradeValue = _calculateGrade(earnedPoints, completedTotalPoints);
    final gradeColor = _getScoreColor(earnedPoints, completedTotalPoints);
    final totalDuration = (firstStart != null && lastEnd != null)
        ? lastEnd.difference(firstStart)
        : null;

    final qrKey = GlobalKey();
    final qrPayload = jsonEncode({
      'quiz': quiz.title,
      'nama': quiz.participantName.isEmpty ? '-' : quiz.participantName,
      'selesai': '${completedParts.length}/${quiz.parts.length}',
      'poin': '$earnedPoints/$totalPoints',
      'nilai': gradeValue,
      if (firstStart != null) 'mulai': _formatDateTime(firstStart.toIso8601String()),
      if (lastEnd != null) 'akhir': _formatDateTime(lastEnd.toIso8601String()),
      if (totalDuration != null) 'durasi': _formatDurationLabel(totalDuration),
      'bagian': quiz.parts
          .map((p) => {
                'judul': p.title,
                'status': p.isCompleted ? 'Selesai' : 'Belum',
                'poin': '${p.lastScore ?? 0}/${p.totalWeight}',
                if (p.startedAt != null) 'mulai': _formatDateTime(p.startedAt!),
                if (p.completedAt != null) 'selesai': _formatDateTime(p.completedAt!),
              })
          .toList(),
    });

    final clipboardBuffer = StringBuffer()
      ..writeln('=== LAPORAN HASIL KUIS ===')
      ..writeln('Judul: ${quiz.title}')
      ..writeln(
        'Nama Peserta: ${quiz.participantName.isEmpty ? '-' : quiz.participantName}',
      )
      ..writeln('Bagian Selesai: ${completedParts.length} / ${quiz.parts.length}')
      ..writeln('Total Poin: $earnedPoints / $totalPoints')
      ..writeln('Nilai Akhir: $gradeValue / 100');
    if (firstStart != null) {
      clipboardBuffer.writeln(
        'Waktu Mulai: ${_formatDateTime(firstStart.toIso8601String())}',
      );
    }
    if (lastEnd != null) {
      clipboardBuffer.writeln(
        'Waktu Selesai: ${_formatDateTime(lastEnd.toIso8601String())}',
      );
    }
    if (totalDuration != null) {
      clipboardBuffer.writeln(
        'Total Durasi: ${_formatDurationLabel(totalDuration)}',
      );
    }
    clipboardBuffer.writeln('\n--- Rincian Per Bagian ---');
    for (final p in quiz.parts) {
      clipboardBuffer.writeln(
        '• ${p.title}: ${p.isCompleted ? '${p.lastScore ?? 0}/${p.totalWeight} (Selesai)' : 'Belum'}',
      );
      if (p.startedAt != null) {
        clipboardBuffer.writeln('  Mulai: ${_formatDateTime(p.startedAt!)}');
      }
      if (p.completedAt != null) {
        clipboardBuffer.writeln('  Selesai: ${_formatDateTime(p.completedAt!)}');
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => BasePopupDialog(
        title: const Row(
          children: [
            Icon(Icons.assessment_outlined, color: Colors.white),
            SizedBox(width: 8),
            Text('Laporan & QR Hasil Kuis'),
          ],
        ),
        titleColor: Colors.white,
        themeColor: _themeColor,
        content: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final boundary = qrKey.currentContext?.findRenderObject()
                        as RenderRepaintBoundary?;
                    if (boundary == null) return;
                    final image = await boundary.toImage(pixelRatio: 3.0);
                    final byteData =
                        await image.toByteData(format: ui.ImageByteFormat.png);
                    if (byteData == null || !ctx.mounted) return;
                    final tempDir = await getTemporaryDirectory();
                    final tempFile = File('${tempDir.path}/qr_${quiz.id}.png');
                    await tempFile.writeAsBytes(byteData.buffer.asUint8List());
                    if (!ctx.mounted) return;
                    await MultimediaImageDialog.show(ctx, tempFile);
                  },
                  child: RepaintBoundary(
                    key: qrKey,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: QrImageView(
                        data: qrPayload,
                        version: QrVersions.auto,
                        size: 160,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _themeColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quiz.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Nama Peserta: ${quiz.participantName.isEmpty ? '-' : quiz.participantName}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      'Bagian Selesai: ${completedParts.length} / ${quiz.parts.length}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      'Total Poin: $earnedPoints / $totalPoints',
                      style: const TextStyle(fontSize: 13),
                    ),
                    if (firstStart != null)
                      Text(
                        'Mulai Keseluruhan: ${_formatDateTime(firstStart.toIso8601String())}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    if (lastEnd != null)
                      Text(
                        'Akhir Keseluruhan: ${_formatDateTime(lastEnd.toIso8601String())}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    if (totalDuration != null)
                      Text(
                        'Lama Waktu: ${_formatDurationLabel(totalDuration)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Nilai Akhir: $gradeValue / 100',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: gradeColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Rincian Per Bagian',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ...quiz.parts.map((part) {
                final partScore = part.lastScore ?? 0;
                final partTotal = part.totalWeight;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            part.isCompleted
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 16,
                            color: part.isCompleted ? Colors.green : Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              part.title,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            part.isCompleted
                                ? '$partScore / $partTotal'
                                : 'Belum',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: part.isCompleted
                                  ? _getScoreColor(partScore, partTotal)
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      if (part.startedAt != null || part.completedAt != null) ...[
                        const SizedBox(height: 4),
                        if (part.startedAt != null)
                          Text(
                            'Mulai: ${_formatDateTime(part.startedAt!)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        if (part.completedAt != null)
                          Text(
                            'Selesai: ${_formatDateTime(part.completedAt!)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Salin', style: TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: clipboardBuffer.toString()),
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Laporan berhasil disalin ke clipboard'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: const Text('QR', style: TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () async {
                        final boundary = qrKey.currentContext?.findRenderObject()
                            as RenderRepaintBoundary?;
                        if (boundary == null) return;
                        final image = await boundary.toImage(pixelRatio: 3.0);
                        final byteData = await image.toByteData(
                            format: ui.ImageByteFormat.png);
                        if (byteData == null) return;
                        final tempDir = await getTemporaryDirectory();
                        final tempFile =
                            File('${tempDir.path}/qr_${quiz.id}.png');
                        await tempFile
                            .writeAsBytes(byteData.buffer.asUint8List());
                        await SharePlus.instance.share(
                          ShareParams(
                            files: [XFile(tempFile.path)],
                            text: 'Laporan Kuis: ${quiz.title}',
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Builder(
                      builder: (btnCtx) => OutlinedButton.icon(
                        icon: const Icon(Icons.description_outlined, size: 16),
                        label: const Text('.md/.txt',
                            style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: () async {
                          final overlay = Overlay.of(btnCtx)
                              .context
                              .findRenderObject() as RenderBox;
                          final box = btnCtx.findRenderObject() as RenderBox;
                          final offset = box.localToGlobal(
                            Offset.zero,
                            ancestor: overlay,
                          );
                          final ext = await showMenu<String>(
                            context: btnCtx,
                            position: RelativeRect.fromRect(
                              Rect.fromLTWH(
                                offset.dx,
                                offset.dy,
                                box.size.width,
                                box.size.height,
                              ),
                              Offset.zero & overlay.size,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            items: AppPopupMenuHelper.buildEntries<String>(
                              [
                                const AppPopupMenuItemData<String>(
                                  value: 'md',
                                  label: 'Markdown (.md)',
                                  icon: Icons.code_rounded,
                                  color: Colors.indigo,
                                ),
                                const AppPopupMenuItemData<String>(
                                  value: 'txt',
                                  label: 'Teks Biasa (.txt)',
                                  icon: Icons.text_snippet_outlined,
                                  color: Colors.teal,
                                ),
                              ],
                            ),
                          );
                          if (ext == null) return;
                          final tempDir = await getTemporaryDirectory();
                          final tempFile = File(
                            '${tempDir.path}/laporan_${quiz.id}.$ext',
                          );
                          await tempFile
                              .writeAsString(clipboardBuffer.toString());
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [XFile(tempFile.path)],
                              text: 'Laporan Kuis: ${quiz.title}',
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Tutup'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyAiEvaluationPrompt(QuizData quiz) async {
    final completedParts = quiz.parts.where((p) => p.isCompleted).toList();
    if (completedParts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada bagian yang diselesaikan untuk disalin sebagai prompt.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final selectedIds = completedParts.map((p) => p.id).toSet();
    final chosenParts = await showDialog<List<QuizPart>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final allSelected = selectedIds.length == completedParts.length;
          return BasePopupDialog(
            themeColor: _themeColor,
            titleColor: Colors.white,
            title: const Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pilih Bagian untuk Prompt AI',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${selectedIds.length} / ${completedParts.length} bagian dipilih',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setDialogState(() {
                              if (allSelected) {
                                selectedIds.clear();
                              } else {
                                selectedIds.addAll(
                                  completedParts.map((p) => p.id),
                                );
                              }
                            });
                          },
                          child: Text(
                            allSelected ? 'Batal Semua' : 'Pilih Semua',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: completedParts.length,
                      itemBuilder: (context, index) {
                        final part = completedParts[index];
                        final isChecked = selectedIds.contains(part.id);
                        return CheckboxListTile(
                          value: isChecked,
                          activeColor: _themeColor,
                          title: Text(
                            part.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Poin: ${part.lastScore ?? 0} / ${part.totalWeight}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onChanged: (val) {
                            setDialogState(() {
                              if (val == true) {
                                selectedIds.add(part.id);
                              } else {
                                selectedIds.remove(part.id);
                              }
                            });
                          },
                        );
                      },
                    ),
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
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Salin Prompt'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: selectedIds.isEmpty
                        ? null
                        : () {
                            final result = completedParts
                                .where((p) => selectedIds.contains(p.id))
                                .toList();
                            Navigator.pop(ctx, result);
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (chosenParts == null || chosenParts.isEmpty || !mounted) return;

    int earnedFromCompleted = 0;
    int totalFromCompleted = 0;
    for (final part in chosenParts) {
      totalFromCompleted += part.totalWeight;
      earnedFromCompleted += part.lastScore ?? 0;
    }

    final buffer = StringBuffer();
    buffer.writeln(
      'Halo AI, saya baru saja menyelesaikan kuis berjudul "${quiz.title}".',
    );
    buffer.writeln(
      'Ringkasan: ${chosenParts.length} dari ${quiz.parts.length} bagian dipilih untuk dievaluasi.',
    );
    buffer.writeln(
      'Total Poin (dari bagian yang dipilih): $earnedFromCompleted / $totalFromCompleted',
    );
    buffer.writeln();
    buffer.writeln(
      'Berikut adalah daftar soal dari bagian yang sudah saya selesaikan beserta kunci jawaban benarnya:',
    );
    buffer.writeln();

    for (final part in chosenParts) {
      buffer.writeln(
        '=== ${part.title} (Poin: ${part.lastScore ?? 0} / ${part.totalWeight}) ===',
      );
      for (int i = 0; i < part.questions.length; i++) {
        final q = part.questions[i];
        buffer.writeln('${i + 1}. ${q.question}');
        final correctOpt =
            (q.correctIndex >= 0 && q.correctIndex < q.options.length)
                ? q.options[q.correctIndex]
                : '-';
        buffer.writeln('   Jawaban Benar: $correctOpt');
      }
      buffer.writeln();
    }

    buffer.writeln('--- INSTRUKSI UNTUK AI ---');
    buffer.writeln(
      'Tolong analisa hasil kuis saya di atas dan berikan evaluasi yang lengkap, terstruktur, dan mendalam:',
    );
    buffer.writeln(
      '1. Analisa tingkat pemahaman saya berdasarkan poin yang diperoleh pada tiap bagian.',
    );
    buffer.writeln(
      '2. Evaluasi topik-topik penting dari soal-soal di atas dan jelaskan konsep kuncinya.',
    );
    buffer.writeln(
      '3. Identifikasi hal-hal yang perlu diperbaiki, diperdalam, dan dikembangkan agar penguasaan materi lebih maksimal.',
    );
    buffer.writeln(
      '4. Berikan rekomendasi langkah belajar selanjutnya, ringkasan poin penting, serta tips praktis untuk meningkatkan skor.',
    );

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Prompt evaluasi AI berhasil disalin ke clipboard!'),
        backgroundColor: _themeColor,
      ),
    );
  }

  Widget _buildOverview() {
    final quiz = _quizData!;
    final completedCount = quiz.parts.where((p) => p.isCompleted).length;
    final isAllCompleted =
        quiz.parts.isNotEmpty && completedCount == quiz.parts.length;

    int earnedPoints = 0;
    int totalPoints = 0;
    int completedTotalPoints = 0;
    for (final part in quiz.parts) {
      totalPoints += part.totalWeight;
      if (part.isCompleted) {
        earnedPoints += part.lastScore ?? 0;
        completedTotalPoints += part.totalWeight;
      }
    }
    final isPerfectScore = totalPoints > 0 && earnedPoints == totalPoints;
    final gradeValue = _calculateGrade(earnedPoints, completedTotalPoints);
    final gradeColor = _getScoreColor(earnedPoints, completedTotalPoints);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isAllCompleted
                  ? [Colors.green.shade600, Colors.teal.shade500]
                  : [_themeColor, Colors.indigo.shade400],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: (isAllCompleted ? Colors.green : _themeColor)
                    .withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (isAllCompleted) ...[
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: Colors.amberAccent,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      quiz.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildColoredDateTime(
                prefix: 'Dibuat: ',
                iso: quiz.createdAt,
                prefixColor: Colors.white70,
                separatorColor: Colors.white54,
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: quiz.parts.isEmpty ? 0 : completedCount / quiz.parts.length,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isAllCompleted ? Colors.lightGreenAccent : Colors.amberAccent,
                ),
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.2),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: quiz.participantName.trim().isEmpty
                    ? const SizedBox.shrink()
                    : TweenAnimationBuilder<double>(
                        key: ValueKey(quiz.participantName),
                        tween: Tween(begin: 0.94, end: 1.0),
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeOutBack,
                        builder: (context, scale, child) => Transform.scale(
                          scale: scale,
                          alignment: Alignment.centerLeft,
                          child: child,
                        ),
                        child: Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.badge_rounded,
                                color: Colors.amberAccent,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  quiz.participantName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAllCompleted
                              ? Icons.check_circle_rounded
                              : Icons.playlist_add_check_rounded,
                          color: isAllCompleted
                              ? Colors.lightGreenAccent
                              : Colors.cyanAccent,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$completedCount / ${quiz.parts.length} Bagian Selesai',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: gradeColor.withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.stars_rounded,
                          color: isPerfectScore
                              ? Colors.amberAccent
                              : Colors.orangeAccent,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Poin: $earnedPoints / $totalPoints  •  Nilai: $gradeValue',
                          style: TextStyle(
                            color: gradeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => _copyAiEvaluationPrompt(quiz),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Colors.amberAccent,
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Salin Prompt AI',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _showUserReportDialog(quiz),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_2_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Laporan & QR',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (!quiz.isExpired && quiz.expiresAt != null) ...[
                Builder(
                  builder: (context) {
                    final expDt = DateTime.tryParse(quiz.expiresAt!);
                    if (expDt == null) return const SizedBox.shrink();
                    final remSec = expDt.difference(DateTime.now()).inSeconds;
                    final warningSec = quiz.expiryWarningSeconds ?? 0;
                    if (warningSec <= 0 || remSec <= 0 || remSec > warningSec) {
                      return const SizedBox.shrink();
                    }
                    final mins = (remSec ~/ 60).toString().padLeft(2, '0');
                    final secs = (remSec % 60).toString().padLeft(2, '0');
                    return TweenAnimationBuilder<double>(
                      key: ValueKey(remSec),
                      tween: Tween(begin: 0.96, end: 1.0),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOut,
                      builder: (context, scale, child) => Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade900.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.redAccent.withValues(alpha: 0.85),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              color: Colors.redAccent,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Perhatian! Masa berlaku kuis akan habis dalam $mins:$secs',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (quiz.reviewAvailableAt != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (quiz.isReviewLocked
                              ? Colors.amberAccent
                              : Colors.lightGreenAccent)
                          .withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        quiz.isReviewLocked
                            ? Icons.lock_clock_outlined
                            : Icons.visibility_outlined,
                        color: quiz.isReviewLocked
                            ? Colors.amberAccent
                            : Colors.lightGreenAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          quiz.isReviewLocked
                              ? 'Tinjauan dibuka pada: ${_formatDateTime(quiz.reviewAvailableAt!)}'
                              : 'Tinjauan telah dibuka (${_formatDateTime(quiz.reviewAvailableAt!)})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (quiz.isExpired) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.shade900.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_busy_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Masa berlaku kuis telah habis pada ${_formatDateTime(quiz.expiresAt!)}. Semua bagian hanya dapat ditinjau.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isAllCompleted) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.lightGreenAccent.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isPerfectScore
                            ? Icons.workspace_premium_rounded
                            : Icons.celebration_rounded,
                        color: Colors.amberAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isPerfectScore
                              ? '🏆 Luar Biasa! Semua bagian selesai dengan skor sempurna!'
                              : '🎉 Hebat! Semua bagian kuis telah selesai dikerjakan!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              ...() {
                final List<Widget> statusWidgets = [];
                for (final p in _quizData!.parts) {
                  if (p.startedAt != null &&
                      !p.isCompleted &&
                      p.durationSeconds != null &&
                      p.durationSeconds! > 0) {
                    final start = DateTime.tryParse(p.startedAt!);
                    if (start != null) {
                      final rem = p.durationSeconds! -
                          DateTime.now().difference(start).inSeconds;
                      if (rem > 0) {
                        statusWidgets.add(
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: ((() {
                                  final dur = p.durationSeconds ?? 1;
                                  final prog = (rem / dur).clamp(0.0, 1.0);
                                  if (prog >= 0.5) {
                                    return Color.lerp(Colors.orange,
                                            Colors.green, (prog - 0.5) * 2) ??
                                        Colors.green;
                                  }
                                  return Color.lerp(
                                          Colors.red, Colors.orange, prog * 2) ??
                                      Colors.red;
                                })())
                                    .withValues(alpha: 0.8),
                              ),
                            ),
                            child: Builder(
                              builder: (context) {
                                final dur = p.durationSeconds ?? 1;
                                final prog = (rem / dur).clamp(0.0, 1.0);
                                final timerColor = prog >= 0.5
                                    ? (Color.lerp(Colors.orange, Colors.green,
                                            (prog - 0.5) * 2) ??
                                        Colors.green)
                                    : (Color.lerp(Colors.red, Colors.orange,
                                            prog * 2) ??
                                        Colors.red);
                                return Row(
                                  children: [
                                    Icon(
                                      Icons.timer_outlined,
                                      color: timerColor,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: 'Sedang berjalan: ${p.title} ',
                                            ),
                                            TextSpan(
                                              text:
                                                  '(sisa ${_formatRemainingTime(rem)})',
                                              style: TextStyle(
                                                color: timerColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        );
                      } else {
                        _expiredNoticePartIds.add(p.id);
                      }
                    }
                  }

                  if (_expiredNoticePartIds.contains(p.id) &&
                      !_dismissedExpiredPartIds.contains(p.id)) {
                    statusWidgets.add(
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.red.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_off_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Waktu habis: ${p.title}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _dismissedExpiredPartIds.add(p.id);
                                });
                              },
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                }
                return statusWidgets;
              }(),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Pilih Bagian Kuis',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ...List.generate(quiz.parts.length, (index) {
          final part = quiz.parts[index];
          final isLockedBySequence =
              (_quizData?.unlockPartsSequentially ?? false) &&
                  index > 0 &&
                  !quiz.parts[index - 1].isCompleted;
          int? delayRemaining;
          final delaySec = _quizData?.sequentialDelaySeconds ?? 0;
          if (!isLockedBySequence &&
              (_quizData?.unlockPartsSequentially ?? false) &&
              index > 0 &&
              !part.isCompleted &&
              delaySec > 0) {
            final prevPart = quiz.parts[index - 1];
            if (prevPart.completedAt != null) {
              final completedAt = DateTime.tryParse(prevPart.completedAt!);
              if (completedAt != null) {
                final elapsed =
                    DateTime.now().difference(completedAt).inSeconds;
                final rem = delaySec - elapsed;
                if (rem > -3) {
                  delayRemaining = rem;
                }
              }
            }
          }
          final isWaitingDelay = delayRemaining != null && delayRemaining > 0;
          final isDelayGreenHold =
              delayRemaining != null && delayRemaining <= 0;
          final Color? delayButtonColor = isWaitingDelay
              ? Color.lerp(
                  Colors.green,
                  Colors.redAccent,
                  (delayRemaining / delaySec).clamp(0.0, 1.0),
                )
              : (isDelayGreenHold ? Colors.green : null);
          final isPartInProgress = !part.isCompleted &&
              part.startedAt != null &&
              part.durationSeconds != null &&
              part.durationSeconds! > 0 &&
              (DateTime.tryParse(part.startedAt!) != null &&
                  part.durationSeconds! -
                          DateTime.now()
                              .difference(DateTime.parse(part.startedAt!))
                              .inSeconds >
                      0);
          final Color? scoreColor =
              (part.isCompleted && part.questions.isNotEmpty)
                  ? _getScoreColor(part.lastScore ?? 0, part.totalWeight)
                  : null;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: scoreColor != null
                  ? BorderSide(color: scoreColor, width: 1.5)
                  : BorderSide.none,
            ),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: isLockedBySequence
                        ? Colors.grey.withValues(alpha: 0.15)
                        : (scoreColor ?? _themeColor).withValues(alpha: 0.15),
                    child: Icon(
                      isLockedBySequence
                          ? Icons.lock_outline
                          : (part.isCompleted
                              ? Icons.check_circle_rounded
                              : Icons.play_arrow_rounded),
                      color: isLockedBySequence
                          ? Colors.grey.shade600
                          : (scoreColor ?? _themeColor),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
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
                                text: part.durationSeconds != null &&
                                        part.durationSeconds! > 0
                                    ? '⏱ ${_formatRemainingTime(part.durationSeconds!)}'
                                    : 'Tanpa batas waktu',
                                style: TextStyle(
                                  color: part.durationSeconds != null &&
                                          part.durationSeconds! > 0
                                      ? Colors.amber.shade800
                                      : Colors.grey.shade600,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (part.isCompleted && part.completedAt != null) ...[
                          const SizedBox(height: 4),
                          _buildColoredCompletedDateTime(part.completedAt!),
                          const SizedBox(height: 2),
                          Text(
                            'Poin: ${part.lastScore ?? 0} / ${part.totalWeight}  •  Nilai: ${_calculateGrade(part.lastScore ?? 0, part.totalWeight)}',
                            style: TextStyle(
                              color: _getScoreColor(
                                  part.lastScore ?? 0, part.totalWeight),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Builder(
                    builder: (btnContext) => ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ((quiz.isExpired ||
                                    (part.isCompleted &&
                                        !_quizData!.allowRetryPart)) &&
                                quiz.isReviewLocked)
                            ? Colors.grey.shade500
                            : quiz.isExpired
                                ? Colors.green.shade600
                                : isLockedBySequence
                            ? Colors.grey.shade400
                            : (delayButtonColor ??
                                (part.isCompleted
                                    ? Colors.teal
                                    : (isPartInProgress
                                        ? Colors.amber.shade700
                                        : _themeColor))),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        if (quiz.isExpired) {
                          _startReviewPart(index);
                          return;
                        }
                        if (isLockedBySequence) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Selesaikan bagian sebelumnya terlebih dahulu.',
                              ),
                            ),
                          );
                          return;
                        }
                        if (isWaitingDelay) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Tunggu jedah waktu selesai (${_formatRemainingTime(delayRemaining!)}).',
                              ),
                            ),
                          );
                          return;
                        }
                        if (!part.isCompleted) {
                          _startPart(index);
                          return;
                        }
                        if (!_quizData!.allowRetryPart) {
                          _startReviewPart(index);
                          return;
                        }
                        final renderBox =
                            btnContext.findRenderObject() as RenderBox?;
                        final overlay = Overlay.of(btnContext)
                            .context
                            .findRenderObject() as RenderBox?;
                      final position = (renderBox != null && overlay != null)
                          ? RelativeRect.fromRect(
                              Rect.fromPoints(
                                renderBox.localToGlobal(
                                  Offset.zero,
                                  ancestor: overlay,
                                ),
                                renderBox.localToGlobal(
                                  renderBox.size.bottomRight(Offset.zero),
                                  ancestor: overlay,
                                ),
                              ),
                              Offset.zero & overlay.size,
                            )
                          : const RelativeRect.fromLTRB(100, 100, 16, 100);
                      final selected = await showMenu<String>(
                        context: context,
                        position: position,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        items: AppPopupMenuHelper.buildEntries<String>([
                          if (_quizData!.allowRetryPart)
                            AppPopupMenuItemData<String>(
                              value: 'retry',
                              label: 'Ulangi Bagian',
                              icon: Icons.replay_rounded,
                              color: _themeColor,
                            ),
                          const AppPopupMenuItemData<String>(
                            value: 'review',
                            label: 'Tinjau Ulang',
                            icon: Icons.visibility_outlined,
                            color: Colors.teal,
                          ),
                        ]),
                      );
                      if (selected == 'retry') {
                        if (!mounted) return;
                        final confirmed = await ConfirmDialog.show(
                          context: context,
                          title: 'Ulangi Bagian Kuis?',
                          message:
                              'Peringatan: Mengulangi bagian "${part.title}" akan mereset skor dan riwayat jawaban Anda sebelumnya pada bagian ini. Lanjutkan?',
                          confirmText: 'Ulangi',
                          icon: Icons.warning_amber_rounded,
                        );
                        if (!confirmed || !mounted) return;
                        _startPart(index);
                      } else if (selected == 'review') {
                        _startReviewPart(index);
                      }
                    },
                      child: Text(
                        quiz.isExpired
                            ? 'Tinjau'
                            : (isLockedBySequence
                                ? 'Terkunci'
                                : (isWaitingDelay
                                    ? 'Tunggu ${_formatRemainingTime(delayRemaining!)}'
                                    : (isDelayGreenHold
                                        ? 'Terbuka!'
                                        : (part.isCompleted
                                            ? (_quizData!.allowRetryPart
                                                ? 'Opsi'
                                                : 'Tinjau')
                                            : (isPartInProgress
                                                ? 'Lanjut'
                                                : 'Mulai'))))),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildQuestionView() {
    final question = _activeQuestions[_currentQuestionIndex];
    final hasAnswered = _selectedOptionIndex != null;
    final allAnsweredInPart =
        _answeredOptions.length >= _activeQuestions.length;
    final showFeedback = _isReviewMode ||
        (hasAnswered &&
            (!(_quizData?.showResultAfterAllAnswered ?? false) ||
                allAnsweredInPart));
    final isCorrect =
        showFeedback && _selectedOptionIndex == question.correctIndex;
    final appreciation = isCorrect
        ? _correctAppreciations[_currentQuestionIndex % _correctAppreciations.length]
        : _wrongAppreciations[_currentQuestionIndex % _wrongAppreciations.length];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Soal ${_currentQuestionIndex + 1} dari ${_activeQuestions.length}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            if (!(_quizData?.showResultAfterAllAnswered ?? false))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_lastAddedScore > 0)
                    TweenAnimationBuilder<double>(
                      key: ValueKey(_scoreAnimKey),
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 1200),
                      builder: (context, t, child) {
                        final double opacity;
                        if (t < 0.2) {
                          opacity = t / 0.2;
                        } else if (t < 0.7) {
                          opacity = 1.0;
                        } else {
                          opacity = ((1.0 - t) / 0.3).clamp(0.0, 1.0);
                        }
                        return Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(0, -6 * t),
                            child: child,
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.green.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          '+$_lastAddedScore',
                          style: TextStyle(
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  Chip(
                    avatar: const Icon(Icons.star_rounded,
                        color: Colors.amber, size: 18),
                    label: TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: _partScore),
                      duration: const Duration(milliseconds: 450),
                      builder: (context, val, _) => Text('Skor: $val'),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: List.generate(_activeQuestions.length, (index) {
            final answeredOpt = _answeredOptions[index];
            final isCurrent = index == _currentQuestionIndex;
            Color segmentColor;
            if (answeredOpt == null) {
              segmentColor = _isReviewMode
                  ? Colors.red
                  : (isCurrent
                      ? _themeColor.withValues(alpha: 0.45)
                      : Colors.red.shade300);
            } else if ((_quizData?.showResultAfterAllAnswered ?? false) &&
                !allAnsweredInPart) {
              segmentColor = _themeColor;
            } else if (answeredOpt == _activeQuestions[index].correctIndex) {
              segmentColor = Colors.green;
            } else {
              segmentColor = Colors.red;
            }
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == _activeQuestions.length - 1 ? 0 : 4,
                ),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _currentQuestionIndex = index;
                      _selectedOptionIndex = _answeredOptions[index];
                      _showHint = false;
                    });
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: isCurrent ? 12 : 8,
                    decoration: BoxDecoration(
                      color: segmentColor,
                      borderRadius: BorderRadius.circular(6),
                      border: isCurrent
                          ? Border.all(color: _themeColor, width: 1.5)
                          : null,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.question,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _showHint = !_showHint),
                    icon: const Icon(Icons.lightbulb_outline, color: Colors.amber),
                    label: Text(_showHint ? 'Sembunyikan Hint' : 'Lihat Hint'),
                  ),
                ),
                if (_showHint)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade400),
                    ),
                    child: Text(
                      '💡 Hint: ${question.hint}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ...List.generate(question.options.length, (idx) {
          final isSelected = _selectedOptionIndex == idx;
          final isRightOption = idx == question.correctIndex;
          Color? bgColor;
          Color borderColor = Colors.grey.shade300;
          if (showFeedback) {
            if (isRightOption) {
              bgColor = Colors.green.withValues(alpha: 0.15);
              borderColor = Colors.green;
            } else if (isSelected) {
              bgColor = Colors.red.withValues(alpha: 0.15);
              borderColor = Colors.red;
            }
          } else if (isSelected) {
            bgColor = _themeColor.withValues(alpha: 0.12);
            borderColor = _themeColor;
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: hasAnswered ? null : () => _selectOption(idx),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: bgColor ?? Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor, width: 1.5),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: _themeColor.withValues(alpha: 0.12),
                      child: Text(
                        String.fromCharCode(65 + idx),
                        style: TextStyle(
                          color: _themeColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        question.options[idx],
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                    if (showFeedback && isRightOption)
                      const Icon(Icons.check_circle, color: Colors.green),
                    if (showFeedback && isSelected && !isRightOption)
                      const Icon(Icons.cancel, color: Colors.red),
                  ],
                ),
              ),
            ),
          );
        }),
        if (showFeedback) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isCorrect
                  ? Colors.green.withValues(alpha: 0.12)
                  : Colors.orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isCorrect ? Colors.green : Colors.orange,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appreciation,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isCorrect
                        ? Colors.green.shade800
                        : Colors.orange.shade900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Penjelasan: ${isCorrect ? question.explanation : (_selectedOptionIndex != null && _selectedOptionIndex! < question.optionExplanations.length && question.optionExplanations[_selectedOptionIndex!].isNotEmpty ? question.optionExplanations[_selectedOptionIndex!] : (question.wrongExplanation.isNotEmpty ? question.wrongExplanation : question.explanation))}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ],
        if (_isReviewMode) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _themeColor,
                      side: BorderSide(
                        color: _currentQuestionIndex > 0
                            ? _themeColor
                            : Colors.grey.shade300,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _currentQuestionIndex > 0
                        ? () {
                            setState(() {
                              _currentQuestionIndex--;
                              _selectedOptionIndex =
                                  _answeredOptions[_currentQuestionIndex];
                              _showHint = false;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.chevron_left),
                    label: const Text(
                      'Sebelumnya',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themeColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _nextQuestion,
                    icon: Icon(
                      _currentQuestionIndex < _activeQuestions.length - 1
                          ? Icons.chevron_right
                          : Icons.check_circle_outline,
                    ),
                    iconAlignment: IconAlignment.end,
                    label: Text(
                      _currentQuestionIndex < _activeQuestions.length - 1
                          ? 'Berikutnya'
                          : 'Selesai',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ] else if (hasAnswered) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _themeColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _nextQuestion,
              child: Text(
                _currentQuestionIndex < _activeQuestions.length - 1
                    ? 'Lanjut ke Soal Berikutnya'
                    : (_isReviewMode ? 'Selesai Tinjauan' : 'Selesaikan Bagian Ini'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPartSummary() {
    final part = _quizData!.parts[_activePartIndex!];
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.amber,
                  size: 64,
                ),
                const SizedBox(height: 12),
                Text(
                  '${part.title} Selesai!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Skor Kamu: $_partScore / ${part.totalWeight}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _themeColor,
                  ),
                ),
                if (part.completedAt != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Diselesaikan pada ${_formatDateTime(part.completedAt!)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _backToParts,
                  icon: const Icon(Icons.list_alt),
                  label: const Text('Kembali ke Daftar Bagian'),
                ),
                if (!_quizData!.isReviewLocked) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _themeColor,
                        side: BorderSide(color: _themeColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _partFinished = false;
                          _isReviewMode = true;
                          _currentQuestionIndex = 0;
                          _selectedOptionIndex = _answeredOptions[0];
                          _showHint = false;
                        });
                      },
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Lihat Semua Jawaban'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

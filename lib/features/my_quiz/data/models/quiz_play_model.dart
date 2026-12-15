import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/utils/crypto_helper.dart';

class QuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String hint;
  final String explanation;
  final String wrongExplanation;
  final List<String> optionExplanations;
  final int weight;

  QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.hint,
    required this.explanation,
    this.wrongExplanation = '',
    this.optionExplanations = const [],
    this.weight = 1,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    final rawWeight = json['weight'];
    int parsedWeight = 1;
    if (rawWeight is int && rawWeight > 0) {
      parsedWeight = rawWeight;
    } else if (rawWeight is num && rawWeight > 0) {
      parsedWeight = rawWeight.toInt();
    }
    return QuizQuestion(
      id: json['id'] ?? '',
      question: json['question'] ?? '',
      options: List<String>.from(json['options'] ?? []),
      correctIndex: json['correctIndex'] ?? 0,
      hint: json['hint'] ?? '',
      explanation: json['explanation'] ?? '',
      wrongExplanation: json['wrongExplanation'] ?? '',
      optionExplanations: List<String>.from(json['optionExplanations'] ?? []),
      weight: parsedWeight,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'question': question,
      'options': options,
      'correctIndex': correctIndex,
      'hint': hint,
      'explanation': explanation,
      'wrongExplanation': wrongExplanation,
      'optionExplanations': optionExplanations,
      'weight': weight,
    };
  }
}

class QuizPart {
  final String id;
  String title;
  final List<QuizQuestion> questions;
  bool isCompleted;
  String? completedAt;
  int? lastScore;
  bool shuffleQuestions;
  int? durationSeconds;
  String? startedAt;
  Map<String, int> lastAnswers;

  QuizPart({
    required this.id,
    required this.title,
    required this.questions,
    this.isCompleted = false,
    this.completedAt,
    this.lastScore,
    this.shuffleQuestions = false,
    this.durationSeconds,
    this.startedAt,
    this.lastAnswers = const {},
  });

  int get totalWeight => questions.fold(0, (sum, q) => sum + q.weight);

  factory QuizPart.fromJson(Map<String, dynamic> json) {
    final rawAnswers = json['lastAnswers'];
    final parsedAnswers = <String, int>{};
    if (rawAnswers is Map) {
      rawAnswers.forEach((k, v) {
        if (v is int) {
          parsedAnswers[k.toString()] = v;
        }
      });
    }
    return QuizPart(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((q) => QuizQuestion.fromJson(q as Map<String, dynamic>))
          .toList(),
      isCompleted: json['isCompleted'] ?? false,
      completedAt: json['completedAt'],
      lastScore: json['lastScore'],
      shuffleQuestions: json['shuffleQuestions'] ?? false,
      durationSeconds: json['durationSeconds'] as int? ??
          (json['durationMinutes'] != null
              ? (json['durationMinutes'] as int) * 60
              : null),
      startedAt: json['startedAt'] as String?,
      lastAnswers: parsedAnswers,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'questions': questions.map((q) => q.toJson()).toList(),
      'isCompleted': isCompleted,
      'completedAt': completedAt,
      'lastScore': lastScore,
      'shuffleQuestions': shuffleQuestions,
      'durationSeconds': durationSeconds,
      'startedAt': startedAt,
      'lastAnswers': lastAnswers,
    };
  }
}

class QuizData {
  final String id;
  String title;
  String createdAt;
  bool shuffleQuestions;
  bool shuffleOptions;
  bool allowRetryPart;
  bool showResultAfterAllAnswered;
  bool unlockPartsSequentially;
  int? sequentialDelaySeconds;
  String participantName;
  bool requireParticipantName;
  String? expiresAt;
  int? expiryWarningSeconds;
  String? reviewAvailableAt;
  final List<QuizPart> parts;

  QuizData({
    required this.id,
    required this.title,
    required this.createdAt,
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
    this.allowRetryPart = true,
    this.showResultAfterAllAnswered = false,
    this.unlockPartsSequentially = true,
    this.sequentialDelaySeconds,
    this.participantName = '',
    this.requireParticipantName = false,
    this.expiresAt,
    this.expiryWarningSeconds = 60,
    this.reviewAvailableAt,
    required this.parts,
  });

  bool get isExpired {
    if (expiresAt == null || expiresAt!.isEmpty) return false;
    final dt = DateTime.tryParse(expiresAt!);
    if (dt == null) return false;
    return DateTime.now().isAfter(dt);
  }

  bool get isReviewLocked {
    if (reviewAvailableAt == null || reviewAvailableAt!.isEmpty) return false;
    final dt = DateTime.tryParse(reviewAvailableAt!);
    if (dt == null) return false;
    return DateTime.now().isBefore(dt);
  }

  factory QuizData.fromJson(Map<String, dynamic> json) {
    return QuizData(
      id: json['id'] ?? '',
      title: json['title'] ?? 'Quiz',
      createdAt: json['createdAt'] ?? DateTime.now().toIso8601String(),
      shuffleQuestions: json['shuffleQuestions'] ?? false,
      shuffleOptions: json['shuffleOptions'] ?? false,
      allowRetryPart: json['allowRetryPart'] ?? true,
      showResultAfterAllAnswered: json['showResultAfterAllAnswered'] ?? false,
      unlockPartsSequentially: json['unlockPartsSequentially'] ?? true,
      sequentialDelaySeconds: json['sequentialDelaySeconds'] as int?,
      participantName: json['participantName'] as String? ?? '',
      requireParticipantName: json['requireParticipantName'] ?? false,
      expiresAt: json['expiresAt'] as String?,
      expiryWarningSeconds: json.containsKey('expiryWarningSeconds')
          ? json['expiryWarningSeconds'] as int?
          : 60,
      reviewAvailableAt: json['reviewAvailableAt'] as String?,
      parts: (json['parts'] as List<dynamic>? ?? [])
          .map((p) => QuizPart.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt,
      'shuffleQuestions': shuffleQuestions,
      'shuffleOptions': shuffleOptions,
      'allowRetryPart': allowRetryPart,
      'showResultAfterAllAnswered': showResultAfterAllAnswered,
      'unlockPartsSequentially': unlockPartsSequentially,
      'sequentialDelaySeconds': sequentialDelaySeconds,
      'participantName': participantName,
      'requireParticipantName': requireParticipantName,
      'expiresAt': expiresAt,
      'expiryWarningSeconds': expiryWarningSeconds,
      'reviewAvailableAt': reviewAvailableAt,
      'parts': parts.map((p) => p.toJson()).toList(),
    };
  }
}

class QuizJsonFileService {
  Future<File> _getQuizFile(String quizId) async {
    final baseSetting = await StorageService().getBaseDirSetting();
    final dir = (baseSetting.isNotEmpty && baseSetting != 'default')
        ? Directory(baseSetting)
        : await getApplicationDocumentsDirectory();
    final quizDir = Directory('${dir.path}/my_quiz');
    if (!await quizDir.exists()) {
      await quizDir.create(recursive: true);
    }
    return File('${quizDir.path}/$quizId.json');
  }

  static const String _savedPwdPrefix = 'my_quiz_pwd_';
  static const String _savedEditPwdPrefix = 'my_quiz_edit_pwd_';

  bool _isEncryptedContent(String raw) {
    final trimmed = raw.trim();
    return trimmed.isNotEmpty &&
        !trimmed.startsWith('{') &&
        trimmed.contains(':');
  }

  Future<bool> isQuizEncrypted(String quizId) async {
    final file = await _getQuizFile(quizId);
    if (!await file.exists()) return false;
    final raw = await file.readAsString();
    return _isEncryptedContent(raw);
  }

  Future<String?> getSavedPassword(String quizId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_savedPwdPrefix$quizId');
  }

  Future<void> savePassword(String quizId, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_savedPwdPrefix$quizId', password);
  }

  Future<void> clearSavedPassword(String quizId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_savedPwdPrefix$quizId');
  }

  Future<String?> getSavedEditPassword(String quizId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_savedEditPwdPrefix$quizId');
  }

  Future<void> saveEditPassword(String quizId, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_savedEditPwdPrefix$quizId', password);
  }

  Future<void> clearSavedEditPassword(String quizId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_savedEditPwdPrefix$quizId');
  }

  Future<bool> verifyQuizPassword(String quizId, String password) async {
    try {
      final file = await _getQuizFile(quizId);
      if (!await file.exists()) return false;
      final raw = await file.readAsString();
      if (!_isEncryptedContent(raw)) return true;
      final decrypted = CryptoHelper.decrypt(raw, password);
      jsonDecode(decrypted);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> encryptQuizFile(String quizId, String password) async {
    final file = await _getQuizFile(quizId);
    if (!await file.exists()) return;
    final raw = await file.readAsString();
    if (_isEncryptedContent(raw)) return;
    final encrypted = CryptoHelper.encrypt(raw, password);
    await file.writeAsString(encrypted, flush: true);
  }

  Future<void> decryptQuizFile(String quizId, String password) async {
    final file = await _getQuizFile(quizId);
    if (!await file.exists()) return;
    final raw = await file.readAsString();
    if (!_isEncryptedContent(raw)) return;
    final decrypted = CryptoHelper.decrypt(raw, password);
    jsonDecode(decrypted); // validate JSON
    await file.writeAsString(decrypted, flush: true);
    await clearSavedPassword(quizId);
    await clearSavedEditPassword(quizId);
  }

  Future<QuizData> loadOrCreateDummyQuiz({
    required String quizId,
    required String title,
    required String createdAt,
    String? password,
  }) async {
    final file = await _getQuizFile(quizId);
    if (await file.exists()) {
      final raw = await file.readAsString();
      if (raw.isNotEmpty) {
        String jsonStr = raw;
        if (_isEncryptedContent(raw)) {
          if (password == null || password.isEmpty) {
            throw Exception('File kuis terenkripsi, password diperlukan.');
          }
          jsonStr = CryptoHelper.decrypt(raw, password);
        }
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        decoded['id'] = quizId;
        return QuizData.fromJson(decoded);
      }
    }

    final emptyQuiz = QuizData(
      id: quizId,
      title: title,
      createdAt: createdAt,
      parts: [],
    );
    await saveQuiz(emptyQuiz, password: password);
    return emptyQuiz;
  }

  Future<void> saveRawQuizContent(String quizId, String rawContent) async {
    final file = await _getQuizFile(quizId);
    await file.writeAsString(rawContent, flush: true);
  }

  Future<void> saveQuiz(QuizData quiz, {String? password}) async {
    final file = await _getQuizFile(quiz.id);
    final jsonStr = jsonEncode(quiz.toJson());
    if (password != null && password.isNotEmpty) {
      final encrypted = CryptoHelper.encrypt(jsonStr, password);
      await file.writeAsString(encrypted, flush: true);
    } else {
      await file.writeAsString(jsonStr, flush: true);
    }
  }

  QuizData _buildDummyQuiz({
    required String quizId,
    required String title,
    required String createdAt,
  }) {
    return QuizData(
      id: quizId,
      title: title,
      createdAt: createdAt,
      parts: [
        QuizPart(
          id: 'part_1',
          title: 'Bagian 1: Dasar & Logika',
          questions: [
            QuizQuestion(
              id: 'q1',
              question: 'Planet manakah yang dikenal sebagai Planet Merah?',
              options: ['Venus', 'Mars', 'Jupiter', 'Saturnus'],
              correctIndex: 1,
              hint: 'Warnanya berasal dari oksida besi di permukaannya.',
              explanation:
                  'Mars disebut Planet Merah karena permukaannya kaya akan debu oksida besi (karat).',
              optionExplanations: [
                'Venus berwarna kuning keputihan karena awan asam sulfat yang tebal.',
                '',
                'Jupiter adalah planet raksasa gas dengan pita awan oranye dan putih.',
                'Saturnus dikenal dengan cincinnya dan berwarna kuning pucat.',
              ],
            ),
            QuizQuestion(
              id: 'q2',
              question: 'Berapa hasil dari 12 × 8?',
              options: ['84', '92', '96', '104'],
              correctIndex: 2,
              hint: 'Coba hitung (10 × 8) + (2 × 8).',
              explanation: '12 × 8 = (10 × 8) + (2 × 8) = 80 + 16 = 96.',
              optionExplanations: [
                '84 adalah hasil dari 12 × 7, bukan 12 × 8.',
                '92 masih kurang 4 dari hasil 12 × 8.',
                '',
                '104 adalah hasil dari 13 × 8, bukan 12 × 8.',
              ],
            ),
            QuizQuestion(
              id: 'q3',
              question: 'Gas apa yang paling banyak menyusun atmosfer Bumi?',
              options: ['Oksigen', 'Karbon Dioksida', 'Nitrogen', 'Hidrogen'],
              correctIndex: 2,
              hint: 'Persentasenya sekitar 78% di udara.',
              explanation:
                  'Atmosfer Bumi tersusun atas sekitar 78% Nitrogen dan 21% Oksigen.',
              optionExplanations: [
                'Oksigen hanya menyusun sekitar 21% atmosfer Bumi.',
                'Karbon Dioksida hanya sekitar 0,04% di atmosfer.',
                '',
                'Hidrogen sangat ringan dan jumlahnya sangat kecil di atmosfer.',
              ],
            ),
          ],
        ),
        QuizPart(
          id: 'part_2',
          title: 'Bagian 2: Pengetahuan Umum',
          questions: [
            QuizQuestion(
              id: 'q4',
              question: 'Siapa penemu lampu pijar yang paling terkenal?',
              options: [
                'Nikola Tesla',
                'Thomas Alva Edison',
                'Albert Einstein',
                'Isaac Newton',
              ],
              correctIndex: 1,
              hint: 'Inisialnya T.A.E.',
              explanation:
                  'Thomas Alva Edison mengembangkan lampu pijar komersial yang tahan lama pada tahun 1879.',
              optionExplanations: [
                'Nikola Tesla terkenal dengan arus bolak-balik (AC), bukan lampu pijar.',
                '',
                'Albert Einstein terkenal dengan teori relativitas.',
                'Isaac Newton terkenal dengan hukum gravitasi dan gerak.',
              ],
            ),
            QuizQuestion(
              id: 'q5',
              question: 'Ibu kota negara Jepang adalah...',
              options: ['Kyoto', 'Osaka', 'Tokyo', 'Yokohama'],
              correctIndex: 2,
              hint: 'Terletak di wilayah Kanto, pulau Honshu.',
              explanation:
                  'Tokyo telah menjadi ibu kota Jepang sejak tahun 1868 menggantikan Kyoto.',
              optionExplanations: [
                'Kyoto adalah ibu kota lama Jepang sebelum tahun 1868.',
                'Osaka adalah kota pelabuhan besar, bukan ibu kota.',
                '',
                'Yokohama adalah kota besar di selatan Tokyo, bukan ibu kota.',
              ],
            ),
            QuizQuestion(
              id: 'q6',
              question: 'Alat musik angklung berasal dari daerah...',
              options: ['Jawa Tengah', 'Jawa Barat', 'Bali', 'Sumatera Barat'],
              correctIndex: 1,
              hint: 'Dibuat dari bambu dan terkenal di tanah Sunda.',
              explanation:
                  'Angklung adalah alat musik tradisional masyarakat Sunda di Jawa Barat yang diakui UNESCO.',
              optionExplanations: [
                'Jawa Tengah lebih dikenal dengan gamelan Jawa.',
                '',
                'Bali terkenal dengan gamelan Bali seperti Gong Kebyar.',
                'Sumatera Barat terkenal dengan talempong dan saluang.',
              ],
            ),
          ],
        ),
        QuizPart(
          id: 'part_3',
          title: 'Bagian 3: Teknologi & Sains',
          questions: [
            QuizQuestion(
              id: 'q7',
              question: 'Bahasa pemrograman utama yang digunakan oleh Flutter adalah...',
              options: ['Kotlin', 'Swift', 'Dart', 'JavaScript'],
              correctIndex: 2,
              hint: 'Dikembangkan oleh Google dan namanya mirip permainan panah.',
              explanation:
                  'Flutter menggunakan bahasa Dart yang memungkinkan kompilasi cepat ke kode native.',
              optionExplanations: [
                'Kotlin adalah bahasa utama untuk pengembangan Android native.',
                'Swift adalah bahasa utama untuk pengembangan iOS native.',
                '',
                'JavaScript digunakan oleh framework seperti React Native, bukan Flutter.',
              ],
            ),
            QuizQuestion(
              id: 'q8',
              question: 'Simbol kimia untuk air adalah...',
              options: ['CO2', 'H2O', 'O2', 'NaCl'],
              correctIndex: 1,
              hint: 'Terdiri dari 2 atom Hidrogen dan 1 atom Oksigen.',
              explanation:
                  'H2O berarti setiap molekul air terdiri dari dua atom hidrogen dan satu atom oksigen.',
              optionExplanations: [
                'CO2 adalah simbol kimia untuk karbon dioksida.',
                '',
                'O2 adalah simbol kimia untuk molekul gas oksigen.',
                'NaCl adalah simbol kimia untuk natrium klorida (garam dapur).',
              ],
            ),
            QuizQuestion(
              id: 'q9',
              question: '1 Kilobyte (KB) dalam sistem biner setara dengan...',
              options: ['512 Byte', '1000 Byte', '1024 Byte', '2048 Byte'],
              correctIndex: 2,
              hint: 'Merupakan hasil dari 2 pangkat 10.',
              explanation:
                  'Dalam komputasi biner, 1 KB = 2^10 = 1024 Byte.',
              optionExplanations: [
                '512 Byte adalah setengah dari 1 Kilobyte biner (2^9).',
                '1000 Byte adalah standar desimal (SI), bukan sistem biner.',
                '',
                '2048 Byte setara dengan 2 Kilobyte dalam sistem biner.',
              ],
            ),
          ],
        ),
      ],
    );
  }
}

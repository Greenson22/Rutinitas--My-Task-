import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Model satu entri kutipan beserta nama pembuatnya.
class QuoteItem {
  final String text;
  final String author;

  const QuoteItem({required this.text, this.author = ''});

  Map<String, dynamic> toJson() => {'text': text, 'author': author};

  factory QuoteItem.fromJson(Map<String, dynamic> json) {
    return QuoteItem(
      text: (json['text'] as String?) ?? '',
      author: (json['author'] as String?) ?? '',
    );
  }
}

/// Layanan pengelola kutipan harian (kutipan default + kutipan kustom).
class QuoteService {
  static const String _useDefaultQuotesKey = 'quote_use_default';
  static const String _customQuotesKey = 'quote_custom_list';

  static const List<QuoteItem> defaultQuotes = [
    QuoteItem(
      text: 'Imajinasi lebih penting daripada pengetahuan. Pengetahuan terbatas, sedangkan imajinasi melingkupi seluruh dunia.',
      author: 'Albert Einstein',
    ),
    QuoteItem(
      text: 'Tidak ada yang perlu ditakuti dalam hidup, hanya perlu dipahami. Sekaranglah saatnya untuk memahami lebih banyak, agar kita semakin sedikit merasa takut.',
      author: 'Marie Curie',
    ),
    QuoteItem(
      text: 'Jika saya bisa melihat lebih jauh, itu karena saya berdiri di atas bahu para raksasa.',
      author: 'Isaac Newton',
    ),
    QuoteItem(
      text: 'Di suatu tempat, sesuatu yang luar biasa sedang menunggu untuk diketahui.',
      author: 'Carl Sagan',
    ),
    QuoteItem(
      text: 'Hal pertama yang harus Anda ingat adalah jangan pernah membodohi diri sendiri—dan Anda adalah orang yang paling mudah dibodohi.',
      author: 'Richard Feynman',
    ),
    QuoteItem(
      text: 'Kecerdasan adalah kemampuan untuk beradaptasi terhadap perubahan.',
      author: 'Stephen Hawking',
    ),
    QuoteItem(
      text: 'Penemuan terbesar sepanjang masa adalah bahwa seseorang dapat mengubah masa depannya hanya dengan mengubah sikapnya.',
      author: 'William James',
    ),
    QuoteItem(
      text: 'Kita adalah apa yang kita lakukan berulang kali. Keunggulan bukanlah suatu tindakan, melainkan kebiasaan.',
      author: 'Aristoteles',
    ),
    QuoteItem(
      text: 'Apa yang kita capai secara batin akan mengubah realitas luar kita.',
      author: 'Plutarch',
    ),
    QuoteItem(
      text: 'Sampai Anda membuat alam bawah sadar menjadi sadar, ia akan mengarahkan hidup Anda dan Anda akan menyebutnya takdir.',
      author: 'Carl Jung',
    ),
    QuoteItem(
      text: 'Saya bukan produk dari keadaan saya. Saya adalah produk dari keputusan-keputusan saya.',
      author: 'Stephen Covey',
    ),
    QuoteItem(
      text: 'Antara stimulus dan respons terdapat ruang. Di dalam ruang itu terletak kekuatan kita untuk memilih respons kita.',
      author: 'Viktor Frankl',
    ),
    QuoteItem(
      text: 'Ketika kita tidak lagi mampu mengubah situasi, kita ditantang untuk mengubah diri kita sendiri.',
      author: 'Viktor Frankl',
    ),
    QuoteItem(
      text: 'Paradoks yang aneh adalah ketika saya menerima diri saya apa adanya, barulah saya bisa berubah.',
      author: 'Carl Rogers',
    ),
    QuoteItem(
      text: 'Kehidupan yang baik adalah sebuah proses, bukan suatu keadaan yang tetap. Ia adalah arah, bukan tujuan.',
      author: 'Carl Rogers',
    ),
    QuoteItem(
      text: 'Apa yang dapat dilakukan seseorang, harus ia lakukan. Kebutuhan untuk mewujudkan potensi diri adalah aktualisasi diri.',
      author: 'Abraham Maslow',
    ),
    QuoteItem(
      text: 'Jika satu-satunya alat yang Anda miliki adalah palu, Anda cenderung melihat setiap masalah sebagai paku.',
      author: 'Abraham Maslow',
    ),
    QuoteItem(
      text: 'Keyakinan diri adalah syarat utama dari setiap usaha besar.',
      author: 'Albert Bandura',
    ),
    QuoteItem(
      text: 'Orang-orang yang percaya bahwa mereka memiliki kekuatan untuk memengaruhi hasil akan bertindak lebih gigih menghadapi rintangan.',
      author: 'Albert Bandura',
    ),
    QuoteItem(
      text: 'Menjadi sukses bukanlah soal tidak pernah gagal, melainkan soal belajar dari setiap kegagalan dan terus bertumbuh.',
      author: 'Carol Dweck',
    ),
    QuoteItem(
      text: 'Kata "belum" memiliki kekuatan luar biasa untuk mengubah rasa putus asa menjadi jalur pembelajaran.',
      author: 'Carol Dweck',
    ),
    QuoteItem(
      text: 'Kebahagiaan bukanlah sesuatu yang sudah jadi. Ia berasal dari tindakan Anda sendiri.',
      author: 'Dalai Lama',
    ),
    QuoteItem(
      text: 'Momen terbaik dalam hidup biasanya terjadi ketika tubuh atau pikiran seseorang diregangkan hingga batasnya dalam upaya sukarela untuk mencapai sesuatu yang sulit.',
      author: 'Mihaly Csikszentmihalyi',
    ),
    QuoteItem(
      text: 'Perhatian adalah energi psikis yang membentuk pengalaman hidup kita.',
      author: 'Mihaly Csikszentmihalyi',
    ),
    QuoteItem(
      text: 'Harapan adalah keyakinan bahwa masa depan akan lebih baik daripada masa kini, dan Anda memiliki peran untuk mewujudkannya.',
      author: 'Martin Seligman',
    ),
    QuoteItem(
      text: 'Ketangguhan bukanlah sifat bawaan yang langka; ia adalah keterampilan yang dapat dipelajari dan dilatih.',
      author: 'Angela Duckworth',
    ),
    QuoteItem(
      text: 'Bakat saja tidak cukup; ketekunan dan gairah jangka panjanglah yang menentukan hasil akhir.',
      author: 'Angela Duckworth',
    ),
    QuoteItem(
      text: 'Tidak ada yang dalam hidup ini yang lebih penting daripada apa yang Anda perhatikan saat ini.',
      author: 'Daniel Kahneman',
    ),
    QuoteItem(
      text: 'Kecerdasan emosional adalah kemampuan untuk mengenali perasaan diri sendiri dan orang lain, serta mengelolanya dengan bijak.',
      author: 'Daniel Goleman',
    ),
    QuoteItem(
      text: 'Pengendalian diri adalah otot psikologis; semakin sering dilatih, semakin kuat ia menjadi.',
      author: 'Roy Baumeister',
    ),
    QuoteItem(
      text: 'Kita tidak melihat dunia sebagaimana adanya, kita melihat dunia sebagaimana diri kita.',
      author: 'Anaïs Nin',
    ),
    QuoteItem(
      text: 'Kegagalan adalah kesempatan untuk memulai lagi dengan lebih cerdas.',
      author: 'Henry Ford',
    ),
    QuoteItem(
      text: 'Keajaiban terjadi di luar zona nyaman Anda.',
      author: 'Neale Donald Walsch',
    ),
    QuoteItem(
      text: 'Sains bukan hanya kumpulan pengetahuan, melainkan cara berpikir.',
      author: 'Carl Sagan',
    ),
    QuoteItem(
      text: 'Jangan pernah berhenti bertanya. Rasa ingin tahu memiliki alasannya sendiri untuk ada.',
      author: 'Albert Einstein',
    ),
    QuoteItem(
      text: 'Kehidupan tidak diukur dari seberapa banyak napas yang kita ambil, melainkan dari momen-momen yang membuat kita terpesona.',
      author: 'Maya Angelou',
    ),
    QuoteItem(
      text: 'Kebiasaan kecil yang dilakukan secara konsisten akan menghasilkan efek majemuk yang luar biasa.',
      author: 'James Clear',
    ),
    QuoteItem(
      text: 'Anda tidak naik ke level tujuan Anda; Anda turun ke level sistem Anda.',
      author: 'James Clear',
    ),
    QuoteItem(
      text: 'Disiplin diri dimulai dari penguasaan atas pikiran Anda. Jika Anda tidak mengendalikan apa yang Anda pikirkan, Anda tidak dapat mengendalikan apa yang Anda lakukan.',
      author: 'Napoleon Hill',
    ),
    QuoteItem(
      text: 'Orang yang memindahkan gunung memulai dengan membawa batu-batu kecil.',
      author: 'Konfusius',
    ),
    QuoteItem(
      text: 'Pikiran yang tenang membawa kekuatan batin dan rasa percaya diri.',
      author: 'Dalai Lama',
    ),
    QuoteItem(
      text: 'Belajar tanpa berpikir itu sia-sia, tetapi berpikir tanpa belajar itu berbahaya.',
      author: 'Konfusius',
    ),
    QuoteItem(
      text: 'Keberanian bukanlah tidak adanya rasa takut, melainkan penilaian bahwa ada sesuatu yang lebih penting daripada rasa takut itu sendiri.',
      author: 'Ambrose Redmoon',
    ),
    QuoteItem(
      text: 'Rahasia untuk maju adalah memulai.',
      author: 'Mark Twain',
    ),
    QuoteItem(
      text: 'Waktu yang Anda nikmati untuk dihabiskan bukanlah waktu yang terbuang.',
      author: 'Bertrand Russell',
    ),
    QuoteItem(
      text: 'Alam semesta tidak berkewajiban untuk masuk akal bagi Anda.',
      author: 'Neil deGrasse Tyson',
    ),
    QuoteItem(
      text: 'Semakin banyak kita belajar, semakin kita sadar betapa sedikitnya yang kita ketahui.',
      author: 'John Archibald Wheeler',
    ),
    QuoteItem(
      text: 'Kebenaran ilmiah tidak pernah menang dengan meyakinkan para penentangnya, melainkan karena generasi baru tumbuh dengan memahaminya.',
      author: 'Max Planck',
    ),
    QuoteItem(
      text: 'Tujuan psikologi adalah memberi kita gambaran yang sama sekali berbeda tentang hal-hal yang paling kita kenal.',
      author: 'Paul Valéry',
    ),
    QuoteItem(
      text: 'Kebijaksanaan adalah mengetahui apa yang harus diabaikan.',
      author: 'William James',
    ),
  ];

  Future<bool> isDefaultQuotesEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_useDefaultQuotesKey) ?? true;
  }

  Future<void> setDefaultQuotesEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useDefaultQuotesKey, enabled);
  }

  Future<List<QuoteItem>> getCustomQuotes() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_customQuotesKey) ?? [];
    return rawList.map((raw) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return QuoteItem.fromJson(decoded);
        }
      } catch (_) {}
      return QuoteItem(text: raw);
    }).toList();
  }

  Future<void> saveCustomQuotes(List<QuoteItem> quotes) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = quotes.map((q) => jsonEncode(q.toJson())).toList();
    await prefs.setStringList(_customQuotesKey, encoded);
  }

  Future<List<QuoteItem>> getActiveQuotes() async {
    final useDefault = await isDefaultQuotesEnabled();
    final custom = await getCustomQuotes();
    return [
      if (useDefault) ...defaultQuotes,
      ...custom.where((q) => q.text.trim().isNotEmpty),
    ];
  }
}

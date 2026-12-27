/// Eğitim ve danışmanlık.
library;

import '../common/enum_contracts.dart';
import '../user/seller_summary.dart';

/// Kurs dersi.
class Lesson {
  /// Ders oluşturur.
  const Lesson({required this.id, required this.title, required this.minutes, this.hasVideo = false, this.done = false, this.body, this.videoUrl});

  /// Kimlik.
  final String id;

  /// Başlık.
  final String title;

  /// Süre (dakika).
  final int minutes;

  /// Videosu var mı?
  final bool hasVideo;

  /// Tamamlandı mı?
  final bool done;

  /// Ders metni (yalnızca kurs sayfasında gelir).
  final String? body;

  /// Video bağlantısı.
  final String? videoUrl;
}

/// Kurs.
class Course {
  /// Kurs oluşturur.
  const Course({
    required this.id,
    required this.slug,
    required this.title,
    required this.category,
    required this.level,
    this.summary,
    this.cover,
    this.lessonCount = 0,
    this.minutes = 0,
    this.enrolled = false,
    this.doneCount = 0,
    this.lessons = const [],
  });

  /// Kimlik.
  final String id;

  /// Adres parçası.
  final String slug;

  /// Başlık.
  final String title;

  /// Kategori.
  final String category;

  /// Seviye (`Başlangıç`, `Orta`, `İleri`).
  final String level;

  /// Özet.
  final String? summary;

  /// Kapak: `asset:<yol>` (uygulamadaki görsel) ya da `content-media` yolu.
  final String? cover;

  /// Ders sayısı.
  final int lessonCount;

  /// Toplam süre (dakika).
  final int minutes;

  /// Kullanıcının listesinde mi?
  final bool enrolled;

  /// Tamamlanan ders.
  final int doneCount;

  /// Dersler.
  final List<Lesson> lessons;

  /// İlerleme (0–1).
  double get progress => lessonCount == 0 ? 0 : doneCount / lessonCount;
}

/// Webinar.
class Webinar {
  /// Webinar oluşturur.
  const Webinar({required this.id, required this.title, required this.startsAt, required this.minutes, this.description, this.host, this.registered = false, this.joinUrl, this.registrationCount = 0});

  /// Kimlik.
  final String id;

  /// Başlık.
  final String title;

  /// Açıklama.
  final String? description;

  /// Anlatan.
  final String? host;

  /// Başlangıç.
  final DateTime startsAt;

  /// Süre (dakika).
  final int minutes;

  /// Kullanıcı kayıtlı mı?
  final bool registered;

  /// Katılma bağlantısı (kayıtlı üyeye, yayın yaklaşınca).
  final String? joinUrl;

  /// Kayıt sayısı.
  final int registrationCount;
}

/// Soru konusu.
enum QuestionTopic implements DbEnum, Labeled {
  /// Veteriner hekim.
  vet('vet', 'Veteriner'),

  /// Ziraat mühendisi.
  agronomy('agronomy', 'Ziraat');

  const QuestionTopic(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static QuestionTopic fromDb(String? value) => values.byDb(value, orElse: vet);
}

/// Soru.
class Question {
  /// Soru oluşturur.
  const Question({required this.id, required this.topic, required this.body, required this.createdAt, this.answerCount = 0, this.authorName, this.isMine = false, this.hasExpertAnswer = false, this.answers = const []});

  /// Kimlik.
  final String id;

  /// Konu.
  final QuestionTopic topic;

  /// Metin.
  final String body;

  /// Yanıt sayısı.
  final int answerCount;

  /// Soranın görünen adı.
  final String? authorName;

  /// Oturum sahibinin sorusu mu?
  final bool isMine;

  /// Uzman yanıtı var mı?
  final bool hasExpertAnswer;

  /// Yanıtlar (yalnızca soru sayfasında).
  final List<Answer> answers;

  /// Zaman.
  final DateTime createdAt;
}

/// Yanıt.
class Answer {
  /// Yanıt oluşturur.
  const Answer({required this.id, required this.body, required this.createdAt, this.isExpert = false, this.author, this.isMine = false});

  /// Kimlik.
  final String id;

  /// Metin.
  final String body;

  /// Diploması onaylı bir veteriner hekim (veteriner sorusunda) ya da TarımHayat ekibi mi yazdı?
  final bool isExpert;

  /// Yazan.
  final SellerSummary? author;

  /// Oturum sahibinin yanıtı mı?
  final bool isMine;

  /// Zaman.
  final DateTime createdAt;
}

/// Favori, kayıtlı arama, değerlendirme, şikâyet ve bildirim.
library;

import '../common/enum_contracts.dart';
import '../user/seller_summary.dart';

/// Bildirim.
class AppNotification {
  /// Bildirim oluşturur.
  const AppNotification({required this.id, required this.category, required this.type, required this.title, required this.createdAt, this.body, this.route, this.readAt});

  /// Sıra numarası.
  final int id;

  /// Kategori; ör. `offers`.
  final String category;

  /// Olay; ör. `offer.received`.
  final String type;

  /// Başlık.
  final String title;

  /// Açıklama.
  final String? body;

  /// Tıklanınca gidilecek uygulama yolu.
  final String? route;

  /// Okunma zamanı.
  final DateTime? readAt;

  /// Oluşma zamanı.
  final DateTime createdAt;

  /// Okunmamış mı?
  bool get isUnread => readAt == null;
}

/// Kayıtlı arama.
class SavedSearch {
  /// Kayıtlı arama oluşturur.
  const SavedSearch({required this.id, required this.name, required this.route, this.notify = true});

  /// Kimlik.
  final String id;

  /// Kullanıcının verdiği ad.
  final String name;

  /// Aramayı yeniden açan yol.
  final String route;

  /// Yeni ilan gelince haber verilsin mi?
  final bool notify;
}

/// Değerlendirme.
class Review {
  /// Değerlendirme oluşturur.
  const Review({required this.id, required this.rating, required this.createdAt, this.comment, this.reply, this.reviewer, this.listingId, this.listingTitle, this.isMine = false});

  /// Kimlik.
  final String id;

  /// Puan (1–5).
  final int rating;

  /// Yorum.
  final String? comment;

  /// Satıcının yanıtı.
  final String? reply;

  /// Yorumu yazan.
  final SellerSummary? reviewer;

  /// İlgili ilan; aynı ilan için ikinci değerlendirme ilkini günceller.
  final String? listingId;

  /// İlgili ilanın başlığı.
  final String? listingTitle;

  /// Zaman.
  final DateTime createdAt;

  /// Oturum sahibi mi yazdı?
  final bool isMine;
}

/// Şikâyet nedeni.
enum ReportReason implements DbEnum, Labeled {
  /// Dolandırıcılık.
  fraud('fraud', 'Dolandırıcılık şüphesi'),

  /// Yanlış bilgi.
  wrongInfo('wrong_info', 'Yanlış ya da yanıltıcı bilgi'),

  /// Satılmış ilan.
  soldAlready('sold_already', 'Ürün satılmış, ilan duruyor'),

  /// Mükerrer.
  duplicate('duplicate', 'Aynı ilan birden çok kez verilmiş'),

  /// Yasak ürün.
  prohibited('prohibited', 'Yasak ürün ya da hizmet'),

  /// Hakaret.
  abuse('abuse', 'Hakaret ya da taciz'),

  /// Kişisel veri.
  personalData('personal_data', 'Kişisel bilgi paylaşımı'),

  /// Diğer.
  other('other', 'Diğer');

  const ReportReason(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static ReportReason fromDb(String? value) => values.byDb(value, orElse: other);
}

/// Personelin gördüğü şikâyet.
class ReportEntry {
  /// Şikâyet oluşturur.
  const ReportEntry({required this.id, required this.targetType, required this.targetId, required this.reason, required this.createdAt, this.detail, this.reporter, this.openCount = 1, this.targetTitle, this.targetRoute});

  /// Kimlik.
  final String id;

  /// Şikâyet edilen: `listing`, `user`, `review`, `message`, `question`, `answer`.
  final String targetType;

  /// Şikâyet edilenin kimliği.
  final String targetId;

  /// Neden.
  final ReportReason reason;

  /// Açıklama.
  final String? detail;

  /// Bildiren üye.
  final SellerSummary? reporter;

  /// Aynı hedef için açık şikâyet sayısı.
  final int openCount;

  /// Hedefin başlığı / metni.
  final String? targetTitle;

  /// Hedefin sayfası.
  final String? targetRoute;

  /// Zaman.
  final DateTime createdAt;

  /// Hedefin Türkçe adı.
  String get targetLabel => switch (targetType) {
        'listing' => 'İlan',
        'user' => 'Üye',
        'review' => 'Değerlendirme',
        'message' => 'Mesaj',
        'question' => 'Soru',
        _ => 'Yanıt',
      };
}

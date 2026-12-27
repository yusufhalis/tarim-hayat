/// Güven sistemi: doğrulama, güvenli ödeme, uyuşmazlık.
library;

import '../common/enum_contracts.dart';
import '../listing/listing_models.dart';
import '../user/seller_summary.dart';
import '../user/verification.dart';

/// Bir doğrulama türünün durumu; `documentPath` incelemesi biten ve henüz silinmemiş belgedir.
typedef VerificationEntry = ({VerificationType type, VerificationStatus status, String? rejectReason, String? documentPath});

/// Personelin incelediği doğrulama başvurusu.
class VerificationRequest {
  /// Başvuru oluşturur.
  const VerificationRequest({required this.id, required this.type, required this.documentPath, required this.createdAt, this.fullName, this.user, this.note});

  /// Kimlik.
  final String id;

  /// Tür.
  final VerificationType type;

  /// Belgenin `verification-docs` kovasındaki yolu.
  final String documentPath;

  /// Başvuranın yasal adı.
  final String? fullName;

  /// Başvuran üye.
  final SellerSummary? user;

  /// Not.
  final String? note;

  /// Zaman.
  final DateTime createdAt;
}

/// Güvenli ödeme durumu.
enum EscrowStatus implements DbEnum, Labeled {
  /// Ödeme bekleniyor.
  awaitingPayment('awaiting_payment', 'Ödeme bekleniyor'),

  /// Tutar emanette.
  funded('funded', 'Tutar emanette'),

  /// Teslim edildi.
  delivered('delivered', 'Teslim edildi'),

  /// Uyuşmazlıkta.
  disputed('disputed', 'Uyuşmazlıkta'),

  /// Satıcıya aktarıldı.
  released('released', 'Satıcıya aktarıldı'),

  /// Alıcıya iade edildi.
  refunded('refunded', 'İade edildi'),

  /// İptal.
  cancelled('cancelled', 'İptal edildi');

  const EscrowStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static EscrowStatus fromDb(String? value) => values.byDb(value, orElse: awaitingPayment);
}

/// Güvenli ödeme işlemi.
class Escrow {
  /// İşlem oluşturur.
  const Escrow({required this.id, required this.publicNo, required this.amount, required this.status, required this.createdAt, this.isBuyer = false, this.buyer, this.seller, this.listing, this.inspectionEndsAt});

  /// Kimlik.
  final String id;

  /// Görünen numara.
  final int publicNo;

  /// Tutar (TL).
  final double amount;

  /// Durum.
  final EscrowStatus status;

  /// Oturum sahibi alıcı mı?
  final bool isBuyer;

  /// Alıcı.
  final SellerSummary? buyer;

  /// Satıcı.
  final SellerSummary? seller;

  /// İlan.
  final Listing? listing;

  /// Teslimattan sonra alıcının itiraz edebileceği son an.
  final DateTime? inspectionEndsAt;

  /// Açılış.
  final DateTime createdAt;
}

/// Uyuşmazlık nedeni.
enum DisputeReason implements DbEnum, Labeled {
  /// Tarif edildiği gibi değil.
  notAsDescribed('not_as_described', 'Tarif edildiği gibi değil'),

  /// Teslim edilmedi.
  notDelivered('not_delivered', 'Teslim edilmedi'),

  /// Sağlık sorunu.
  healthIssue('health_issue', 'Hayvanda sağlık sorunu'),

  /// Eksik belge.
  missingDocument('missing_document', 'Belge eksik ya da sahte'),

  /// Diğer.
  other('other', 'Diğer');

  const DisputeReason(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static DisputeReason fromDb(String? value) => values.byDb(value, orElse: other);
}

/// Uyuşmazlık durumu.
enum DisputeStatus implements DbEnum, Labeled {
  /// Açık.
  open('open', 'Açık'),

  /// İnceleniyor.
  inReview('in_review', 'İnceleniyor'),

  /// Çözüldü.
  resolved('resolved', 'Çözüldü'),

  /// Kapatıldı.
  closed('closed', 'Kapatıldı');

  const DisputeStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Yazışmaya açık mı?
  bool get isOpen => this == open || this == inReview;

  /// Veritabanı değerinden.
  static DisputeStatus fromDb(String? value) => values.byDb(value, orElse: open);
}

/// Yazışma satırı (uyuşmazlık ve destek talebi).
class ThreadMessage {
  /// Mesaj oluşturur.
  const ThreadMessage({required this.body, required this.createdAt, this.isStaff = false, this.isMine = false, this.author});

  /// Metin.
  final String body;

  /// Zaman.
  final DateTime createdAt;

  /// Personel mi yazdı?
  final bool isStaff;

  /// Oturum sahibi mi yazdı?
  final bool isMine;

  /// Yazan kişinin görünen adı.
  final String? author;
}

/// Uyuşmazlık kaydı.
class Dispute {
  /// Kayıt oluşturur.
  const Dispute({
    required this.id,
    required this.publicNo,
    required this.reason,
    required this.description,
    required this.status,
    required this.createdAt,
    this.listingNo,
    this.listingTitle,
    this.resolution,
    this.isMine = false,
    this.opener,
    this.other,
    this.escrowId,
    this.escrowStatus,
    this.attachmentPaths = const [],
    this.messages = const [],
  });

  /// Kimlik.
  final String id;

  /// Görünen numara.
  final int publicNo;

  /// İlan numarası.
  final int? listingNo;

  /// İlan başlığı.
  final String? listingTitle;

  /// Neden.
  final DisputeReason reason;

  /// Açıklama.
  final String description;

  /// Durum.
  final DisputeStatus status;

  /// Sonuç açıklaması.
  final String? resolution;

  /// Kaydı oturum sahibi mi açtı?
  final bool isMine;

  /// Açan üye.
  final SellerSummary? opener;

  /// Karşı taraf.
  final SellerSummary? other;

  /// Emanet işlemi üzerinden açıldıysa o işlemin kimliği.
  final String? escrowId;

  /// O emanetin durumu; sunucu bildirmediyse `null`.
  final EscrowStatus? escrowStatus;

  /// Kanıt dosyaları (`escrow-docs`).
  final List<String> attachmentPaths;

  /// Yazışma.
  final List<ThreadMessage> messages;

  /// Açılış.
  final DateTime createdAt;
}

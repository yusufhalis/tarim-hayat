/// Mesajlaşma ve teklifler.
library;

import '../common/enum_contracts.dart';
import '../common/fmt.dart';
import '../listing/listing_models.dart';
import '../user/seller_summary.dart';

/// Teklif / talep türü.
enum OfferKind implements DbEnum, Labeled {
  /// Fiyat teklifi.
  price('price', 'Fiyat teklifi'),

  /// Kiralama talebi.
  rental('rental', 'Kiralama talebi'),

  /// Toplu sipariş.
  bulkOrder('bulk_order', 'Toplu sipariş'),

  /// Veteriner randevusu.
  appointment('appointment', 'Randevu talebi'),

  /// İş başvurusu / teklifi.
  application('application', 'İş başvurusu'),

  /// Taşıma talebi.
  transport('transport', 'Taşıma talebi');

  const OfferKind(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static OfferKind fromDb(String? value) => values.byDb(value, orElse: price);
}

/// Teklif durumu.
enum OfferStatus implements DbEnum, Labeled {
  /// Yanıt bekliyor.
  pending('pending', 'Yanıt bekliyor'),

  /// Kabul edildi.
  accepted('accepted', 'Kabul edildi'),

  /// Reddedildi.
  rejected('rejected', 'Reddedildi'),

  /// Geri çekildi.
  withdrawn('withdrawn', 'Geri çekildi'),

  /// Yeni teklifle değişti.
  countered('countered', 'Yeni teklif verildi'),

  /// Süresi doldu.
  expired('expired', 'Süresi doldu'),

  /// Kabulden sonra vazgeçildi.
  cancelled('cancelled', 'İptal edildi'),

  /// Tamamlandı.
  completed('completed', 'Tamamlandı');

  const OfferStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static OfferStatus fromDb(String? value) => values.byDb(value, orElse: pending);
}

/// Teklif, sipariş, randevu, başvuru ya da taşıma talebi.
class Offer {
  /// Teklif oluşturur.
  const Offer({
    required this.id,
    required this.kind,
    required this.status,
    required this.conversationId,
    required this.summary,
    required this.createdAt,
    this.listingId,
    this.amount,
    this.quantity,
    this.startDate,
    this.endDate,
    this.scheduledAt,
    this.note,
    this.responseNote,
    this.details = const {},
    this.isMine = false,
    this.canRespond = false,
    this.canWithdraw = false,
    this.canCancel = false,
  });

  /// Teklif kimliği.
  final String id;

  /// Tür.
  final OfferKind kind;

  /// Durum.
  final OfferStatus status;

  /// Ait olduğu sohbet.
  final String conversationId;

  /// İlgili ilan.
  final String? listingId;

  /// Tutar (TL).
  final double? amount;

  /// Miktar (toplu sipariş).
  final double? quantity;

  /// Başlangıç günü.
  final DateTime? startDate;

  /// Bitiş günü.
  final DateTime? endDate;

  /// Randevu zamanı.
  final DateTime? scheduledAt;

  /// Teklif edenin notu.
  final String? note;

  /// Yanıtlayanın notu.
  final String? responseNote;

  /// Türe özel ek bilgiler.
  final Map<String, Object?> details;

  /// Tek satır özet; ör. `120.000 TL teklif`.
  final String summary;

  /// Oluşturulma.
  final DateTime createdAt;

  /// Teklifi oturum sahibi mi verdi?
  final bool isMine;

  /// Kabul / ret verebilir mi?
  final bool canRespond;

  /// Geri çekebilir mi?
  final bool canWithdraw;

  /// Kabulden sonra iptal edebilir / tamamlayabilir mi?
  final bool canCancel;

  /// Durumu değişmiş hâli; sonuçlanan teklif yeniden yanıtlanamaz.
  Offer withStatus(OfferStatus status) => Offer(
        id: id,
        kind: kind,
        status: status,
        conversationId: conversationId,
        summary: summary,
        createdAt: createdAt,
        listingId: listingId,
        amount: amount,
        quantity: quantity,
        startDate: startDate,
        endDate: endDate,
        scheduledAt: scheduledAt,
        note: note,
        responseNote: responseNote,
        details: details,
        isMine: isMine,
        canRespond: canRespond && status == OfferStatus.pending,
        canWithdraw: canWithdraw && status == OfferStatus.pending,
        canCancel: status == OfferStatus.accepted,
      );
}

/// `Gelen teklifler` listesindeki satır.
typedef OfferEntry = ({Offer offer, Listing? listing, SellerSummary? other});

/// Mesaj türü.
enum MessageType implements DbEnum {
  /// Metin.
  text('text'),

  /// Fotoğraf.
  image('image'),

  /// Belge.
  file('file'),

  /// Teklif kartı.
  offer('offer'),

  /// Sistem bilgisi.
  system('system');

  const MessageType(this.dbValue);

  @override
  final String dbValue;

  /// Veritabanı değerinden.
  static MessageType fromDb(String? value) => values.byDb(value, orElse: text);
}

/// Sohbet mesajı.
class ChatMessage {
  /// Mesaj oluşturur.
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.type,
    required this.createdAt,
    this.isMine = false,
    this.body,
    this.attachmentPath,
    this.attachmentName,
    this.offer,
    this.clientId,
    this.deleted = false,
    this.isSending = false,
  });

  /// Sıra numarası (gönderilmekte olanda `0`).
  final int id;

  /// Sohbet.
  final String conversationId;

  /// Oturum sahibi mi yazdı?
  final bool isMine;

  /// Tür.
  final MessageType type;

  /// Metin.
  final String? body;

  /// Ekin `chat-media` kovasındaki yolu.
  final String? attachmentPath;

  /// Ekin adı.
  final String? attachmentName;

  /// Teklif kartı.
  final Offer? offer;

  /// İstemcinin ürettiği kimlik (çift gönderimi önler).
  final String? clientId;

  /// Gönderilme zamanı.
  final DateTime createdAt;

  /// Silinmiş mi?
  final bool deleted;

  /// Sunucudan onay bekliyor mu?
  final bool isSending;

  /// Teklif kartının durumu değişmiş hâli.
  ChatMessage withOfferStatus(OfferStatus status) => ChatMessage(
        id: id,
        conversationId: conversationId,
        type: type,
        createdAt: createdAt,
        isMine: isMine,
        body: body,
        attachmentPath: attachmentPath,
        attachmentName: attachmentName,
        offer: offer?.withStatus(status),
        clientId: clientId,
        deleted: deleted,
        isSending: isSending,
      );
}

/// Sohbet.
class Conversation {
  /// Sohbet oluşturur.
  const Conversation({
    required this.id,
    required this.createdAt,
    this.other,
    this.listing,
    this.lastMessage,
    this.lastMessageAt,
    this.lastMessageMine = false,
    this.unreadCount = 0,
    this.archived = false,
    this.otherLastReadId,
    this.isListingOwner = false,
    this.blocked = false,
  });

  /// Sohbet kimliği.
  final String id;

  /// Karşı taraf.
  final SellerSummary? other;

  /// Konuşulan ilan.
  final Listing? listing;

  /// Son mesajın özeti.
  final String? lastMessage;

  /// Son mesaj zamanı.
  final DateTime? lastMessageAt;

  /// Son mesajı oturum sahibi mi yazdı?
  final bool lastMessageMine;

  /// Okunmamış mesaj.
  final int unreadCount;

  /// Arşivde mi?
  final bool archived;

  /// Karşı tarafın okuduğu son mesaj.
  final int? otherLastReadId;

  /// İlan oturum sahibinin mi?
  final bool isListingOwner;

  /// Taraflardan biri diğerini engellemiş mi?
  final bool blocked;

  /// Açılış.
  final DateTime createdAt;

  /// `14:32`, `Dün`, `12 May`.
  String timeLabel(DateTime now) {
    final at = lastMessageAt ?? createdAt;
    final label = Fmt.chatDay(at, now);
    return label == 'Bugün' ? Fmt.time(at) : (label == 'Dün' ? label : Fmt.dateShort(at));
  }
}

/// Menü rozetleri.
class Badges {
  /// Rozet sayıları.
  const Badges({this.unreadMessages = 0, this.unreadNotifications = 0, this.pendingOffers = 0});

  /// Okunmamış mesaj.
  final int unreadMessages;

  /// Okunmamış bildirim.
  final int unreadNotifications;

  /// Yanıt bekleyen teklif.
  final int pendingOffers;
}

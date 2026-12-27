/// Yardım merkezi.
library;

import '../common/enum_contracts.dart';
import '../trust/trust.dart';
import '../user/seller_summary.dart';

/// Sık sorulan soru.
typedef Faq = ({String id, String question, String answer});

/// Destek konusu.
enum TicketTopic implements DbEnum, Labeled {
  /// İlan.
  listing('listing', 'İlan işlemleri'),

  /// Ödeme.
  payment('payment', 'Ödeme ve güven'),

  /// Hesap.
  account('account', 'Hesap ve doğrulama'),

  /// Sürü.
  herd('herd', 'Sürü yönetimi'),

  /// Diğer.
  other('other', 'Diğer');

  const TicketTopic(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static TicketTopic fromDb(String? value) => values.byDb(value, orElse: other);
}

/// Destek talebi durumu.
enum TicketStatus implements DbEnum, Labeled {
  /// Yanıt bekliyor.
  open('open', 'Yanıt bekliyor'),

  /// Yanıtlandı.
  answered('answered', 'Yanıtlandı'),

  /// Kapatıldı.
  closed('closed', 'Kapatıldı');

  const TicketStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static TicketStatus fromDb(String? value) => values.byDb(value, orElse: open);
}

/// Destek talebi.
class SupportTicket {
  /// Talep oluşturur.
  const SupportTicket({required this.id, required this.publicNo, required this.topic, required this.status, required this.createdAt, this.isLive = false, this.preview, this.contactName, this.contact, this.user, this.messages = const []});

  /// Kimlik.
  final String id;

  /// Görünen numara.
  final int publicNo;

  /// Konu.
  final TicketTopic topic;

  /// Durum.
  final TicketStatus status;

  /// Öncelikli destek kutusundan mı açıldı? Kuyrukta önde durur.
  final bool isLive;

  /// Son mesajın özeti.
  final String? preview;

  /// Üye olmayanın adı (personel görür).
  final String? contactName;

  /// Üye olmayanın iletişim bilgisi (personel görür).
  final String? contact;

  /// Talebi açan üye (personel görür).
  final SellerSummary? user;

  /// Yazışma.
  final List<ThreadMessage> messages;

  /// Açılış.
  final DateTime createdAt;
}

/// Herkese açık uygulama ayarları.
class AppConfig {
  /// Ayarları oluşturur.
  const AppConfig({this.escrowEnabled = false, this.supportEmail, this.supportPhone, this.supportHours});

  /// Güvenli ödeme açık mı (lisanslı ödeme kuruluşu bağlandı mı)?
  final bool escrowEnabled;

  /// Destek e-postası.
  final String? supportEmail;

  /// Destek telefonu.
  final String? supportPhone;

  /// Destek saatleri.
  final String? supportHours;
}

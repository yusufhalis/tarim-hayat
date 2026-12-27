import 'package:meta/meta.dart';

import '../common/enum_contracts.dart';
import '../common/fmt.dart';
import '../common/value_equality.dart';

/// Kapatılıp açılabilen bildirim kategorileri.
enum NotificationTopic implements DbEnum, Labeled {
  /// Yeni mesaj.
  messages('messages', 'Yeni mesajlar', 'Biri sana yazdığında haber ver'),

  /// Teklif, başvuru, talep.
  offers('offers', 'Teklifler ve başvurular', 'Teklif geldiğinde ya da yanıtlandığında haber ver'),

  /// İlan onayı, süre bitimi, favori ilan değişikliği.
  listingUpdates('listing_updates', 'İlan güncellemeleri', 'İlan onayı ve süre bitimi'),

  /// Favori ilanlarda fiyat düşüşü.
  priceDrops('price_drops', 'Fiyat düşüşleri', 'Favori ilanların ucuzlayınca haber ver'),

  /// Sürü hatırlatmaları.
  reminders('reminders', 'Sürü hatırlatmaları', 'Aşı, muayene ve doğum günü yaklaşınca haber ver'),

  /// Veteriner randevuları.
  appointments('appointments', 'Randevular', 'Randevu onayı ve hatırlatması'),

  /// Duyuru ve kampanyalar.
  campaigns('campaigns', 'Duyurular', 'Eğitim, webinar ve kampanya haberleri');

  const NotificationTopic(this.dbValue, this.label, this.description);

  @override
  final String dbValue;

  @override
  final String label;

  /// Ayar satırındaki açıklama.
  final String description;
}

/// Yalnızca hesap sahibinin gördüğü bilgiler.
@immutable
class AccountDetails with ValueEquality {
  /// Hesap bilgisi oluşturur.
  const AccountDetails({
    required this.fullName,
    this.phone,
    this.email,
    this.kvkkConsentAt,
    this.marketingConsent = false,
    this.showPhoneOnListings = false,
    this.mutedTopics = const {},
  });

  /// Yasal ad soyad.
  final String fullName;

  /// Telefon (`+905…`); girilmediyse `null`.
  final String? phone;

  /// E-posta; girilmediyse `null`.
  final String? email;

  /// KVKK onayının verildiği an.
  final DateTime? kvkkConsentAt;

  /// Ticari ileti izni.
  final bool marketingConsent;

  /// İlanlarda telefon gösterilsin mi?
  final bool showPhoneOnListings;

  /// Kapatılmış bildirim kategorileri.
  final Set<NotificationTopic> mutedTopics;

  /// [topic] bildirimleri açık mı?
  bool notifies(NotificationTopic topic) => !mutedTopics.contains(topic);

  /// Okunaklı telefon; yoksa `null`.
  String? get phonePretty => phone == null ? null : Fmt.phonePretty(phone!);

  @override
  List<Object?> get props => [fullName, phone, email, kvkkConsentAt, marketingConsent, showPhoneOnListings, mutedTopics];
}

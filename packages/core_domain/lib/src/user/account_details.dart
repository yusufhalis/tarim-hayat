import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/value_equality.dart';

/// Bildirim tercihleri: kanallar ve konu başlıkları.
@immutable
class NotificationPreferences with ValueEquality {
  /// Tercihleri oluşturur (varsayılan: pazarlama dışında hepsi açık,
  /// SMS kapalı).
  const NotificationPreferences({
    this.push = true,
    this.email = true,
    this.sms = false,
    this.messages = true,
    this.offers = true,
    this.listingUpdates = true,
    this.priceDrops = true,
    this.herdReminders = true,
    this.appointments = true,
    this.announcements = true,
  });

  /// Anlık (push / tarayıcı) bildirimleri.
  final bool push;

  /// E-posta bildirimleri.
  final bool email;

  /// SMS bildirimleri.
  final bool sms;

  /// Yeni mesajlar.
  final bool messages;

  /// Teklifler ve pazarlık.
  final bool offers;

  /// İlan onayı / reddi / süre dolumu.
  final bool listingUpdates;

  /// Favori ilanlarda fiyat düşüşü.
  final bool priceDrops;

  /// Aşı ve sürü hatırlatmaları.
  final bool herdReminders;

  /// Veteriner randevuları.
  final bool appointments;

  /// Platform duyuruları.
  final bool announcements;

  /// Değiştirilmiş kopya.
  NotificationPreferences copyWith({
    bool? push,
    bool? email,
    bool? sms,
    bool? messages,
    bool? offers,
    bool? listingUpdates,
    bool? priceDrops,
    bool? herdReminders,
    bool? appointments,
    bool? announcements,
  }) =>
      NotificationPreferences(
        push: push ?? this.push,
        email: email ?? this.email,
        sms: sms ?? this.sms,
        messages: messages ?? this.messages,
        offers: offers ?? this.offers,
        listingUpdates: listingUpdates ?? this.listingUpdates,
        priceDrops: priceDrops ?? this.priceDrops,
        herdReminders: herdReminders ?? this.herdReminders,
        appointments: appointments ?? this.appointments,
        announcements: announcements ?? this.announcements,
      );

  @override
  List<Object?> get props => [
        push,
        email,
        sms,
        messages,
        offers,
        listingUpdates,
        priceDrops,
        herdReminders,
        appointments,
        announcements,
      ];
}

/// Hesabın yalnızca sahibine görünen kısmı (KVKK kapsamındaki kişisel
/// veriler).
@immutable
class AccountDetails with ValueEquality {
  /// Hesap ayrıntılarını oluşturur.
  const AccountDetails({
    required this.fullName,
    required this.phone,
    this.email,
    this.kvkkConsentAt,
    this.marketingConsent = false,
    this.showPhoneOnListings = true,
    this.notifications = const NotificationPreferences(),
  });

  /// Ad soyad.
  final String fullName;

  /// Telefon (E.164: `+905321234567`).
  final String phone;

  /// E-posta.
  final String? email;

  /// KVKK aydınlatma metni / açık rıza onay zamanı.
  final DateTime? kvkkConsentAt;

  /// Ticari ileti izni.
  final bool marketingConsent;

  /// Telefon ilanlarda gösterilsin mi ("Ara" düğmesi)?
  final bool showPhoneOnListings;

  /// Bildirim tercihleri.
  final NotificationPreferences notifications;

  /// KVKK onayı verilmiş mi?
  bool get hasKvkkConsent => kvkkConsentAt != null;

  /// `0532 123 45 67`.
  String get phonePretty => Fmt.phonePretty(phone);

  /// `0532 *** ** 67`.
  String get phoneMasked => Fmt.phoneMasked(phone);

  /// Değiştirilmiş kopya (`null` verilen alanlar korunur).
  AccountDetails copyWith({
    String? fullName,
    String? phone,
    String? email,
    DateTime? kvkkConsentAt,
    bool? marketingConsent,
    bool? showPhoneOnListings,
    NotificationPreferences? notifications,
  }) =>
      AccountDetails(
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        kvkkConsentAt: kvkkConsentAt ?? this.kvkkConsentAt,
        marketingConsent: marketingConsent ?? this.marketingConsent,
        showPhoneOnListings: showPhoneOnListings ?? this.showPhoneOnListings,
        notifications: notifications ?? this.notifications,
      );

  @override
  List<Object?> get props => [
        fullName,
        phone,
        email,
        kvkkConsentAt,
        marketingConsent,
        showPhoneOnListings,
        notifications,
      ];
}

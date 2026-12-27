import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/tr_text.dart';
import '../common/value_equality.dart';
import 'organization.dart';
import 'seller_trust.dart';
import 'user_role.dart';
import 'verification.dart';

/// Herkese açık üye özeti: ilan kartı, sohbet, yorum ve profilde kullanılır.
///
/// Telefon, e-posta ve yasal ad burada ASLA bulunmaz.
@immutable
class SellerSummary with ValueEquality {
  /// Üye özeti oluşturur.
  const SellerSummary({
    required this.id,
    required this.displayName,
    required this.memberSince,
    this.avatarPath,
    this.role = UserRole.producer,
    this.badges = VerificationBadges.none,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.listingCount = 0,
    this.organizationName,
    this.organizationType,
    this.responseRate,
    this.responseTimeMinutes,
    this.lastSeenAt,
  });

  /// Üye kimliği.
  final String id;

  /// Görünen ad.
  final String displayName;

  /// Profil fotoğrafının `avatars` kovasındaki yolu.
  final String? avatarPath;

  /// Rolü.
  final UserRole role;

  /// Doğrulama rozetleri.
  final VerificationBadges badges;

  /// Ortalama puan (0–5).
  final double ratingAvg;

  /// Değerlendirme sayısı.
  final int ratingCount;

  /// Yayındaki ilan sayısı.
  final int listingCount;

  /// Üyelik başlangıcı.
  final DateTime memberSince;

  /// Bağlı olduğu kurumun adı.
  final String? organizationName;

  /// Bağlı olduğu kurumun türü.
  final OrganizationType? organizationType;

  /// Yanıt oranı (0–1); yeterli veri yoksa `null`.
  final double? responseRate;

  /// Ortalama yanıt süresi (dakika).
  final int? responseTimeMinutes;

  /// Son görülme.
  final DateTime? lastSeenAt;

  /// Kimlik ya da belge doğrulaması var mı?
  bool get isVerified => badges.isVerified;

  /// Değerlendirme almış mı?
  bool get hasRating => ratingCount > 0;

  /// `4,8 (32)` ya da `Henüz değerlendirilmedi`.
  String get ratingLabel => hasRating ? Fmt.ratingWithCount(ratingAvg, ratingCount) : 'Henüz değerlendirilmedi';

  /// Ad baş harfleri.
  String get initials => TrText.initials(displayName);

  /// Adın altındaki tanım; ör. `Kooperatif`, `Veteriner Hekim`.
  String get roleLabel => switch ((role, organizationType)) {
        (UserRole.vet, OrganizationType.clinic) => 'Klinik',
        (UserRole.vet, _) => 'Veteriner Hekim',
        (_, OrganizationType.cooperative) => 'Kooperatif',
        (UserRole.enterprise, _) => 'Büyük Çiftlik',
        (UserRole.producer, _) => 'Bireysel Üretici',
        (UserRole.dealer, _) => 'Bayi',
        _ => role.shortLabel,
      };

  /// Kart altındaki satır: kurum adı varsa o, yoksa rol.
  String get subtitle => organizationName ?? roleLabel;

  /// Çevrim içi mi (son 5 dakikada görüldü)?
  bool isOnline(DateTime now) => lastSeenAt != null && now.difference(lastSeenAt!).inMinutes < 5;

  /// `2 yıldır üye`, `5 aydır üye`, `Yeni üye`.
  String tenureLabel(DateTime now) {
    final months = (now.difference(memberSince).inDays / 30.44).floor();
    if (months >= 12) return '${months ~/ 12} yıldır üye';
    return months >= 1 ? '$months aydır üye' : 'Yeni üye';
  }

  /// Güven puanı.
  SellerTrust trust(DateTime now) => SellerTrust.compute(
        badges: badges,
        ratingAvg: ratingAvg,
        ratingCount: ratingCount,
        memberSince: memberSince,
        responseRate: responseRate,
        now: now,
      );

  /// Herkese açık profil adresi.
  String get routePath => '/uye/$id';

  @override
  List<Object?> get props => [
        id,
        displayName,
        avatarPath,
        role,
        badges,
        ratingAvg,
        ratingCount,
        listingCount,
        memberSince,
        organizationName,
        organizationType,
        responseRate,
        responseTimeMinutes,
        lastSeenAt,
      ];
}

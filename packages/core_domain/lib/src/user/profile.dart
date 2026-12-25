import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/tr_text.dart';
import '../common/value_equality.dart';
import '../location/place_ref.dart';
import 'seller_summary.dart';
import 'seller_trust.dart';
import 'user_role.dart';
import 'verification.dart';

/// Kullanıcının herkese açık profili.
@immutable
class Profile with ValueEquality {
  /// Profil oluşturur.
  const Profile({
    required this.id,
    required this.role,
    required this.displayName,
    required this.place,
    required this.memberSince,
    this.avatarUrl,
    this.bio,
    this.lastSeenAt,
    this.badges = VerificationBadges.none,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.listingCount = 0,
    this.responseRate,
    this.responseTimeMinutes,
    this.organizationId,
    this.organizationName,
  });

  /// Kullanıcı kimliği (uuid = auth kullanıcı kimliği).
  final String id;

  /// Rol.
  final UserRole role;

  /// Görünen ad.
  final String displayName;

  /// Profil fotoğrafı.
  final String? avatarUrl;

  /// Kısa tanıtım yazısı.
  final String? bio;

  /// Konum.
  final PlaceRef place;

  /// Üyelik tarihi.
  final DateTime memberSince;

  /// Son görülme.
  final DateTime? lastSeenAt;

  /// Onaylı rozetler.
  final VerificationBadges badges;

  /// Ortalama puan (0 … 5).
  final double ratingAvg;

  /// Yorum sayısı.
  final int ratingCount;

  /// Yayındaki ilan sayısı.
  final int listingCount;

  /// Mesajlara yanıt oranı (0 … 1).
  final double? responseRate;

  /// Ortalama yanıt süresi (dakika).
  final int? responseTimeMinutes;

  /// Bağlı kurum kimliği.
  final String? organizationId;

  /// Bağlı kurum adı.
  final String? organizationName;

  /// İlan kartlarına gömülen özet.
  SellerSummary get summary => SellerSummary(
        id: id,
        displayName: displayName,
        avatarUrl: avatarUrl,
        role: role,
        badges: badges,
        ratingAvg: ratingAvg,
        ratingCount: ratingCount,
        memberSince: memberSince,
        organizationName: organizationName,
      );

  /// Onaylı satıcı mı?
  bool get isVerified => badges.isVerified;

  /// Puanı var mı?
  bool get hasRating => ratingCount > 0;

  /// Avatar yokken gösterilen baş harfler.
  String get initials => TrText.initials(displayName);

  /// `Mayıs 2024'ten beri üye`.
  String get memberSinceLabel => Fmt.memberSince(memberSince);

  /// `4,8 (32)`; yorum yoksa `Henüz değerlendirilmedi`.
  String get ratingLabel => hasRating
      ? Fmt.ratingWithCount(ratingAvg, ratingCount)
      : 'Henüz değerlendirilmedi';

  /// `Genellikle 15 dk içinde yanıtlar`; veri yoksa `null`.
  String? get responseTimeLabel {
    final minutes = responseTimeMinutes;
    if (minutes == null) return null;
    return 'Genellikle ${Fmt.durationMinutes(minutes)} içinde yanıtlar';
  }

  /// `Yanıt oranı %92`; veri yoksa `null`.
  String? get responseRateLabel {
    final rate = responseRate;
    if (rate == null) return null;
    return 'Yanıt oranı ${Fmt.percent((rate * 100).round())}';
  }

  /// Son 5 dakikada görüldüyse çevrimiçi sayılır.
  bool isOnline(DateTime now) {
    final seen = lastSeenAt;
    return seen != null && now.difference(seen).inMinutes < 5;
  }

  /// Satıcı kartındaki güven puanı.
  SellerTrust trust(DateTime now) => SellerTrust.compute(
        badges: badges,
        ratingAvg: ratingAvg,
        ratingCount: ratingCount,
        memberSince: memberSince,
        responseRate: responseRate,
        now: now,
      );

  /// Herkese açık profil yolu: `/profil/<id>`.
  String get routePath => '/profil/$id';

  /// Değiştirilmiş kopya (`null` verilen alanlar korunur).
  Profile copyWith({
    UserRole? role,
    String? displayName,
    String? avatarUrl,
    String? bio,
    PlaceRef? place,
    DateTime? lastSeenAt,
    VerificationBadges? badges,
    double? ratingAvg,
    int? ratingCount,
    int? listingCount,
    double? responseRate,
    int? responseTimeMinutes,
    String? organizationId,
    String? organizationName,
  }) =>
      Profile(
        id: id,
        role: role ?? this.role,
        displayName: displayName ?? this.displayName,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        bio: bio ?? this.bio,
        place: place ?? this.place,
        memberSince: memberSince,
        lastSeenAt: lastSeenAt ?? this.lastSeenAt,
        badges: badges ?? this.badges,
        ratingAvg: ratingAvg ?? this.ratingAvg,
        ratingCount: ratingCount ?? this.ratingCount,
        listingCount: listingCount ?? this.listingCount,
        responseRate: responseRate ?? this.responseRate,
        responseTimeMinutes: responseTimeMinutes ?? this.responseTimeMinutes,
        organizationId: organizationId ?? this.organizationId,
        organizationName: organizationName ?? this.organizationName,
      );

  @override
  List<Object?> get props => [
        id,
        role,
        displayName,
        avatarUrl,
        bio,
        place,
        memberSince,
        lastSeenAt,
        badges,
        ratingAvg,
        ratingCount,
        listingCount,
        responseRate,
        responseTimeMinutes,
        organizationId,
        organizationName,
      ];
}

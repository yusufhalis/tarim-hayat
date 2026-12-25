import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/tr_text.dart';
import '../common/value_equality.dart';
import 'user_role.dart';
import 'verification.dart';

/// İlan kartına gömülen satıcı özeti (profilin küçük bir dilimi).
@immutable
class SellerSummary with ValueEquality {
  /// Satıcı özeti oluşturur.
  const SellerSummary({
    required this.id,
    required this.displayName,
    required this.memberSince,
    this.avatarUrl,
    this.role = UserRole.producer,
    this.badges = VerificationBadges.none,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.organizationName,
  });

  /// Kullanıcı kimliği (uuid).
  final String id;

  /// Görünen ad.
  final String displayName;

  /// Profil fotoğrafı.
  final String? avatarUrl;

  /// Rol.
  final UserRole role;

  /// Onaylı rozetler.
  final VerificationBadges badges;

  /// Ortalama puan (0 … 5; yorum yoksa 0).
  final double ratingAvg;

  /// Yorum sayısı.
  final int ratingCount;

  /// Üyelik tarihi.
  final DateTime memberSince;

  /// Bağlı kurum adı (varsa).
  final String? organizationName;

  /// Onaylı satıcı mı?
  bool get isVerified => badges.isVerified;

  /// Puanı var mı?
  bool get hasRating => ratingCount > 0;

  /// `4,8 (32)`; yorum yoksa `Henüz değerlendirilmedi`.
  String get ratingLabel => hasRating
      ? Fmt.ratingWithCount(ratingAvg, ratingCount)
      : 'Henüz değerlendirilmedi';

  /// `Mayıs 2024'ten beri üye`.
  String get memberSinceLabel => Fmt.memberSince(memberSince);

  /// Avatar yokken gösterilen baş harfler; ör. `AY`.
  String get initials => TrText.initials(displayName);

  /// Kurum adı varsa o, yoksa rolün kısa adı.
  String get subtitle => organizationName ?? role.shortLabel;

  /// Herkese açık profil yolu: `/profil/<id>`.
  String get routePath => '/profil/$id';

  @override
  List<Object?> get props => [
        id,
        displayName,
        avatarUrl,
        role,
        badges,
        ratingAvg,
        ratingCount,
        memberSince,
        organizationName,
      ];
}

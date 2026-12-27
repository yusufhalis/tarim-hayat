import 'package:meta/meta.dart';

import 'verification.dart';

/// Güven düzeyi (satıcı kartındaki etiket).
enum SellerTrustLevel {
  /// 75 ve üzeri.
  high('Yüksek güven', 'success'),

  /// 50 – 74.
  good('İyi güven', 'info'),

  /// 25 – 49.
  medium('Orta güven', 'warning'),

  /// 25'in altı.
  low('Yeni üye', 'neutral');

  const SellerTrustLevel(this.label, this.tone);

  /// Türkçe etiket; ör. `Yüksek güven`.
  final String label;

  /// Renk tonu anahtarı: `success`, `info`, `warning`, `neutral`.
  final String tone;
}

/// Satıcı güven puanı (0 … 100) ve dökümü.
///
/// Puan dört bileşenden oluşur:
///
/// * Doğrulamalar — en çok 50 (telefon 10, kimlik 20, ÇKS 10, mesleki 10)
/// * Değerlendirmeler — en çok 25 (ortalama puan; 10 yoruma kadar ağırlıklı)
/// * Üyelik süresi — en çok 15 (24 ayda tam puan)
/// * Yanıt oranı — en çok 10
///
/// ```dart
/// final trust = profile.trust(DateTime.now());
/// Text('${trust.score} • ${trust.label}'); // 82 • Yüksek güven
/// ```
@immutable
class SellerTrust {
  const SellerTrust._({
    required this.score,
    required this.verificationPoints,
    required this.ratingPoints,
    required this.tenurePoints,
    required this.responsePoints,
  });

  /// Güven puanını hesaplar.
  factory SellerTrust.compute({
    required VerificationBadges badges,
    required double ratingAvg,
    required int ratingCount,
    required DateTime memberSince,
    required DateTime now,
    double? responseRate,
  }) {
    final verification = (badges.phone ? 10 : 0) +
        (badges.identity ? 20 : 0) +
        (badges.cks ? 10 : 0) +
        (badges.professional || badges.vet ? 10 : 0);

    var rating = 0;
    if (ratingCount > 0) {
      final quality = ((ratingAvg - 1) / 4).clamp(0.0, 1.0);
      final confidence = (ratingCount / 10).clamp(0.0, 1.0);
      rating = (25 * quality * confidence).round();
    }

    final months = now.difference(memberSince).inDays / 30.44;
    final tenure = (15 * (months / 24).clamp(0.0, 1.0)).round();

    final response =
        responseRate == null ? 0 : (10 * responseRate.clamp(0.0, 1.0)).round();

    return SellerTrust._(
      score: (verification + rating + tenure + response).clamp(0, 100),
      verificationPoints: verification,
      ratingPoints: rating,
      tenurePoints: tenure,
      responsePoints: response,
    );
  }

  /// Toplam puan (0 … 100).
  final int score;

  /// Doğrulamalardan gelen puan (0 … 50).
  final int verificationPoints;

  /// Değerlendirmelerden gelen puan (0 … 25).
  final int ratingPoints;

  /// Üyelik süresinden gelen puan (0 … 15).
  final int tenurePoints;

  /// Yanıt oranından gelen puan (0 … 10).
  final int responsePoints;

  /// Güven düzeyi.
  SellerTrustLevel get level => switch (score) {
        >= 75 => SellerTrustLevel.high,
        >= 50 => SellerTrustLevel.good,
        >= 25 => SellerTrustLevel.medium,
        _ => SellerTrustLevel.low,
      };

  /// Türkçe etiket; ör. `Yüksek güven`.
  String get label => level.label;

  /// İlerleme çubuğu için oran (0 … 1).
  double get fraction => score / 100;

  /// Puan dökümü (etiket, alınan puan, en yüksek puan).
  List<({String label, int points, int max})> get breakdown => [
        (label: 'Doğrulamalar', points: verificationPoints, max: 50),
        (label: 'Değerlendirmeler', points: ratingPoints, max: 25),
        (label: 'Üyelik süresi', points: tenurePoints, max: 15),
        (label: 'Yanıt oranı', points: responsePoints, max: 10),
      ];

  @override
  bool operator ==(Object other) =>
      other is SellerTrust &&
      other.score == score &&
      other.verificationPoints == verificationPoints &&
      other.ratingPoints == ratingPoints &&
      other.tenurePoints == tenurePoints &&
      other.responsePoints == responsePoints;

  @override
  int get hashCode => Object.hash(
        score,
        verificationPoints,
        ratingPoints,
        tenurePoints,
        responsePoints,
      );

  @override
  String toString() => 'SellerTrust($score, ${level.name})';
}

import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/value_equality.dart';
import '../location/place_ref.dart';
import 'seller_summary.dart';

/// Üye profili: özet + tanıtım yazısı + konum.
@immutable
class Profile with ValueEquality {
  /// Profil oluşturur.
  const Profile({required this.summary, this.bio, this.place, this.organizationId, this.isSuspended = false});

  /// Herkese açık özet (ad, rol, rozet, puan).
  final SellerSummary summary;

  /// Tanıtım yazısı.
  final String? bio;

  /// İl / ilçe; seçilmediyse `null`.
  final PlaceRef? place;

  /// Bağlı kurumun kimliği.
  final String? organizationId;

  /// Hesap askıda mı?
  final bool isSuspended;

  /// `Genellikle 15 dk içinde yanıtlar`; veri yoksa `null`.
  String? get responseTimeLabel {
    final minutes = summary.responseTimeMinutes;
    return minutes == null ? null : 'Genellikle ${Fmt.durationMinutes(minutes)} içinde yanıtlar';
  }

  /// `Yanıt oranı %96`; veri yoksa `null`.
  String? get responseRateLabel {
    final rate = summary.responseRate;
    return rate == null ? null : 'Yanıt oranı ${Fmt.percent((rate * 100).round())}';
  }

  @override
  List<Object?> get props => [summary, bio, place, organizationId, isSuspended];
}

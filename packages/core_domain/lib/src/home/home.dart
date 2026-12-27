/// Ana sayfa ve profil özetleri.
library;

import '../herd/herd.dart';
import '../messaging/messaging.dart';

/// Kullanıcının ana sayfa özeti.
class DashboardData {
  /// Özet oluşturur.
  const DashboardData({this.offersToday = 0, this.pendingOffers = 0, this.tasksSoon = 0, this.vaccinesSoon = 0, this.herd = const HerdOverview(), this.conversations = const []});

  /// Bugün gelen teklif.
  final int offersToday;

  /// Yanıt bekleyen teklif.
  final int pendingOffers;

  /// Yaklaşan sürü görevi.
  final int tasksSoon;

  /// Yaklaşan aşı.
  final int vaccinesSoon;

  /// Sürü özeti.
  final HerdOverview herd;

  /// Son sohbetler (en çok 3).
  final List<Conversation> conversations;
}

/// Profil sayıları.
class ProfileStats {
  /// Sayıları oluşturur.
  const ProfileStats({this.liveListings = 0, this.views30d = 0, this.viewsDeltaPct, this.pendingOffers = 0, this.favoriteCount = 0});

  /// Yayındaki ilan.
  final int liveListings;

  /// Son 30 gün görüntülenme.
  final int views30d;

  /// Önceki 30 güne göre değişim (%).
  final double? viewsDeltaPct;

  /// Yanıt bekleyen teklif.
  final int pendingOffers;

  /// Favori ilan.
  final int favoriteCount;
}

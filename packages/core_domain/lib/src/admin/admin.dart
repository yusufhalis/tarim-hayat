/// Yönetim paneli.
library;

import '../user/seller_summary.dart';
import '../user/verification.dart';

/// Panel sayıları.
class AdminOverview {
  /// Sayıları oluşturur.
  const AdminOverview({
    this.listingsToday = 0,
    this.listingsDeltaPct,
    this.membersToday = 0,
    this.membersDeltaPct,
    this.memberCount = 0,
    this.liveListings = 0,
    this.escrowTotal = 0,
    this.openDisputes = 0,
    this.pendingListings = 0,
    this.pendingVerifications = 0,
    this.openReports = 0,
    this.openTickets = 0,
    this.dailyListings = const [],
    this.isAdmin = false,
  });

  /// Bugün verilen ilan.
  final int listingsToday;

  /// Düne göre değişim (%).
  final double? listingsDeltaPct;

  /// Bugün üye olan.
  final int membersToday;

  /// Düne göre değişim (%).
  final double? membersDeltaPct;

  /// Toplam üye.
  final int memberCount;

  /// Yayındaki ilan.
  final int liveListings;

  /// Emanetteki tutar (TL).
  final double escrowTotal;

  /// Açık uyuşmazlık.
  final int openDisputes;

  /// Onay bekleyen ilan.
  final int pendingListings;

  /// Bekleyen belge.
  final int pendingVerifications;

  /// Açık şikâyet.
  final int openReports;

  /// Yanıt bekleyen destek talebi.
  final int openTickets;

  /// Son 14 günün ilan sayıları.
  final List<({DateTime day, int count})> dailyListings;

  /// Oturum sahibi yönetici mi (moderatör değil)?
  final bool isAdmin;
}

/// Sistem sağlığı.
class AdminHealth {
  /// Ölçümleri oluşturur.
  const AdminHealth({this.avgApiMs, this.cacheHitPct, this.connections = 0, this.maxConnections = 0, this.databaseMb = 0, this.databaseLimitMb = 500, this.jobs = const []});

  /// Ortalama sorgu süresi (ms).
  final double? avgApiMs;

  /// Bellekten okuma oranı (%).
  final double? cacheHitPct;

  /// Açık bağlantı.
  final int connections;

  /// Bağlantı sınırı.
  final int maxConnections;

  /// Veritabanı boyutu (MB).
  final double databaseMb;

  /// Boyut sınırı (MB).
  final double databaseLimitMb;

  /// Zamanlanmış işler.
  final List<({String job, DateTime? lastRunAt, String? error})> jobs;
}

/// Üye satırı.
class AdminUser {
  /// Satır oluşturur.
  const AdminUser({required this.user, this.fullName, this.email, this.phone, this.isSuspended = false, this.staffRole, this.verified});

  /// Üye özeti.
  final SellerSummary user;

  /// Yasal ad.
  final String? fullName;

  /// E-posta.
  final String? email;

  /// Telefon.
  final String? phone;

  /// Askıda mı?
  final bool isSuspended;

  /// Personel rolü (`moderator`, `admin`).
  final String? staffRole;

  /// Onaylı belge türleri; sunucu bildirmediyse `null`.
  final List<VerificationType>? verified;

  /// Yöneticinin geri alabileceği rozetler. Tür listesi yoksa profildeki rozetlerden çıkarılır;
  /// mesleki rozetin işletme mi taşıma belgesinden mi geldiği o zaman bilinmez, ikisi de sunulur.
  List<VerificationType> get revocable =>
      verified ??
      [
        if (user.badges.identity) VerificationType.identity,
        if (user.badges.cks) VerificationType.cks,
        if (user.badges.vet) VerificationType.vetDiploma,
        if (user.badges.professional) ...[VerificationType.company, VerificationType.vehiclePermit],
      ];
}

/// Ekip üyelerinin yaptığı bir işlem (denetim kaydı).
class AuditEntry {
  /// Kayıt oluşturur.
  const AuditEntry({required this.id, required this.action, required this.entity, required this.createdAt, this.entityId, this.actor});

  /// Kimlik.
  final int id;

  /// İşlem kodu (`listing_status`, `setting_changed` …).
  final String action;

  /// Etkilenen tablo.
  final String entity;

  /// Etkilenen kaydın kimliği.
  final String? entityId;

  /// İşlemi yapanın görünen adı; zamanlanmış işlerde `null`.
  final String? actor;

  /// Zaman.
  final DateTime createdAt;
}

/// Sunucu ayarı.
class AppSetting {
  /// Ayar oluşturur.
  const AppSetting({required this.key, required this.value, this.description});

  /// Anahtar.
  final String key;

  /// Değer (JSON).
  final Object? value;

  /// Açıklama.
  final String? description;
}

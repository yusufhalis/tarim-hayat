/// Saha hizmetleri: kiralama, nakliye, veteriner.
library;

import '../listing/listing_enums.dart';
import '../listing/listing_models.dart';
import '../location/place_ref.dart';
import '../user/seller_summary.dart';

/// Kiralama fiyat hesabı.
class RentalQuote {
  /// Hesap oluşturur.
  const RentalQuote({required this.days, required this.available, this.total, this.deposit, this.withOperator = false, this.fuelIncluded, this.minDays, this.minDaysOk = true});

  /// Gün sayısı.
  final int days;

  /// Toplam (TL); fiyat günlüğe çevrilemiyorsa `null`.
  final double? total;

  /// Depozito.
  final double? deposit;

  /// Operatör dahil mi?
  final bool withOperator;

  /// Yakıt dahil mi (belirtilmediyse `null`)?
  final bool? fuelIncluded;

  /// En az gün.
  final int? minDays;

  /// En az gün şartı sağlandı mı?
  final bool minDaysOk;

  /// Bu tarihler boş mu?
  final bool available;
}

/// Toplu siparişin tutarı (TL); fiyat yazılmamışsa ya da birim çevrilemiyorsa `null`.
///
/// [unit] ilanın satış birimidir (`ton`, `kg`, `bag`, `bale`). Sunucudaki
/// `request_bulk_order` ile kuruşu kuruşuna aynı hesaptır: kilogram fiyatı
/// yuvarlanmadan çarpılır.
double? bulkOrderTotal(Listing listing, double quantity, String unit) {
  final price = listing.price ?? 0;
  if (price <= 0) return null;
  final package = listing.specs.number('package_weight_kg')?.toDouble() ?? 0;
  final kg = switch (unit) { 'ton' => quantity * 1000, 'kg' => quantity, _ when package > 0 => quantity * package, _ => null };
  final total = switch (listing.priceUnit) {
    PriceUnit.perBag when unit == 'bag' => price * quantity,
    PriceUnit.perBale when unit == 'bale' => price * quantity,
    PriceUnit.perKg when kg != null => price * kg,
    PriceUnit.perTon when kg != null => price * kg / 1000,
    PriceUnit.perBag || PriceUnit.perBale when kg != null && package > 0 => price * kg / package,
    _ => null,
  };
  return total == null ? null : (total * 100).round() / 100;
}

/// Dolu tarih aralığı.
typedef BusyRange = ({DateTime from, DateTime to, bool manual});

/// Nakliye tahmini.
class TransportEstimate {
  /// Tahmin oluşturur.
  const TransportEstimate({required this.distanceKm, required this.durationHours, this.priceMin, this.priceMax, this.sampleCount = 0});

  /// Yol mesafesi (km).
  final int distanceKm;

  /// Süre (saat).
  final double durationHours;

  /// İlanlardan hesaplanan alt fiyat; yeterli ilan yoksa `null`.
  final double? priceMin;

  /// Üst fiyat.
  final double? priceMax;

  /// Hesaba giren ilan sayısı.
  final int sampleCount;
}

/// Randevu saati.
typedef VetSlot = ({String time, DateTime at, bool available});

/// Haftalık çalışma saatleri: gün (1 = Pazartesi) → saatler.
typedef VetHours = Map<int, List<String>>;

/// Acil çağrıya yanıt verebilecek hekim.
typedef EmergencyVet = ({Listing listing, double? distanceKm});

/// Acil hekim çağrısı.
class VetEmergency {
  /// Çağrı oluşturur.
  const VetEmergency({
    required this.id,
    required this.status,
    required this.description,
    required this.createdAt,
    this.place,
    this.isMine = false,
    this.requester,
    this.phone,
    this.vet,
    this.conversationId,
    this.calledCount = 0,
    this.vets = const [],
    this.nearest = const [],
    this.distanceKm,
  });

  /// Kimlik.
  final String id;

  /// `open`, `accepted`, `closed`, `cancelled`, `expired`.
  final String status;

  /// Çağıranın yazdığı açıklama.
  final String description;

  /// Konum.
  final PlaceRef? place;

  /// Zaman.
  final DateTime createdAt;

  /// Çağrıyı oturum sahibi mi açtı?
  final bool isMine;

  /// Çağıran üye.
  final SellerSummary? requester;

  /// Aranacak telefon (çağrı açıkken haber verilen hekimlere, sonra yalnızca kabul edene).
  final String? phone;

  /// Kabul eden hekim.
  final SellerSummary? vet;

  /// Kabul edilince açılan sohbet.
  final String? conversationId;

  /// Haber verilen hekim sayısı.
  final int calledCount;

  /// Haber verilen hekimler.
  final List<EmergencyVet> vets;

  /// Menzilde kimse yoksa en yakın hekim.
  final List<EmergencyVet> nearest;

  /// Hekime uzaklık (gelen çağrılarda).
  final double? distanceKm;

  /// Hâlâ yanıt bekliyor mu?
  bool get isOpen => status == 'open';

  /// Hekim kabul etti mi?
  bool get isAccepted => status == 'accepted';
}

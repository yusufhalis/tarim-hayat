/// Piyasa endeksi.
library;

import '../common/fmt.dart';
import '../location/region.dart';

/// Piyasada izlenen ürün.
class MarketProduct {
  /// Ürün oluşturur.
  const MarketProduct({required this.slug, required this.name, required this.unit, this.price, this.day, this.source, this.fromListings = false, this.changePct, this.series = const []});

  /// Adres parçası.
  final String slug;

  /// Ad.
  final String name;

  /// Birim (`TL/kg`).
  final String unit;

  /// Son fiyat; henüz girilmediyse `null`.
  final double? price;

  /// Fiyatın günü.
  final DateTime? day;

  /// Kaynak; ör. `Ulusal Süt Konseyi`.
  final String? source;

  /// TarımHayat ilanlarının ortancası mı?
  final bool fromListings;

  /// Aynı kaynağın dört hafta önceki fiyatına göre değişim (%).
  final double? changePct;

  /// Aylık ortalamalar (eskiden yeniye).
  final List<({DateTime month, double price})> series;

  /// Fiyat girilmiş mi?
  bool get hasPrice => price != null;

  /// `512,50`, `9.480`.
  String get priceText => price == null ? Fmt.dash : Fmt.number(price!, decimals: price! % 1 == 0 ? 0 : 2, trimZeros: false);
}

/// Bölgesel et fiyatı.
class RegionalPrice {
  /// Satır oluşturur.
  const RegionalPrice({required this.region, this.beef, this.lamb, this.day, this.source});

  /// Bölge.
  final Region region;

  /// Dana karkas (TL/kg).
  final double? beef;

  /// Kuzu karkas (TL/kg).
  final double? lamb;

  /// Gün.
  final DateTime? day;

  /// Kaynak.
  final String? source;
}

/// Piyasa notu.
class MarketBulletin {
  /// Not oluşturur.
  const MarketBulletin({required this.id, required this.title, required this.body, required this.tone, required this.publishedOn});

  /// Kimlik.
  final String id;

  /// Başlık.
  final String title;

  /// Metin.
  final String body;

  /// Renk tonu (`brand`, `gold` …).
  final String tone;

  /// Yayın günü.
  final DateTime publishedOn;
}

/// Piyasa sayfası.
class MarketOverview {
  /// Sayfa verisi oluşturur.
  const MarketOverview({this.products = const [], this.regions = const [], this.bulletins = const []});

  /// Ürünler.
  final List<MarketProduct> products;

  /// Bölgeler.
  final List<RegionalPrice> regions;

  /// Notlar.
  final List<MarketBulletin> bulletins;

  /// Fiyatı girilmiş ürünler.
  List<MarketProduct> get priced => [for (final p in products) if (p.hasPrice) p];

  /// En güncel fiyat günü.
  DateTime? get updatedAt => priced.map((p) => p.day).nonNulls.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
}

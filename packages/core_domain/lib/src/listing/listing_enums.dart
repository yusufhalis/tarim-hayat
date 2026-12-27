import '../common/enum_contracts.dart';

/// İlan türü.
enum ListingKind implements DbEnum, Labeled {
  /// Hayvan alım-satım.
  animal('animal', 'Hayvan Alım-Satım', '/ilanlar/hayvan'),

  /// Satılık makine.
  machinery('machinery', 'Tarım Makinesi', '/makine-pazari'),

  /// Kiralık makine.
  rental('rental', 'Kiralama', '/kiralama'),

  /// Yem ve tarımsal ürün.
  feed('feed', 'Yem ve Ürün', '/yem-ve-urunler'),

  /// Çoban / işçi ilanı.
  job('job', 'Çoban İlanı', '/coban-ilanlari'),

  /// Veteriner hizmeti.
  vet('vet', 'Veteriner', '/veteriner-hizmetleri'),

  /// Nakliye.
  transport('transport', 'Nakliye', '/nakliye-agi'),

  /// Diğer.
  other('other', 'Diğer', '/yem-ve-urunler');

  const ListingKind(this.dbValue, this.label, this.marketPath);

  @override
  final String dbValue;

  @override
  final String label;

  /// Bu türün listelendiği sayfa.
  final String marketPath;

  /// Veritabanı değerinden; bilinmiyorsa [other].
  static ListingKind fromDb(String? value) => values.byDb(value, orElse: other);
}

/// İlan durumu.
enum ListingStatus implements DbEnum, Labeled {
  /// Taslak.
  draft('draft', 'Taslak'),

  /// Moderasyon bekliyor.
  pending('pending', 'Onay bekliyor'),

  /// Yayında.
  active('active', 'Yayında'),

  /// Ayrıldı (kapora / anlaşma).
  reserved('reserved', 'Ayrıldı'),

  /// Satıldı.
  sold('sold', 'Satıldı'),

  /// Süresi doldu.
  expired('expired', 'Süresi doldu'),

  /// Reddedildi.
  rejected('rejected', 'Reddedildi'),

  /// Yayından kaldırıldı.
  archived('archived', 'Yayında değil');

  const ListingStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Pazarda görünüyor mu?
  bool get isLive => this == active || this == reserved;

  /// Veritabanı değerinden.
  static ListingStatus fromDb(String? value) => values.byDb(value, orElse: active);
}

/// Fiyat birimi.
enum PriceUnit implements DbEnum, Labeled {
  /// Toplam.
  total('total', 'Toplam', null),

  /// Baş başına.
  perHead('per_head', 'Baş', 'baş'),

  /// Kilogram.
  perKg('per_kg', 'Kg', 'kg'),

  /// Ton.
  perTon('per_ton', 'Ton', 'ton'),

  /// Çuval.
  perBag('per_bag', 'Çuval', 'çuval'),

  /// Balya.
  perBale('per_bale', 'Balya', 'balya'),

  /// Günlük.
  perDay('per_day', 'Gün', 'gün'),

  /// Haftalık.
  perWeek('per_week', 'Hafta', 'hafta'),

  /// Aylık.
  perMonth('per_month', 'Ay', 'ay'),

  /// Sezonluk.
  perSeason('per_season', 'Sezon', 'sezon'),

  /// Saatlik.
  perHour('per_hour', 'Saat', 'saat'),

  /// Kilometre.
  perKm('per_km', 'Km', 'km'),

  /// Muayene.
  perVisit('per_visit', 'Muayene', 'muayene'),

  /// Dekar.
  perDecare('per_decare', 'Dekar', 'dekar'),

  /// Litre.
  perLiter('per_liter', 'Litre', 'lt'),

  /// Uygulama.
  perService('per_service', 'Uygulama', 'uygulama');

  const PriceUnit(this.dbValue, this.label, this.suffix);

  @override
  final String dbValue;

  @override
  final String label;

  /// Fiyatın yanındaki ek (`125.000 TL / baş`); toplamda `null`.
  final String? suffix;

  /// Veritabanı değerinden.
  static PriceUnit fromDb(String? value) => values.byDb(value, orElse: total);

  /// Bu türde ilan verilirken sunulan birimler (ilki varsayılan).
  static List<PriceUnit> forKind(ListingKind kind) => switch (kind) {
        ListingKind.animal => const [total, perHead, perKg],
        ListingKind.machinery => const [total],
        ListingKind.rental => const [perDay, perWeek, perMonth, perSeason, perHour, perDecare],
        ListingKind.feed => const [perTon, perBag, perBale, perKg, total],
        ListingKind.job => const [perMonth, perDay, perSeason],
        ListingKind.vet => const [perVisit, perHead, perService, total],
        ListingKind.transport => const [perKm, total],
        ListingKind.other => const [total, perKg, perTon, perLiter],
      };
}

/// Arama sıralaması.
enum ListingSort implements DbEnum, Labeled {
  /// Önerilen (öne çıkan, yakın, yeni).
  recommended('recommended', 'Önerilen'),

  /// En yakın; ölçütte `lat` + `lng` ister.
  nearest('nearest', 'En yakın'),

  /// En yeni.
  newest('newest', 'En yeni'),

  /// Fiyat artan.
  priceAsc('price_asc', 'Fiyat: artan'),

  /// Fiyat azalan.
  priceDesc('price_desc', 'Fiyat: azalan');

  const ListingSort(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// [kinds] aranırken gösterilen ad. Yalnızca yem aranıyorsa sunucu kilogram
  /// fiyatına göre sıralar (çuval, ton ve kilo fiyatı karşılaştırılabilsin).
  String labelFor(List<ListingKind> kinds) {
    if (kinds.length != 1 || kinds.single != ListingKind.feed) return label;
    return switch (this) { priceAsc => 'Kilogram fiyatı: artan', priceDesc => 'Kilogram fiyatı: azalan', _ => label };
  }
}

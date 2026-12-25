// Örnek (tanıtım) içerik. Veritabanı bağlandığında bu dosyanın yerini gerçek veri alır.
import 'dart:typed_data';

String fmtInt(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      b.write('.');
    }
    b.write(s[i]);
  }
  return (v < 0 ? '-' : '') + b.toString();
}

String fmtTl(num v) => '${fmtInt(v)} TL';

/// Paketlenmiş fotoğraflar (packages/core_ui/assets/images altında).
abstract final class Img {
  static const heroSunrise = 'hero/pasture_sunrise_01.jpg';
  static const heroGold = 'hero/pasture_sunrise_02.jpg';
  static const heroDawn = 'hero/pasture_sunrise_03.jpg';
  static const greenHerd = 'hero/green_pasture_herd_01.jpg';
  static const alpine = 'hero/green_pasture_herd_02.jpg';
  static const highland = 'hero/highland_flock_01.jpg';
  static const steppe = 'hero/steppe_hills_01.jpg';
  static const tractorDusk = 'hero/tractor_dusk_01.jpg';
  static const wheatSunset = 'hero/wheat_sunset_02.jpg';
  static const aerial = 'hero/aerial_farmland_02.jpg';
}

enum ListingKind { animal, machinery, rental, feed, job, vet, transport }

class Listing {
  const Listing({
    required this.id,
    required this.kind,
    required this.title,
    required this.city,
    required this.district,
    required this.seller,
    this.price,
    this.unit,
    this.pricePrefix,
    this.image,
    this.specs = const <String>[],
    this.tags = const <String>[],
    this.badge,
    this.featured = false,
    this.urgent = false,
    this.sellerRole = 'Bireysel Üretici',
    this.verified = true,
    this.rating = 4.7,
    this.reviews = 18,
    this.days = 1,
    this.description = '',
    this.attrs = const <String, String>{},
    this.photos = const <String>[],
  });

  final String id;
  final ListingKind kind;
  final String title;
  final String city;
  final String district;
  final String seller;
  final int? price;
  final String? unit;
  final String? pricePrefix;
  final String? image;
  final List<String> specs;
  final List<String> tags;
  final String? badge;
  final bool featured;
  final bool urgent;
  final String sellerRole;
  final bool verified;
  final double rating;
  final int reviews;
  final int days;
  final String description;
  final Map<String, String> attrs;

  /// Satıcının eklediği fotoğraflar; boşsa sayfa örnek galeri gösterir.
  final List<String> photos;

  String get location => '$city / $district';

  String get priceLabel {
    if (price == null) {
      return 'Fiyat sorunuz';
    }
    if (pricePrefix != null) {
      return '$pricePrefix ${fmtTl(price!)}';
    }
    return unit == null ? fmtTl(price!) : '${fmtTl(price!)} / $unit';
  }

  String get ago => switch (days) { 0 => 'Bugün', 1 => 'Dün', _ => '$days gün önce' };

  String get kindLabel => switch (kind) {
        ListingKind.animal => 'Hayvan Alım-Satım',
        ListingKind.machinery => 'Tarım Makinesi',
        ListingKind.rental => 'Kiralama',
        ListingKind.feed => 'Yem ve Ürün',
        ListingKind.job => 'Çoban İlanı',
        ListingKind.vet => 'Veteriner',
        ListingKind.transport => 'Nakliye',
      };

  String get marketPath => switch (kind) {
        ListingKind.animal => '/ilanlar/hayvan',
        ListingKind.machinery => '/makine-pazari',
        ListingKind.rental => '/kiralama',
        ListingKind.feed => '/yem-ve-urunler',
        ListingKind.job => '/coban-ilanlari',
        ListingKind.vet => '/veteriner-hizmetleri',
        ListingKind.transport => '/nakliye-agi',
      };
}

const _animalDesc =
    'Hayvanımız kendi işletmemizde doğup büyümüştür. Aşıları tamdır, küpe ve pasaport belgeleri mevcuttur. '
    'Yerinde görüp inceleyebilirsiniz; veteriner sağlık raporu teslimatta verilir. Ciddi alıcılarla pazarlık payı vardır.';

const sampleListings = <Listing>[
  // ── Hayvan Alım-Satım ───────────────────────────────────────────────
  Listing(
    id: 'satilik-simental-duve-erzurum-oltu-10482',
    kind: ListingKind.animal,
    title: 'Satılık Simental Düve',
    price: 125000,
    city: 'Erzurum',
    district: 'Oltu',
    image: 'cattle/simental_01.jpg',
    specs: ['2 yaşında', '450 kg'],
    tags: ['Büyükbaş', 'Damızlık'],
    featured: true,
    seller: 'Mehmet Yılmaz',
    rating: 4.9,
    reviews: 32,
    days: 0,
    description: _animalDesc,
    attrs: {'Irk': 'Simental', 'Cinsiyet': 'Dişi', 'Yaş': '2 yaşında', 'Canlı Ağırlık': '450 kg', 'Küpe No': 'TR25 0001 4482', 'Aşı Durumu': 'Tam', 'Gebelik': '4 aylık gebe', 'Sağlık Raporu': 'Var'},
  ),
  Listing(
    id: 'holstein-sut-inegi-konya-eregli-10511',
    kind: ListingKind.animal,
    title: 'Holstein Süt İneği',
    price: 165000,
    city: 'Konya',
    district: 'Ereğli',
    image: 'cattle/holstein_01.jpg',
    specs: ['4 yaşında', '620 kg', '32 lt/gün'],
    tags: ['Büyükbaş', 'Süt Hayvanı'],
    featured: true,
    seller: 'Ereğli Süt Çiftliği',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.8,
    reviews: 57,
    days: 1,
    description: _animalDesc,
    attrs: {'Irk': 'Holstein (Siyah Alaca)', 'Cinsiyet': 'Dişi', 'Yaş': '4 yaşında', 'Canlı Ağırlık': '620 kg', 'Günlük Süt': '32 litre', 'Laktasyon': '2. laktasyon', 'Aşı Durumu': 'Tam', 'Küpe No': 'TR42 0007 1190'},
  ),
  Listing(
    id: 'satilik-akkaraman-koc-erzurum-pasinler-10533',
    kind: ListingKind.animal,
    title: 'Satılık Koç (Akkaraman)',
    price: 18000,
    city: 'Erzurum',
    district: 'Pasinler',
    image: 'sheep_goat/ram_01.jpg',
    specs: ['2 yaşında', '85 kg'],
    tags: ['Küçükbaş', 'Damızlık'],
    seller: 'Hasan Demir',
    rating: 4.6,
    reviews: 11,
    days: 2,
    description: _animalDesc,
    attrs: {'Irk': 'Akkaraman', 'Cinsiyet': 'Erkek', 'Yaş': '2 yaşında', 'Canlı Ağırlık': '85 kg', 'Aşı Durumu': 'Tam', 'Küpe No': 'TR25 0031 0092'},
  ),
  Listing(
    id: 'kurbanlik-tosun-kars-merkez-10540',
    kind: ListingKind.animal,
    title: 'Kurbanlık Tosun',
    price: 98000,
    city: 'Kars',
    district: 'Merkez',
    image: 'cattle/bull_01.jpg',
    specs: ['2,5 yaşında', '520 kg'],
    tags: ['Büyükbaş', 'Kurbanlık'],
    urgent: true,
    seller: 'Kars Besi Çiftliği',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.7,
    reviews: 24,
    days: 1,
    description: _animalDesc,
    attrs: {'Irk': 'Doğu Anadolu Kırmızısı', 'Cinsiyet': 'Erkek', 'Yaş': '2,5 yaşında', 'Canlı Ağırlık': '520 kg', 'Aşı Durumu': 'Tam', 'Kurban Uygunluğu': 'Uygun'},
  ),
  Listing(
    id: 'kuzulu-koyun-20-bas-sivas-zara-10562',
    kind: ListingKind.animal,
    title: '20 Baş Kuzulu Koyun',
    price: 14500,
    unit: 'baş',
    city: 'Sivas',
    district: 'Zara',
    image: 'sheep_goat/flock_01.jpg',
    specs: ['3 yaşında', '20 baş', 'Kuzulu'],
    tags: ['Küçükbaş', 'Damızlık', 'Süt Hayvanı'],
    featured: true,
    seller: 'Ali Kaya',
    rating: 4.8,
    reviews: 19,
    days: 3,
    description: _animalDesc,
    attrs: {'Irk': 'Kangal Akkaraman', 'Cinsiyet': 'Dişi', 'Yaş': '3 yaşında', 'Adet': '20 baş', 'Aşı Durumu': 'Tam', 'Durum': 'Kuzulu'},
  ),
  Listing(
    id: 'besilik-dana-12-bas-balikesir-gonen-10571',
    kind: ListingKind.animal,
    title: 'Besilik Dana (12 Baş)',
    price: 62000,
    unit: 'baş',
    city: 'Balıkesir',
    district: 'Gönen',
    image: 'cattle/calf_03.jpg',
    specs: ['6 aylık', '210 kg', '12 baş'],
    tags: ['Büyükbaş', 'Besilik'],
    seller: 'Gönen Hayvancılık',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.5,
    reviews: 41,
    days: 4,
    description: _animalDesc,
    attrs: {'Irk': 'Simental melezi', 'Cinsiyet': 'Erkek', 'Yaş': '6 aylık', 'Canlı Ağırlık': '210 kg', 'Adet': '12 baş', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'montofon-gebe-duve-erzurum-askale-10588',
    kind: ListingKind.animal,
    title: 'Montofon Gebe Düve',
    price: 138000,
    city: 'Erzurum',
    district: 'Aşkale',
    image: 'cattle/brown_swiss_02.jpg',
    specs: ['2,5 yaşında', '480 kg', '6 aylık gebe'],
    tags: ['Büyükbaş', 'Damızlık', 'Süt Hayvanı'],
    seller: 'Yusuf Aydın',
    rating: 4.9,
    reviews: 8,
    days: 5,
    description: _animalDesc,
    attrs: {'Irk': 'Montofon', 'Cinsiyet': 'Dişi', 'Yaş': '2,5 yaşında', 'Canlı Ağırlık': '480 kg', 'Gebelik': '6 aylık gebe', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'kurbanlik-koc-ankara-polatli-10593',
    kind: ListingKind.animal,
    title: 'Kurbanlık Koç (Merinos)',
    price: 21500,
    city: 'Ankara',
    district: 'Polatlı',
    image: 'sheep_goat/ram_02.jpg',
    specs: ['1,5 yaşında', '78 kg'],
    tags: ['Küçükbaş', 'Kurbanlık'],
    seller: 'Polatlı Ağılı',
    rating: 4.4,
    reviews: 15,
    days: 6,
    description: _animalDesc,
    attrs: {'Irk': 'Merinos', 'Cinsiyet': 'Erkek', 'Yaş': '1,5 yaşında', 'Canlı Ağırlık': '78 kg', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'angus-besi-danasi-bursa-karacabey-10601',
    kind: ListingKind.animal,
    title: 'Angus Besi Danası',
    price: 145000,
    city: 'Bursa',
    district: 'Karacabey',
    image: 'cattle/angus_02.jpg',
    specs: ['18 aylık', '540 kg'],
    tags: ['Büyükbaş', 'Besilik', 'Kurbanlık'],
    seller: 'Karacabey Besi',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.7,
    reviews: 36,
    days: 2,
    description: _animalDesc,
    attrs: {'Irk': 'Angus', 'Cinsiyet': 'Erkek', 'Yaş': '18 aylık', 'Canlı Ağırlık': '540 kg', 'Aşı Durumu': 'Tam', 'Kurban Uygunluğu': 'Sorunuz'},
  ),
  Listing(
    id: 'simental-sut-inegi-burdur-merkez-10604',
    kind: ListingKind.animal,
    title: 'Simental Süt İneği',
    price: 158000,
    city: 'Burdur',
    district: 'Merkez',
    image: 'cattle/simental_04.jpg',
    specs: ['4 yaşında', '640 kg', '26 lt/gün'],
    tags: ['Büyükbaş', 'Süt Hayvanı'],
    seller: 'Göller Süt Kooperatifi',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.8,
    reviews: 63,
    days: 2,
    description: _animalDesc,
    attrs: {'Irk': 'Simental', 'Cinsiyet': 'Dişi', 'Yaş': '4 yaşında', 'Canlı Ağırlık': '640 kg', 'Günlük Süt': '26 litre', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'damizlik-sarole-boga-izmir-odemis-10607',
    kind: ListingKind.animal,
    title: 'Damızlık Şarole Boğa',
    price: 245000,
    city: 'İzmir',
    district: 'Ödemiş',
    image: 'cattle/bull_02.jpg',
    specs: ['3 yaşında', '980 kg'],
    tags: ['Büyükbaş', 'Damızlık'],
    featured: true,
    seller: 'Küçük Menderes Damızlık',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.9,
    reviews: 22,
    days: 3,
    description: _animalDesc,
    attrs: {'Irk': 'Şarole', 'Cinsiyet': 'Erkek', 'Yaş': '3 yaşında', 'Canlı Ağırlık': '980 kg', 'Soy Kütüğü': 'Kayıtlı', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'saanen-sut-kecisi-canakkale-ezine-10612',
    kind: ListingKind.animal,
    title: 'Saanen Süt Keçisi',
    price: 16500,
    unit: 'baş',
    city: 'Çanakkale',
    district: 'Ezine',
    image: 'sheep_goat/goat_02.jpg',
    specs: ['2 yaşında', '3 lt/gün'],
    tags: ['Küçükbaş', 'Süt Hayvanı'],
    seller: 'Ezine Keçi Çiftliği',
    rating: 4.6,
    reviews: 17,
    days: 4,
    description: _animalDesc,
    attrs: {'Irk': 'Saanen melezi', 'Cinsiyet': 'Dişi', 'Yaş': '2 yaşında', 'Günlük Süt': '3 litre', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'simental-erkek-buzagi-erzincan-merkez-10615',
    kind: ListingKind.animal,
    title: 'Simental Erkek Buzağı',
    price: 38000,
    city: 'Erzincan',
    district: 'Merkez',
    image: 'cattle/calf_01.jpg',
    specs: ['3 aylık', '110 kg'],
    tags: ['Büyükbaş', 'Besilik'],
    seller: 'Osman Koç',
    rating: 4.5,
    reviews: 9,
    days: 4,
    description: _animalDesc,
    attrs: {'Irk': 'Simental', 'Cinsiyet': 'Erkek', 'Yaş': '3 aylık', 'Canlı Ağırlık': '110 kg', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'merinos-koyun-50-bas-afyonkarahisar-10618',
    kind: ListingKind.animal,
    title: '50 Baş Merinos Koyun',
    price: 13200,
    unit: 'baş',
    city: 'Afyonkarahisar',
    district: 'Sandıklı',
    image: 'sheep_goat/flock_03.jpg',
    specs: ['2-4 yaş', '50 baş'],
    tags: ['Küçükbaş', 'Damızlık'],
    seller: 'Sandıklı Koyunculuk',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.7,
    reviews: 28,
    days: 5,
    description: _animalDesc,
    attrs: {'Irk': 'Merinos', 'Cinsiyet': 'Dişi', 'Yaş': '2-4 yaş', 'Adet': '50 baş', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'besilik-kuzu-15-bas-van-ercis-10620',
    kind: ListingKind.animal,
    title: 'Besilik Kuzu (15 Baş)',
    price: 7800,
    unit: 'baş',
    city: 'Van',
    district: 'Erciş',
    image: 'sheep_goat/lamb_01.jpg',
    specs: ['3 aylık', '28 kg', '15 baş'],
    tags: ['Küçükbaş', 'Besilik'],
    seller: 'Erciş Mera Birliği',
    rating: 4.4,
    reviews: 13,
    days: 6,
    description: _animalDesc,
    attrs: {'Irk': 'Akkaraman', 'Cinsiyet': 'Erkek', 'Yaş': '3 aylık', 'Canlı Ağırlık': '28 kg', 'Adet': '15 baş', 'Aşı Durumu': 'Tam'},
  ),
  Listing(
    id: 'holstein-gebe-duve-konya-cumra-10624',
    kind: ListingKind.animal,
    title: 'Holstein Gebe Düve',
    price: 148000,
    city: 'Konya',
    district: 'Çumra',
    image: 'cattle/holstein_03.jpg',
    specs: ['2 yaşında', '510 kg', '5 aylık gebe'],
    tags: ['Büyükbaş', 'Damızlık', 'Süt Hayvanı'],
    seller: 'Çumra Damızlık',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.8,
    reviews: 31,
    days: 6,
    description: _animalDesc,
    attrs: {'Irk': 'Holstein (Siyah Alaca)', 'Cinsiyet': 'Dişi', 'Yaş': '2 yaşında', 'Canlı Ağırlık': '510 kg', 'Gebelik': '5 aylık gebe', 'Aşı Durumu': 'Tam'},
  ),

  // ── Tarım Makinesi (satılık) ────────────────────────────────────────
  Listing(
    id: 'satilik-traktor-75-hp-konya-karatay-20114',
    kind: ListingKind.machinery,
    title: '2016 Model Traktör 75 HP',
    price: 1250000,
    city: 'Konya',
    district: 'Karatay',
    image: 'machinery/tractor_red_02.jpg',
    specs: ['2016', '6.000 saat', '75 HP'],
    tags: ['Satılık', 'Traktör'],
    featured: true,
    seller: 'Karatay Tarım Makineleri',
    sellerRole: 'Makine Bayisi',
    rating: 4.7,
    reviews: 63,
    days: 1,
    description: 'Bakımları yetkili serviste yapılmış, klimalı kabinli, 4 çeker traktör. Ön yükleyici ve römork ile birlikte verilebilir. Takas değerlendirilir.',
    attrs: {'Marka': 'New Holland', 'Model': 'TD75', 'Model Yılı': '2016', 'Çalışma Saati': '6.000 saat', 'Motor Gücü': '75 HP', 'Çekiş': '4 çeker', 'Kabin': 'Klimalı', 'Durum': 'İkinci El'},
  ),
  Listing(
    id: 'bicerdover-2019-adana-ceyhan-20131',
    kind: ListingKind.machinery,
    title: 'Biçerdöver 2019 Model',
    price: 6850000,
    city: 'Adana',
    district: 'Ceyhan',
    image: 'machinery/combine_02.jpg',
    specs: ['2019', '2.400 saat', '6 m tabla'],
    tags: ['Satılık', 'Biçerdöver'],
    seller: 'Ceyhan Hasat Hizmetleri',
    sellerRole: 'Makine Bayisi',
    rating: 4.6,
    reviews: 22,
    days: 3,
    description: 'Sezon bakımı yapılmış, hasada hazır biçerdöver. Mısır ve buğday tablaları dahildir.',
    attrs: {'Marka': 'Claas', 'Model': 'Tucano 440', 'Model Yılı': '2019', 'Çalışma Saati': '2.400 saat', 'Tabla Genişliği': '6 m', 'Durum': 'İkinci El'},
  ),
  Listing(
    id: 'romork-10-ton-samsun-bafra-20140',
    kind: ListingKind.machinery,
    title: 'Damperli Römork 10 Ton',
    price: 385000,
    city: 'Samsun',
    district: 'Bafra',
    image: 'machinery/trailer_01.jpg',
    specs: ['2021', '10 ton', 'Damperli'],
    tags: ['Satılık', 'Römork'],
    seller: 'Bafra Tarım',
    sellerRole: 'Makine Bayisi',
    rating: 4.5,
    reviews: 17,
    days: 5,
    description: 'Çift dingil, hidrolik damperli, tahıl kapaklı römork. Lastikleri yenidir.',
    attrs: {'Tür': 'Römork', 'Kapasite': '10 ton', 'Model Yılı': '2021', 'Dingil': 'Çift', 'Durum': 'İkinci El'},
  ),
  Listing(
    id: 'balya-makinesi-tekirdag-hayrabolu-20152',
    kind: ListingKind.machinery,
    title: 'Balya Makinesi (Sıfır)',
    price: 720000,
    city: 'Tekirdağ',
    district: 'Hayrabolu',
    image: 'machinery/baler_01.jpg',
    specs: ['2026', 'Sıfır', 'İpli bağlama'],
    tags: ['Satılık', 'Balya Makinesi'],
    seller: 'Trakya Ziraat Aletleri',
    sellerRole: 'Makine Bayisi',
    rating: 4.8,
    reviews: 36,
    days: 2,
    description: 'Sıfır, faturalı ve 2 yıl garantili balya makinesi. Kredi ve leasing imkânı vardır.',
    attrs: {'Tür': 'Balya Makinesi', 'Model Yılı': '2026', 'Bağlama': 'İpli', 'Garanti': '2 yıl', 'Durum': 'Sıfır'},
  ),

  // ── Kiralama ────────────────────────────────────────────────────────
  Listing(
    id: 'gunluk-kiralik-traktor-erzurum-oltu-30021',
    kind: ListingKind.rental,
    title: 'Operatörlü Kiralık Traktör',
    price: 5000,
    unit: 'gün',
    pricePrefix: 'Günlük',
    city: 'Erzurum',
    district: 'Oltu',
    image: 'machinery/tractor_green_01.jpg',
    specs: ['95 HP', 'Operatörlü', 'Pulluk dahil'],
    tags: ['Kiralık', 'Traktör'],
    featured: true,
    seller: 'Oltu Tarım Kooperatifi',
    sellerRole: 'Kooperatif',
    rating: 4.9,
    reviews: 44,
    days: 1,
    description: 'Deneyimli operatörüyle birlikte günlük veya haftalık kiralanır. Pulluk, diskaro ve römork seçenekleri mevcuttur.',
    attrs: {'Motor Gücü': '95 HP', 'Operatör': 'Dahil', 'En Az Süre': '1 gün', 'Depozito': 'Yok', 'Ekipman': 'Pulluk, diskaro'},
  ),
  Listing(
    id: 'sezonluk-bicerdover-sanliurfa-harran-30034',
    kind: ListingKind.rental,
    title: 'Sezonluk Kiralık Biçerdöver',
    price: 1450,
    unit: 'dekar',
    city: 'Şanlıurfa',
    district: 'Harran',
    image: 'machinery/combine_01.jpg',
    specs: ['Sezonluk', 'Operatörlü', 'Buğday • Arpa'],
    tags: ['Kiralık', 'Biçerdöver'],
    seller: 'Harran Hasat',
    sellerRole: 'Makine Bayisi',
    rating: 4.6,
    reviews: 29,
    days: 4,
    description: 'Hasat sezonu için dekar başı fiyatlandırma. Ekip, nakliye ve yakıt dahildir.',
    attrs: {'Süre': 'Sezonluk', 'Operatör': 'Dahil', 'Ürünler': 'Buğday, arpa, mısır', 'Yakıt': 'Dahil'},
  ),
  Listing(
    id: 'haftalik-ilaclama-makinesi-izmir-odemis-30041',
    kind: ListingKind.rental,
    title: 'Kiralık İlaçlama Makinesi',
    price: 9500,
    unit: 'hafta',
    pricePrefix: 'Haftalık',
    city: 'İzmir',
    district: 'Ödemiş',
    image: 'machinery/sprayer_01.jpg',
    specs: ['1.000 lt', '18 m kanat', 'Operatörsüz'],
    tags: ['Kiralık', 'Ekipman'],
    seller: 'Ödemiş Zirai Hizmetler',
    rating: 4.5,
    reviews: 13,
    days: 6,
    description: 'Çekilir tip, 1.000 litre depolu ilaçlama makinesi. Haftalık ve aylık kiralanır.',
    attrs: {'Depo': '1.000 litre', 'Kanat': '18 m', 'Operatör': 'Hariç', 'Depozito': '10.000 TL'},
  ),

  // ── Yem ve Tarımsal Ürün ────────────────────────────────────────────
  Listing(
    id: 'sut-yemi-21-protein-konya-selcuklu-40007',
    kind: ListingKind.feed,
    title: 'Süt Yemi 21 Protein',
    price: 720,
    unit: 'çuval',
    city: 'Konya',
    district: 'Selçuklu',
    image: 'feed/feed_sacks_01.jpg',
    specs: ['50 kg', '%21 protein', 'Nakliye dahil'],
    tags: ['Yem'],
    featured: true,
    seller: 'Selçuklu Yem Sanayi',
    sellerRole: 'Yem Bayisi',
    rating: 4.8,
    reviews: 88,
    days: 1,
    description: 'Fabrikadan doğrudan satış. 5 ton ve üzeri siparişlerde nakliye ücretsizdir.',
    attrs: {'Tür': 'Süt Yemi', 'Ambalaj': '50 kg çuval', 'Ham Protein': '%21', 'Nakliye': 'Dahil (5 ton üzeri)', 'Satış': 'Toptan • Perakende'},
  ),
  Listing(
    id: 'toptan-arpa-ankara-polatli-40012',
    kind: ListingKind.feed,
    title: 'Arpa (Toptan)',
    price: 9500,
    unit: 'ton',
    city: 'Ankara',
    district: 'Polatlı',
    image: 'feed/grain_barley_01.jpg',
    specs: ['Toptan', 'En az 1 ton', '2026 mahsulü'],
    tags: ['Yem', 'Tarımsal Ürün'],
    seller: 'Polatlı Hububat',
    sellerRole: 'Yem Bayisi',
    rating: 4.6,
    reviews: 34,
    days: 2,
    description: 'Elenmiş, temiz yemlik arpa. Dökme veya çuvallı teslim edilir.',
    attrs: {'Tür': 'Arpa', 'Mahsul Yılı': '2026', 'En Az Sipariş': '1 ton', 'Nakliye': 'Hariç'},
  ),
  Listing(
    id: 'yonca-balyasi-igdir-merkez-40018',
    kind: ListingKind.feed,
    title: 'Yonca Balyası',
    price: 180,
    unit: 'balya',
    city: 'Iğdır',
    district: 'Merkez',
    image: 'feed/hay_bales_02.jpg',
    specs: ['25 kg balya', '3. biçim', 'Kuru'],
    tags: ['Yem'],
    seller: 'Aras Ovası Tarım',
    rating: 4.7,
    reviews: 26,
    days: 3,
    description: 'Yağmur yememiş, yeşil renkli 3. biçim yonca. 500 balya üzeri nakliye yardımı yapılır.',
    attrs: {'Tür': 'Yonca', 'Balya Ağırlığı': '25 kg', 'Biçim': '3. biçim', 'Stok': '4.000 balya'},
  ),
  Listing(
    id: 'misir-silaji-aydin-cine-40023',
    kind: ListingKind.feed,
    title: 'Mısır Silajı (Paketli)',
    price: 3200,
    unit: 'ton',
    city: 'Aydın',
    district: 'Çine',
    image: 'feed/corn_silage_01.jpg',
    specs: ['Paketli', '%32 kuru madde', 'Nakliye hariç'],
    tags: ['Yem', 'Tarımsal Ürün'],
    seller: 'Çine Silaj',
    sellerRole: 'Yem Bayisi',
    rating: 4.5,
    reviews: 21,
    days: 5,
    description: 'Vakumlu 50 kg paketlerde mısır silajı. Analiz raporu mevcuttur.',
    attrs: {'Tür': 'Mısır Silajı', 'Kuru Madde': '%32', 'Ambalaj': '50 kg paket', 'Nakliye': 'Hariç'},
  ),
  Listing(
    id: 'sertifikali-bugday-tohumu-eskisehir-40031',
    kind: ListingKind.feed,
    title: 'Sertifikalı Buğday Tohumu',
    price: 18,
    unit: 'kg',
    city: 'Eskişehir',
    district: 'Sivrihisar',
    image: 'education/seeds_hands_01.jpg',
    specs: ['Sertifikalı', 'İlaçlı', '50 kg çuval'],
    tags: ['Tarımsal Ürün'],
    seller: 'Anadolu Tohumculuk',
    sellerRole: 'Yem Bayisi',
    rating: 4.9,
    reviews: 52,
    days: 2,
    description: 'Sertifikalı ekmeklik buğday tohumu. Destekleme belgeleri ile birlikte verilir.',
    attrs: {'Tür': 'Tohum', 'Sertifika': 'Var', 'Ambalaj': '50 kg', 'İlaçlama': 'Yapılmış'},
  ),
  Listing(
    id: 'organik-gubre-antalya-kumluca-40036',
    kind: ListingKind.feed,
    title: 'Organik Solucan Gübresi',
    price: 14500,
    unit: 'ton',
    city: 'Antalya',
    district: 'Kumluca',
    image: 'education/seedlings_01.jpg',
    specs: ['Organik', 'Elenmiş', 'Big-bag'],
    tags: ['Diğer', 'Tarımsal Ürün'],
    seller: 'Kumluca Organik',
    rating: 4.6,
    reviews: 14,
    days: 7,
    description: 'Tescilli organik solucan gübresi. Sera ve açık tarla için uygundur.',
    attrs: {'Tür': 'Gübre', 'Sertifika': 'Organik', 'Ambalaj': 'Big-bag'},
  ),

  // ── Çoban İlanları ──────────────────────────────────────────────────
  Listing(
    id: 'coban-araniyor-erzurum-oltu-50003',
    image: 'farm/shepherd_03.jpg',
    kind: ListingKind.job,
    title: 'Çoban Aranıyor',
    price: 42000,
    unit: 'ay',
    city: 'Erzurum',
    district: 'Oltu',
    specs: ['50 koyun, 20 büyükbaş', 'SSK', 'Konaklama'],
    tags: ['İş Veren'],
    badge: 'İşveren',
    seller: 'Mehmet Yılmaz',
    rating: 4.9,
    reviews: 32,
    days: 0,
    description: 'Yayla döneminde sürümüze bakacak deneyimli çoban arıyoruz. Aile evi, yemek ve SSK tarafımızca karşılanır.',
    attrs: {'Hayvan Sayısı': '50 koyun, 20 büyükbaş', 'Maaş': '42.000 TL / ay', 'Sigorta': 'SSK var', 'Konaklama': 'Aile evi', 'Yemek': 'Dahil', 'Başlangıç': 'Hemen'},
  ),
  Listing(
    id: 'deneyimli-coban-is-ariyor-kars-50011',
    kind: ListingKind.job,
    title: 'Deneyimli Çoban İş Arıyor',
    price: 38000,
    unit: 'ay',
    city: 'Kars',
    district: 'Sarıkamış',
    specs: ['Deneyim: 5 yıl', 'Küçükbaş • Büyükbaş', '2 referans'],
    tags: ['İş Arayan'],
    badge: 'Çoban',
    seller: 'İbrahim Çelik',
    sellerRole: 'Çoban',
    rating: 4.8,
    reviews: 6,
    days: 1,
    description: 'Küçükbaş ve büyükbaş sürü yönetiminde 5 yıl deneyimliyim. Ailemle birlikte taşınabilirim.',
    attrs: {'Deneyim': '5 yıl', 'Uzmanlık': 'Küçükbaş, büyükbaş', 'Beklenen Maaş': '38.000 TL / ay', 'Referans': '2 doğrulanmış işveren', 'Taşınma': 'Aile ile mümkün'},
  ),
  Listing(
    id: 'sagimci-araniyor-izmir-tire-50018',
    image: 'farm/milking_parlour_01.jpg',
    kind: ListingKind.job,
    title: 'Sağımcı Aranıyor',
    price: 36000,
    unit: 'ay',
    city: 'İzmir',
    district: 'Tire',
    specs: ['120 sağmal', 'SSK', 'Vardiyalı'],
    tags: ['İş Veren'],
    badge: 'İşveren',
    seller: 'Tire Süt Çiftliği',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.6,
    reviews: 27,
    days: 2,
    description: 'Modern sağım ünitesinde çalışacak sağımcı aranıyor. Lojman imkânı vardır.',
    attrs: {'Hayvan Sayısı': '120 sağmal inek', 'Maaş': '36.000 TL / ay', 'Sigorta': 'SSK var', 'Konaklama': 'Lojman'},
  ),
  Listing(
    id: 'aile-coban-is-ariyor-agri-50024',
    kind: ListingKind.job,
    title: 'Aile Olarak Çobanlık Arıyoruz',
    price: 55000,
    unit: 'ay',
    city: 'Ağrı',
    district: 'Diyadin',
    specs: ['Deneyim: 12 yıl', 'Karı-koca', 'Sağım dahil'],
    tags: ['İş Arayan'],
    badge: 'Çoban',
    seller: 'Kemal Arslan',
    sellerRole: 'Çoban',
    rating: 4.9,
    reviews: 9,
    days: 3,
    description: 'Eşimle birlikte sürü bakımı ve sağım işlerini yapıyoruz. Aile evi olan işletmeleri tercih ederiz.',
    attrs: {'Deneyim': '12 yıl', 'Uzmanlık': 'Koyun, keçi, sağım', 'Beklenen Maaş': '55.000 TL / ay', 'Referans': '3 doğrulanmış işveren'},
  ),
  Listing(
    id: 'mevsimlik-tarim-iscisi-adana-50031',
    image: 'farm/farmer_field_01.jpg',
    kind: ListingKind.job,
    title: 'Mevsimlik Tarım İşçisi Aranıyor',
    price: 1400,
    unit: 'gün',
    city: 'Adana',
    district: 'Yüreğir',
    specs: ['15 kişi', 'Hasat dönemi', 'Yemek dahil'],
    tags: ['İş Veren'],
    badge: 'İşveren',
    seller: 'Çukurova Tarım',
    sellerRole: 'Büyük Çiftlik',
    rating: 4.4,
    reviews: 31,
    days: 4,
    description: 'Narenciye hasadı için 15 kişilik ekip aranıyor. Servis ve yemek sağlanır.',
    attrs: {'İş': 'Hasat', 'Kişi Sayısı': '15', 'Ücret': '1.400 TL / gün', 'Süre': '45 gün'},
  ),

  // ── Veteriner ───────────────────────────────────────────────────────
  Listing(
    id: 'veteriner-hekim-ayse-demir-erzurum-60002',
    kind: ListingKind.vet,
    title: 'Vet. Hek. Ayşe Demir',
    price: 1200,
    unit: 'muayene',
    city: 'Erzurum',
    district: 'Yakutiye',
    specs: ['Muayene', 'Aşı', 'Tedavi'],
    tags: ['Veteriner'],
    badge: '7/24 Acil',
    urgent: true,
    seller: 'Ayşe Demir',
    sellerRole: 'Veteriner Hekim',
    rating: 4.9,
    reviews: 126,
    days: 0,
    description: 'Büyükbaş ve küçükbaş hayvan sağlığı, doğum ve sürü sağlığı yönetimi. 60 km çevreye saha hizmeti verilir.',
    attrs: {'Uzmanlık': 'Büyükbaş doğum ve jinekoloji', 'Deneyim': '11 yıl', 'Hizmet Alanı': '60 km', 'Acil': '7/24', 'Diploma': 'Doğrulandı'},
  ),
  Listing(
    id: 'dogu-veteriner-klinigi-erzurum-60008',
    image: 'vet/herd_check_tablet_01.jpg',
    kind: ListingKind.vet,
    title: 'Doğu Veteriner Kliniği',
    price: 950,
    unit: 'muayene',
    city: 'Erzurum',
    district: 'Palandöken',
    specs: ['Ultrason', 'Suni Tohumlama', 'Laboratuvar'],
    tags: ['Veteriner'],
    seller: 'Doğu Veteriner Kliniği',
    sellerRole: 'Klinik',
    rating: 4.7,
    reviews: 84,
    days: 1,
    description: 'Tam donanımlı klinik: ultrason, laboratuvar, operasyon. Toplu aşılama kampanyaları düzenlenir.',
    attrs: {'Hizmetler': 'Ultrason, suni tohumlama, laboratuvar', 'Ekip': '4 veteriner hekim', 'Hizmet Alanı': '80 km'},
  ),
  Listing(
    id: 'toplu-asilama-hizmeti-kars-60015',
    image: 'vet/syringe_01.jpg',
    kind: ListingKind.vet,
    title: 'Toplu Aşılama Hizmeti',
    price: 85,
    unit: 'baş',
    city: 'Kars',
    district: 'Merkez',
    specs: ['Şap', 'Brusella', 'En az 50 baş'],
    tags: ['Hizmet'],
    seller: 'Kars Hayvan Sağlığı',
    sellerRole: 'Klinik',
    rating: 4.6,
    reviews: 47,
    days: 2,
    description: 'Sürünüze yerinde toplu aşılama. Aşı kayıtları dijital sürü defterinize otomatik işlenir.',
    attrs: {'Aşılar': 'Şap, brusella, LSD, enterotoksemi', 'En Az': '50 baş', 'Kayıt': 'Dijital'},
  ),
  Listing(
    id: 'acil-dogum-mudahale-ardahan-60021',
    image: 'vet/calf_care_01.jpg',
    kind: ListingKind.vet,
    title: '7/24 Acil Doğum Müdahalesi',
    price: 3500,
    unit: 'müdahale',
    city: 'Ardahan',
    district: 'Göle',
    specs: ['7/24', 'Sezaryen', 'Güç doğum'],
    tags: ['Hizmet'],
    badge: '7/24 Acil',
    urgent: true,
    seller: 'Vet. Hek. Murat Şahin',
    sellerRole: 'Veteriner Hekim',
    rating: 4.9,
    reviews: 73,
    days: 3,
    description: 'Gece gündüz güç doğum ve sezaryen müdahalesi. Ortalama ulaşım süresi 40 dakika.',
    attrs: {'Hizmet': 'Güç doğum, sezaryen', 'Ulaşım': 'Ort. 40 dk', 'Hizmet Alanı': '70 km'},
  ),
  Listing(
    id: 'suni-tohumlama-konya-60027',
    image: 'vet/cattle_exam_01.jpg',
    kind: ListingKind.vet,
    title: 'Suni Tohumlama ve Gebelik Kontrolü',
    price: 1800,
    unit: 'uygulama',
    city: 'Konya',
    district: 'Çumra',
    specs: ['Suni Tohumlama', 'Ultrason', 'Gebelik'],
    tags: ['Hizmet'],
    seller: 'Çumra Veteriner',
    sellerRole: 'Klinik',
    rating: 4.8,
    reviews: 59,
    days: 4,
    description: 'İthal ve yerli sperma seçenekleri, ultrasonla gebelik kontrolü ve kızgınlık takibi.',
    attrs: {'Hizmet': 'Suni tohumlama, ultrason', 'Sperma': 'Simental, Holstein, Montofon'},
  ),

  // ── Nakliye ─────────────────────────────────────────────────────────
  Listing(
    id: 'cift-katli-hayvan-nakil-tiri-erzurum-70004',
    kind: ListingKind.transport,
    title: 'Çift Katlı Hayvan Nakil Tırı',
    price: 48,
    unit: 'km',
    city: 'Erzurum',
    district: 'Aziziye',
    image: 'transport/livestock_truck_01.jpg',
    specs: ['Erzurum → İstanbul', '240 küçükbaş', 'Rampa • Havalandırma'],
    tags: ['Hayvan Nakli'],
    featured: true,
    seller: 'Palandöken Lojistik',
    sellerRole: 'Nakliyeci',
    rating: 4.8,
    reviews: 91,
    days: 0,
    description: 'Hayvan refahı yönetmeliğine uygun, belgeli çift katlı tır. Sulama sistemi ve havalandırma mevcuttur.',
    attrs: {'Araç': 'Çift katlı tır', 'Kapasite': '240 küçükbaş / 32 büyükbaş', 'Rampa': 'Hidrolik', 'Havalandırma': 'Var', 'Yetki Belgesi': 'Doğrulandı'},
  ),
  Listing(
    id: 'bos-donus-konya-erzurum-70011',
    kind: ListingKind.transport,
    title: 'Boş Dönüş: Konya → Erzurum',
    price: 32,
    unit: 'km',
    city: 'Konya',
    district: 'Karatay',
    image: 'transport/livestock_truck_02.jpg',
    specs: ['Konya → Erzurum', '22 büyükbaş', 'Ekonomik yük'],
    tags: ['Hayvan Nakli', 'Boş Dönüş'],
    badge: 'Boş Dönüş',
    seller: 'Yıldız Nakliyat',
    sellerRole: 'Nakliyeci',
    rating: 4.6,
    reviews: 38,
    days: 1,
    description: 'Cuma günü Konya çıkışlı boş dönüş. Güzergâh üzerindeki illere uygun fiyatla taşıma yapılır.',
    attrs: {'Araç': 'Kamyon', 'Kapasite': '22 büyükbaş', 'Tarih': 'Cuma', 'Güzergâh': 'Konya → Kayseri → Sivas → Erzurum'},
  ),
  Listing(
    id: 'yem-urun-nakli-tir-mersin-70018',
    kind: ListingKind.transport,
    title: 'Yem ve Hububat Nakliyesi (Tır)',
    price: 41,
    unit: 'km',
    city: 'Mersin',
    district: 'Tarsus',
    image: 'transport/lorry_01.jpg',
    specs: ['Mersin → Tüm Türkiye', '27 ton', 'Damperli'],
    tags: ['Ürün Nakli'],
    seller: 'Tarsus Taşımacılık',
    sellerRole: 'Nakliyeci',
    rating: 4.7,
    reviews: 65,
    days: 2,
    description: 'Dökme yem, hububat ve balya taşımacılığı. Damperli ve brandalı dorse seçenekleri.',
    attrs: {'Araç': 'Tır (damperli dorse)', 'Kapasite': '27 ton', 'Yük': 'Yem, hububat, balya'},
  ),
  Listing(
    id: 'kamyonet-hayvan-nakli-sivas-70023',
    kind: ListingKind.transport,
    title: 'Kamyonet ile Hayvan Nakli',
    price: 26,
    unit: 'km',
    city: 'Sivas',
    district: 'Merkez',
    image: 'transport/pickup_trailer_01.jpg',
    specs: ['İl içi • Komşu iller', '6 büyükbaş', 'Rampa'],
    tags: ['Hayvan Nakli'],
    seller: 'Osman Koç',
    sellerRole: 'Nakliyeci',
    rating: 4.5,
    reviews: 22,
    days: 3,
    description: 'Küçük partiler için ekonomik çözüm. Hayvan pazarı günleri düzenli sefer.',
    attrs: {'Araç': 'Kamyonet', 'Kapasite': '6 büyükbaş / 30 küçükbaş', 'Rampa': 'Var'},
  ),
  Listing(
    id: 'balya-nakliyesi-bos-donus-igdir-70029',
    kind: ListingKind.transport,
    title: 'Boş Dönüş: Iğdır → Ankara (Balya)',
    price: 29,
    unit: 'km',
    city: 'Iğdır',
    district: 'Merkez',
    image: 'transport/hay_truck_01.jpg',
    specs: ['Iğdır → Ankara', '24 ton', 'Ekonomik yük'],
    tags: ['Ürün Nakli', 'Boş Dönüş'],
    badge: 'Boş Dönüş',
    seller: 'Aras Lojistik',
    sellerRole: 'Nakliyeci',
    rating: 4.6,
    reviews: 19,
    days: 5,
    description: 'Pazartesi çıkışlı boş dönüş. Yonca ve saman balyası için uygun açık kasa.',
    attrs: {'Araç': 'Tır (açık kasa)', 'Kapasite': '24 ton', 'Tarih': 'Pazartesi'},
  ),
];

/// Bu oturumda eklenen kayıtlar (sayfa yenilenince sıfırlanır; kalıcı kayıt veritabanıyla gelecek).
final sessionListings = <Listing>[];
final sessionAnimals = <HerdAnimal>[];

/// Kullanıcının seçtiği fotoğraflar: `yukleme:1` → dosya içeriği.
final uploadedImages = <String, Uint8List>{};

List<Listing> get allListings => [...sessionListings, ...sampleListings];
List<HerdAnimal> get allAnimals => [...sessionAnimals, ...herdAnimals];

Listing? listingById(String id) {
  for (final l in allListings) {
    if (l.id == id) {
      return l;
    }
  }
  return null;
}

List<Listing> listingsOf(List<ListingKind> kinds) => allListings.where((l) => kinds.contains(l.kind)).toList();

List<Listing> get featuredListings => sampleListings.where((l) => l.featured).toList();

// ── Sürü yönetimi ─────────────────────────────────────────────────────
class HerdAnimal {
  const HerdAnimal(this.tag, this.name, this.breed, this.gender, this.age, this.group, this.milk, this.lastVaccine, this.status);
  final String tag;
  final String name;
  final String breed;
  final String gender;
  final String age;
  final String group;
  final double milk;
  final String lastVaccine;
  final String status;
}

const herdAnimals = <HerdAnimal>[
  HerdAnimal('TR25 0001 4482', 'Sarıkız', 'Simental', 'Dişi', '4 yaş', 'Sağmal', 28.5, 'Şap • 12.11.2026', 'Sağlıklı'),
  HerdAnimal('TR25 0001 4490', 'Benekli', 'Holstein', 'Dişi', '5 yaş', 'Sağmal', 33.0, 'Şap • 12.11.2026', 'Sağlıklı'),
  HerdAnimal('TR25 0001 4517', 'Ceylan', 'Montofon', 'Dişi', '3 yaş', 'Sağmal', 24.2, 'Brusella • 03.10.2026', 'Gebe'),
  HerdAnimal('TR25 0001 4533', 'Karabaş', 'Simental', 'Erkek', '2 yaş', 'Besi', 0, 'LSD • 21.09.2026', 'Sağlıklı'),
  HerdAnimal('TR25 0001 4541', 'Gülbahar', 'Holstein', 'Dişi', '6 yaş', 'Kuru', 0, 'Şap • 12.11.2026', 'Kuruda'),
  HerdAnimal('TR25 0001 4560', 'Yıldız', 'Simental', 'Dişi', '2 yaş', 'Düve', 0, 'Brusella • 03.10.2026', 'Gebe'),
  HerdAnimal('TR25 0001 4572', 'Boncuk', 'Montofon', 'Dişi', '4 yaş', 'Sağmal', 26.8, 'Şap • 12.11.2026', 'Tedavide'),
  HerdAnimal('TR25 0001 4588', 'Aslan', 'Angus', 'Erkek', '1,5 yaş', 'Besi', 0, 'LSD • 21.09.2026', 'Sağlıklı'),
  HerdAnimal('TR25 0001 4593', 'Papatya', 'Holstein', 'Dişi', '3 yaş', 'Sağmal', 30.4, 'Şap • 12.11.2026', 'Sağlıklı'),
  HerdAnimal('TR25 0001 4601', 'Fındık', 'Simental', 'Dişi', '8 aylık', 'Buzağı', 0, 'Karma • 15.08.2026', 'Sağlıklı'),
];

const milkYield30 = <double>[612, 618, 605, 624, 631, 628, 640, 636, 645, 652, 648, 655, 661, 658, 649, 663, 670, 668, 674, 681, 677, 685, 690, 688, 694, 699, 703, 698, 706, 712];
const monthNames = <String>['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
const monthlyIncome = <double>[412, 398, 430, 455, 468, 490, 502, 488, 476, 495, 510, 528];
const monthlyExpense = <double>[298, 305, 312, 301, 296, 310, 322, 318, 309, 315, 326, 331];

class VaccineTask {
  const VaccineTask(this.day, this.month, this.title, this.detail, this.tone);
  final String day;
  final String month;
  final String title;
  final String detail;
  final String tone; // due | soon | done
}

const vaccineTasks = <VaccineTask>[
  VaccineTask('26', 'Ara', 'Şap aşısı (2. doz)', 'Sağmal grup • 18 baş', 'due'),
  VaccineTask('29', 'Ara', 'Buzağı karma aşı', 'Buzağılar • 6 baş', 'soon'),
  VaccineTask('04', 'Oca', 'Gebelik kontrolü', 'Ceylan, Yıldız', 'soon'),
  VaccineTask('09', 'Oca', 'Brusella (S19)', 'Genç dişiler • 4 baş', 'soon'),
  VaccineTask('15', 'Oca', 'İç-dış parazit', 'Tüm sürü • 42 baş', 'soon'),
];

// ── Piyasa ────────────────────────────────────────────────────────────
class MarketPrice {
  const MarketPrice(this.name, this.unit, this.price, this.change, this.series);
  final String name;
  final String unit;
  final double price;
  final double change;
  final List<double> series;
}

const marketPrices = <MarketPrice>[
  MarketPrice('Dana Karkas', 'TL/kg', 512.50, 1.8, [470, 474, 479, 481, 486, 490, 488, 495, 499, 503, 508, 512.5]),
  MarketPrice('Kuzu Karkas', 'TL/kg', 548.00, 2.4, [498, 503, 507, 512, 518, 521, 527, 531, 536, 540, 544, 548]),
  MarketPrice('Çiğ Süt', 'TL/lt', 21.45, 0.0, [19.2, 19.2, 19.6, 19.6, 20.1, 20.1, 20.7, 20.7, 21.1, 21.1, 21.45, 21.45]),
  MarketPrice('Arpa', 'TL/ton', 9480, -1.2, [9820, 9790, 9760, 9700, 9690, 9640, 9610, 9580, 9560, 9520, 9500, 9480]),
  MarketPrice('Mısır', 'TL/ton', 10250, 0.9, [9850, 9880, 9900, 9960, 9990, 10040, 10080, 10110, 10150, 10190, 10220, 10250]),
  MarketPrice('Yonca Balyası', 'TL/balya', 182, 3.1, [158, 160, 163, 165, 168, 170, 172, 175, 177, 179, 181, 182]),
  MarketPrice('Süt Yemi', 'TL/çuval', 718, -0.4, [731, 729, 728, 727, 726, 725, 724, 722, 721, 720, 719, 718]),
  MarketPrice('Canlı Büyükbaş', 'TL/kg', 268, 1.1, [245, 247, 250, 252, 255, 257, 259, 261, 263, 265, 267, 268]),
];

// ── Mesajlar ──────────────────────────────────────────────────────────
class ChatPreview {
  const ChatPreview(this.name, this.role, this.last, this.time, this.unread, this.listingId);
  final String name;
  final String role;
  final String last;
  final String time;
  final int unread;
  final String listingId;
}

const chatPreviews = <ChatPreview>[
  ChatPreview('Ali Kaya', 'Alıcı', '120.000 TL olur mu? Yarın gelip görebilirim.', '14:32', 2, 'satilik-simental-duve-erzurum-oltu-10482'),
  ChatPreview('Palandöken Lojistik', 'Nakliyeci', 'Cuma sabahı araç müsait, rampa hazır.', '11:05', 0, 'cift-katli-hayvan-nakil-tiri-erzurum-70004'),
  ChatPreview('Vet. Hek. Ayşe Demir', 'Veteriner Hekim', 'Aşı kayıtlarını sürü defterinize işledim.', 'Dün', 0, 'veteriner-hekim-ayse-demir-erzurum-60002'),
  ChatPreview('İbrahim Çelik', 'Çoban', 'Referanslarımı gönderdim, müsaitseniz arayayım.', 'Dün', 1, 'deneyimli-coban-is-ariyor-kars-50011'),
  ChatPreview('Selçuklu Yem Sanayi', 'Yem Bayisi', '10 ton için nakliye dahil teklifimiz ektedir.', 'Pzt', 0, 'sut-yemi-21-protein-konya-selcuklu-40007'),
];

const provinces = <String>[
  'Erzurum / Oltu', 'Erzurum / Yakutiye', 'Kars / Merkez', 'Konya / Karatay', 'Ankara / Polatlı', 'İzmir / Tire', 'Sivas / Zara', 'Balıkesir / Gönen', 'Adana / Ceyhan', 'Şanlıurfa / Harran',
];

/// İlan detay galerisi: ana fotoğraf + aynı türden diğer fotoğraflar.
List<String> galleryOf(Listing l) {
  final main = l.image;
  final all = l.attrs['Irk'] ?? l.title;
  final pool = switch (l.kind) {
    ListingKind.animal when all.contains('Simental') => ['cattle/simental_02.jpg', 'cattle/simental_03.jpg', 'cattle/simental_04.jpg', 'cattle/simental_05.jpg', 'cattle/herd_barn_01.jpg'],
    ListingKind.animal when all.contains('Holstein') => ['cattle/holstein_02.jpg', 'cattle/holstein_03.jpg', 'cattle/holstein_05.jpg', 'farm/barn_interior_02.jpg', 'farm/milking_parlour_01.jpg'],
    ListingKind.animal when all.contains('Saanen') || all.contains('Keçi') => ['sheep_goat/goat_01.jpg', 'sheep_goat/goat_03.jpg', 'sheep_goat/goat_02.jpg', 'farm/farmstead_01.jpg'],
    ListingKind.animal when all.contains('Angus') => ['cattle/angus_01.jpg', 'cattle/angus_02.jpg', 'cattle/bull_01.jpg', 'farm/farmer_herd_01.jpg'],
    ListingKind.animal when l.tags.contains('Küçükbaş') => ['sheep_goat/flock_02.jpg', 'sheep_goat/sheep_01.jpg', 'sheep_goat/flock_03.jpg', 'sheep_goat/lamb_01.jpg'],
    ListingKind.animal => ['cattle/brown_swiss_01.jpg', 'cattle/herd_barn_02.jpg', 'cattle/bull_02.jpg', 'farm/barn_interior_01.jpg'],
    ListingKind.machinery || ListingKind.rental => ['machinery/tractor_field_01.jpg', 'machinery/cultivator_01.jpg', 'machinery/tractor_blue_01.jpg', 'machinery/plough_01.jpg'],
    ListingKind.feed => ['feed/grain_wheat_01.jpg', 'feed/hay_bales_01.jpg', 'feed/straw_bales_01.jpg', 'feed/feed_pellets_01.jpg'],
    ListingKind.job => ['farm/shepherd_01.jpg', 'farm/shepherd_02.jpg', 'farm/shepherd_dog_01.jpg', 'sheep_goat/flock_03.jpg'],
    ListingKind.vet => ['vet/cattle_exam_02.jpg', 'vet/sheep_check_01.jpg', 'vet/lamb_bottle_01.jpg', 'vet/herd_check_tablet_01.jpg'],
    ListingKind.transport => ['transport/livestock_truck_03.jpg', 'transport/lorry_02.jpg', 'transport/hay_truck_01.jpg', 'transport/livestock_truck_02.jpg'],
  };
  return <String>[?main, ...pool.where((p) => p != main)];
}

/// İl merkezlerinin yaklaşık koordinatları (harita görünümü).
const cityCoords = <String, (double, double)>{
  'Erzurum': (40.55, 41.99), 'Konya': (37.87, 32.48), 'Kars': (40.60, 43.10), 'Sivas': (39.75, 37.02),
  'Balıkesir': (39.65, 27.89), 'Ankara': (39.58, 32.14), 'Adana': (37.03, 35.80), 'Samsun': (41.57, 35.90),
  'Tekirdağ': (41.21, 27.10), 'Şanlıurfa': (36.86, 39.03), 'İzmir': (38.23, 27.97), 'Iğdır': (39.92, 44.04),
  'Aydın': (37.61, 28.06), 'Eskişehir': (39.45, 31.54), 'Antalya': (36.37, 30.29), 'Ağrı': (39.54, 43.67),
  'Ardahan': (40.79, 42.61), 'Mersin': (36.92, 34.89), 'Bursa': (40.21, 28.36), 'Çanakkale': (39.79, 26.34),
  'Burdur': (37.72, 30.29), 'Erzincan': (39.75, 39.49), 'Van': (38.50, 43.38), 'Afyonkarahisar': (38.76, 30.54),
};

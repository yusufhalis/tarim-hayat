import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/geo_point.dart';
import '../common/value_equality.dart';
import '../location/place_ref.dart';
import '../user/seller_summary.dart';
import 'listing_enums.dart';
import 'listing_specs.dart';

/// İlan kartı: liste, harita, favori ve arama sonuçlarında kullanılır.
@immutable
class Listing with ValueEquality {
  /// İlan oluşturur.
  const Listing({
    required this.id,
    required this.slug,
    required this.kind,
    required this.title,
    required this.createdAt,
    this.publicNo = 0,
    this.status = ListingStatus.active,
    this.price,
    this.priceUnit = PriceUnit.total,
    this.negotiable = false,
    this.place,
    this.point,
    this.coverPath,
    this.photoCount = 0,
    this.isFeatured = false,
    this.isUrgent = false,
    this.viewCount = 0,
    this.favoriteCount = 0,
    this.publishedAt,
    this.specs = const ListingSpecs(ListingKind.other),
    this.seller,
  });

  /// İlan kimliği (uuid).
  final String id;

  /// Ekranda görünen ilan numarası.
  final int publicNo;

  /// Adres parçası (`/ilan/<slug>`).
  final String slug;

  /// Tür.
  final ListingKind kind;

  /// Durum.
  final ListingStatus status;

  /// Başlık.
  final String title;

  /// Fiyat (TL); belirtilmediyse `null`.
  final double? price;

  /// Fiyat birimi.
  final PriceUnit priceUnit;

  /// Pazarlık payı var mı?
  final bool negotiable;

  /// İl / ilçe.
  final PlaceRef? place;

  /// Yaklaşık konum (~1 km).
  final GeoPoint? point;

  /// Kapak fotoğrafının `listing-photos` kovasındaki yolu.
  final String? coverPath;

  /// Fotoğraf sayısı.
  final int photoCount;

  /// Öne çıkan mı?
  final bool isFeatured;

  /// Acil mi?
  final bool isUrgent;

  /// Görüntülenme.
  final int viewCount;

  /// Favoriye ekleyen sayısı.
  final int favoriteCount;

  /// Yayına giriş.
  final DateTime? publishedAt;

  /// Oluşturulma.
  final DateTime createdAt;

  /// Türe özel ayrıntılar.
  final ListingSpecs specs;

  /// İlan sahibi (harita noktalarında bulunmaz).
  final SellerSummary? seller;

  /// İlan sayfasının adresi.
  String get routePath => '/ilan/$slug';

  /// `Erzurum / Oltu`.
  String get location => place?.label ?? 'Türkiye';

  /// `125.000 TL / baş`, `Günlük 5.000 TL`, `Fiyat sorunuz`.
  String get priceLabel {
    final amount = price;
    if (amount == null || amount <= 0) {
      return (kind == ListingKind.job ? specs.salaryLabel : null) ?? 'Fiyat sorunuz';
    }
    final text = Fmt.price(amount);
    if (kind == ListingKind.rental) {
      final prefix = switch (priceUnit) {
        PriceUnit.perDay => 'Günlük',
        PriceUnit.perWeek => 'Haftalık',
        PriceUnit.perMonth => 'Aylık',
        PriceUnit.perSeason => 'Sezonluk',
        PriceUnit.perHour => 'Saatlik',
        _ => null,
      };
      if (prefix != null) return '$prefix $text';
    }
    final suffix = priceUnit.suffix;
    return suffix == null ? text : '$text / $suffix';
  }

  /// Yemde kilogram başına fiyat (kuruşa yuvarlı); birim çevrilemiyorsa `null`.
  /// Sunucudaki `private.feed_price_per_kg` ile aynı hesaptır.
  double? get pricePerKg {
    final amount = price;
    if (amount == null || amount <= 0) return null;
    final package = specs.number('package_weight_kg');
    final perKg = switch (priceUnit) {
      PriceUnit.perKg => amount,
      PriceUnit.perTon => amount / 1000,
      PriceUnit.perBag || PriceUnit.perBale when package != null && package > 0 => amount / package,
      _ => null,
    };
    return perKg == null ? null : (perKg * 100).round() / 100;
  }

  /// `Bugün`, `Dün`, `3 gün önce`.
  String ago(DateTime now) => Fmt.relativeDay(publishedAt ?? createdAt, now);

  @override
  List<Object?> get props => [
        id,
        publicNo,
        slug,
        kind,
        status,
        title,
        price,
        priceUnit,
        negotiable,
        place,
        point,
        coverPath,
        photoCount,
        isFeatured,
        isUrgent,
        viewCount,
        favoriteCount,
        publishedAt,
        createdAt,
        specs,
        seller,
      ];
}

/// İlan fotoğrafı.
typedef ListingPhoto = ({String path, int? width, int? height});

/// İlan sayfası: kart + açıklama + fotoğraflar.
@immutable
class ListingDetail with ValueEquality {
  /// Ayrıntı oluşturur.
  const ListingDetail({
    required this.listing,
    this.description = '',
    this.photos = const [],
    this.expiresAt,
    this.isOwner = false,
    this.canEdit = false,
    this.addressText,
    this.rejectReason,
    this.riskScore,
    this.riskReasons = const [],
  });

  /// Kart bilgileri.
  final Listing listing;

  /// Açıklama.
  final String description;

  /// Fotoğraflar (ilki kapak).
  final List<ListingPhoto> photos;

  /// Yayın bitişi.
  final DateTime? expiresAt;

  /// İlan oturum sahibinin mi?
  final bool isOwner;

  /// Düzenleyebilir mi (sahibi ya da kurum editörü)?
  final bool canEdit;

  /// Adres tarifi (yalnızca sahibi görür).
  final String? addressText;

  /// Ret gerekçesi (yalnızca sahibi görür).
  final String? rejectReason;

  /// Risk puanı 0–100 (yalnızca moderasyon kuyruğunda).
  final int? riskScore;

  /// Riskin nedenleri (yalnızca moderasyon kuyruğunda).
  final List<String> riskReasons;

  @override
  List<Object?> get props => [listing, description, photos, expiresAt, isOwner, canEdit, addressText, rejectReason, riskScore, riskReasons];
}

/// İlanlarım listesindeki satır.
@immutable
class MyListing with ValueEquality {
  /// Satır oluşturur.
  const MyListing({required this.listing, this.rejectReason, this.expiresAt});

  /// İlan.
  final Listing listing;

  /// Ret gerekçesi.
  final String? rejectReason;

  /// Yayın bitişi.
  final DateTime? expiresAt;

  @override
  List<Object?> get props => [listing, rejectReason, expiresAt];
}

/// Yem türüne göre en uygun fiyat satırı.
@immutable
class FeedPriceRow with ValueEquality {
  /// Satır oluşturur.
  const FeedPriceRow({
    required this.slug,
    required this.title,
    required this.feedType,
    required this.price,
    required this.priceUnit,
    required this.pricePerKg,
    required this.offerCount,
    this.proteinPct,
  });

  /// En uygun ilanın adresi.
  final String slug;

  /// En uygun ilanın başlığı.
  final String title;

  /// Tür etiketi (`Arpa`).
  final String feedType;

  /// İlan fiyatı.
  final double price;

  /// Fiyat birimi.
  final PriceUnit priceUnit;

  /// Kilogram başına fiyat.
  final double pricePerKg;

  /// Bu türdeki teklif sayısı.
  final int offerCount;

  /// Protein (%).
  final double? proteinPct;

  @override
  List<Object?> get props => [slug, title, feedType, price, priceUnit, pricePerKg, offerCount, proteinPct];
}

/// Irk sözlüğü kaydı.
typedef Breed = ({String species, String name, String slug});

/// Arama sonucu.
@immutable
class ListingPage with ValueEquality {
  /// Sonuç oluşturur.
  const ListingPage({required this.items, required this.total, this.totalCapped = false, this.page = 1, this.pageSize = 24, this.fuzzy = false});

  /// İlanlar.
  final List<Listing> items;

  /// Toplam sonuç.
  final int total;

  /// [total] üst sınıra takıldı mı?
  final bool totalCapped;

  /// Sayfa (1'den başlar).
  final int page;

  /// Sayfa boyu.
  final int pageSize;

  /// Yazım hatası düzeltilerek mi bulundu?
  final bool fuzzy;

  /// Daha fazla sonuç var mı?
  bool get hasMore => page * pageSize < total && items.isNotEmpty;

  /// `1.284` ya da `10.000+`.
  String get totalLabel => totalCapped ? '${Fmt.count(total)}+' : Fmt.count(total);

  @override
  List<Object?> get props => [items, total, totalCapped, page, pageSize, fuzzy];
}

/// Arama ölçütü. Anahtarlar `search_listings` işlevinin gövdesidir; boş
/// değerler gönderilmez. Değer eşitliği vardır (sağlayıcı anahtarı olur).
@immutable
class ListingQuery with ValueEquality {
  /// Ölçüt oluşturur.
  const ListingQuery({
    this.text,
    this.kinds = const [],
    this.sort = ListingSort.recommended,
    this.filters = const {},
    this.preferProvinceId,
    this.page = 1,
    this.pageSize = 24,
  });

  /// Serbest metin.
  final String? text;

  /// Türler (boşsa hepsi).
  final List<ListingKind> kinds;

  /// Sıralama.
  final ListingSort sort;

  /// Ek süzgeçler (`max_price`, `breeds`, `gender`, `vaccinated` …).
  final Map<String, Object?> filters;

  /// "Önerilen" sıralamasında öne alınacak il.
  final int? preferProvinceId;

  /// Sayfa.
  final int page;

  /// Sayfa boyu.
  final int pageSize;

  /// Aynı ölçütün [page]. sayfası.
  ListingQuery at(int page) => ListingQuery(
        text: text,
        kinds: kinds,
        sort: sort,
        filters: filters,
        preferProvinceId: preferProvinceId,
        page: page,
        pageSize: pageSize,
      );

  @override
  List<Object?> get props => [text, kinds, sort, filters, preferProvinceId, page, pageSize];
}

import 'package:meta/meta.dart';

import '../common/geo_point.dart';
import 'district.dart';
import 'province.dart';
import 'turkey_provinces.dart';

/// İlan ve profillerde kullanılan konum referansı.
///
/// Etiketi maketlerdeki gibi `Erzurum / Oltu` biçimindedir.
@immutable
class PlaceRef {
  /// Konum oluşturur.
  const PlaceRef({
    required this.provinceId,
    required this.provinceName,
    this.districtId,
    this.districtName,
    this.point,
    this.addressText,
  });

  /// [province] ve isteğe bağlı [district] kayıtlarından oluşturur.
  ///
  /// [point] verilmezse ilçe merkezi, o da yoksa il merkezi kullanılır.
  factory PlaceRef.of(
    Province province, {
    District? district,
    GeoPoint? point,
    String? addressText,
  }) =>
      PlaceRef(
        provinceId: province.id,
        provinceName: province.name,
        districtId: district?.id,
        districtName: district?.name,
        point: point ?? district?.center ?? province.center,
        addressText: addressText,
      );

  /// Varsayılan demo konumu: Erzurum / Oltu (maketlerdeki gibi).
  ///
  /// `districtId` veriye bağlı olduğu için boştur; veri katmanı kendi ilçe
  /// kimliğini `copyWith(districtId: …)` ile ekler.
  static const PlaceRef erzurumOltu = PlaceRef(
    provinceId: 25,
    provinceName: 'Erzurum',
    districtName: 'Oltu',
    point: GeoPoint(40.5469, 41.9958),
  );

  /// İl plaka kodu.
  final int provinceId;

  /// İl adı.
  final String provinceName;

  /// İlçe kimliği (seçildiyse).
  final int? districtId;

  /// İlçe adı (seçildiyse).
  final String? districtName;

  /// Haritadaki nokta (işaretlendiyse).
  final GeoPoint? point;

  /// Açık adres / tarif (köy, mahalle …).
  final String? addressText;

  /// `Erzurum / Oltu`; ilçe yoksa `Erzurum`.
  String get label {
    final district = districtName;
    return district == null || district.isEmpty
        ? provinceName
        : '$provinceName / $district';
  }

  /// `Oltu, Erzurum`; ilçe yoksa `Erzurum`.
  String get labelDistrictFirst {
    final district = districtName;
    return district == null || district.isEmpty
        ? provinceName
        : '$district, $provinceName';
  }

  /// En dar birim: ilçe varsa ilçe, yoksa il adı.
  String get shortLabel {
    final district = districtName;
    return district == null || district.isEmpty ? provinceName : district;
  }

  /// İl kaydı (81 il tablosundan); bilinmeyen kodda `null`.
  Province? get province => TurkeyProvinces.byId(provinceId);

  /// Uzaklık hesabı için nokta: [point], yoksa il merkezi.
  GeoPoint? get effectivePoint => point ?? province?.center;

  /// [origin] noktasına uzaklık (km); konum bilinmiyorsa `null`.
  double? distanceKmFrom(GeoPoint? origin) {
    final target = effectivePoint;
    if (origin == null || target == null) return null;
    return origin.distanceKm(target);
  }

  /// Değiştirilmiş kopya (`null` verilen alanlar korunur).
  PlaceRef copyWith({
    int? provinceId,
    String? provinceName,
    int? districtId,
    String? districtName,
    GeoPoint? point,
    String? addressText,
  }) =>
      PlaceRef(
        provinceId: provinceId ?? this.provinceId,
        provinceName: provinceName ?? this.provinceName,
        districtId: districtId ?? this.districtId,
        districtName: districtName ?? this.districtName,
        point: point ?? this.point,
        addressText: addressText ?? this.addressText,
      );

  /// Yalnızca il düzeyine indirgenmiş kopya (ilçe, nokta ve adres silinir).
  PlaceRef get provinceOnly =>
      PlaceRef(provinceId: provinceId, provinceName: provinceName);

  @override
  bool operator ==(Object other) =>
      other is PlaceRef &&
      other.provinceId == provinceId &&
      other.provinceName == provinceName &&
      other.districtId == districtId &&
      other.districtName == districtName &&
      other.point == point &&
      other.addressText == addressText;

  @override
  int get hashCode => Object.hash(
        provinceId,
        provinceName,
        districtId,
        districtName,
        point,
        addressText,
      );

  @override
  String toString() => 'PlaceRef($label)';
}

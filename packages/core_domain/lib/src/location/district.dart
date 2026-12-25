import 'package:meta/meta.dart';

import '../common/geo_point.dart';

/// İlçe. İlçeler veridir (veritabanı / demo verisi); burada sabit liste
/// tutulmaz.
@immutable
class District {
  /// İlçe oluşturur.
  const District({
    required this.id,
    required this.provinceId,
    required this.name,
    required this.slug,
    this.lat,
    this.lng,
  });

  /// Veritabanı kimliği.
  final int id;

  /// Bağlı olduğu ilin plaka kodu.
  final int provinceId;

  /// Türkçe ad; ör. `Oltu`.
  final String name;

  /// URL parçası; ör. `oltu`.
  final String slug;

  /// İlçe merkezinin enlemi (biliniyorsa).
  final double? lat;

  /// İlçe merkezinin boylamı (biliniyorsa).
  final double? lng;

  /// İlçe merkezi; koordinat yoksa `null`.
  GeoPoint? get center =>
      lat != null && lng != null ? GeoPoint(lat!, lng!) : null;

  @override
  bool operator ==(Object other) =>
      other is District &&
      other.id == id &&
      other.provinceId == provinceId &&
      other.name == name;

  @override
  int get hashCode => Object.hash(id, provinceId, name);

  @override
  String toString() => 'District($id, $name)';
}

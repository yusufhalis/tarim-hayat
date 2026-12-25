import 'package:meta/meta.dart';

import '../common/geo_point.dart';
import 'region.dart';

/// İl. [id] plaka kodudur (1 … 81).
@immutable
class Province {
  /// İl oluşturur.
  const Province({
    required this.id,
    required this.name,
    required this.slug,
    required this.region,
    required this.lat,
    required this.lng,
  });

  /// Plaka kodu (1 … 81).
  final int id;

  /// Türkçe ad; ör. `Şanlıurfa`.
  final String name;

  /// URL parçası; ör. `sanliurfa`.
  final String slug;

  /// Coğrafi bölge.
  final Region region;

  /// İl merkezinin yaklaşık enlemi.
  final double lat;

  /// İl merkezinin yaklaşık boylamı.
  final double lng;

  /// İl merkezi.
  GeoPoint get center => GeoPoint(lat, lng);

  /// İki haneli plaka kodu; ör. `06`.
  String get plateCode => id < 10 ? '0$id' : '$id';

  @override
  bool operator ==(Object other) => other is Province && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Province($id, $name)';
}

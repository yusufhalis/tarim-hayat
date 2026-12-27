import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Coğrafi nokta (WGS84, derece).
@immutable
class GeoPoint {
  /// Enlem ([lat]) ve boylam ([lng]) ile oluşturur.
  const GeoPoint(this.lat, this.lng);

  /// Enlem (−90 … 90).
  final double lat;

  /// Boylam (−180 … 180).
  final double lng;

  /// Dünya'nın ortalama yarıçapı (km).
  static const double earthRadiusKm = 6371.0088;

  /// Koordinatlar geçerli aralıkta mı?
  bool get isValid =>
      lat.isFinite && lng.isFinite && lat.abs() <= 90 && lng.abs() <= 180;

  /// Nokta Türkiye sınır kutusunun içinde mi?
  bool get isInTurkey => GeoBounds.turkey.contains(this);

  /// 6 ondalığa (yaklaşık 10 cm) yuvarlanmış nokta. Haritaya dokunma ve tarayıcının
  /// konumu 14-15 ondalıkla gelir; o kadar kesinlik hiçbir yerde gerekmez.
  GeoPoint get rounded => GeoPoint(_round(lat), _round(lng));

  static double _round(double degrees) => (degrees * 1e6).roundToDouble() / 1e6;

  /// [other] noktasına kuş uçuşu uzaklık (haversine, km).
  ///
  /// `const GeoPoint(39.90, 41.27).distanceKm(const GeoPoint(40.55, 41.99))`
  /// ≈ `94`
  double distanceKm(GeoPoint other) {
    final dLat = _rad(other.lat - lat);
    final dLng = _rad(other.lng - lng);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(other.lat)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(a)));
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// Enlem/boylam sınır kutusu.
@immutable
class GeoBounds {
  /// Güney-batı ve kuzey-doğu köşeleriyle oluşturur.
  const GeoBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  /// [points] noktalarının tümünü içeren en küçük kutu.
  ///
  /// [points] boş olamaz.
  factory GeoBounds.fromPoints(Iterable<GeoPoint> points) {
    final iterator = points.iterator;
    if (!iterator.moveNext()) {
      throw ArgumentError.value(points, 'points', 'En az bir nokta gerekli');
    }
    var south = iterator.current.lat;
    var north = south;
    var west = iterator.current.lng;
    var east = west;
    while (iterator.moveNext()) {
      final p = iterator.current;
      south = math.min(south, p.lat);
      north = math.max(north, p.lat);
      west = math.min(west, p.lng);
      east = math.max(east, p.lng);
    }
    return GeoBounds(south: south, west: west, north: north, east: east);
  }

  /// [center] çevresinde [radiusKm] yarıçaplı daireyi içine alan kutu
  /// (yarıçap araması için hızlı ön eleme).
  factory GeoBounds.around(GeoPoint center, double radiusKm) {
    final dLat = radiusKm / 111.195;
    final cosLat = math.cos(center.lat * math.pi / 180).abs();
    final dLng = radiusKm / (111.195 * math.max(cosLat, 0.01));
    return GeoBounds(
      south: math.max(-90, center.lat - dLat),
      west: math.max(-180, center.lng - dLng),
      north: math.min(90, center.lat + dLat),
      east: math.min(180, center.lng + dLng),
    );
  }

  /// Türkiye'nin sınır kutusu (yaklaşık).
  static const GeoBounds turkey =
      GeoBounds(south: 35.8, west: 25.6, north: 42.2, east: 44.9);

  /// Güney sınırı (en küçük enlem).
  final double south;

  /// Batı sınırı (en küçük boylam).
  final double west;

  /// Kuzey sınırı (en büyük enlem).
  final double north;

  /// Doğu sınırı (en büyük boylam).
  final double east;

  /// Güney-batı köşesi.
  GeoPoint get southWest => GeoPoint(south, west);

  /// Kuzey-doğu köşesi.
  GeoPoint get northEast => GeoPoint(north, east);

  /// Kutunun merkezi.
  GeoPoint get center => GeoPoint((south + north) / 2, (west + east) / 2);

  /// [point] kutunun içinde mi (sınırlar dahil)?
  bool contains(GeoPoint point) =>
      point.lat >= south &&
      point.lat <= north &&
      point.lng >= west &&
      point.lng <= east;

  /// [point] noktasını da içine alacak biçimde genişletilmiş kutu.
  GeoBounds extend(GeoPoint point) => GeoBounds(
        south: math.min(south, point.lat),
        west: math.min(west, point.lng),
        north: math.max(north, point.lat),
        east: math.max(east, point.lng),
      );

  /// Her yönde [degrees] kadar boşluk eklenmiş kutu.
  GeoBounds pad(double degrees) => GeoBounds(
        south: south - degrees,
        west: west - degrees,
        north: north + degrees,
        east: east + degrees,
      );

  @override
  bool operator ==(Object other) =>
      other is GeoBounds &&
      other.south == south &&
      other.west == west &&
      other.north == north &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, west, north, east);

  @override
  String toString() => 'GeoBounds($south, $west, $north, $east)';
}

import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app/icons.dart';
import 'listing_cards.dart';

/// Temaya göre açık/koyu harita karoları.
class ThemedTiles extends StatelessWidget {
  const ThemedTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final tiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.tarimhayat.mobile',
      maxNativeZoom: 19,
    );
    return context.isDark ? ColorFiltered(colorFilter: _night, child: tiles) : tiles;
  }

  /// Açık harita karolarını markanın koyu yeşil gece paletine çevirir.
  static const _night = ColorFilter.matrix(<double>[
    -0.170, -0.572, -0.058, 0, 212, //
    -0.200, -0.672, -0.068, 0, 255, //
    -0.185, -0.622, -0.063, 0, 236, //
    0, 0, 0, 1, 0, //
  ]);
}

const _gestures = InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate);

/// Harita verisinin kaynağı; lisansı gereği haritanın köşesinde durur.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.85), borderRadius: ThRadius.brXs),
      // İlçe koordinatları GeoNames'ten (CC BY 4.0) gelir; adı anılmalıdır.
      child: Text(
        '© OpenStreetMap katkıda bulunanlar  •  GeoNames',
        style: context.tt.caption.copyWith(fontSize: 10.5, color: context.c.textMuted),
      ),
    ),
  );
}

/// Bulunduğu alanı dolduran, fiyat balonlu ilan haritası. Balona dokununca ilanın kartı altta açılır.
class ListingMap extends StatefulWidget {
  const ListingMap(this.listings, {super.key});

  final List<Listing> listings;

  @override
  State<ListingMap> createState() => _ListingMapState();
}

class _ListingMapState extends State<ListingMap> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final picked = widget.listings.where((l) => l.id == _selected).firstOrNull;
    final seen = <GeoPoint, int>{};
    final markers = <Marker>[];
    Marker? top;
    for (final l in widget.listings) {
      final p = l.point ?? l.place?.effectivePoint;
      if (p == null) continue;
      final marker = _marker(context, l, p, seen.update(p, (v) => v + 1, ifAbsent: () => 0));
      if (l.id == _selected) {
        top = marker;
      } else {
        markers.add(marker);
      }
    }
    // Seçilen balon komşularının altında kalmasın.
    if (top != null) markers.add(top);
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: const LatLng(39.0, 35.4),
            initialZoom: 5,
            minZoom: 4,
            maxZoom: 14,
            backgroundColor: c.bgAlt,
            interactionOptions: _gestures,
            onTap: (_, _) => setState(() => _selected = null),
          ),
          children: [
            const ThemedTiles(),
            MarkerLayer(markers: markers),
          ],
        ),
        const MapAttribution(),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12 + MediaQuery.paddingOf(context).bottom,
          child: AnimatedSwitcher(
            duration: ThMotion.base,
            transitionBuilder: (child, anim) => SlideTransition(
              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: picked == null
                ? const SizedBox(width: double.infinity)
                : ListingTile(picked, key: ValueKey(picked.id)),
          ),
        ),
      ],
    );
  }

  /// Aynı ilçedeki ilanlar üst üste binmesin diye gerçek noktanın çevresinde küçük bir sarmala
  /// dizilir: yakınlaşınca hepsi ayrılır, 300 ilanda bile en uzağı 21 km'dir.
  Marker _marker(BuildContext context, Listing l, GeoPoint p, int n) {
    final c = context.c;
    final r = 0.011 * math.sqrt(n);
    final angle = n * 2.399963; // altın açı
    final on = l.id == _selected;
    final price = l.price ?? 0;
    final unit = l.priceUnit.suffix;
    return Marker(
      point: LatLng(p.lat + r * math.sin(angle), p.lng + r * math.cos(angle)),
      width: 150,
      height: 44,
      child: GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        onTap: () => setState(() => _selected = l.id),
        child: Center(
          child: AnimatedContainer(
            duration: ThMotion.fast,
            padding: EdgeInsets.symmetric(horizontal: on ? 13 : 10, vertical: on ? 9 : 7),
            decoration: BoxDecoration(
              color: on ? c.textStrong : (l.isFeatured ? c.gold : c.brand),
              borderRadius: ThRadius.brPill,
              border: Border.all(color: c.surface, width: 1.5),
              boxShadow: c.shadowMd,
            ),
            child: Text(
              price > 0 ? '${Fmt.priceCompact(price)}${unit == null ? '' : '/$unit'}' : l.priceLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSm.copyWith(
                color: on ? c.surface : (l.isFeatured ? c.onGold : c.onBrand),
                fontSize: 12,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tek konum haritası (ilan detayı ve ilan verme). [onPick] verilirse nokta dokunarak seçilir;
/// verilmezse harita hareketsizdir ve sayfa rahatça kayar.
class PointMap extends StatelessWidget {
  const PointMap({
    super.key,
    required this.lat,
    required this.lng,
    this.height = 200,
    this.zoom = 10,
    this.onPick,
    this.onTap,
  });

  final double lat;
  final double lng;
  final double height;
  final double zoom;
  final ValueChanged<GeoPoint>? onPick;

  /// Hareketsiz haritaya dokununca (telefonun harita uygulamasını açmak için).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: ThRadius.brLg,
    child: SizedBox(
      height: height,
      child: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(lat, lng),
              initialZoom: zoom,
              minZoom: 4,
              maxZoom: 18,
              backgroundColor: context.c.bgAlt,
              interactionOptions: onPick == null ? const InteractionOptions(flags: InteractiveFlag.none) : _gestures,
              onTap: (_, p) => onPick == null ? onTap?.call() : onPick!(GeoPoint(p.latitude, p.longitude).rounded),
            ),
            children: [
              const ThemedTiles(),
              MarkerLayer(
                markers: [
                  Marker(
                    point: LatLng(lat, lng),
                    width: 54,
                    height: 54,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      AppIcons.pinFill,
                      size: 46,
                      color: context.c.brandText,
                      shadows: const [Shadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 4))],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const MapAttribution(),
        ],
      ),
    ),
  );
}

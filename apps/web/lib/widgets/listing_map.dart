import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../app/icons.dart';
import '../data/data.dart';

/// Temaya göre açık/koyu harita karoları.
class ThemedTiles extends StatelessWidget {
  const ThemedTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final tiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'web',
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

Widget mapAttribution(BuildContext context) => Align(
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.85), borderRadius: ThRadius.brXs),
        child: Text('© OpenStreetMap katkıda bulunanlar', style: context.tt.caption.copyWith(fontSize: 10.5, color: context.c.textMuted)),
      ),
    );

/// Türkiye üzerinde fiyat balonlu ilan haritası.
class ListingMap extends StatelessWidget {
  const ListingMap(this.listings, {super.key, this.height = 520});

  final List<Listing> listings;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final seen = <String, int>{};
    return ClipRRect(
      borderRadius: ThRadius.brMd,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: const LatLng(39.0, 35.4),
                initialZoom: context.isMobile ? 4.8 : 5.8,
                minZoom: 4,
                maxZoom: 14,
                backgroundColor: c.bgAlt,
              ),
              children: [
                const ThemedTiles(),
                MarkerLayer(
                  markers: [
                    for (final l in listings)
                      if (cityCoords[l.city] != null)
                        () {
                          final n = seen.update(l.city, (v) => v + 1, ifAbsent: () => 0);
                          final (lat, lng) = cityCoords[l.city]!;
                          return Marker(
                            point: LatLng(lat - n * 0.42, lng + (n.isOdd ? 0.35 : 0)),
                            width: 118,
                            height: 34,
                            child: Tooltip(
                              message: '${l.title}\n${l.location}',
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => context.go('/ilan/${l.id}'),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: l.featured ? c.gold : c.brand,
                                        borderRadius: ThRadius.brPill,
                                        border: Border.all(color: c.surface, width: 1.5),
                                        boxShadow: c.shadowMd,
                                      ),
                                      child: Text(
                                        fmtTl(l.price ?? 0),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.tt.labelSm.copyWith(color: l.featured ? c.onGold : c.onBrand, fontSize: 11.5, height: 1.1),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }(),
                  ],
                ),
              ],
            ),
            mapAttribution(context),
          ],
        ),
      ),
    );
  }
}

/// Tek konum haritası (ilan detayı ve ilan verme).
class PointMap extends StatelessWidget {
  const PointMap({super.key, required this.lat, required this.lng, this.height = 260, this.zoom = 10, this.onTap, this.interactive = false});

  final double lat;
  final double lng;
  final double height;
  final double zoom;
  final void Function(double lat, double lng)? onTap;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ClipRRect(
      borderRadius: ThRadius.brMd,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: LatLng(lat, lng),
                initialZoom: zoom,
                backgroundColor: c.bgAlt,
                interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none),
                onTap: onTap == null ? null : (_, p) => onTap!(p.latitude, p.longitude),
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
                      child: Icon(AppIcons.pinFill, size: 46, color: c.brandText, shadows: const [Shadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 4))]),
                    ),
                  ],
                ),
              ],
            ),
            mapAttribution(context),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../app/icons.dart';

/// Temaya göre açık/koyu harita karoları.
class ThemedTiles extends StatelessWidget {
  const ThemedTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final tiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.tarimhayat.web',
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

/// Fare tekerleği sayfayı kaydırır; harita düğmelerle, çift tıklamayla ya da iki parmakla yakınlaşır.
const _interactive = InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.scrollWheelZoom);

/// Haritanın köşesindeki yakınlaştırma düğmeleri.
class _ZoomButtons extends StatelessWidget {
  const _ZoomButtons();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final camera = MapCamera.of(context);
    Widget button(String label, IconData icon, double by) {
      final zoom = camera.clampZoom(camera.zoom + by);
      return IconButton(
        tooltip: label,
        onPressed: zoom == camera.zoom ? null : () => MapController.of(context).move(camera.center, zoom),
        icon: Icon(icon, size: 18),
      );
    }

    return Align(
      alignment: Alignment.topRight,
      child: Container(
        margin: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.92), borderRadius: ThRadius.brSm, border: Border.all(color: c.border)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [button('Yakınlaştır', AppIcons.add, 1), button('Uzaklaştır', AppIcons.minus, -1)]),
      ),
    );
  }
}

Widget mapAttribution(BuildContext context) => Align(
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.85), borderRadius: ThRadius.brXs),
        // İlçe koordinatları GeoNames'ten (CC BY 4.0) gelir; adı anılmalıdır.
        child: Text('© OpenStreetMap katkıda bulunanlar  •  GeoNames', style: context.tt.caption.copyWith(fontSize: 10.5, color: context.c.textMuted)),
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
    final seen = <GeoPoint, int>{};
    return ClipRRect(
      borderRadius: ThRadius.brMd,
      child: SizedBox(
        // Telefonda haritanın dışında, sayfayı kaydıracak yer kalsın.
        height: context.isMobile ? math.min(height, MediaQuery.sizeOf(context).height * 0.6) : height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: const LatLng(39.0, 35.4),
                initialZoom: context.isMobile ? 4.8 : 5.8,
                minZoom: 4,
                maxZoom: 14,
                backgroundColor: c.bgAlt,
                interactionOptions: _interactive,
              ),
              children: [
                const ThemedTiles(),
                MarkerLayer(
                  markers: [
                    for (final l in listings)
                      if (l.point ?? l.place?.effectivePoint case final p?)
                        () {
                          // Aynı ilçedeki ilanlar üst üste binmesin diye gerçek noktanın çevresinde küçük bir
                          // sarmala dizilir: yakınlaşınca hepsi ayrılır, 300 ilanda bile en uzağı 21 km'dir.
                          final n = seen.update(p, (v) => v + 1, ifAbsent: () => 0);
                          final r = 0.011 * math.sqrt(n);
                          final angle = n * 2.399963; // altın açı
                          return Marker(
                            point: LatLng(p.lat + r * math.sin(angle), p.lng + r * math.cos(angle)),
                            width: 150,
                            height: 34,
                            child: Tooltip(
                              message: '${l.title}\n${l.location}',
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => context.go(l.routePath),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: l.isFeatured ? c.gold : c.brand,
                                        borderRadius: ThRadius.brPill,
                                        border: Border.all(color: c.surface, width: 1.5),
                                        boxShadow: c.shadowMd,
                                      ),
                                      child: Text(
                                        (l.price ?? 0) > 0 ? '${Fmt.price(l.price!)}${l.priceUnit.suffix == null ? '' : '/${l.priceUnit.suffix}'}' : l.priceLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.tt.labelSm.copyWith(color: l.isFeatured ? c.onGold : c.onBrand, fontSize: 11.5, height: 1.1),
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
                const _ZoomButtons(),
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
                minZoom: 4,
                maxZoom: 18,
                backgroundColor: c.bgAlt,
                interactionOptions: interactive ? _interactive : const InteractionOptions(flags: InteractiveFlag.none),
                onTap: onTap == null
                    ? null
                    : (_, p) {
                        final point = GeoPoint(p.latitude, p.longitude).rounded;
                        onTap!(point.lat, point.lng);
                      },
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
                if (interactive) const _ZoomButtons(),
              ],
            ),
            mapAttribution(context),
          ],
        ),
      ),
    );
  }
}

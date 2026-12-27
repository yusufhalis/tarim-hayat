import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';
import 'market_tabs.dart';
import 'service_card.dart';

/// Nakliye ağı: önce güzergâh ve tahmini ücret, altında nakliyeciler.
class TransportScreen extends StatelessWidget {
  const TransportScreen({super.key, this.params = const {}});

  final Map<String, String> params;

  /// Nakil belgesi hayvan taşımada aranır.
  static const _only = <String?, Set<String>>{
    null: {'belgeli'},
    'urun': {},
  };

  static bool _produce(MarketFilters f) => f['sekme'] == 'urun';

  static String _type(MarketFilters f) => _produce(f) ? 'produce' : 'livestock';

  static Province? _from(MarketFilters f) => TurkeyProvinces.byId(int.tryParse(f['nereden'] ?? ''));

  static Province? _to(MarketFilters f) => TurkeyProvinces.byId(int.tryParse(f['nereye'] ?? ''));

  static ListingQuery _query(WidgetRef ref, MarketFilters f) => ListingQuery(
    kinds: const [ListingKind.transport],
    filters: {
      ...f.common(ref),
      'transport_type': _type(f),
      if (f.choice('arac', ListingLabels.vehicle) case final vehicle?) 'vehicle_types': [vehicle.key],
      if (f.on('belgeli')) 'has_permit': true,
      'origin_province_id': ?_from(f)?.id,
      'destination_province_id': ?_to(f)?.id,
      if (f.on('bos')) 'return_trip': true,
    },
  );

  static String _saveName(WidgetRef ref, MarketFilters f) => switch ((_from(f)?.name, _to(f)?.name)) {
    (null, null) => 'Nakliye araması',
    (final from, final to) => 'Nakliye: ${from ?? 'her yer'} – ${to ?? 'her yer'}',
  };

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: 'Nakliye Ağı',
    path: '/nakliye-agi',
    kind: ListingKind.transport,
    params: tabParams(params, _only),
    query: _query,
    saveName: _saveName,
    showPlace: false,
    lead: (context, f) => PillTabs(
      labels: const ['Hayvan Nakli', 'Ürün Nakli'],
      index: _produce(f) ? 1 : 0,
      onChanged: (i) => openTab(f, i == 0 ? null : 'urun', _only),
    ),
    top: (context, ref, f) => _Route(f, from: _from(f), to: _to(f), type: _type(f)),
    pills: (context, ref, f) => [
      TogglePill(f, 'bos', 'Boş dönüş fırsatları', icon: AppIcons.sparkle),
      if (!_produce(f)) TogglePill(f, 'belgeli', 'Nakil belgesi olanlar', icon: AppIcons.clipboard),
      for (final MapEntry(:key, :value) in ListingLabels.vehicle.entries)
        ChoicePill(
          label: value,
          selected: f.choice('arac', ListingLabels.vehicle)?.key == key,
          onTap: () => f.set({'arac': f['arac'] == value.trSlug ? null : value.trSlug}),
        ),
    ],
    loading: const ServiceSkeletons(),
    item: (context, f, listing) => TransportCard(listing, from: _from(f), to: _to(f)),
    onRefresh: (ref) => ref.invalidate(transportEstimateProvider),
    onCreate: (context) => unawaited(context.push('/ilan-ver?tur=transport')),
    empty: const EmptyState(
      title: 'Burada henüz ilan yok',
      text:
          'Hayvan ya da ürün taşıyorsan ilanını ver, yük sahipleri seni bulsun. '
          'Yeni ilan gelince haber almak için sağ üstteki zile dokun.',
      icon: AppIcons.truck,
      action: CreateListingButton(ListingKind.transport, label: 'Nakliye İlanı Ver'),
    ),
  );
}

/// Çıkış ve varış ili ile seçilince beliren mesafe, süre ve ücret tahmini.
class _Route extends StatelessWidget {
  const _Route(this.filters, {required this.from, required this.to, required this.type});

  final MarketFilters filters;
  final Province? from;
  final Province? to;
  final String type;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final line = Divider(height: 1, indent: 46, color: c.border);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: ThRadius.brLg,
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _Stop(filters, param: 'nereden', label: 'Nereden', title: 'Çıkış ili', value: from),
                      line,
                      _Stop(filters, param: 'nereye', label: 'Nereye', title: 'Varış ili', value: to),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: IconButton(
                    tooltip: 'Yer değiştir',
                    onPressed: from == null && to == null
                        ? null
                        : () {
                            unawaited(HapticFeedback.selectionClick());
                            filters.set({'nereden': to?.id.toString(), 'nereye': from?.id.toString()});
                          },
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(46),
                      backgroundColor: c.brandSoft,
                      foregroundColor: c.brandText,
                      disabledBackgroundColor: c.fill,
                    ),
                    icon: const Icon(AppIcons.swap, size: 20),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.fill,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(17)),
              ),
              child: from == null || to == null || from == to
                  ? Text(
                      'Mesafe ve tahmini ücret için iki farklı il seç.',
                      style: context.tt.bodySm.copyWith(color: c.textSecondary),
                    )
                  : _Estimate((from: from!.id, to: to!.id, type: type)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Güzergâhın bir ucu.
class _Stop extends StatelessWidget {
  const _Stop(this.filters, {required this.param, required this.label, required this.title, required this.value});

  final MarketFilters filters;
  final String param;
  final String label;
  final String title;
  final Province? value;

  Future<void> _pick(BuildContext context) async {
    final picked = await pickPlace(context, title: title, districts: false);
    if (picked != null) filters.set({param: '${picked.provinceId}'});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: ThRadius.brLg,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(param == 'nereye' ? AppIcons.pinFill : AppIcons.pin, size: 20, color: c.brandText),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: tt.caption.copyWith(color: c.textMuted)),
                    Text(
                      value?.name ?? 'İl seç',
                      style: tt.subtitle.copyWith(color: value == null ? c.textSecondary : c.textStrong, height: 1.25),
                    ),
                  ],
                ),
              ),
            ),
            if (value != null)
              IconButton(
                tooltip: '$title seçimini kaldır',
                onPressed: () => filters.set({param: null}),
                icon: Icon(AppIcons.close, size: 17, color: c.textMuted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Seçilen iki il için mesafe, süre ve yayındaki ilanlardan ücret aralığı.
class _Estimate extends ConsumerWidget {
  const _Estimate(this.route);

  final ({int from, int to, String type}) route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return AsyncBody(
      ref.watch(transportEstimateProvider(route)),
      compact: true,
      onRetry: () => ref.invalidate(transportEstimateProvider(route)),
      loading: const LoadingBox(height: 78),
      builder: (e) {
        final priced = e.priceMin != null && e.priceMax != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              priced ? 'Tahmini ücret (${e.sampleCount} ilandan)' : 'Tahmini ücret',
              style: tt.caption.copyWith(color: c.textSecondary),
            ),
            FitText(
              priced ? '${fmtTl(e.priceMin!)} – ${fmtTl(e.priceMax!)}' : 'Yeterli ilan yok',
              maxWidth: 500,
              style: priced
                  ? tt.price.copyWith(color: c.brandText, fontSize: 21)
                  : tt.subtitle.copyWith(color: c.textStrong),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                IconLabel(AppIcons.route, 'Yaklaşık ${fmtInt(e.distanceKm)} km', size: 17),
                IconLabel(AppIcons.clock, 'Tahmini ${e.durationHours.ceil()} saat', size: 17),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Nakliyecinin ilanı: güzergâhı, aracı ve belgesi ilk bakışta görünür.
class TransportCard extends StatelessWidget {
  const TransportCard(this.listing, {super.key, this.from, this.to});

  final Listing listing;

  /// Aranan güzergâh; talepte seçili gelir.
  final Province? from;
  final Province? to;

  @override
  Widget build(BuildContext context) {
    final specs = listing.specs;
    final info = specs.attributes;
    final day = specs.date('available_from');
    final now = DateTime.now();
    return ServiceCard(
      listing,
      action: 'Taşıma İste',
      onAction: (context, ref) => unawaited(requestTransport(context, ref, listing, from: from, to: to)),
      lead: ClipRRect(
        borderRadius: ThRadius.brMd,
        child: SizedBox.square(dimension: 72, child: ListingVisual(listing, iconSize: 30)),
      ),
      headline: specs.routeLabel,
      facts: [?info['Araç'], ?info['Kapasite']],
      tags: [
        // Geçmiş gün artık bir şey söylemez.
        if (day != null && !day.isBefore(DateTime(now.year, now.month, now.day)))
          AppBadge(Fmt.dateLong(day), tone: Tone.neutral, icon: AppIcons.calendar),
        if (specs.flag('has_permit')) const AppBadge('Nakil belgesi', tone: Tone.neutral, icon: AppIcons.clipboard),
        if (specs.flag('has_ramp')) const AppBadge('Rampa', tone: Tone.neutral),
        if (specs.flag('has_ventilation')) const AppBadge('Havalandırma', tone: Tone.neutral),
      ],
    );
  }
}

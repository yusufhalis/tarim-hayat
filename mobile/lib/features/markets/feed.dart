import 'dart:async';

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';
import 'market_tabs.dart';
import 'request_footer.dart';

/// Yem ve tarımsal ürün pazarı.
class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key, this.params = const {}});

  final Map<String, String> params;

  /// Adres değeri → sekme adı, yem grubu ve sunucunun o gruba koyduğu ürünler.
  static const _tabs = <String?, (String, String, List<String>)>{
    null: (
      'Yem',
      'feed',
      ['dairy_feed', 'fattening_feed', 'calf_feed', 'barley', 'corn', 'corn_silage', 'alfalfa', 'straw', 'hay'],
    ),
    'urun': ('Tarımsal Ürün', 'crop', ['barley', 'wheat', 'corn', 'corn_silage', 'seed', 'fertilizer']),
    'diger': ('Diğer', 'other', ['fertilizer']),
  };

  /// [product] yalnızca satıldığı sekmelerde süzer.
  static TabFilters _only(String? product) => {
    for (final MapEntry(key: tab, value: (_, _, products)) in _tabs.entries)
      tab: {
        if (tab != 'diger') 'protein',
        if (products.any((p) => ListingLabels.feedType[p]!.trSlug == product)) 'urun',
      },
  };

  static String? _tab(MarketFilters f) => _tabs.containsKey(f['sekme']) ? f['sekme'] : null;

  static MapEntry<String, String>? _product(MarketFilters f) => f.choice('urun', ListingLabels.feedType);

  static ListingQuery _query(WidgetRef ref, MarketFilters f) => ListingQuery(
    kinds: _tab(f) == 'diger' ? const [ListingKind.feed, ListingKind.other] : const [ListingKind.feed],
    filters: {
      ...f.common(ref),
      'feed_groups': [_tabs[_tab(f)]!.$2],
      if (_product(f) case final p?) 'feed_types': [p.key],
      'min_protein': ?f.number('protein'),
      if (f.on('toptan')) 'wholesale': true,
      if (f.on('nakliye')) 'delivery_included': true,
    },
  );

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: 'Yem ve Ürün Pazarı',
    path: '/yem-ve-urunler',
    kind: ListingKind.feed,
    params: tabParams(params, _only(params['urun'])),
    query: _query,
    saveName: (ref, f) => '${_product(f)?.value ?? _tabs[_tab(f)]!.$1} ilanları',
    uncounted: const {'urun'},
    top: (context, ref, f) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kGutter),
          child: PillTabs(
            labels: [for (final (label, _, _) in _tabs.values) label],
            index: _tabs.keys.toList().indexOf(_tab(f)),
            onChanged: (i) => openTab(f, _tabs.keys.elementAt(i), _only(f['urun'])),
          ),
        ),
        const SizedBox(height: 12),
        _Products(f, _tabs[_tab(f)]!.$3, key: ValueKey(_tab(f))),
        const SizedBox(height: 12),
      ],
    ),
    before: (context, ref, f) => [if (!(ref.watch(feedPricesProvider).value?.isEmpty ?? false)) const _PriceLink()],
    filters: (context, ref, f) => [
      if (_tab(f) != 'diger') NumberFilter(f, param: 'protein', title: 'En az protein', hint: '18', suffix: '%'),
      PlaceFilter(f, f.place(ref)),
      Column(
        children: [
          ToggleFilter(
            f,
            param: 'toptan',
            title: 'Toptan',
            subtitle: 'Fabrikadan ya da üreticiden çok miktarda',
            icon: AppIcons.package,
          ),
          ToggleFilter(
            f,
            param: 'nakliye',
            title: 'Nakliye dahil',
            subtitle: 'Taşıma ücreti fiyatın içinde',
            icon: AppIcons.truck,
          ),
          ToggleFilter(
            f,
            param: 'onayli',
            title: 'Onaylı satıcı',
            subtitle: 'Kimliği ya da işletmesi doğrulanmış',
            icon: AppIcons.trust,
          ),
        ],
      ),
    ],
    item: (context, f, l) => ListingTile(l, footer: l.kind == ListingKind.feed ? _OrderFooter(l) : null),
    onCreate: (context) => unawaited(context.push('/ilan-ver?tur=feed')),
    onRefresh: (ref) => ref.invalidate(feedPricesProvider),
    empty: const EmptyState(
      title: 'Burada henüz ilan yok',
      text: 'Elindeki yemi, samanı ya da ürünü burada sat. İlk ilanı sen ver, arayanlar seni bulsun.',
      icon: AppIcons.feed,
      action: CreateListingButton(ListingKind.feed),
    ),
    after: (context, ref, f, items) => [
      if (ref.watch(feedPricesProvider).value?.isEmpty ?? false)
        Panel(
          title: _pricesTitle,
          icon: AppIcons.scales,
          child: Text(
            'Fiyatı belli yem ilanları geldikçe burada karşılaştırılacak.',
            style: context.tt.body.copyWith(color: context.c.textSecondary),
          ),
        ),
    ],
  );
}

/// Sekmedeki ürünler, yana kayan tek satırda. Kayıtlı aramayla gelen seçim satırın sonundaysa görünür yere kayar.
class _Products extends StatefulWidget {
  const _Products(this.filters, this.products, {super.key});

  final MarketFilters filters;
  final List<String> products;

  @override
  State<_Products> createState() => _ProductsState();
}

class _ProductsState extends State<_Products> {
  final _picked = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_picked.currentContext case final chip?) unawaited(Scrollable.ensureVisible(chip, alignment: 0.5));
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final picked = FeedScreen._product(f)?.key;
    return PillRow(
      children: [
        for (final p in widget.products)
          ChoicePill(
            key: p == picked ? _picked : null,
            label: ListingLabels.feedType[p]!,
            selected: p == picked,
            onTap: () => f.set({'urun': p == picked ? null : ListingLabels.feedType[p]!.trSlug}),
          ),
      ],
    );
  }
}

class _OrderFooter extends StatelessWidget {
  const _OrderFooter(this.listing);

  final Listing listing;

  @override
  Widget build(BuildContext context) => RequestFooter(
    listing,
    icon: AppIcons.package,
    fact: switch (listing.specs.attributes['En Az Sipariş']) {
      final least? => 'En az $least',
      null => 'Toplu sipariş',
    },
    label: 'Teklif İste',
    ownLabel: null,
    sheet: BulkOrderPanel(listing),
  );
}

// ───────────────────────────────────────────────────────────── Kilogram fiyatları
const _pricesTitle = 'Kilogram fiyatı karşılaştırması';

/// Karşılaştırmayı açan satır; ilanların önünde az yer tutar.
class _PriceLink extends StatelessWidget {
  const _PriceLink();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: () => unawaited(showAppSheet<void>(context, (_) => const _PriceSheet())),
      child: Row(
        spacing: 11,
        children: [
          Icon(AppIcons.scales, size: 21, color: c.brandText),
          Expanded(
            child: Text(_pricesTitle, style: context.tt.label.copyWith(color: c.textStrong)),
          ),
          Icon(AppIcons.right, size: 15, color: c.textMuted),
        ],
      ),
    );
  }
}

/// Yayındaki yem ilanlarının türe göre en uygun kilogram fiyatları.
class _PriceSheet extends ConsumerWidget {
  const _PriceSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppSheet(
    title: 'Kilogram başına fiyat',
    subtitle: 'Yayındaki ilanlarda her yemin en uygunu',
    child: AsyncBody(
      ref.watch(feedPricesProvider),
      compact: true,
      onRetry: () => ref.invalidate(feedPricesProvider),
      builder: (rows) {
        final top = rows.map((r) => r.pricePerKg).maxOrNull ?? 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, r) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, color: context.c.borderSoft),
              _PriceRow(r, share: r.pricePerKg / top),
            ],
          ],
        );
      },
    ),
  );
}

class _PriceRow extends StatelessWidget {
  const _PriceRow(this.row, {required this.share});

  final FeedPriceRow row;

  /// En pahalı kilogram fiyatına oranı.
  final double share;

  void _open(BuildContext context) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    unawaited(router.push('/ilan/${row.slug}'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final unit = row.priceUnit.suffix;
    return InkWell(
      onTap: () => _open(context),
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(row.feedType, style: tt.subtitle.copyWith(color: c.textStrong)),
                ),
                Text('${priceText(row.pricePerKg)} TL/kg', style: tt.price.copyWith(fontSize: 17, color: c.brandText)),
                Icon(AppIcons.right, size: 14, color: c.textMuted),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: ThRadius.brPill,
              child: LinearProgressIndicator(value: share, minHeight: 6, backgroundColor: c.fill, color: c.brandText),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${priceText(row.price)} TL${unit == null ? '' : ' / $unit'}  •  ${Fmt.count(row.offerCount)} ilan',
                  style: tt.bodySm.copyWith(color: c.textSecondary),
                ),
                if (row.proteinPct case final p?) AppBadge('${Fmt.percent(p)} protein', tone: Tone.gold),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

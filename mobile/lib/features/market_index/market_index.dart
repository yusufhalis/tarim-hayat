import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';
import 'product_sheet.dart';

/// Piyasa endeksi: ürünlerin son fiyatı, değişimi ve grafiği, bölgelerin karkas fiyatları ve bültenler.
class MarketIndexScreen extends ConsumerWidget {
  const MarketIndexScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(marketOverviewProvider);
    try {
      await ref.read(marketOverviewProvider.future);
    } on Object {
      // Hata sayfada gösterilir.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: 'Piyasa Endeksi',
    onRefresh: () => _refresh(ref),
    children: [
      AsyncBody(
        ref.watch(marketOverviewProvider),
        onRetry: () => ref.invalidate(marketOverviewProvider),
        loading: Shimmer(
          child: Column(
            spacing: 16,
            children: [
              for (final h in const [380.0, 260.0]) SkeletonBox(height: h, radius: 18),
            ],
          ),
        ),
        builder: (market) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: market.priced.isEmpty ? _unpriced(context, market) : _priced(context, market),
        ),
      ),
    ],
  );

  List<Widget> _priced(BuildContext context, MarketOverview market) {
    final waiting = [
      for (final p in market.products)
        if (!p.hasPrice) p,
    ];
    return [
      if (market.updatedAt case final day?)
        IconLabel(AppIcons.clock, 'Son fiyat: ${Fmt.dateLong(day)}', color: context.c.textSecondary),
      _Rows([for (final p in market.priced) _ProductRow(p)]),
      if (waiting.isNotEmpty) _Waiting('Fiyatı henüz girilmeyenler', waiting),
      _Regions(market.regions),
      if (market.bulletins.isEmpty)
        const Panel(
          title: 'Piyasa bülteni',
          icon: AppIcons.megaphone,
          child: EmptyState(
            compact: true,
            title: 'Yeni bülten yok',
            text: 'Piyasa değerlendirmeleri yayınlandıkça burada görünür.',
            icon: AppIcons.article,
          ),
        )
      else
        ..._bulletins(market.bulletins),
    ];
  }

  /// Hiç fiyat yokken boş bölümler alt alta dizilmez; tek açıklama ve izlenecek ürünler görünür.
  List<Widget> _unpriced(BuildContext context, MarketOverview market) => [
    EmptyState(
      title: 'Piyasa verisi henüz yok',
      text: market.products.isEmpty ? 'Fiyatlar yayınlanmaya başladığında burada göreceksin.' : 'Aşağıdaki ürünlerin fiyatı yayınlanmaya başladığında son fiyatı, değişimi ve 12 aylık grafiği burada göreceksin.',
      icon: AppIcons.market,
      action: FilledButton(
        onPressed: () => openAddress(context, '/ilanlar'),
        child: const Text('İlanlardaki Fiyatlara Bak'),
      ),
    ),
    if (market.products.isNotEmpty) _Waiting('İzlenen ürünler', market.products),
    if (market.regions.isNotEmpty) _Regions(market.regions),
    if (market.bulletins.isNotEmpty) ..._bulletins(market.bulletins),
  ];

  List<Widget> _bulletins(List<MarketBulletin> bulletins) => [
    const Padding(padding: EdgeInsets.only(top: 6), child: SectionHeader('Piyasa bülteni')),
    for (final b in bulletins)
      Callout(
        title: b.title,
        text: '${b.body}\n${Fmt.dateLong(b.publishedOn)}',
        tone: Tone.values.asNameMap()[b.tone] ?? Tone.brand,
        icon: AppIcons.megaphone,
      ),
  ];
}

/// Aralarında çizgi olan satırlar.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[if (i > 0) Divider(height: 1, color: context.c.borderSoft), row],
      ],
    ),
  );
}

/// Ürünün adı, son 12 ayın çizgisi, fiyatı ve değişimi; dokununca grafiği açılır.
class _ProductRow extends StatelessWidget {
  const _ProductRow(this.product);

  final MarketProduct product;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final p = product;
    // Dar ekranda ya da büyük yazıda yer ürünün adına kalır.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) > 340;
    return InkWell(
      onTap: () => showProduct(context, p),
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: tt.subtitle.copyWith(color: c.textStrong)),
                  Text(p.unit, style: tt.bodySm.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            if (roomy && p.series.length > 1) ...[
              const SizedBox(width: 10),
              Sparkline([for (final s in p.series) s.price], width: 66, height: 30),
            ],
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p.priceText, style: tt.price.copyWith(color: c.textStrong)),
                if (p.changePct case final change?) ...[const SizedBox(height: 4), DeltaBadge(change)],
              ],
            ),
            const SizedBox(width: 6),
            Icon(AppIcons.right, size: 15, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Fiyatı henüz yayınlanmamış ürünler ve fiyatın hangi birimden yazılacağı.
class _Waiting extends StatelessWidget {
  const _Waiting(this.title, this.products);

  final String title;
  final List<MarketProduct> products;

  @override
  Widget build(BuildContext context) => Panel(
    title: title,
    icon: AppIcons.clock,
    child: Column(
      children: [
        for (final p in products)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(p.name, style: context.tt.body)),
                const SizedBox(width: 12),
                Text(p.unit, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Bölgelerin dana ve kuzu karkas fiyatı.
class _Regions extends StatelessWidget {
  const _Regions(this.prices);

  final List<RegionalPrice> prices;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final byRegion = {for (final r in prices) r.region: r};
    final latest = prices.map((r) => r.day).nonNulls.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    Widget cells(Widget name, Widget beef, Widget lamb) => Row(
      children: [
        Expanded(flex: 5, child: name),
        Expanded(
          flex: 3,
          child: Align(alignment: Alignment.centerRight, child: beef),
        ),
        Expanded(
          flex: 3,
          child: Align(alignment: Alignment.centerRight, child: lamb),
        ),
      ],
    );
    Widget head(String text) => Text(text, style: tt.labelSm.copyWith(color: c.textSecondary));
    Widget price(double? v) => Text(
      v == null ? Fmt.dash : priceText(v),
      style: tt.numeric.copyWith(color: v == null ? c.textMuted : c.textStrong),
    );
    return Panel(
      title: 'Bölgelere göre karkas (TL/kg)',
      icon: AppIcons.map,
      child: prices.isEmpty
          ? const EmptyState(
              compact: true,
              title: 'Bölge fiyatı henüz yok',
              text: 'Bölgelerin dana ve kuzu karkas fiyatları girildiğinde burada karşılaştırabilirsin.',
              icon: AppIcons.map,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cells(const SizedBox.shrink(), head('Dana'), head('Kuzu')),
                const SizedBox(height: 4),
                for (final region in Region.values)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: c.borderSoft)),
                    ),
                    child: cells(
                      Text(region.label, style: tt.body.copyWith(height: 1.3)),
                      price(byRegion[region]?.beef),
                      price(byRegion[region]?.lamb),
                    ),
                  ),
                PriceSource('Kaynak: ${prices.map((r) => r.source).nonNulls.toSet().join(', ')}', latest),
              ],
            ),
    );
  }
}

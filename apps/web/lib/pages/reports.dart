import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/ui.dart';

/// Tarım ve hayvancılık piyasa endeksi.
class MarketReportsPage extends ConsumerStatefulWidget {
  const MarketReportsPage({super.key});

  @override
  ConsumerState<MarketReportsPage> createState() => _MarketReportsPageState();
}

class _MarketReportsPageState extends ConsumerState<MarketReportsPage> {
  /// Grafiği açık ürün; seçilmediyse fiyatı olan ilk ürün.
  String? _slug;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(marketOverviewProvider);
    final updated = overview.value?.updatedAt;
    return PageBody(
      children: [
        PageHeader(
          title: 'Piyasa Endeksi',
          subtitle: 'Karkas, çiğ süt, yem ve canlı hayvan fiyatları',
          icon: AppIcons.market,
          actions: [if (updated != null) AppBadge('Son fiyat: ${Fmt.dateLong(updated)}', tone: Tone.neutral, icon: AppIcons.clock)],
        ),
        AsyncBody(overview, onRetry: () => ref.invalidate(marketOverviewProvider), builder: (m) => _content(context, m)),
      ],
    );
  }

  Widget _content(BuildContext context, MarketOverview market) {
    if (market.products.isEmpty) {
      return const EmptyState(title: 'Piyasa verisi henüz yok', text: 'Fiyatlar yayınlanmaya başladığında burada göreceksin.', icon: AppIcons.market);
    }
    final selected = market.products.firstWhere((p) => p.slug == _slug, orElse: () => market.priced.firstOrNull ?? market.products.first);
    final chart = _chart(context, selected);
    final region = _regions(context, market.regions);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 220,
          maxColumns: 4,
          gap: 14,
          children: [for (final p in market.products) _card(context, p, selected: p == selected)],
        ),
        const SizedBox(height: 18),
        if (context.isDesktop)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 5, child: chart), const SizedBox(width: 18), Expanded(flex: 3, child: region)])
        else ...[
          chart,
          const SizedBox(height: 18),
          region,
        ],
        const SizedBox(height: 18),
        Panel(
          title: 'Piyasa bülteni',
          icon: AppIcons.article,
          child: market.bulletins.isEmpty
              ? const EmptyState(compact: true, title: 'Yeni bülten yok', text: 'Piyasa değerlendirmeleri yayınlandıkça burada görünür.', icon: AppIcons.megaphone)
              : ResponsiveGrid(
                  minItemWidth: 280,
                  maxColumns: 3,
                  children: [
                    for (final b in market.bulletins) Callout(title: b.title, text: '${b.body}\n${Fmt.dateLong(b.publishedOn)}', tone: Tone.values.asNameMap()[b.tone] ?? Tone.brand, icon: AppIcons.megaphone),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, MarketProduct p, {required bool selected}) {
    final c = context.c;
    final tt = context.tt;
    return HoverCard(
      onTap: () => setState(() => _slug = p.slug),
      color: selected ? c.brandSoft : null,
      borderColor: selected ? c.brandText : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Değişim rozeti olmayan kart da diğerleriyle aynı boyda kalsın.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 22),
            child: Row(
              children: [
                Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textSecondary))),
                if (p.changePct != null) DeltaBadge(p.changePct!),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.priceText, style: tt.h2.copyWith(color: p.hasPrice ? c.textStrong : c.textMuted)),
                    Text(p.hasPrice ? p.unit : 'Fiyat henüz girilmedi', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
              if (p.series.length > 1) Sparkline([for (final s in p.series) s.price], width: 78, color: (p.changePct ?? 0) < 0 ? c.danger : null),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chart(BuildContext context, MarketProduct p) => Panel(
        title: '${p.name} — son 12 ay (${p.unit})',
        icon: AppIcons.market,
        trailing: p.changePct == null ? null : DeltaBadge(p.changePct!),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p.series.length > 1)
              LineAreaChart(
                key: ValueKey<String>(p.slug),
                values: [for (final s in p.series) s.price],
                labels: [for (final s in p.series) Fmt.monthsShort[s.month.month - 1]],
                height: 320,
                color: (p.changePct ?? 0) < 0 ? context.c.danger : null,
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 84),
                child: p.hasPrice
                    ? const EmptyState(compact: true, title: 'Grafik için veri birikiyor', text: 'En az iki ayın fiyatı girildiğinde eğilim burada çizilir.', icon: AppIcons.market)
                    : const EmptyState(compact: true, title: 'Fiyat henüz girilmedi', text: 'Bu ürünün fiyatı yayınlandığında grafiği burada görünür.', icon: AppIcons.market),
              ),
            if (p.source != null) _source(context, '${p.changePct == null ? '' : 'Yüzde, dört hafta öncesine göre değişimdir. '}Kaynak: ${p.source}', p.day),
          ],
        ),
      );

  Widget _regions(BuildContext context, List<RegionalPrice> prices) {
    final c = context.c;
    final tt = context.tt;
    final byRegion = {for (final r in prices) r.region: r};
    final latest = prices.map((r) => r.day).nonNulls.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    Widget price(double? v, Color color) =>
        Expanded(flex: 2, child: Text(v == null ? Fmt.dash : priceText(v), textAlign: TextAlign.right, style: tt.label.copyWith(color: v == null ? c.textMuted : color)));
    return Panel(
      title: 'Bölgelere göre karkas (TL/kg)',
      icon: AppIcons.map,
      child: prices.isEmpty
          ? const EmptyState(compact: true, title: 'Bölge fiyatı henüz yok', text: 'Bölgelerin dana ve kuzu karkas fiyatları girildiğinde burada karşılaştırabilirsin.', icon: AppIcons.map)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(flex: 5, child: SizedBox()),
                    Expanded(flex: 2, child: Text('Dana', textAlign: TextAlign.right, style: tt.caption.copyWith(color: c.textMuted))),
                    Expanded(flex: 2, child: Text('Kuzu', textAlign: TextAlign.right, style: tt.caption.copyWith(color: c.textMuted))),
                  ],
                ),
                for (final region in Region.values)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 11.5),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: Text(region.label, style: tt.body.copyWith(color: c.text))),
                        price(byRegion[region]?.beef, c.brandText),
                        price(byRegion[region]?.lamb, c.goldText),
                      ],
                    ),
                  ),
                _source(context, 'Kaynak: ${prices.map((r) => r.source).nonNulls.toSet().join(', ')}', latest),
              ],
            ),
    );
  }

  /// Fiyatın nereden ve hangi günden geldiği.
  Widget _source(BuildContext context, String text, DateTime? day) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(day == null ? text : '$text • ${Fmt.date(day)}', style: context.tt.caption.copyWith(color: context.c.textMuted)),
      );
}

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/ui.dart';
import 'landing.dart' show priceText;

/// Tarım ve hayvancılık piyasa endeksi.
class MarketReportsPage extends StatefulWidget {
  const MarketReportsPage({super.key});

  @override
  State<MarketReportsPage> createState() => _MarketReportsPageState();
}

class _MarketReportsPageState extends State<MarketReportsPage> {
  int _i = 0;

  static const _regions = <(String, double, double)>[
    ('Doğu Anadolu', 498, 531),
    ('İç Anadolu', 510, 545),
    ('Ege', 521, 556),
    ('Marmara', 528, 564),
    ('Akdeniz', 515, 550),
    ('Güneydoğu Anadolu', 503, 542),
    ('Karadeniz', 508, 540),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final m = marketPrices[_i];
    final chart = Panel(
      title: '${m.name} — son 12 ay (${m.unit})',
      icon: AppIcons.market,
      trailing: DeltaBadge(m.change),
      child: LineAreaChart(key: ValueKey<int>(_i), values: m.series, labels: monthNames, height: 320, color: m.change < 0 ? c.danger : null),
    );
    final region = Panel(
      title: 'Bölgelere göre karkas (TL/kg)',
      icon: AppIcons.map,
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(flex: 5, child: SizedBox()),
              Expanded(flex: 2, child: Text('Dana', textAlign: TextAlign.right, style: tt.caption.copyWith(color: c.textMuted))),
              Expanded(flex: 2, child: Text('Kuzu', textAlign: TextAlign.right, style: tt.caption.copyWith(color: c.textMuted))),
            ],
          ),
          for (final (n, d, k) in _regions)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11.5),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
              child: Row(
                children: [
                  Expanded(flex: 5, child: Text(n, style: tt.body.copyWith(color: c.text))),
                  Expanded(flex: 2, child: Text(priceText(d), textAlign: TextAlign.right, style: tt.label.copyWith(color: c.brandText))),
                  Expanded(flex: 2, child: Text(priceText(k), textAlign: TextAlign.right, style: tt.label.copyWith(color: c.goldText))),
                ],
              ),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        const PageHeader(title: 'Piyasa Endeksi', subtitle: 'Karkas, çiğ süt, yem ve canlı hayvan fiyat eğilimleri', icon: AppIcons.market, actions: [SampleNote(text: 'Örnek veri — gerçek fiyat değildir')]),
        ResponsiveGrid(
          minItemWidth: 220,
          maxColumns: 4,
          gap: 14,
          children: [
            for (final (i, p) in marketPrices.indexed)
              HoverCard(
                onTap: () => setState(() => _i = i),
                color: i == _i ? c.brandSoft : null,
                borderColor: i == _i ? c.brandText : null,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textSecondary))), DeltaBadge(p.change)]),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [Text(priceText(p.price), style: tt.h2.copyWith(color: c.textStrong)), Text(p.unit, style: tt.caption.copyWith(color: c.textMuted))],
                          ),
                        ),
                        Sparkline(p.series, width: 78, color: p.change < 0 ? c.danger : null),
                      ],
                    ),
                  ],
                ),
              ),
          ],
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
          title: 'Haftalık bülten',
          icon: AppIcons.article,
          child: ResponsiveGrid(
            minItemWidth: 280,
            maxColumns: 3,
            children: [
              for (final (t, d, tone) in [
                ('Yonca talebi arttı', 'Kış stokları nedeniyle balya fiyatlarında yukarı yönlü hareket sürüyor.', Tone.gold),
                ('Arpa yatay-aşağı', 'Arzın rahatlamasıyla ton fiyatı son 12 ayın en düşük seviyesinde.', Tone.sky),
                ('Karkas istikrarlı', 'Dana karkas haftayı sınırlı artışla kapattı, kuzuda talep güçlü.', Tone.brand),
              ])
                Callout(title: t, text: d, tone: tone, icon: AppIcons.megaphone),
            ],
          ),
        ),
      ],
    );
  }
}

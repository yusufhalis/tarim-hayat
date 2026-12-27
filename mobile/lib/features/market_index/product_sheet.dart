import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Ürünün son fiyatı, değişimi, 12 aylık grafiği ve kaynağı.
Future<void> showProduct(BuildContext context, MarketProduct product) =>
    showAppSheet<void>(context, (_) => _ProductSheet(product));

class _ProductSheet extends StatelessWidget {
  const _ProductSheet(this.product);

  final MarketProduct product;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final p = product;
    return AppSheet(
      title: p.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  text: p.priceText,
                  style: tt.priceLg,
                  children: [
                    TextSpan(
                      text: '  ${p.unit}',
                      style: tt.body.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              if (p.changePct case final change?) DeltaBadge(change),
            ],
          ),
          if (p.source != null)
            PriceSource(
              '${p.changePct == null ? '' : 'Yüzde, dört hafta öncesine göre değişimdir. '}Kaynak: ${p.source}',
              p.day,
            ),
          const SizedBox(height: 20),
          if (p.series.length > 1) ...[
            Text('Son 12 ay', style: tt.label.copyWith(color: c.textStrong)),
            const SizedBox(height: 10),
            LineAreaChart(
              values: [for (final s in p.series) s.price],
              labels: [for (final s in p.series) Fmt.monthsShort[s.month.month - 1]],
              height: 210,
            ),
            const SizedBox(height: 14),
            for (final s in p.series.reversed)
              DetailLine(Fmt.monthYear(s.month), '${priceText(round(s.price))} ${p.unit}'),
          ] else
            const EmptyState(
              compact: true,
              title: 'Grafik için veri birikiyor',
              text: 'En az iki ayın fiyatı girildiğinde eğilim burada çizilir.',
              icon: AppIcons.market,
            ),
        ],
      ),
    );
  }

  /// Aylık ortalamanın kuruştan küçük basamağı yazılmaz.
  static double round(double v) => (v * 100).roundToDouble() / 100;
}

/// Fiyatın nereden ve hangi günden geldiği.
class PriceSource extends StatelessWidget {
  const PriceSource(this.text, this.day, {super.key});

  final String text;
  final DateTime? day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      day == null ? text : '$text • ${Fmt.date(day!)}',
      style: context.tt.caption.copyWith(color: context.c.textSecondary),
    ),
  );
}

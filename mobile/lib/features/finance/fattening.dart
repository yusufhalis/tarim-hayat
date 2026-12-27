import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'dial.dart';
import 'result.dart';
import 'saved.dart';

/// Besinin tahmini kârı.
class Fattening extends Calculator {
  static const kind = 'fattening';

  final heads = Dial('Hayvan sayısı', 'baş', 20, min: 1, max: 200, steps: 199);
  final buyPrice = Dial('Alış fiyatı (baş)', 'TL', 62000, min: 30000, max: 120000, steps: 90);
  final startKg = Dial('Alış ağırlığı', 'kg', 210, min: 100, max: 500, steps: 40);
  final dailyGain = Dial('Günlük canlı ağırlık artışı', 'kg', 1.35, min: 0.6, max: 2, steps: 28, decimals: 2);
  final days = Dial('Besi süresi', 'gün', 240, min: 90, max: 420, steps: 33);
  final dailyFeed = Dial('Günlük yem gideri (baş)', 'TL', 165, min: 60, max: 350, steps: 58, decimals: 2);
  final sellPrice = Dial('Canlı satış fiyatı', 'TL/kg', 268, min: 150, max: 450, steps: 60, decimals: 2);

  @override
  late final dials = [heads, buyPrice, startKg, dailyGain, days, dailyFeed, sellPrice];

  double get endKg => startKg.value + dailyGain.value * days.value;
  double get income => endKg * sellPrice.value * heads.value;
  double get animals => buyPrice.value * heads.value;
  double get feed => dailyFeed.value * days.value * heads.value;
  double get other => (animals + feed) * 0.06;
  double get cost => animals + feed + other;
  double get profit => income - cost;

  Future<void> save(FinanceRepository repo) => repo.save(
    kind,
    input: {
      'heads': heads.value.round(),
      'buy_price': buyPrice.value,
      'start_kg': startKg.value,
      'daily_gain_kg': dailyGain.value,
      'days': days.value.round(),
      'daily_feed_cost': dailyFeed.value,
      'sell_price_kg': sellPrice.value,
    },
    result: {'profit': round2(profit), 'cost': round2(cost), 'income': round2(income)},
  );

  void open(SavedCalculation s) {
    heads.set(s.inputOf('heads'));
    buyPrice.set(s.inputOf('buy_price'));
    startKg.set(s.inputOf('start_kg'));
    dailyGain.set(s.inputOf('daily_gain_kg'));
    days.set(s.inputOf('days'));
    dailyFeed.set(s.inputOf('daily_feed_cost'));
    sellPrice.set(s.inputOf('sell_price_kg'));
  }

  static (String, String, String) describe(SavedCalculation s) => (
    '${s.inputOf('heads').round()} baş, ${s.inputOf('days').round()} gün besi',
    'Alış ${fmtTl(s.inputOf('buy_price'))}  •  satış ${priceText(s.inputOf('sell_price_kg'))} TL/kg',
    fmtTl(s.resultOf('profit')),
  );
}

/// Gelir ve maliyetin dökümü.
class FatteningSummary extends StatelessWidget {
  const FatteningSummary(this.calc, {super.key});

  final Fattening calc;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: calc.changes,
    builder: (context, _) => Panel(
      title: 'Sonuç',
      icon: AppIcons.chartPie,
      child: Dimmed(
        when: !calc.ok,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DetailLine('Baş başına', fmtTl(calc.profit / calc.heads.value)),
            DetailLine('Satış ağırlığı', '${calc.endKg.round()} kg'),
            DetailLine('Satış geliri', fmtTl(calc.income)),
            DetailLine('Maliyet', fmtTl(calc.cost)),
            const SizedBox(height: 8),
            SplitBar([
              DonutSegment('Hayvan alımı', calc.animals, context.c.chart[0]),
              DonutSegment('Yem', calc.feed, context.c.chart[1]),
              DonutSegment('Diğer (%6)', calc.other, context.c.chart[2]),
            ]),
          ],
        ),
      ),
    ),
  );
}

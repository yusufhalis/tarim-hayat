import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'services.dart' show PhotoBand;

String _short(double v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(2).replaceAll('.', ',')} Mn' : '${(v / 1000).round()} bin';

/// Çiftçi finansmanı, hibe ve maliyet merkezi.
class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  int _tab = 0;
  double _amount = 1000000;
  double _months = 36;
  double _rate = 2.0;
  final _saved = <(double amount, int months, double rate, double pay)>[];

  // Besi hesabı
  double _heads = 20;
  double _buy = 62000;
  double _gain = 1.35;
  double _days = 240;
  double _feedPerDay = 165;
  double _sellKg = 268;

  double get _installment {
    final r = _rate / 100;
    final n = _months.round();
    if (r == 0) {
      return _amount / n;
    }
    final p = math.pow(1 + r, n);
    return _amount * r * p / (p - 1);
  }

  Widget _slider(String label, String value, double v, double min, double max, int div, ValueChanged<double> onChanged) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [Expanded(child: Text(label, style: context.tt.body.copyWith(color: c.textSecondary))), Text(value, style: context.tt.label.copyWith(color: c.textStrong))]),
        Slider(value: v, min: min, max: max, divisions: div, onChanged: (x) => setState(() => onChanged(x))),
      ],
    );
  }

  Widget _two(Widget a, Widget b) => context.isDesktop
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 18), Expanded(child: b)])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 18), b]);

  Widget _loan(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final total = _installment * _months.round();
    final calc = _two(
      Panel(
        title: 'Taksit hesaplama',
        icon: AppIcons.calculator,
        child: Column(
          children: [
            _slider('Kredi tutarı', fmtTl(_amount), _amount, 50000, 5000000, 99, (v) => _amount = v),
            _slider('Vade', '${_months.round()} ay', _months, 6, 84, 26, (v) => _months = v),
            _slider('Aylık faiz oranı', '%${_rate.toStringAsFixed(2).replaceAll('.', ',')}', _rate, 0, 5, 100, (v) => _rate = v),
            const SizedBox(height: 6),
            Text('Faiz oranını bankandan aldığın güncel teklife göre ayarla.', style: tt.caption.copyWith(color: c.textMuted)),
          ],
        ),
      ),
      Panel(
        title: 'Ödeme planı özeti',
        icon: AppIcons.receipt,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Aylık taksit', style: tt.body.copyWith(color: c.textSecondary)),
            Text(fmtTl(_installment), style: tt.priceLg.copyWith(color: c.brandText, fontSize: 40)),
            const SizedBox(height: 16),
            DonutChart(
              size: 150,
              centerLabel: 'Toplam',
              centerValue: _short(total),
              segments: [DonutSegment('Anapara', _amount, c.brandText), DonutSegment('Faiz', math.max(1, total - _amount), c.gold)],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                setState(() => _saved.insert(0, (_amount, _months.round(), _rate, _installment)));
                showToast(context, 'Hesaplaman aşağıdaki listeye eklendi.');
              },
              child: const Text('Hesaplamayı Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (_saved.isEmpty) {
      return calc;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        calc,
        const SizedBox(height: 18),
        Panel(
          title: 'Kayıtlı hesaplamalar',
          icon: AppIcons.clipboard,
          child: Column(
            children: [
              for (final (i, s) in _saved.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fmtTl(s.$1), style: tt.label.copyWith(color: c.textStrong)),
                            Text('${s.$2} ay  •  aylık %${s.$3.toStringAsFixed(2).replaceAll('.', ',')} faiz', style: tt.caption.copyWith(color: c.textSecondary)),
                          ],
                        ),
                      ),
                      Text('${fmtTl(s.$4)} / ay', style: tt.title.copyWith(color: c.brandText)),
                      IconButton(tooltip: 'Sil', onPressed: () => setState(() => _saved.removeAt(i)), icon: Icon(AppIcons.trash, size: 18, color: c.textMuted)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _grants(BuildContext context) {
    const items = <(IconData, String, String, String)>[
      (AppIcons.finance, 'TKDK / IPARD', 'Süt, et ve yetiştiricilik tesisleri ile makine-ekipman yatırımlarına hibe desteği.', 'Yatırım hibesi'),
      (AppIcons.cow, 'Hayvancılık destekleri', 'Buzağı, küçükbaş, çiğ süt ve hastalıktan ari işletme destekleri.', 'Tarım Bakanlığı'),
      (AppIcons.plant, 'Bitkisel üretim destekleri', 'Yem bitkisi, sertifikalı tohum, mazot ve gübre destekleri.', 'Tarım Bakanlığı'),
      (AppIcons.users, 'Genç çiftçi ve kırsal kalkınma', 'Kırsalda ekonomik yatırımlar ve genç üreticilere yönelik programlar.', 'KKYDP'),
    ];
    final c = context.c;
    final tt = context.tt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 420,
          maxColumns: 2,
          children: [
            for (final (icon, t, d, tag) in items)
              Panel(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 50, height: 50, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd), child: Icon(icon, color: c.brandText, size: 25)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t, style: tt.title.copyWith(color: c.textStrong)),
                          const SizedBox(height: 5),
                          Text(d, style: tt.body.copyWith(color: c.textSecondary)),
                          const SizedBox(height: 12),
                          AppBadge(tag, tone: Tone.gold),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Callout(title: 'Güncel şartları resmi kaynaktan doğrula', text: 'Destek tutarları ve başvuru tarihleri her yıl değişir. Başvurudan önce il/ilçe tarım müdürlüğü ve TKDK duyurularını kontrol et.', icon: AppIcons.info, tone: Tone.sky),
      ],
    );
  }

  Widget _insurance(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget card(IconData icon, String t, List<String> items) => Panel(
          title: t,
          icon: icon,
          child: Column(
            children: [
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(AppIcons.checkCircle, size: 18, color: c.success), const SizedBox(width: 10), Expanded(child: Text(i, style: tt.body.copyWith(color: c.textSecondary)))]),
                ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 300,
          maxColumns: 3,
          children: [
            card(AppIcons.cow, 'Büyükbaş hayat sigortası', const ['Hastalık, kaza ve doğum riskleri', 'Yangın, sel, yıldırım, vahşi hayvan saldırısı', 'Primin bir bölümü devlet desteğiyle karşılanır']),
            card(AppIcons.smallRuminant, 'Küçükbaş hayat sigortası', const ['Sürü bazında teminat', 'Merada ve ağılda geçerli', 'Kulak küpesi kaydı gerekir']),
            card(AppIcons.plant, 'Bitkisel ürün sigortası', const ['Dolu, don, fırtına ve sel', 'Ürün bazında poliçe', 'ÇKS kaydı güncel olmalı']),
          ],
        ),
        const SizedBox(height: 18),
        const Callout(title: 'TARSİM', text: 'Tarım sigortaları TARSİM havuzu üzerinden, yetkili sigorta acenteleri ve bankalar aracılığıyla yapılır.', icon: AppIcons.trustFill),
      ],
    );
  }

  Widget _fattening(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    const startKg = 210.0;
    final endKg = startKg + _gain * _days;
    final income = endKg * _sellKg * _heads;
    final feed = _feedPerDay * _days * _heads;
    final animal = _buy * _heads;
    final other = (feed + animal) * 0.06;
    final profit = income - feed - animal - other;
    return _two(
      Panel(
        title: 'Besi kârlılık hesaplayıcı',
        icon: AppIcons.fattening,
        child: Column(
          children: [
            _slider('Hayvan sayısı', '${_heads.round()} baş', _heads, 1, 200, 199, (v) => _heads = v),
            _slider('Alış fiyatı (baş)', fmtTl(_buy), _buy, 30000, 120000, 90, (v) => _buy = v),
            _slider('Günlük canlı ağırlık artışı', '${_gain.toStringAsFixed(2).replaceAll('.', ',')} kg', _gain, 0.6, 2, 28, (v) => _gain = v),
            _slider('Besi süresi', '${_days.round()} gün', _days, 90, 420, 33, (v) => _days = v),
            _slider('Günlük yem gideri (baş)', fmtTl(_feedPerDay), _feedPerDay, 60, 350, 58, (v) => _feedPerDay = v),
            _slider('Canlı satış fiyatı', '${_sellKg.round()} TL/kg', _sellKg, 150, 450, 60, (v) => _sellKg = v),
          ],
        ),
      ),
      Panel(
        title: 'Sonuç',
        icon: AppIcons.chartPie,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(profit >= 0 ? 'Tahmini net kâr' : 'Tahmini zarar', style: tt.body.copyWith(color: c.textSecondary)),
            FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(fmtTl(profit), style: tt.priceLg.copyWith(fontSize: 40, color: profit >= 0 ? c.brandText : c.danger))),
            const SizedBox(height: 4),
            Text('Baş başına ${fmtTl(profit / _heads)}  •  Satış ağırlığı ${endKg.round()} kg', style: tt.bodySm.copyWith(color: c.textSecondary)),
            const SizedBox(height: 18),
            DonutChart(
              size: 158,
              centerLabel: 'Maliyet',
              centerValue: _short(feed + animal + other),
              segments: [DonutSegment('Hayvan alımı', animal, c.brandText), DonutSegment('Yem', feed, c.gold), DonutSegment('Diğer (%6)', other, c.sky)],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_tab) { 0 => _loan(context), 1 => _grants(context), 2 => _insurance(context), _ => _fattening(context) };
    return PageBody(
      children: [
        const PhotoBand(image: 'hero/wheat_sunset_01.jpg', title: 'Çiftçi Finansmanı', text: 'Kredi taksitini hesapla, hibe ve destekleri keşfet, besinin kârlılığını yatırım yapmadan gör.', height: 210),
        const SizedBox(height: 22),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PillTabs(labels: const ['Kredi', 'Hibe ve Destekler', 'Sigorta', 'Besi Hesaplayıcı'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        const SizedBox(height: 22),
        body,
      ],
    );
  }
}

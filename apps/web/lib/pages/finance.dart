import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart' show numberError;
import '../widgets/photo_band.dart';
import '../widgets/ui.dart';
import 'create_listing.dart' show SuggestField;

String _short(double v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(2).replaceAll('.', ',')} Mn' : '${(v / 1000).round()} bin';

String _percent(double v) => '%${v.toStringAsFixed(2).replaceAll('.', ',')}';

/// Kuruş altı basamaklar kayda girmesin.
double _round(double v) => (v * 100).roundToDouble() / 100;

/// Yazılan sayının hatası: okunamıyorsa ya da [ok] değilse. Boş alan hata sayılmaz.
String? _wrong(String text, bool Function(num n) ok, String error) => text.trim().isEmpty ? null : numberError(text) ?? (ok(Fmt.parse(text)!) ? null : error);

/// Her yem türünün sitedeki en uygun kilogram fiyatı.
final _feedPrices = FutureProvider.autoDispose((ref) => ref.watch(listingRepositoryProvider).feedPrices(limit: 12));

/// Yem karışımı formunun bir satırı.
class _FeedRow {
  _FeedRow([RationFeed? f]) : name = TextEditingController(text: f?.name), kg = _number(f?.kg), price = _number(f?.price), protein = _number(f?.protein);

  static TextEditingController _number(double? v) => TextEditingController(text: v == null ? null : Fmt.number(v, decimals: 3));

  final TextEditingController name;
  final TextEditingController kg;
  final TextEditingController price;
  final TextEditingController protein;

  List<TextEditingController> get _all => [name, kg, price, protein];

  bool get isEmpty => _all.every((t) => t.text.trim().isEmpty);

  static String? kgError(String? v) => _wrong(v!, (n) => n <= 100, 'En çok 100 kg olabilir');
  static String? priceError(String? v) => _wrong(v!, (n) => n <= 1000, 'Tonun değil, kilonun fiyatını yaz');
  static String? proteinError(String? v) => _wrong(v!, (n) => n <= 100, 'En çok 100 olabilir');

  /// Hesaba girecek yem; miktarı ya da fiyatı eksikse, bir sayısı yanlışsa null.
  RationFeed? feed(String label) => switch ((Fmt.parse(kg.text), Fmt.parse(price.text))) {
        (final k?, final p?) when (kgError(kg.text) ?? priceError(price.text) ?? proteinError(protein.text)) == null => (name: label, kg: k.toDouble(), price: p.toDouble(), protein: Fmt.parse(protein.text)?.toDouble()),
        _ => null,
      };

  void dispose() {
    for (final t in _all) {
      t.dispose();
    }
  }
}

/// Çiftçi finansmanı, hibe ve maliyet merkezi.
class FinancePage extends ConsumerStatefulWidget {
  const FinancePage({super.key});

  @override
  ConsumerState<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends ConsumerState<FinancePage> {
  int _tab = 0;
  final _tabs = GlobalKey();

  // Kaydırıcıların başlangıç yerleri; kullanıcı kendi değerlerine getirir.
  double _amount = 1000000;
  double _months = 36;
  double _rate = 2;

  double _heads = 20;
  double _buy = 62000;
  double _startKg = 210;
  double _gain = 1.35;
  double _days = 240;
  double _feedPerDay = 165;
  double _sellKg = 268;

  static const _feedMin = 60.0;
  static const _feedMax = 350.0;

  static const _maxFeeds = 10;
  List<_FeedRow> _feeds = [_FeedRow(), _FeedRow()];
  final _rationHeads = TextEditingController();

  double get _installment {
    final r = _rate / 100;
    final n = _months.round();
    if (r == 0) {
      return _amount / n;
    }
    final p = math.pow(1 + r, n);
    return _amount * r * p / (p - 1);
  }

  @override
  void dispose() {
    _rationHeads.dispose();
    for (final row in _feeds) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _save(String kind, Future<void> Function(FinanceRepository repo) save) async {
    if (!requireSignIn(context, ref, 'Hesaplamanı saklamak için giriş yapmalısın.')) return;
    await runAction(context, () async {
      await save(ref.read(financeRepositoryProvider));
      ref.invalidate(calculationsProvider(kind));
    }, success: 'Hesaplaman aşağıdaki listeye eklendi.');
  }

  Widget _slider(String label, String value, double v, double min, double max, int div, ValueChanged<double> onChanged) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [Expanded(child: Text(label, style: context.tt.body.copyWith(color: c.textSecondary))), Text(value, style: context.tt.label.copyWith(color: c.textStrong))]),
        Slider(value: v, min: min, max: max, divisions: div, semanticFormatterCallback: (_) => '$label: $value', onChanged: (x) => setState(() => onChanged(x))),
      ],
    );
  }

  Widget _two(Widget a, Widget b) => context.isDesktop
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 18), Expanded(child: b)])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 18), b]);

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: context.tt.caption.copyWith(color: context.c.textMuted)),
      );

  Widget _loan(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final total = _installment * _months.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _two(
          Panel(
            title: 'Taksit hesaplama',
            icon: AppIcons.calculator,
            child: Column(
              children: [
                _slider('Kredi tutarı', fmtTl(_amount), _amount, 50000, 5000000, 99, (v) => _amount = v),
                _slider('Vade', '${_months.round()} ay', _months, 6, 84, 26, (v) => _months = v),
                _slider('Aylık faiz oranı', _percent(_rate), _rate, 0, 5, 100, (v) => _rate = v),
                _hint('Faiz oranını bankandan aldığın güncel teklife göre ayarla.'),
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
                  segments: [DonutSegment('Anapara', _amount, c.brandText), DonutSegment('Faiz', math.max(0, total - _amount), c.gold)],
                ),
                const SizedBox(height: 16),
                ActionButton(
                  label: 'Hesaplamayı Kaydet',
                  onPressed: () => _save(
                    'loan',
                    (repo) => repo.save(
                      'loan',
                      input: {'amount': _amount, 'months': _months.round(), 'monthly_rate': _round(_rate)},
                      result: {'installment': _round(_installment), 'total': _round(total)},
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _Saved(
          kind: 'loan',
          describe: (s) => (
            fmtTl(s.inputOf('amount')),
            '${s.inputOf('months').round()} ay  •  aylık ${_percent(s.inputOf('monthly_rate'))} faiz',
            '${fmtTl(s.resultOf('installment'))} / ay',
          ),
          onOpen: (s) => setState(() {
            _amount = s.inputOf('amount').clamp(50000, 5000000);
            _months = s.inputOf('months').clamp(6, 84);
            _rate = s.inputOf('monthly_rate').clamp(0, 5);
          }),
        ),
      ],
    );
  }

  static IconData _cardIcon(String? key) => switch (key) {
        'cow' => AppIcons.cow,
        'smallRuminant' => AppIcons.smallRuminant,
        'plant' => AppIcons.plant,
        'users' => AppIcons.users,
        'tractor' => AppIcons.tractor,
        'dairy' => AppIcons.dairy,
        'insurance' => AppIcons.trust,
        _ => AppIcons.finance,
      };

  Widget _official(InfoCard card) => TextButton.icon(
        onPressed: () => launchUrl(Uri.parse(card.url!), webOnlyWindowName: '_blank'),
        icon: const Icon(AppIcons.arrowUpRight, size: 15),
        label: const Text('Resmî sayfa'),
      );

  /// Personelin düzenlediği bilgi kartları ve altındaki sabit uyarı.
  Widget _cards(List<InfoCard> Function(FinanceContent content) pick, {required double minWidth, required int columns, required Widget Function(InfoCard card) card, required Widget note}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AsyncBody(
            ref.watch(financeContentProvider),
            onRetry: () => ref.invalidate(financeContentProvider),
            builder: (content) {
              final cards = pick(content);
              return cards.isEmpty
                  ? const EmptyState(title: 'Bilgi kartı henüz yok', text: 'Yayınlandığında burada görünür.', icon: AppIcons.finance)
                  : ResponsiveGrid(minItemWidth: minWidth, maxColumns: columns, children: [for (final i in cards) card(i)]);
            },
          ),
          const SizedBox(height: 18),
          note,
        ],
      );

  Widget _grants(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return _cards(
      (content) => content.grants,
      minWidth: 420,
      columns: 2,
      card: (i) => Panel(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 50, height: 50, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd), child: Icon(_cardIcon(i.icon), color: c.brandText, size: 25)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.title, style: tt.title.copyWith(color: c.textStrong)),
                  if (i.body != null) ...[const SizedBox(height: 5), Text(i.body!, style: tt.body.copyWith(color: c.textSecondary))],
                  for (final item in i.items) _item(item),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [if (i.tag != null) AppBadge(i.tag!, tone: Tone.gold), if (i.url != null) _official(i)],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      note: const Callout(title: 'Güncel şartları resmi kaynaktan doğrula', text: 'Destek tutarları ve başvuru tarihleri her yıl değişir. Başvurudan önce il/ilçe tarım müdürlüğü ve TKDK duyurularını kontrol et.', icon: AppIcons.info, tone: Tone.sky),
    );
  }

  Widget _item(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Icon(AppIcons.checkCircle, size: 18, color: context.c.success), const SizedBox(width: 10), Expanded(child: Text(text, style: context.tt.body.copyWith(color: context.c.textSecondary)))],
        ),
      );

  Widget _insurance(BuildContext context) => _cards(
        (content) => content.insurance,
        minWidth: 300,
        columns: 3,
        card: (i) => Panel(
          title: i.title,
          icon: _cardIcon(i.icon),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (i.body != null) Text(i.body!, style: context.tt.body.copyWith(color: context.c.textSecondary)),
              for (final item in i.items) _item(item),
              if (i.url != null) _official(i),
            ],
          ),
        ),
        note: const Callout(title: 'TARSİM', text: 'Tarım sigortaları TARSİM havuzu üzerinden, yetkili sigorta acenteleri ve bankalar aracılığıyla yapılır.', icon: AppIcons.trustFill),
      );

  Widget _fattening(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final endKg = _startKg + _gain * _days;
    final income = endKg * _sellKg * _heads;
    final feed = _feedPerDay * _days * _heads;
    final animal = _buy * _heads;
    final other = (feed + animal) * 0.06;
    final cost = feed + animal + other;
    final profit = income - cost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _two(
          Panel(
            title: 'Besi kârlılık hesaplayıcı',
            icon: AppIcons.fattening,
            child: Column(
              children: [
                _slider('Hayvan sayısı', '${_heads.round()} baş', _heads, 1, 200, 199, (v) => _heads = v),
                _slider('Alış fiyatı (baş)', fmtTl(_buy), _buy, 30000, 120000, 90, (v) => _buy = v),
                _slider('Alış ağırlığı', '${_startKg.round()} kg', _startKg, 100, 500, 40, (v) => _startKg = v),
                _slider('Günlük canlı ağırlık artışı', '${_gain.toStringAsFixed(2).replaceAll('.', ',')} kg', _gain, 0.6, 2, 28, (v) => _gain = v),
                _slider('Besi süresi', '${_days.round()} gün', _days, 90, 420, 33, (v) => _days = v),
                _slider('Günlük yem gideri (baş)', fmtTl(_feedPerDay), _feedPerDay, _feedMin, _feedMax, 58, (v) => _feedPerDay = v),
                _slider('Canlı satış fiyatı', '${_sellKg.round()} TL/kg', _sellKg, 150, 450, 60, (v) => _sellKg = v),
                _hint('Değerleri kendi alış, yem ve satış fiyatlarına göre ayarla.'),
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
                  centerValue: _short(cost),
                  segments: [DonutSegment('Hayvan alımı', animal, c.brandText), DonutSegment('Yem', feed, c.gold), DonutSegment('Diğer (%6)', other, c.sky)],
                ),
                const SizedBox(height: 16),
                ActionButton(
                  label: 'Hesaplamayı Kaydet',
                  onPressed: () => _save(
                    'fattening',
                    (repo) => repo.save(
                      'fattening',
                      input: {'heads': _heads.round(), 'buy_price': _buy, 'start_kg': _startKg, 'daily_gain_kg': _round(_gain), 'days': _days.round(), 'daily_feed_cost': _feedPerDay, 'sell_price_kg': _sellKg},
                      result: {'profit': _round(profit), 'cost': _round(cost), 'income': _round(income)},
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _Saved(
          kind: 'fattening',
          describe: (s) => ('${s.inputOf('heads').round()} baş, ${s.inputOf('days').round()} gün besi', 'Alış ${fmtTl(s.inputOf('buy_price'))}  •  satış ${s.inputOf('sell_price_kg').round()} TL/kg', fmtTl(s.resultOf('profit'))),
          onOpen: (s) => setState(() {
            _heads = s.inputOf('heads').clamp(1, 200);
            _buy = s.inputOf('buy_price').clamp(30000, 120000);
            _startKg = s.inputOf('start_kg').clamp(100, 500);
            _gain = s.inputOf('daily_gain_kg').clamp(0.6, 2);
            _days = s.inputOf('days').clamp(90, 420);
            _feedPerDay = s.inputOf('daily_feed_cost').clamp(_feedMin, _feedMax);
            _sellKg = s.inputOf('sell_price_kg').clamp(150, 450);
          }),
        ),
      ],
    );
  }

  /// Kaldırılan satırın alanları ekrandan çıktıktan sonra kapatılır.
  void _setFeeds(List<_FeedRow> rows) {
    final gone = _feeds.where((row) => !rows.contains(row)).toList();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final row in gone) {
        row.dispose();
      }
    });
    setState(() => _feeds = rows.isEmpty ? [_FeedRow()] : rows);
  }

  static String? _headsError(String? v) => _wrong(v!, (n) => n >= 1 && n <= 100000 && n % 1 == 0, '1 ile 100.000 arasında tam sayı yaz');

  Widget _numberField(String label, TextEditingController text, String hint, String suffix, FormFieldValidator<String> validator) => LabeledField(
        label,
        child: TextFormField(
          controller: text,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autovalidateMode: AutovalidateMode.always,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: hint, suffixText: suffix, errorMaxLines: 3),
          validator: validator,
        ),
      );

  Widget _feedFields(String title, _FeedRow row) {
    final name = row.name.text.trNormalized;
    final offer = ref.watch(_feedPrices).value?.where((p) => p.feedType.trNormalized == name).firstOrNull;
    final price = offer == null ? null : Fmt.number(offer.pricePerKg, decimals: 2);
    return Column(
      key: ObjectKey(row),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabeledField(
          title,
          child: Row(
            children: [
              Expanded(
                child: SuggestField(
                  controller: row.name,
                  options: [for (final MapEntry(:key, :value) in ListingLabels.feedType.entries) if (!const {'seed', 'fertilizer', 'other'}.contains(key)) value],
                  decoration: const InputDecoration(hintText: 'Yemi seç ya da adını yaz'),
                  formatters: [LengthLimitingTextInputFormatter(60)], // sunucu bir hesaba 4 KB yer ayırır
                  onChanged: () => setState(() {}),
                ),
              ),
              IconButton(tooltip: 'Kaldır', onPressed: () => _setFeeds([for (final r in _feeds) if (r != row) r]), icon: Icon(AppIcons.close, size: 18, color: context.c.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ResponsiveGrid(
          minItemWidth: 118,
          maxColumns: 3,
          gap: 10,
          children: [
            _numberField('Günlük miktar', row.kg, '5', 'kg', _FeedRow.kgError),
            _numberField('Kilo fiyatı', row.price, '8,50', 'TL', _FeedRow.priceError),
            _numberField('Ham protein', row.protein, '17', '%', _FeedRow.proteinError),
          ],
        ),
        if (price != null && price != row.price.text)
          TextButton.icon(onPressed: () => setState(() => row.price.text = price), icon: const Icon(AppIcons.tag, size: 16), label: Text('Sitedeki en uygun: $price TL/kg')),
        const Divider(height: 32),
      ],
    );
  }

  Widget _mix(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final feeds = <RationFeed>[];
    final skipped = <String>[];
    for (final (i, row) in _feeds.indexed) {
      final label = row.name.text.trim().isEmpty ? '${i + 1}. yem' : row.name.text.trim();
      if (row.feed(label) case final feed?) {
        feeds.add(feed);
      } else if (!row.isEmpty) {
        skipped.add(label);
      }
    }
    final ration = Ration(feeds);
    final cost = _round(ration.cost);
    final headsOk = _headsError(_rationHeads.text) == null;
    final heads = headsOk ? Fmt.parse(_rationHeads.text)?.toInt() : null;
    Widget total(String label, double amount) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [Expanded(child: Text(label, style: tt.body.copyWith(color: c.textSecondary))), Text(fmtTl(amount), style: tt.title.copyWith(color: c.textStrong))]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _two(
          Panel(
            title: 'Yem karışımı',
            icon: AppIcons.feed,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hint('Miktarı bir hayvana günde verdiğin kadar, fiyatı kendi aldığın fiyattan yaz. Protein oranı yem çuvalının etiketinde yazar; bilmiyorsan boş bırak.'),
                const SizedBox(height: 14),
                _numberField('Hayvan sayısı', _rationHeads, '20', 'baş', _headsError),
                const Divider(height: 32),
                for (final (i, row) in _feeds.indexed) _feedFields('${i + 1}. yem', row),
                OutlinedButton.icon(onPressed: _feeds.length < _maxFeeds ? () => _setFeeds([..._feeds, _FeedRow()]) : null, icon: const Icon(AppIcons.add, size: 17), label: const Text('Yem Ekle')),
              ],
            ),
          ),
          Panel(
            title: 'Sonuç',
            icon: AppIcons.chartPie,
            child: ration.kg <= 0
                ? const EmptyState(compact: true, title: 'Karışımını yaz', text: 'Yemin günlük miktarını ve fiyatını yazınca gideri burada görürsün.', icon: AppIcons.feed)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Bir hayvanın günlük yem gideri', style: tt.body.copyWith(color: c.textSecondary)),
                      FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(Fmt.price(cost), style: tt.priceLg.copyWith(color: c.brandText, fontSize: 40))),
                      if (skipped.isNotEmpty) Text('Hesaba katılmadı, eksik ya da yanlış yazılmış: ${skipped.join(', ')}', style: tt.bodySm.copyWith(color: c.danger)),
                      const SizedBox(height: 8),
                      if (heads != null) ...[total('${Fmt.heads(heads)}, günde', cost * heads), total('${Fmt.heads(heads)}, 30 günde', cost * heads * 30)],
                      const SizedBox(height: 12),
                      Text(
                        'Hayvan başına ${Fmt.number(ration.kg, decimals: 2)} kg yem  •  ${switch (ration.protein) { final p? => '${Fmt.percent(p)} ham protein', null => 'Protein için oranı eksik: ${ration.withoutProtein.join(', ')}' }}',
                        style: tt.bodySm.copyWith(color: c.textSecondary),
                      ),
                      const SizedBox(height: 18),
                      DonutChart(
                        centerLabel: 'Baş / gün',
                        centerValue: Fmt.price(cost),
                        segments: [for (final (i, f) in feeds.indexed) DonutSegment('${f.name}  •  ${Fmt.price(f.kg * f.price)}', f.kg * f.price, c.chart[i % c.chart.length].withValues(alpha: i < c.chart.length ? 1 : 0.55))],
                      ),
                      const SizedBox(height: 16),
                      ActionButton(
                        label: 'Hesaplamayı Kaydet',
                        onPressed: () async => skipped.isEmpty && headsOk
                            ? _save('ration', (repo) => repo.saveRation(feeds: feeds, heads: heads))
                            : showToast(context, 'Önce eksik ya da yanlış yazılan yerleri düzelt.', icon: AppIcons.warning),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(onPressed: () => _useInFattening(cost), icon: const Icon(AppIcons.fattening, size: 18), label: const Text('Besi hesabında kullan')),
                    ],
                  ),
          ),
        ),
        _Saved(
          kind: 'ration',
          describe: (s) => (
            s.feeds.isEmpty ? 'Yem karışımı' : '${s.feeds.take(3).map((f) => f.name).join(', ')}${s.feeds.length > 3 ? ' +${s.feeds.length - 3}' : ''}',
            [if (s.inputOf('heads') > 0) Fmt.heads(s.inputOf('heads').round()), 'hayvan başına ${Fmt.number(s.resultOf('kg_per_head'), decimals: 2)} kg'].join('  •  '),
            '${Fmt.price(s.resultOf('cost_per_head'))} / gün',
          ),
          onOpen: (s) {
            _rationHeads.text = s.inputOf('heads') > 0 ? Fmt.count(s.inputOf('heads')) : '';
            _setFeeds([for (final f in s.feeds) _FeedRow(f)]);
          },
        ),
      ],
    );
  }

  /// Karışımın maliyetini besi hesabına taşır; kaydırıcının sınırları dışındaysa bunu söyler.
  void _useInFattening(double cost) {
    setState(() {
      _feedPerDay = cost.clamp(_feedMin, _feedMax);
      _tab = 3;
    });
    unawaited(Scrollable.ensureVisible(_tabs.currentContext!, duration: ThMotion.base));
    showToast(
      context,
      _feedPerDay == cost
          ? 'Günlük yem gideri ${Fmt.price(cost)} olarak yazıldı.'
          : 'Besi hesabında günlük yem gideri ${fmtTl(_feedMin)} ile ${fmtTl(_feedMax)} arasında olabilir. ${fmtTl(_feedPerDay)} yazıldı.',
      icon: _feedPerDay == cost ? AppIcons.checkCircle : AppIcons.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_tab) { 0 => _loan(context), 1 => _grants(context), 2 => _insurance(context), 3 => _fattening(context), _ => _mix(context) };
    return PageBody(
      children: [
        const PhotoBand(image: 'hero/wheat_sunset_01.jpg', title: 'Çiftçi Finansmanı', text: 'Kredi taksitini hesapla, hibe ve destekleri keşfet, besinin kârlılığını yatırım yapmadan gör.', height: 210),
        const SizedBox(height: 22),
        SingleChildScrollView(
          key: _tabs,
          scrollDirection: Axis.horizontal,
          child: PillTabs(labels: const ['Kredi', 'Hibe ve Destekler', 'Sigorta', 'Besi Hesaplayıcı', 'Yem Karışımı'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        const SizedBox(height: 22),
        body,
      ],
    );
  }
}

/// Hesabımdaki kayıtlı hesaplamalar; satıra dokununca değerler kaydırıcılara döner.
class _Saved extends ConsumerWidget {
  const _Saved({required this.kind, required this.describe, required this.onOpen});

  final String kind;
  final (String title, String detail, String result) Function(SavedCalculation s) describe;
  final ValueChanged<SavedCalculation> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(calculationsProvider(kind));
    if (!saved.hasError && (saved.value?.isEmpty ?? true)) {
      return const SizedBox.shrink();
    }
    final c = context.c;
    final tt = context.tt;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Panel(
        title: 'Kayıtlı hesaplamalar',
        icon: AppIcons.clipboard,
        child: AsyncBody(
          saved,
          compact: true,
          onRetry: () => ref.invalidate(calculationsProvider(kind)),
          builder: (list) => Column(
            children: [
              for (final s in list)
                if (describe(s) case (final title, final detail, final result))
                  InkWell(
                    onTap: () => onOpen(s),
                    borderRadius: ThRadius.brSm,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: tt.label.copyWith(color: c.textStrong)),
                                Text('$detail  •  ${Fmt.date(s.createdAt)}', style: tt.caption.copyWith(color: c.textSecondary)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(result, style: tt.title.copyWith(color: result.startsWith('-') ? c.danger : c.brandText)),
                          IconButton(
                            tooltip: 'Sil',
                            onPressed: () async {
                              if (!await confirmDialog(context, title: 'Hesaplama silinsin mi?', text: '$title listenden kalkar. Bu işlem geri alınamaz.', action: 'Sil', icon: AppIcons.trash) || !context.mounted) return;
                              await runAction(context, () async {
                                await ref.read(financeRepositoryProvider).delete(s.id);
                                ref.invalidate(calculationsProvider(kind));
                              });
                            },
                            icon: Icon(AppIcons.trash, size: 18, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

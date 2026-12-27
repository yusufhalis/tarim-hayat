import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'content.dart';
import 'content_types.dart';
import 'shared.dart';

/// Piyasa fiyatlarının elle girildiği form.
class PriceFormPage extends ConsumerStatefulWidget {
  const PriceFormPage({super.key});

  @override
  ConsumerState<PriceFormPage> createState() => _PriceFormPageState();
}

class _PriceFormPageState extends ConsumerState<PriceFormPage> {
  final _source = TextEditingController();

  /// Ürünün kısa adı ya da `bölge:beef` / `bölge:lamb` → fiyat kutusu.
  final _cells = <String, TextEditingController>{};
  DateTime _day = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _source.dispose();
    for (final t in _cells.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save(MarketOverview market) async {
    final bad = <String>[];
    double? read(String key, String label, double max) {
      final raw = _cells[key]?.text.trim() ?? '';
      if (raw.isEmpty) return null;
      final value = Fmt.parse(raw)?.toDouble();
      if (value != null && value > 0 && value <= max) return value;
      bad.add(label);
      return null;
    }

    final products = <String, double>{for (final p in market.products) p.slug: ?read(p.slug, p.name, 99999999)};
    final regions = <RegionalPrice>[];
    for (final r in Region.values) {
      final beef = read('${r.dbValue}:beef', '${r.label} dana', 99999);
      final lamb = read('${r.dbValue}:lamb', '${r.label} kuzu', 99999);
      if (beef != null || lamb != null) regions.add(RegionalPrice(region: r, beef: beef, lamb: lamb));
    }
    final source = _source.text.trim();
    final problem = bad.isNotEmpty
        ? 'Şu fiyatlar okunamadı: ${bad.join(', ')}. Örnek yazım: 1.250,50'
        : source.length < 2 || source.length > 120
        ? 'Fiyatları nereden aldığını yaz (en fazla 120 karakter).'
        : products.isEmpty && regions.isEmpty
        ? 'En az bir fiyat yaz.'
        : null;
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final saved = await runAction(
      context,
      () => ref
          .read(marketRepositoryProvider)
          .savePrices(source: source, day: _day, products: products, regions: regions),
      success: 'Fiyatlar kaydedildi.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!saved) return;
    for (final t in _cells.values) {
      t.clear();
    }
    ref.invalidate(marketOverviewProvider);
  }

  Widget _cell(String key, {String? hint, String? prefix}) => TextField(
    controller: _cells.putIfAbsent(key, TextEditingController.new),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.next,
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9., ]'))],
    decoration: InputDecoration(
      hintText: hint,
      contentPadding: prefix == null ? null : const EdgeInsets.fromLTRB(0, 16, 10, 16),
      prefixIconConstraints: const BoxConstraints(),
      prefixIcon: prefix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Text(prefix, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
            ),
    ),
  );

  Widget _product(MarketProduct p) => LabeledField(
    '${p.name} (${p.unit})',
    help: p.hasPrice
        ? [
            'Son: ${p.priceText}',
            if (p.day case final day?) Fmt.date(day),
            if (p.fromListings) 'ilanlardan otomatik' else ?p.source,
          ].join('  •  ')
        : 'Henüz fiyat girilmedi',
    child: _cell(p.slug),
  );

  Widget _region(Region region, RegionalPrice? last) {
    String? hint(double? v) => v == null ? null : Fmt.number(v, decimals: 2);
    Widget half(String name, String key, double? value) => Expanded(
      child: Semantics(
        label: '${region.label} $name',
        child: _cell('${region.dbValue}:$key', hint: hint(value), prefix: name),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(region.label),
        Row(spacing: 10, children: [half('Dana', 'beef', last?.beef), half('Kuzu', 'lamb', last?.lamb)]),
      ],
    );
  }

  List<Widget> _fields(MarketOverview market) => [
    const Callout(
      title: 'Yalnızca kaynağı belli fiyatları gir',
      text:
          'Kaynak ve tarih uygulamada fiyatın yanında görünür. Boş bıraktıkların değişmez; '
          'aynı güne yeniden yazarsan önceki değerin yerine geçer.',
      tone: Tone.sky,
    ),
    LabeledField(
      'Kaynak',
      child: TextField(
        controller: _source,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(hintText: 'Örn. Ulusal Süt Konseyi'),
      ),
    ),
    LabeledField(
      'Fiyatın günü',
      child: DateField(
        value: _day,
        first: DateTime(DateTime.now().year - 5),
        last: DateTime.now(),
        onChanged: (day) => setState(() => _day = day ?? _day),
      ),
    ),
    const Padding(padding: EdgeInsets.only(top: 8), child: SectionHeader('Ürünler')),
    if (market.products.isEmpty)
      Panel(
        child: EmptyState(
          title: 'Ürün tanımlı değil',
          text: 'İzlenecek ürünleri İçerik bölümündeki Piyasa ürünleri sayfasından ekle.',
          icon: AppIcons.package,
          compact: true,
          action: OutlinedButton(
            onPressed: () => openSection<void>(
              context,
              ContentListPage(contentTypes.firstWhere((t) => t.table == 'market_products')),
            ),
            child: const Text('Piyasa ürünleri'),
          ),
        ),
      )
    else
      for (final p in market.products) _product(p),
    const Padding(
      padding: EdgeInsets.only(top: 8),
      child: SectionHeader('Bölgelere göre karkas et', subtitle: 'TL/kg'),
    ),
    for (final r in Region.values) _region(r, market.regions.where((x) => x.region == r).firstOrNull),
  ];

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(marketOverviewProvider);
    final market = overview.value;
    return LeaveGuard(
      busy: () => _busy,
      unsaved: () => _cells.values.any((t) => t.text.trim().isNotEmpty),
      child: AppPage(
        title: 'Piyasa fiyatı gir',
        spacing: 18,
        bottom: market == null
            ? null
            : FormActions(label: 'Fiyatları Kaydet', error: _error, onPressed: () => _save(market)),
        children: market == null
            ? [
                AsyncBody(
                  overview,
                  onRetry: () => ref.invalidate(marketOverviewProvider),
                  loading: const CardSkeletons(),
                  builder: (_) => const SizedBox.shrink(),
                ),
              ]
            : _fields(market),
      ),
    );
  }
}

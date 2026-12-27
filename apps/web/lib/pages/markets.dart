import 'dart:async';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_results.dart';
import '../widgets/place_picker.dart';
import '../widgets/requests.dart';
import '../widgets/ui.dart';

// ───────────────────────────────────────────────────────────── Hayvan pazarı
/// Kategori düğmeleri: simge, ad, arama süzgeci.
const _categories = <(IconData, String, Map<String, Object?>)>[
  (AppIcons.cow, 'Büyükbaş', {'animal_class': 'large_ruminant'}),
  (AppIcons.smallRuminant, 'Küçükbaş', {'animal_class': 'small_ruminant'}),
  (AppIcons.breeding, 'Damızlık', {'purposes': ['breeding']}),
  (AppIcons.sacrificial, 'Kurbanlık', {'purposes': ['sacrificial']}),
  (AppIcons.dairy, 'Süt Hayvanı', {'purposes': ['dairy']}),
  (AppIcons.fattening, 'Besilik', {'purposes': ['fattening']}),
];

/// Yalnızca hayvan ilanlarında anlamlı süzgeçler.
const _animalParams = ['kategori', 'irk', 'cinsiyet', 'yas_min', 'yas_max', 'kilo_min', 'kilo_max', 'asili'];

/// Üst bardaki genel arama: kelime yazılmış, hayvan süzgeci seçilmemiş.
bool _everywhere(Map<String, String> p) => (p['q'] ?? '').isNotEmpty && p['tur'] != ListingKind.animal.dbValue && !_animalParams.any(p.containsKey);

Set<String> _breedsOf(Map<String, String> p) => {...?p['irk']?.split(',')};

ListingQuery _animalQuery(WidgetRef ref, Map<String, String> p) => ListingQuery(
      text: p['q'],
      kinds: _everywhere(p) ? const [] : const [ListingKind.animal],
      filters: {
        ...commonFilters(ref, p),
        ...?_categories.firstWhereOrNull((c) => c.$2 == p['kategori'])?.$3,
        if (p.containsKey('irk')) 'breeds': _breedsOf(p).toList(),
        'gender': ?switch (p['cinsiyet']) { 'disi' => 'female', 'erkek' => 'male', _ => null },
        'min_age_months': ?numberParam(p, 'yas_min'),
        'max_age_months': ?numberParam(p, 'yas_max'),
        'min_weight_kg': ?numberParam(p, 'kilo_min'),
        'max_weight_kg': ?numberParam(p, 'kilo_max'),
        if (p['asili'] == '1') 'vaccinated': true,
      },
    );

/// Hayvan alım-satım pazaryeri.
class AnimalMarketPage extends ConsumerStatefulWidget {
  const AnimalMarketPage({super.key, required this.params});

  final Map<String, String> params;

  @override
  ConsumerState<AnimalMarketPage> createState() => _AnimalMarketPageState();
}

class _AnimalMarketPageState extends ConsumerState<AnimalMarketPage> {
  late final _q = TextEditingController(text: widget.params['q']);
  Timer? _typing;

  /// Adrese bu alandan yazılan son metin. Adres başka yerden değişmedikçe
  /// alana dokunulmaz; yoksa yazarken harf kaybolur.
  late String _sent = widget.params['q'] ?? '';

  @override
  void didUpdateWidget(AnimalMarketPage old) {
    super.didUpdateWidget(old);
    final q = widget.params['q'] ?? '';
    if (q == _sent) return;
    _typing?.cancel();
    _q.text = _sent = q;
  }

  @override
  void dispose() {
    _typing?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _search(String text, {Duration wait = const Duration(milliseconds: 350)}) {
    _typing?.cancel();
    _typing = Timer(wait, () {
      _sent = text.trim();
      setMarketParams(context, {'q': _sent, if (!_everywhere(widget.params)) 'tur': _sent.isEmpty ? null : ListingKind.animal.dbValue});
    });
  }

  Future<void> _openFilters() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.c.surface,
        builder: (context) {
          final router = GoRouter.of(context);
          return ListenableBuilder(
            listenable: router.routerDelegate,
            builder: (context, _) {
              final params = router.state.uri.queryParameters;
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Filtreler', style: context.tt.h3),
                      const SizedBox(height: 18),
                      _AnimalFilters(params),
                      const SizedBox(height: 10),
                      Consumer(
                        builder: (context, ref, _) {
                          final page = ref.watch(listingSearchProvider(marketQuery(ref, _animalQuery(ref, params), params))).value;
                          return FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(page == null ? 'İlanları Göster' : '${page.totalLabel} İlanı Göster'));
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final params = widget.params;
    final category = params['kategori'];
    final compared = ref.watch(compareProvider).length;
    final named = [?params['q'], ?category, ?placeParam(ref, params)?.shortLabel];
    final desktop = context.isDesktop;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_everywhere(params)) ...[
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconLabel(AppIcons.globe, 'Bütün pazarlarda aranıyor.', color: context.c.textMuted),
              TextButton(onPressed: () => setMarketParams(context, {'tur': ListingKind.animal.dbValue}), child: const Text('Yalnızca hayvanlar')),
            ],
          ),
          const SizedBox(height: 8),
        ],
        ListingResults(
          query: _animalQuery(ref, params),
          params: params,
          onFilter: desktop ? null : _openFilters,
          saveName: '${named.isEmpty ? 'Hayvan' : named.join(' ')} ilanları',
        ),
      ],
    );
    return PageBody(
      children: [
        PageHeader(
          title: 'Hayvan Alım-Satım',
          subtitle: 'Türkiye genelindeki canlı hayvan ilanları',
          icon: AppIcons.cow,
          actions: [
            OutlinedButton.icon(onPressed: () => context.go('/karsilastir'), icon: const Icon(AppIcons.swap, size: 18), label: Text(compared == 0 ? 'Karşılaştır' : 'Karşılaştır ($compared)')),
            const CreateListingButton(ListingKind.animal),
          ],
        ),
        TextField(
          controller: _q,
          onChanged: _search,
          onSubmitted: (text) => _search(text, wait: Duration.zero),
          decoration: InputDecoration(hintText: 'Irk, tür veya şehir ara (ör. simental erzurum)', prefixIcon: Icon(AppIcons.search, size: 20, color: context.c.textMuted)),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoicePill(label: 'Tümü', selected: category == null, onTap: () => setMarketParams(context, {'kategori': null})),
              for (final (icon, label, _) in _categories) ...[
                const SizedBox(width: 8),
                ChoicePill(label: label, icon: icon, selected: category == label, onTap: () => setMarketParams(context, {'kategori': category == label ? null : label, 'irk': null})),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: MediaQuery.textScalerOf(context).scale(272), child: Panel(title: 'Filtreler', icon: AppIcons.filter, child: _AnimalFilters(params))),
              const SizedBox(width: 22),
              Expanded(child: list),
            ],
          )
        else
          list,
      ],
    );
  }
}

/// Hayvan süzgeçleri: masaüstünde sol panelde, telefonda alttan açılan sayfada.
class _AnimalFilters extends ConsumerStatefulWidget {
  const _AnimalFilters(this.params);

  final Map<String, String> params;

  @override
  ConsumerState<_AnimalFilters> createState() => _AnimalFiltersState();
}

class _AnimalFiltersState extends ConsumerState<_AnimalFilters> {
  static final _prices = [for (var i = 0; i <= 100; i++) i * 5000];
  static const _ages = [0, 1, 2, 3, 6, 9, 12, 18, 24, 36, 48, 60, 72, 96, 120];

  /// 100 kiloya kadar onar, sonrası ellişer kilo.
  static final _weights = [for (var i = 0; i < 10; i++) i * 10, for (var i = 2; i <= 20; i++) i * 50];

  bool _allBreeds = false;

  Widget _breedList(BuildContext context, List<Breed> all) {
    final counts = ref.watch(listingFacetsProvider(ListingKind.animal)).value?['breed'] ?? const <String, int>{};
    final picked = _breedsOf(widget.params);
    final species = switch (widget.params['kategori']) { 'Büyükbaş' => const ['cattle', 'buffalo'], 'Küçükbaş' => const ['sheep', 'goat'], _ => null };
    final breeds = [
      for (final b in all)
        if (species == null || species.contains(b.species)) b,
    ];
    mergeSort(breeds, compare: (a, b) => (counts[b.slug] ?? 0).compareTo(counts[a.slug] ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, b) in breeds.indexed)
          if (_allBreeds || i < 7 || picked.contains(b.slug))
            CheckboxListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: picked.contains(b.slug),
              onChanged: (on) => setMarketParams(context, {'irk': (on! ? {...picked, b.slug} : picked.difference({b.slug})).join(',')}),
              title: Text(b.name, style: context.tt.body),
              secondary: Text(Fmt.count(counts[b.slug] ?? 0), style: context.tt.caption.copyWith(color: context.c.textMuted)),
            ),
        if (breeds.length > 7) TextButton(onPressed: () => setState(() => _allBreeds = !_allBreeds), child: Text(_allBreeds ? 'Daha az göster' : 'Tümünü göster')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final params = widget.params;
    Widget option(String param, String label) => SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: params[param] == '1',
          onChanged: (on) => setMarketParams(context, {param: on ? '1' : null}),
          title: Text(label, style: context.tt.body),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilterGroup(
          title: 'Irk',
          child: AsyncBody(ref.watch(breedsProvider), compact: true, onRetry: () => ref.invalidate(breedsProvider), builder: (all) => _breedList(context, all)),
        ),
        FilterGroup(
          title: 'Cinsiyet',
          child: PillTabs(
            labels: const ['Tümü', 'Dişi', 'Erkek'],
            index: math.max(0, const ['', 'disi', 'erkek'].indexOf(params['cinsiyet'] ?? '')),
            expand: true,
            onChanged: (i) => setMarketParams(context, {'cinsiyet': const [null, 'disi', 'erkek'][i]}),
          ),
        ),
        _RangeFilter(params, title: 'Fiyat aralığı', keys: const ('min', 'max'), stops: _prices, label: fmtTl),
        _RangeFilter(params, title: 'Yaş', keys: const ('yas_min', 'yas_max'), stops: _ages, label: Fmt.ageShort),
        _RangeFilter(params, title: 'Canlı ağırlık', keys: const ('kilo_min', 'kilo_max'), stops: _weights, label: Fmt.weightKg),
        FilterGroup(
          title: 'İl ve ilçe',
          child: PlaceField(value: placeParam(ref, params), title: 'İl seç', hint: 'Tüm Türkiye', onChanged: (p) => setPlaceParam(context, p), onClear: () => setPlaceParam(context, null)),
        ),
        FilterGroup(title: 'Güven', child: Column(children: [option('onayli', 'Onaylı satıcı'), option('asili', 'Aşıları tam')])),
        OutlinedButton(onPressed: () => clearMarketFilters(context, params), child: const Text('Filtreleri Temizle')),
      ],
    );
  }
}

/// Sürgülü aralık süzgeci. Sürgünün iki ucu "sınır yok" demektir; o uç adrese yazılmaz.
class _RangeFilter extends StatefulWidget {
  const _RangeFilter(this.params, {required this.title, required this.keys, required this.stops, required this.label});

  final Map<String, String> params;
  final String title;

  /// Alt ve üst sınırın adresteki adları.
  final (String, String) keys;

  /// Sürgünün durduğu değerler, küçükten büyüğe.
  final List<int> stops;
  final String Function(int value) label;

  @override
  State<_RangeFilter> createState() => _RangeFilterState();
}

class _RangeFilterState extends State<_RangeFilter> {
  /// Sürgü bırakılana kadar gösterilen alt ve üst sınır.
  (int?, int?)? _drag;

  @override
  void didUpdateWidget(_RangeFilter old) {
    super.didUpdateWidget(old);
    final (low, high) = widget.keys;
    if (old.params[low] != widget.params[low] || old.params[high] != widget.params[high]) _drag = null;
  }

  @override
  Widget build(BuildContext context) {
    final _RangeFilter(:params, :stops, :label, keys: (lowKey, highKey)) = widget;
    final last = stops.length - 1;
    final (low, high) = _drag ?? (numberParam(params, lowKey), numberParam(params, highKey));
    final start = stops.lastIndexWhere((s) => s <= (low ?? 0));
    final end = high == null || high > stops.last ? last : stops.indexWhere((s) => s >= high);
    return FilterGroup(
      title: widget.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RangeSlider(
            values: RangeValues(start.toDouble(), math.max(start, end).toDouble()),
            max: last.toDouble(),
            divisions: last,
            semanticFormatterCallback: (v) => '${widget.title}: ${label(stops[v.round()])}',
            onChanged: (v) => setState(() => _drag = (v.start == 0 ? null : stops[v.start.round()], v.end == last ? null : stops[math.max(1, v.end.round())])),
            onChangeEnd: (_) {
              if (_drag case (final low, final high)) setMarketParams(context, {lowKey: low?.toString(), highKey: high?.toString()});
            },
          ),
          Text(
            switch ((low, high)) {
              (null, null) => 'Fark etmez',
              (final low?, null) => '${label(low)} ve üstü',
              (null, final high?) => '${label(high)} ve altı',
              (final low?, final high?) => '${label(low)} – ${label(high)}',
            },
            textAlign: TextAlign.center,
            style: context.tt.labelSm.copyWith(color: context.c.textSecondary),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Makine pazarı
/// Tarım makinesi pazarı ve kiralama.
class MachineryMarketPage extends ConsumerWidget {
  const MachineryMarketPage({super.key, required this.params, this.rentalOnly = false});

  final Map<String, String> params;
  final bool rentalOnly;

  static const _tabs = {'satilik': 'Satılık', 'kiralik': 'Kiralık', 'tum': 'Tüm İlanlar'};

  /// Kiralık ilanda model yılı ve çalışma saati, satılıkta kiralama dönemi yoktur.
  static const _only = {'yil': [0, 2], 'saat': [0], 'donem': [1], 'operatorlu': [1]};

  /// Düğme adı → makine kategorileri.
  static const _types = <String, List<String>>{
    'Traktör': ['tractor'],
    'Biçerdöver': ['combine'],
    'Römork': ['trailer'],
    'Balya Makinesi': ['baler'],
    'Ekipman': ['seeder', 'plough', 'sprayer', 'irrigation', 'milking', 'other'],
  };

  static const _anyBrand = 'Tüm markalar';

  Future<void> _openFilters(BuildContext context, WidgetRef ref, Map<String, String> params, int tab) async {
    var brands = const <String>[];
    final ok = await runAction(context, () async => brands = await ref.read(machineryBrandsProvider.future));
    if (!ok || !context.mounted) return;
    await openFilterDialog(context, [
      numberField(params, 'min', 'En az fiyat', suffix: 'TL', half: true),
      numberField(params, 'max', 'En çok fiyat', suffix: 'TL', half: true),
      FieldSpec('marka', 'Marka', initial: params['marka'] ?? _anyBrand, options: [_anyBrand, ...brands]),
      if (tab != 1) numberField(params, 'yil', 'En eski model yılı', hint: '2015', half: true),
      if (tab == 0) numberField(params, 'saat', 'En çok çalışma saati', suffix: 'saat', hint: '5.000', half: true),
      if (tab == 1) choiceField(params, 'donem', 'Kiralama dönemi', ListingLabels.rentalPeriod),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = switch (_tabs.keys.toList().indexOf(this.params['sekme'] ?? '')) { < 0 => rentalOnly ? 1 : 0, final i => i };
    final params = tabParams(this.params, tab, _only);
    final type = params['kategori'];
    final brand = params['marka'];
    final (low, high) = (numberParam(params, 'min'), numberParam(params, 'max'));
    final year = numberParam(params, 'yil');
    final hours = numberParam(params, 'saat');
    final period = choiceParam(params, 'donem', ListingLabels.rentalPeriod);
    final query = ListingQuery(
      kinds: const [
        [ListingKind.machinery],
        [ListingKind.rental],
        [ListingKind.machinery, ListingKind.rental],
      ][tab],
      filters: {
        ...commonFilters(ref, params),
        'categories': ?_types[type],
        if (brand != null) 'brands': [brand],
        'min_year': ?year,
        'max_hours': ?hours,
        'rental_period': ?period?.key,
        if (params['operatorlu'] == '1') 'with_operator': true,
      },
    );
    final rentals = tab == 0 ? const <Listing>[] : [...?ref.watch(listingSearchProvider(marketQuery(ref, query, params))).value?.items.where((l) => l.kind == ListingKind.rental)];
    return PageBody(
      children: [
        PageHeader(
          title: rentalOnly ? 'Kiralama Hizmetleri' : 'Tarım Makinesi Pazarı',
          subtitle: rentalOnly ? 'Günlük, haftalık, sezonluk ve operatörlü kiralık makineler' : 'Traktör, biçerdöver, römork ve ekipman',
          icon: rentalOnly ? AppIcons.rental : AppIcons.tractor,
          actions: [CreateListingButton(rentalOnly ? ListingKind.rental : ListingKind.machinery)],
        ),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarketTabs(_tabs, index: tab, only: _only),
            for (final t in _types.keys) ChoicePill(label: t, selected: type == t, onTap: () => setMarketParams(context, {'kategori': type == t ? null : t})),
            ProvincePill(params),
            TogglePill(params, 'onayli', 'Onaylı satıcı', icon: AppIcons.trust),
            if (tab == 1) TogglePill(params, 'operatorlu', 'Operatörlü'),
            if (low != null || high != null) ActivePill(Fmt.priceRange(low, high), const ['min', 'max']),
            if (brand != null) ActivePill(brand, const ['marka']),
            if (year != null) ActivePill('$year ve sonrası', const ['yil']),
            if (hours != null) ActivePill('En çok ${Fmt.hours(hours)}', const ['saat']),
            if (period != null) ActivePill(period.value, const ['donem']),
          ],
        ),
        const SizedBox(height: 22),
        ListingResults(query: query, params: params, onFilter: () => _openFilters(context, ref, params, tab), saveName: [?type, ?brand, rentalOnly ? 'kiralık makineler' : 'makine ilanları'].join(' ')),
        if (rentals.isNotEmpty) ...[const SizedBox(height: 34), RentalBooking(rentals)],
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Yem ve ürün pazarı
/// Yem ve tarımsal ürün pazarı.
class FeedMarketPage extends ConsumerWidget {
  const FeedMarketPage({super.key, required this.params});

  final Map<String, String> params;

  /// Adres değeri, düğme adı, yem grubu ve sunucunun o gruba koyduğu ürünler.
  static const _tabs = [
    ('yem', 'Yem', 'feed', ['dairy_feed', 'fattening_feed', 'calf_feed', 'barley', 'corn', 'corn_silage', 'alfalfa', 'straw', 'hay']),
    ('urun', 'Tarımsal Ürün', 'crop', ['barley', 'wheat', 'corn', 'corn_silage', 'seed', 'fertilizer']),
    ('diger', 'Diğer', 'other', ['fertilizer']),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = math.max(0, _tabs.indexWhere((t) => t.$1 == this.params['sekme']));
    final chosen = choiceParam(this.params, 'urun', ListingLabels.feedType);
    final only = {
      'urun': [for (final (i, t) in _tabs.indexed) if (t.$4.contains(chosen?.key)) i],
      'protein': const [0, 1],
    };
    final params = tabParams(this.params, tab, only);
    final product = params.containsKey('urun') ? chosen : null;
    final protein = numberParam(params, 'protein');
    final query = ListingQuery(
      kinds: tab == 2 ? const [ListingKind.feed, ListingKind.other] : const [ListingKind.feed],
      filters: {
        ...commonFilters(ref, params),
        'feed_groups': [_tabs[tab].$3],
        if (product != null) 'feed_types': [product.key],
        'min_protein': ?protein,
        if (params['toptan'] == '1') 'wholesale': true,
        if (params['nakliye'] == '1') 'delivery_included': true,
      },
    );
    final feeds = [...?ref.watch(listingSearchProvider(marketQuery(ref, query, params))).value?.items.where((l) => l.kind == ListingKind.feed)];
    return PageBody(
      children: [
        const PageHeader(
          title: 'Yem ve Ürün Pazarı',
          subtitle: 'Fabrikadan ve üreticiden toptan, perakende yem ve ürün',
          icon: AppIcons.feed,
          actions: [CreateListingButton(ListingKind.feed)],
        ),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarketTabs({for (final t in _tabs) t.$1: t.$2}, index: tab, only: only),
            TogglePill(params, 'toptan', 'Toptan', icon: AppIcons.package),
            TogglePill(params, 'nakliye', 'Nakliye dahil', icon: AppIcons.truck),
            ProvincePill(params),
            TogglePill(params, 'onayli', 'Onaylı satıcı', icon: AppIcons.trust),
            if (product != null) ActivePill(product.value, const ['urun']),
            if (protein != null) ActivePill('En az ${Fmt.percent(protein)} protein', const ['protein']),
          ],
        ),
        const SizedBox(height: 22),
        ListingResults(
          query: query,
          params: params,
          onFilter: () => openFilterDialog(context, [
            choiceField(params, 'urun', 'Ürün', {for (final k in _tabs[tab].$4) k: ListingLabels.feedType[k]!}),
            if (tab < 2) numberField(params, 'protein', 'En az protein', suffix: '%', hint: '18'),
          ]),
          saveName: '${product?.value ?? _tabs[tab].$2} ilanları',
        ),
        const SizedBox(height: 34),
        LayoutBuilder(
          builder: (context, constraints) {
            const table = _FeedPrices();
            if (feeds.isEmpty) return table;
            return constraints.maxWidth > 900
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Expanded(flex: 3, child: table), const SizedBox(width: 18), Expanded(flex: 2, child: BulkOrderPanel(feeds))])
                : Column(children: [table, const SizedBox(height: 16), BulkOrderPanel(feeds)]);
          },
        ),
      ],
    );
  }
}

/// Yayındaki yem ilanlarının türe göre en uygun kilogram fiyatları.
class _FeedPrices extends ConsumerWidget {
  const _FeedPrices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      title: 'Kilogram başına fiyat karşılaştırması',
      icon: AppIcons.scales,
      child: AsyncBody(
        ref.watch(feedPricesProvider),
        compact: true,
        onRetry: () => ref.invalidate(feedPricesProvider),
        builder: (rows) {
          if (rows.isEmpty) return Text('Fiyatı belli yem ilanları geldikçe burada karşılaştırılacak.', style: tt.body.copyWith(color: c.textSecondary));
          final top = rows.map((r) => r.pricePerKg).max;
          return Column(
            children: [
              for (final r in rows)
                InkWell(
                  onTap: () => context.go('/ilan/${r.slug}'),
                  borderRadius: ThRadius.brSm,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.feedType, style: tt.label.copyWith(color: c.textStrong)),
                              Text('${priceText(r.price)} TL${r.priceUnit.suffix == null ? '' : ' / ${r.priceUnit.suffix}'} • ${Fmt.count(r.offerCount)} ilan', style: tt.caption.copyWith(color: c.textMuted)),
                            ],
                          ),
                        ),
                        // Telefonda çubuğa yer kalmaz; yazılar sıkışmasın.
                        if (!context.isMobile)
                          Expanded(
                            flex: 3,
                            child: ClipRRect(borderRadius: ThRadius.brPill, child: LinearProgressIndicator(value: r.pricePerKg / top, minHeight: 8, backgroundColor: c.fill, color: c.brandText)),
                          ),
                        const SizedBox(width: 14),
                        SizedBox(width: 86, child: Text('${priceText(r.pricePerKg)} TL/kg', textAlign: TextAlign.right, style: tt.label)),
                        if (r.proteinPct != null) ...[const SizedBox(width: 10), AppBadge('%${Fmt.number(r.proteinPct!, decimals: 1)} protein', tone: Tone.gold)],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

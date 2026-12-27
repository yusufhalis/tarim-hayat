import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Kategori karoları: simge, ad, arama süzgeci.
const _categories = <(IconData, String, Map<String, Object?>)>[
  (AppIcons.cow, 'Büyükbaş', {'animal_class': 'large_ruminant'}),
  (AppIcons.smallRuminant, 'Küçükbaş', {'animal_class': 'small_ruminant'}),
  (
    AppIcons.breeding,
    'Damızlık',
    {
      'purposes': ['breeding'],
    },
  ),
  (
    AppIcons.sacrificial,
    'Kurbanlık',
    {
      'purposes': ['sacrificial'],
    },
  ),
  (
    AppIcons.dairy,
    'Süt Hayvanı',
    {
      'purposes': ['dairy'],
    },
  ),
  (
    AppIcons.fattening,
    'Besilik',
    {
      'purposes': ['fattening'],
    },
  ),
];

/// Yalnızca hayvan ilanlarında anlamlı süzgeçler.
const _animalOnly = ['kategori', 'irk', 'cinsiyet', 'yas_min', 'yas_max', 'kilo_min', 'kilo_max', 'asili'];

/// Genel arama: kelime yazılmış, hayvan süzgeci seçilmemiş ve "yalnızca hayvanlar" denmemiş.
bool _everywhere(MarketFilters f) =>
    f['q'] != null && f['tur'] != ListingKind.animal.dbValue && !_animalOnly.any((k) => f[k] != null);

Set<String> _breedsOf(MarketFilters f) => {...?f['irk']?.split(',')};

/// Hayvan alım-satım pazarı. Alt menüdeki "İlanlar" sekmesi ve bağlantıyla açılan süzülmüş hâli aynı ekrandır.
class AnimalMarketScreen extends StatelessWidget {
  const AnimalMarketScreen({super.key, this.params = const {}});

  final Map<String, String> params;

  static ListingQuery _query(WidgetRef ref, MarketFilters f) => ListingQuery(
    text: f['q'],
    kinds: _everywhere(f) ? const [] : const [ListingKind.animal],
    filters: {
      ...f.common(ref),
      ...?_categories.firstWhereOrNull((c) => c.$2 == f['kategori'])?.$3,
      if (f['irk'] != null) 'breeds': _breedsOf(f).toList(),
      'gender': ?switch (f['cinsiyet']) {
        'disi' => 'female',
        'erkek' => 'male',
        _ => null,
      },
      'min_age_months': ?f.number('yas_min'),
      'max_age_months': ?f.number('yas_max'),
      'min_weight_kg': ?f.number('kilo_min'),
      'max_weight_kg': ?f.number('kilo_max'),
      if (f.on('asili')) 'vaccinated': true,
    },
  );

  static String _saveName(WidgetRef ref, MarketFilters f) {
    final named = [?f['q'], ?f['kategori'], ?f.place(ref)?.shortLabel];
    return '${named.isEmpty ? 'Hayvan' : named.join(' ')} ilanları';
  }

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: 'Hayvan Alım-Satım',
    path: '/ilanlar/hayvan',
    kind: ListingKind.animal,
    params: params,
    query: _query,
    saveName: _saveName,
    searchHint: 'Irk, tür veya şehir ara',
    // Bu pazarda yazılan kelime hayvanlarda aranır; bütün pazarlarda yalnızca genel aramadan gelen kelime.
    onWord: (f, word) => {if (!_everywhere(f)) 'tur': word.isEmpty ? null : ListingKind.animal.dbValue},
    uncounted: const {'kategori', 'tur'},
    top: (context, ref, f) => Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 2, kGutter, 16),
      child: TileGrid(
        columns: 6,
        gap: 4,
        children: [
          for (final (icon, label, _) in _categories)
            MarketCategory(
              icon: icon,
              label: label,
              selected: f['kategori'] == label,
              onTap: () => f.set({'kategori': f['kategori'] == label ? null : label, 'irk': null}),
            ),
        ],
      ),
    ),
    before: (context, ref, f) => [
      if (_everywhere(f))
        Row(
          children: [
            Expanded(child: IconLabel(AppIcons.globe, 'Bütün pazarlarda aranıyor', color: context.c.textMuted)),
            TextButton(
              onPressed: () => f.set({'tur': ListingKind.animal.dbValue}),
              child: const Text('Yalnızca hayvanlar'),
            ),
          ],
        ),
    ],
    filters: (context, ref, f) => [
      _Breeds(f),
      FilterGroup(
        title: 'Cinsiyet',
        child: PillTabs(
          labels: const ['Tümü', 'Dişi', 'Erkek'],
          index: math.max(0, const [null, 'disi', 'erkek'].indexOf(f['cinsiyet'])),
          onChanged: (i) => f.set({
            'cinsiyet': const [null, 'disi', 'erkek'][i],
          }),
        ),
      ),
      RangeFilter(f, title: 'Fiyat', keys: const ('min', 'max'), stops: _prices, label: fmtTl),
      RangeFilter(f, title: 'Yaş', keys: const ('yas_min', 'yas_max'), stops: _ages, label: Fmt.ageShort),
      RangeFilter(
        f,
        title: 'Canlı ağırlık',
        keys: const ('kilo_min', 'kilo_max'),
        stops: _weights,
        label: Fmt.weightKg,
      ),
      PlaceFilter(f, f.place(ref)),
      Column(
        children: [
          ToggleFilter(
            f,
            param: 'onayli',
            title: 'Onaylı satıcı',
            subtitle: 'Kimliği ya da işletmesi doğrulanmış',
            icon: AppIcons.trust,
          ),
          ToggleFilter(
            f,
            param: 'asili',
            title: 'Aşıları tam',
            subtitle: 'Satıcının bildirdiği aşı durumu',
            icon: AppIcons.syringe,
          ),
        ],
      ),
    ],
  );

  static final _prices = [for (var i = 0; i <= 100; i++) i * 5000];
  static const _ages = [0, 1, 2, 3, 6, 9, 12, 18, 24, 36, 48, 60, 72, 96, 120];

  /// 100 kiloya kadar onar, sonrası ellişer kilo.
  static final _weights = [for (var i = 0; i < 10; i++) i * 10, for (var i = 2; i <= 20; i++) i * 50];
}

/// Irk süzgeci: seçili kategoriye uyan ırklar, ilanı çok olan başta.
class _Breeds extends ConsumerStatefulWidget {
  const _Breeds(this.filters);

  final MarketFilters filters;

  @override
  ConsumerState<_Breeds> createState() => _BreedsState();
}

class _BreedsState extends ConsumerState<_Breeds> {
  static const _short = 8;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final counts = ref.watch(listingFacetsProvider(ListingKind.animal)).value?['breed'] ?? const <String, int>{};
    return FilterGroup(
      title: 'Irk',
      child: AsyncBody(
        ref.watch(breedsProvider),
        compact: true,
        onRetry: () => ref.invalidate(breedsProvider),
        builder: (all) {
          final picked = _breedsOf(f);
          final species = switch (f['kategori']) {
            'Büyükbaş' => const ['cattle', 'buffalo'],
            'Küçükbaş' => const ['sheep', 'goat'],
            _ => null,
          };
          final breeds = [
            for (final b in all)
              if (species == null || species.contains(b.species)) b,
          ];
          mergeSort(breeds, compare: (a, b) => (counts[b.slug] ?? 0).compareTo(counts[a.slug] ?? 0));
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, b) in breeds.indexed)
                if (_all || i < _short || picked.contains(b.slug))
                  ChoicePill(
                    label: switch (counts[b.slug] ?? 0) {
                      0 => b.name,
                      final n => '${b.name} (${Fmt.count(n)})',
                    },
                    selected: picked.contains(b.slug),
                    onTap: () => f.set({
                      'irk': (picked.contains(b.slug) ? picked.difference({b.slug}) : {...picked, b.slug}).join(','),
                    }),
                  ),
              if (breeds.length > _short)
                TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Daha az göster' : 'Tümünü göster'),
                ),
            ],
          );
        },
      ),
    );
  }
}

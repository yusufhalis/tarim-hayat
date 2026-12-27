import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';
import 'market_tabs.dart';
import 'request_footer.dart';

/// Tarım makinesi pazarı; [rentalOnly] ile kiralama hizmetleri. İkisi yalnızca açılıştaki sekmeyle ayrılır.
class MachineryScreen extends StatelessWidget {
  const MachineryScreen({super.key, this.params = const {}, this.rentalOnly = false});

  final Map<String, String> params;
  final bool rentalOnly;

  static const _tabs = {'satilik': 'Satılık', 'kiralik': 'Kiralık', 'tum': 'Tüm İlanlar'};

  /// Karo adı → simgesi ve sunucudaki makine kategorileri.
  static const _types = <String, (IconData, List<String>)>{
    'Traktör': (AppIcons.tractor, ['tractor']),
    'Biçerdöver': (AppIcons.feed, ['combine']),
    'Römork': (AppIcons.truck, ['trailer']),
    'Balya Makinesi': (AppIcons.package, ['baler']),
    'Ekipman': (AppIcons.wrench, ['seeder', 'plough', 'sprayer', 'irrigation', 'milking', 'other']),
  };

  /// Adreste yazmayan sekme.
  String get _first => rentalOnly ? 'kiralik' : 'satilik';

  String _tab(MarketFilters f) => _tabs.containsKey(f['sekme']) ? f['sekme']! : _first;

  String? _address(String tab) => tab == _first ? null : tab;

  /// Kiralık ilanda model yılı ve çalışma saati, satılıkta kiralama dönemi yoktur.
  TabFilters get _only => {
    _address('satilik'): const {'yil', 'saat'},
    _address('kiralik'): const {'donem', 'operatorlu'},
    'tum': const {'yil'},
  };

  ListingQuery _query(WidgetRef ref, MarketFilters f) => ListingQuery(
    kinds: switch (_tab(f)) {
      'satilik' => const [ListingKind.machinery],
      'kiralik' => const [ListingKind.rental],
      _ => const [ListingKind.machinery, ListingKind.rental],
    },
    filters: {
      ...f.common(ref),
      'categories': ?_types[f['kategori']]?.$2,
      if (f['marka'] case final brand?) 'brands': [brand],
      'min_year': ?f.number('yil'),
      'max_hours': ?f.number('saat'),
      'rental_period': ?f.choice('donem', ListingLabels.rentalPeriod)?.key,
      if (f.on('operatorlu')) 'with_operator': true,
    },
  );

  String _saveName(WidgetRef ref, MarketFilters f) =>
      [?f['kategori'], ?f['marka'], rentalOnly ? 'kiralık makineler' : 'makine ilanları'].join(' ');

  void _create(BuildContext context) => unawaited(
    rentalOnly
        ? context.push('/ilan-ver?tur=rental')
        : showActions(
            context,
            title: 'İlan ver',
            actions: [
              SheetAction(
                'Makinemi Satacağım',
                AppIcons.tractor,
                () => context.push('/ilan-ver?tur=machinery'),
                detail: 'Traktör, biçerdöver, römork ya da ekipman',
              ),
              SheetAction(
                'Makinemi Kiraya Vereceğim',
                AppIcons.rental,
                () => context.push('/ilan-ver?tur=rental'),
                detail: 'Günlük, haftalık ya da sezonluk; istersen operatörüyle',
              ),
            ],
          ),
  );

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: rentalOnly ? 'Makine Kiralama' : 'Tarım Makinesi Pazarı',
    path: rentalOnly ? '/kiralama' : '/makine-pazari',
    kind: rentalOnly ? ListingKind.rental : ListingKind.machinery,
    params: tabParams(params, _only),
    query: _query,
    saveName: _saveName,
    uncounted: const {'kategori'},
    top: _top,
    filters: _filters,
    item: (context, f, l) => ListingTile(l, footer: l.kind == ListingKind.rental ? _RentalFooter(l) : null),
    onCreate: _create,
    empty: EmptyState(
      title: 'Burada henüz ilan yok',
      text: rentalOnly
          ? 'Boş duran makineni günlük, haftalık ya da sezonluk kiraya ver. İlk ilanı sen ver, arayanlar seni bulsun.'
          : 'Kullanmadığın makineyi sat ya da kiraya ver. İlk ilanı sen ver, arayanlar seni bulsun.',
      icon: rentalOnly ? AppIcons.rental : AppIcons.tractor,
      action: FilledButton.icon(
        onPressed: () => _create(context),
        icon: const Icon(AppIcons.add, size: 17),
        label: const Text('İlan Ver'),
      ),
    ),
  );

  Widget _top(BuildContext context, WidgetRef ref, MarketFilters f) => Padding(
    padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        PillTabs(
          labels: [..._tabs.values],
          index: _tabs.keys.toList().indexOf(_tab(f)),
          onChanged: (i) => openTab(f, _address(_tabs.keys.elementAt(i)), _only),
        ),
        TileGrid(
          columns: _types.length,
          gap: 6,
          children: [
            for (final MapEntry(key: label, value: (icon, _)) in _types.entries)
              MarketCategory(
                icon: icon,
                label: label,
                selected: f['kategori'] == label,
                onTap: () => f.set({'kategori': f['kategori'] == label ? null : label}),
              ),
          ],
        ),
      ],
    ),
  );

  List<Widget> _filters(BuildContext context, WidgetRef ref, MarketFilters f) {
    final tab = _tab(f);
    return [
      _BrandFilter(f),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(
            child: NumberFilter(f, param: 'min', title: 'En az fiyat', suffix: 'TL'),
          ),
          Expanded(
            child: NumberFilter(f, param: 'max', title: 'En çok fiyat', suffix: 'TL'),
          ),
        ],
      ),
      if (tab != 'kiralik') NumberFilter(f, param: 'yil', title: 'En eski model yılı', hint: '2015'),
      if (tab == 'satilik')
        NumberFilter(f, param: 'saat', title: 'En çok çalışma saati', hint: '5.000', suffix: 'saat'),
      if (tab == 'kiralik')
        ChoiceFilter(f, title: 'Kiralama dönemi', param: 'donem', labels: ListingLabels.rentalPeriod),
      PlaceFilter(f, f.place(ref)),
      Column(
        children: [
          if (tab == 'kiralik')
            ToggleFilter(
              f,
              param: 'operatorlu',
              title: 'Operatörlü',
              subtitle: 'Makine, kullanacak kişiyle birlikte gelir',
              icon: AppIcons.profile,
            ),
          ToggleFilter(
            f,
            param: 'onayli',
            title: 'Onaylı satıcı',
            subtitle: 'Kimliği ya da işletmesi doğrulanmış',
            icon: AppIcons.trust,
          ),
        ],
      ),
    ];
  }
}

/// İlanlarda geçen markalar.
class _BrandFilter extends ConsumerWidget {
  const _BrandFilter(this.filters);

  final MarketFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilterGroup(
    title: 'Marka',
    child: AsyncBody(
      ref.watch(machineryBrandsProvider),
      compact: true,
      onRetry: () => ref.invalidate(machineryBrandsProvider),
      loading: const LoadingBox(height: 56),
      builder: (brands) => OptionField<String>(
        title: 'Marka',
        hint: 'Tüm markalar',
        icon: AppIcons.tag,
        // Kayıtlı aramadaki markanın ilanı kalmamış olabilir.
        options: {
          for (final b in {...brands, ?filters['marka']}) b: b,
        },
        value: filters['marka'],
        clearable: true,
        onChanged: (b) => filters.set({'marka': b}),
      ),
    ),
  );
}

class _RentalFooter extends StatelessWidget {
  const _RentalFooter(this.listing);

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final days = listing.specs.number('min_days') ?? 0;
    return RequestFooter(
      listing,
      icon: AppIcons.calendar,
      fact: days > 1 ? 'En az ${days.toInt()} gün' : 'Boş günlere bak',
      label: 'Gün Seç',
      ownLabel: 'Günleri Yönet',
      sheet: RentalBooking(listing),
    );
  }
}

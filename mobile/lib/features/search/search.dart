import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';
import 'app_pages.dart';
import 'load_more.dart';

/// Aramanın daraltılabildiği pazarlar.
enum _Market {
  all('Tümü', AppIcons.all, []),
  animals('Hayvan', AppIcons.cow, [ListingKind.animal]),
  machinery('Makine', AppIcons.tractor, [ListingKind.machinery]),
  rental('Kiralık', AppIcons.rental, [ListingKind.rental]),
  feed('Yem ve ürün', AppIcons.feed, [ListingKind.feed, ListingKind.other]),
  jobs('Çoban', AppIcons.shepherd, [ListingKind.job]),
  vets('Veteriner', AppIcons.vet, [ListingKind.vet]),
  transport('Nakliye', AppIcons.truck, [ListingKind.transport]);

  const _Market(this.label, this.icon, this.kinds);

  final String label;
  final IconData icon;
  final List<ListingKind> kinds;

  /// [word] aramasının bütün süzgeçlerle süren hâli. Hayvan pazarı, tür seçilmedikçe her pazarda arar;
  /// sekmeli pazar, sonuçların başındaki [first] ilanının sekmesiyle açılır.
  String address(String word, {Listing? first}) => Uri(
    path: (kinds.firstOrNull ?? ListingKind.animal).marketPath,
    queryParameters: {
      'q': word,
      if (this == animals) 'tur': ListingKind.animal.dbValue,
      if (this != all && first != null) 'sekme': ?_tabOf(first),
    },
  ).toString();

  static String? _tabOf(Listing l) {
    final specs = l.specs;
    final groups = specs.list('feed_groups');
    return switch (l.kind) {
      ListingKind.feed when groups.contains('feed') => null,
      ListingKind.feed when groups.contains('crop') => 'urun',
      ListingKind.feed || ListingKind.other => 'diger',
      ListingKind.job when specs.isJobSeeker => 'arayan',
      ListingKind.vet when specs.text('listing_type') == 'service' => 'hizmet',
      ListingKind.vet when specs.text('provider_type') == 'clinic' => 'klinik',
      ListingKind.transport when specs.text('transport_type') == 'produce' => 'urun',
      _ => null,
    };
  }
}

/// Bütün pazarlarda ve uygulamanın kendi sayfalarında arama.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _typing;

  /// Aranan kelime; yazma durunca kutudaki yazıya eşitlenir.
  String _word = '';
  _Market _market = _Market.all;
  int _pages = 1;

  /// Yeni sonuç gelene kadar ekranda kalan son sonuç.
  List<Listing>? _last;

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sonuçlardan birine dokunuldu: işe yarayan kelime son aramalara yazılır.
    if (!(ModalRoute.isCurrentOf(context) ?? true) && _word.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(recentSearchesProvider.notifier).add(_word);
      });
    }
  }

  void _type(String text) {
    _typing?.cancel();
    setState(() {});
    _typing = Timer(const Duration(milliseconds: 350), _search);
  }

  void _search() {
    final word = _text.text.trim();
    if (!mounted || word == _word) return;
    _narrow(() {
      _word = word.length < 2 ? '' : word;
      if (_word.isEmpty) {
        _market = _Market.all;
        _last = null;
      }
    });
  }

  void _narrow(VoidCallback change) {
    setState(() {
      change();
      _pages = 1;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _submit(String text) {
    _typing?.cancel();
    _search();
    ref.read(recentSearchesProvider.notifier).add(text);
  }

  void _repeat(String word) {
    _text.value = TextEditingValue(
      text: word,
      selection: TextSelection.collapsed(offset: word.length),
    );
    _submit(word);
  }

  Future<void> _save(ListingQuery query) async {
    if (!requireSignIn(context, ref, 'Aramanı kaydetmek için giriş yapmalısın.')) return;
    // Yalnızca hayvan pazarının web sayfası kelimeyle açılır; öbürlerinde genel arama saklanır.
    final route = (_market == _Market.animals ? _Market.animals : _Market.all).address(_word);
    final saved = await saveSheet(
      context,
      title: 'Aramayı kaydet',
      subtitle: 'Uygun yeni ilan gelince haber verelim',
      submit: 'Kaydet',
      fields: [FieldSpec('ad', 'Arama adı', initial: '$_word ilanları')],
      onSave: (v, _) async {
        await ref.read(engagementRepositoryProvider).saveSearch(name: v['ad']!, query: query, route: route);
        ref.invalidate(savedSearchesProvider);
      },
    );
    if (saved && mounted) showToast(context, 'Araman kaydedildi. Yeni ilan gelince haber vereceğiz.');
  }

  List<Widget> _results(BuildContext context) {
    final query = ListingQuery(
      text: _word,
      kinds: _market.kinds,
      preferProvinceId: ref.watch(placeProvider)?.provinceId,
    );
    final first = ref.watch(listingSearchProvider(query));
    final pages = [first, for (var i = 2; i <= _pages; i++) ref.watch(listingSearchProvider(query.at(i)))];
    final items = {
      for (final p in pages)
        for (final l in p.value?.items ?? const <Listing>[]) l.id: l,
    }.values.toList();
    if (first.hasValue) _last = items;
    final shown = first.hasValue ? items : (first.isLoading ? _last : null);
    final last = pages.last;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: PillRow(
            children: [
              for (final m in _Market.values)
                ChoicePill(
                  label: m.label,
                  icon: m.icon,
                  selected: m == _market,
                  onTap: () => _narrow(() => _market = m),
                ),
            ],
          ),
        ),
      ),
      if (shown == null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
          sliver: SliverToBoxAdapter(
            child: AsyncBody(
              first,
              onRetry: () => ref.invalidate(listingSearchProvider(query)),
              loading: const ListingSkeletons(),
              builder: (_) => const SizedBox.shrink(),
            ),
          ),
        )
      else if (shown.isEmpty)
        SliverToBoxAdapter(
          child: first.isLoading
              ? const LoadingBox()
              : _NoResult(
                  word: _word,
                  market: _market,
                  onAll: _market == _Market.all ? null : () => _narrow(() => _market = _Market.all),
                  onSave: () => _save(query),
                ),
        )
      else ...[
        SliverToBoxAdapter(
          child: _ResultLine(
            total: first.value?.totalLabel,
            fuzzy: first.value?.fuzzy ?? false,
            onFilter: () => context.push(_market.address(_word, first: shown.first)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: kGutter),
          sliver: SliverOpacity(
            opacity: first.hasValue ? 1 : 0.55,
            sliver: SliverList.separated(
              itemCount: shown.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i < shown.length) return ListingTile(shown[i], key: ValueKey(shown[i].id));
                if (last.hasError && !last.isLoading) {
                  return LoadMore(failed: true, onLoad: () => ref.invalidate(listingSearchProvider(query.at(_pages))));
                }
                if (last.isLoading) return const LoadingBox(height: 76);
                // Sunucu en çok 2.400 sonucu sayfalar; gerisi için arama daraltılır.
                final more = (last.value?.hasMore ?? false) && _pages * (last.value?.pageSize ?? 24) < 2400;
                return more
                    ? LoadMore(key: ValueKey((query, _pages)), onLoad: () => setState(() => _pages++))
                    : const SizedBox.shrink();
              },
            ),
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final text = _text.text.trim();
    final pages = findPages(text, staff: ref.watch(accountProvider).value?.isStaff ?? false);

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 0,
        centerTitle: false,
        title: Padding(
          padding: const EdgeInsets.only(right: kGutter),
          child: SearchField(
            controller: _text,
            hint: 'İlan, hizmet ya da ürün ara',
            autofocus: true,
            onChanged: _type,
            onSubmitted: _submit,
          ),
        ),
      ),
      body: Listener(
        // Sonuçlara dokununca klavye kapanır; açılan sayfadan dönünce de yeniden çıkmaz.
        onPointerDown: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            if (text.length < 2)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(kGutter, 18, kGutter, 0),
                sliver: SliverToBoxAdapter(child: _Start(onRepeat: _repeat)),
              )
            else ...[
              if (pages.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
                  sliver: SliverToBoxAdapter(child: _PageLinks(pages)),
                ),
              if (_word.isEmpty)
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
                  sliver: SliverToBoxAdapter(child: ListingSkeletons()),
                )
              else
                ..._results(context),
            ],
            SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
          ],
        ),
      ),
    );
  }
}

/// Yazmaya başlamadan önce: son aramalar, pazarlar ve kısayollar.
class _Start extends ConsumerWidget {
  const _Start({required this.onRepeat});

  final ValueChanged<String> onRepeat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentSearchesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (recent.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(child: SectionHeader('Son aramalar')),
              TextButton(onPressed: ref.read(recentSearchesProvider.notifier).clear, child: const Text('Temizle')),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final word in recent)
                ChoicePill(label: word, icon: AppIcons.history, selected: false, onTap: () => onRepeat(word)),
            ],
          ),
          const SizedBox(height: 24),
        ],
        const SectionHeader('Uygulamada bul'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in toolPages)
              ChoicePill(label: p.title, icon: p.icon, selected: false, onTap: () => openAddress(context, p.address)),
          ],
        ),
        const SizedBox(height: 24),
        const SectionHeader('Pazarlar'),
        const SizedBox(height: 10),
        const _PageLinks(marketPages),
      ],
    );
  }
}

class _PageLinks extends StatelessWidget {
  const _PageLinks(this.pages);

  final List<AppPageLink> pages;

  @override
  Widget build(BuildContext context) => MenuGroup(
    children: [
      for (final p in pages)
        MenuTile(icon: p.icon, title: p.title, subtitle: p.text, onTap: () => openAddress(context, p.address)),
    ],
  );
}

/// Sonuç sayısı ve aramayı seçili pazarda bütün süzgeçlerle sürdüren düğme.
class _ResultLine extends StatelessWidget {
  const _ResultLine({required this.total, required this.fuzzy, required this.onFilter});

  final String? total;
  final bool fuzzy;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final muted = context.tt.bodySm.copyWith(color: c.textSecondary);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter + 2, 6, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: total == null
                    ? Text('İlanlar aranıyor…', style: muted)
                    : Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: total,
                              style: context.tt.label.copyWith(color: c.brandText),
                            ),
                            TextSpan(text: ' ilan bulundu', style: muted),
                          ],
                        ),
                      ),
              ),
              TextButton.icon(
                onPressed: onFilter,
                icon: const Icon(AppIcons.filter, size: 18),
                label: const Text('Filtrele'),
              ),
            ],
          ),
          if (fuzzy)
            Padding(
              padding: const EdgeInsets.only(bottom: 6, right: 8),
              child: IconLabel(
                AppIcons.info,
                'Tam eşleşme yok, yazımı benzeyen ilanlar gösteriliyor.',
                color: c.textMuted,
                maxLines: 2,
              ),
            ),
        ],
      ),
    );
  }
}

class _NoResult extends StatelessWidget {
  const _NoResult({required this.word, required this.market, required this.onAll, required this.onSave});

  final String word;
  final _Market market;

  /// Arama tek pazara daraltılmışsa hepsine genişletir.
  final VoidCallback? onAll;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => EmptyState(
    title: 'Şimdilik ilan yok',
    text: '"$word" için ilan bulunamadı. Aramanı kaydet, uygun ilan gelince haber verelim.',
    icon: AppIcons.search,
    action: Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        FilledButton(onPressed: onSave, child: const Text('Aramayı Kaydet')),
        if (onAll != null) OutlinedButton(onPressed: onAll, child: const Text('Bütün Pazarlarda Ara')),
      ],
    ),
  );
}

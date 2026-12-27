import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import 'basics.dart';
import 'controls.dart';
import 'feedback.dart';
import 'layout.dart';
import 'listing_cards.dart';
import 'maps.dart';
import 'place_picker.dart';
import 'sheets.dart';

// ───────────────────────────────────────────────────────────── Süzgeç durumu
/// Bir pazar ekranının süzgeçleri. Anahtarlar web sitesindeki adresle aynıdır (`il=25&onayli=1`);
/// kayıtlı arama ve bildirim bağlantısı iki yerde de aynı sonucu açar.
class MarketFilters extends ChangeNotifier {
  MarketFilters([Map<String, String> initial = const {}]) : _values = {...initial}..remove('sayfa');

  /// Görünümle ilgili anahtarlar; bunların dışındakiler süzgeçtir.
  static const _view = {'sirala', 'gorunum', 'sayfa', 'sekme'};

  /// Sayı süzgeçlerinin sınırları; sunucu bunların dışındaki değeri hata sayar.
  static const _limits = {
    'ilce': (1, 9999999),
    'yas_min': (0, 600),
    'yas_max': (0, 600),
    'kilo_min': (0, 5000),
    'kilo_max': (0, 5000),
    'yil': (1950, 2100),
    'saat': (0, 1000000),
    'protein': (0, 100),
  };

  Map<String, String> _values;

  Map<String, String> get values => _values;

  String? operator [](String key) => _values[key];

  /// Aç / kapa süzgeci (`anahtar=1`) açık mı?
  bool on(String key) => _values[key] == '1';

  void toggle(String key) => set({key: on(key) ? null : '1'});

  /// Değerleri değiştirir; `null` ya da boş değer süzgeci kaldırır.
  void set(Map<String, String?> changes) {
    _values = {
      for (final MapEntry(:key, :value) in {..._values, ...changes}.entries)
        if (value != null && value.isNotEmpty) key: value,
    };
    notifyListeners();
  }

  /// Sayı değeri; okunamıyorsa ya da sınırın dışındaysa yok sayılır.
  int? number(String key) {
    final n = int.tryParse(_values[key] ?? '');
    final (min, max) = limitsOf(key);
    return n == null || n < min || n > max ? null : n;
  }

  static (int, int) limitsOf(String key) => _limits[key] ?? const (0, 999999999);

  /// Adıyla duran seçim (`urun=misir-silaji`) → [labels] içindeki değeri ve adı.
  MapEntry<String, String>? choice(String key, Map<String, String> labels) =>
      labels.entries.where((e) => e.value.trSlug == _values[key]).firstOrNull;

  /// Uygulanmış süzgeç sayısı; [except] sayılmaz.
  int count({Set<String> except = const {}}) =>
      _values.keys.where((k) => !_view.contains(k) && !except.contains(k)).length;

  bool get isFiltered => count() > 0;

  /// Görünüm dışındaki bütün süzgeçleri kaldırır; [keep] kalır.
  void clear({Set<String> keep = const {}}) {
    _values = {
      for (final e in _values.entries)
        if (_view.contains(e.key) || keep.contains(e.key)) e.key: e.value,
    };
    notifyListeners();
  }

  /// Aynı ekranı web sitesinde ya da burada yeniden açan yol.
  String address(String path) => Uri(path: path, queryParameters: _values.isEmpty ? null : _values).toString();

  /// Seçili il ve ilçe. İlçenin adı ilçeler yüklenince gelir; ilçe o ile ait değilse yalnızca il kalır.
  PlaceRef? place(WidgetRef ref) {
    final province = TurkeyProvinces.byId(int.tryParse(_values['il'] ?? ''));
    if (province == null) return null;
    final id = number('ilce');
    if (id == null) return PlaceRef.of(province);
    final districts = ref.watch(districtsProvider(province.id)).value;
    if (districts == null) return PlaceRef(provinceId: province.id, provinceName: province.name, districtId: id);
    return PlaceRef.of(province, district: districts.where((d) => d.id == id).firstOrNull);
  }

  /// İl ile ilçe birlikte yazılır; il değişince eski ilçe kalmaz.
  void setPlace(PlaceRef? place) => set({'il': place?.provinceId.toString(), 'ilce': place?.districtId?.toString()});

  /// Bütün pazarlarda ortak süzgeçler, sunucunun beklediği adlarla.
  Map<String, Object?> common(WidgetRef ref) {
    final p = place(ref);
    return {
      'province_id': ?p?.provinceId,
      'district_id': ?p?.districtId,
      'min_price': ?number('min'),
      'max_price': ?number('max'),
      if (on('onayli')) 'verified': true,
    };
  }

  ListingSort get sort =>
      ListingSort.values.firstWhere((s) => s.dbValue == _values['sirala'], orElse: () => ListingSort.recommended);
}

/// [base] ölçütüne sıralamayı ve kullanıcının konumunu ekler.
ListingQuery marketQuery(WidgetRef ref, ListingQuery base, MarketFilters filters) {
  final place = ref.watch(placeProvider);
  final sort = filters.sort;
  final point = sort == ListingSort.nearest ? place?.effectivePoint : null;
  return ListingQuery(
    text: base.text ?? filters['q'],
    kinds: base.kinds,
    filters: {...base.filters, 'lat': ?point?.lat, 'lng': ?point?.lng},
    // Konum bilinmiyorken uzaklığa göre sıralanamaz.
    sort: sort == ListingSort.nearest && point == null ? ListingSort.recommended : sort,
    preferProvinceId: place?.provinceId,
  );
}

// ───────────────────────────────────────────────────────────── Pazar ekranı
/// Bütün pazarların ortak ekranı: üstte arama ve kategoriler, kaydırınca yerinde kalan
/// "Konum / Filtrele" satırı, altında sonsuz kayan liste ya da harita.
class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({
    super.key,
    required this.title,
    required this.path,
    required this.kind,
    required this.query,
    required this.saveName,
    this.params = const {},
    this.searchHint,
    this.onWord,
    this.top,
    this.pills,
    this.filters,
    this.before,
    this.after,
    this.empty,
    this.hasMap = true,
    this.placeLabel = 'Konum',
    this.showPlace = true,
    this.uncounted = const {},
    this.onRefresh,
    this.item,
    this.loading = const ListingSkeletons(),
    this.lead,
    this.onCreate,
  });

  final String title;

  /// Aynı sayfanın web yolu (`/ilanlar/hayvan`); kayıtlı arama bu yolla saklanır.
  final String path;

  /// "İlan Ver" düğmesinin türü.
  final ListingKind kind;

  /// Açılıştaki süzgeçler (bildirim ya da kayıtlı arama bağlantısından).
  final Map<String, String> params;

  /// Tür, metin ve süzgeçler; sıralama ile konumu ekran ekler.
  final ListingQuery Function(WidgetRef ref, MarketFilters f) query;

  /// Arama kaydedilirken önerilen ad.
  final String Function(WidgetRef ref, MarketFilters f) saveName;

  /// Verilirse arama kutusu çıkar; yazılan `q` süzgecidir. Kelimeyle açılan pazarda (`?q=saman`) hep çıkar.
  final String? searchHint;

  /// Kutuya kelime yazılınca `q` ile birlikte değişen süzgeçler.
  final Map<String, String?> Function(MarketFilters f, String word)? onWord;

  /// Arama kutusunun altındaki bölüm (sekmeler, kategori karoları).
  final Widget Function(BuildContext context, WidgetRef ref, MarketFilters f)? top;

  /// Listenin üstünde yana kayan hızlı süzgeçler.
  final List<Widget> Function(BuildContext context, WidgetRef ref, MarketFilters f)? pills;

  /// 'Filtrele' sayfasının içeriği; verilmezse düğme çıkmaz.
  final List<Widget> Function(BuildContext context, WidgetRef ref, MarketFilters f)? filters;

  /// Listeden önceki ve sonraki bölümler (acil çağrı, güzergâh, takvim…).
  final List<Widget> Function(BuildContext context, WidgetRef ref, MarketFilters f)? before;
  final List<Widget> Function(BuildContext context, WidgetRef ref, MarketFilters f, List<Listing> items)? after;

  /// Süzgeçsiz hâlde hiç ilan yokken gösterilen içerik.
  final Widget? empty;
  final bool hasMap;
  final String placeLabel;

  /// Konum kutusu (nakliyede güzergâh seçimi bunun yerini tutar).
  final bool showPlace;

  /// 'Filtrele' düğmesindeki sayıya katılmayan anahtarlar (ekranda zaten görünenler).
  final Set<String> uncounted;

  /// Liste dışındaki verileri de yenilemek için.
  final void Function(WidgetRef ref)? onRefresh;

  /// Listedeki ilanın kartı; verilmezse [ListingTile].
  final Widget Function(BuildContext context, MarketFilters f, Listing listing)? item;

  /// İlk sonuçlar gelene kadar duran iskelet; [item] ile aynı biçimdedir.
  final Widget loading;

  /// Yerinde kalan satırda konum kutusunun yerine geçen parça (nakliyede yük sekmeleri).
  final Widget Function(BuildContext context, MarketFilters f)? lead;

  /// Verilirse, süzgeç yokken sonuç sayısının yanında "İlan Ver" çıkar.
  final void Function(BuildContext context)? onCreate;

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  late final _filters = MarketFilters(widget.params);
  late final _search = TextEditingController(text: widget.params['q']);
  Timer? _typing;

  /// Ekrandaki sayfa sayısı; süzgeç değişince başa döner.
  int _pages = 1;

  /// Yeni sonuç gelene kadar ekranda kalan son sonuç.
  List<Listing>? _last;
  String? _lastTotal;

  @override
  void initState() {
    super.initState();
    _filters.addListener(_changed);
  }

  @override
  void didUpdateWidget(MarketScreen old) {
    super.didUpdateWidget(old);
    // Aynı ekran başka süzgeçlerle yeniden açıldı (kayıtlı arama, bildirim).
    if (!identical(old.params, widget.params) && '${old.params}' != '${widget.params}') {
      _search.text = widget.params['q'] ?? '';
      _filters
        ..clear()
        ..set(widget.params);
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _filters.dispose();
    super.dispose();
  }

  void _changed() => setState(() => _pages = 1);

  void _type(String text) {
    _typing?.cancel();
    _typing = Timer(Duration(milliseconds: text.isEmpty ? 0 : 350), () {
      final word = text.trim();
      _filters.set({'q': word, ...?widget.onWord?.call(_filters, word)});
    });
  }

  Future<void> _save(ListingQuery query) async {
    if (!requireSignIn(context, ref, 'Aramanı kaydetmek için giriş yapmalısın.')) return;
    await saveSheet(
      context,
      title: 'Aramayı kaydet',
      subtitle: 'Uygun yeni ilan gelince haber verelim',
      submit: 'Kaydet',
      fields: [FieldSpec('ad', 'Arama adı', initial: widget.saveName(ref, _filters))],
      onSave: (v, _) async {
        await ref
            .read(engagementRepositoryProvider)
            .saveSearch(name: v['ad']!, query: query, route: _filters.address(widget.path));
        ref.invalidate(savedSearchesProvider);
      },
    ).then((saved) {
      if (saved && mounted) showToast(context, 'Araman kaydedildi. Yeni ilan gelince haber vereceğiz.');
    });
  }

  Future<void> _sort(List<ListingKind> kinds) async {
    final sort = await pickOption<ListingSort>(
      context,
      title: 'Sırala',
      options: {for (final s in ListingSort.values) s: s.labelFor(kinds)},
      selected: _filters.sort,
    );
    if (sort == null || !mounted) return;
    if (sort == ListingSort.nearest && ref.read(placeProvider) == null) {
      await chooseMyPlace(context, ref);
      if (!mounted || ref.read(placeProvider) == null) return;
    }
    _filters.set({'sirala': sort == ListingSort.recommended ? null : sort.dbValue});
  }

  Future<void> _refresh(ListingQuery query) async {
    setState(() => _pages = 1);
    ref.invalidate(listingSearchProvider);
    widget.onRefresh?.call(ref);
    try {
      await ref.read(listingSearchProvider(query).future);
    } on Object {
      // Hata listede gösterilir.
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final query = marketQuery(ref, widget.query(ref, _filters), _filters);
    final first = ref.watch(listingSearchProvider(query));
    final pages = [first, for (var i = 2; i <= _pages; i++) ref.watch(listingSearchProvider(query.at(i)))];
    final loaded = [for (final p in pages) ?p.value];
    final items = {
      for (final p in loaded)
        for (final l in p.items) l.id: l,
    }.values.toList();
    if (first.hasValue) {
      _last = items;
      _lastTotal = first.value!.totalLabel;
    }
    final shown = first.hasValue ? items : (first.isLoading ? _last : null);
    final stale = !first.hasValue && shown != null;
    final map = widget.hasMap && _filters['gorunum'] == 'harita';
    final compared = ref.watch(compareProvider).length;

    final actions = [
      if (widget.hasMap)
        IconButton(
          tooltip: map ? 'Liste görünümü' : 'Harita görünümü',
          onPressed: () => _filters.set({'gorunum': map ? null : 'harita'}),
          icon: Icon(map ? AppIcons.rows : AppIcons.map),
        ),
      IconButton(tooltip: 'Aramayı kaydet', onPressed: () => _save(query), icon: const Icon(AppIcons.bell)),
    ];
    final bar = _FilterBar(
      filters: _filters,
      place: widget.showPlace ? _filters.place(ref) : null,
      placeLabel: widget.placeLabel,
      showPlace: widget.showPlace,
      lead: widget.lead?.call(context, _filters),
      count: _filters.count(except: {'q', 'il', 'ilce', ...widget.uncounted}),
      onFilter: widget.filters == null
          ? null
          : () => showMarketFilters(context, _filters, widget.filters!, widget.query),
      onSort: map ? null : () => _sort(query.kinds),
      sorted: _filters.sort != ListingSort.recommended,
    );
    final head = Container(
      color: c.surface,
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.searchHint != null || widget.params['q'] != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
              child: SearchField(controller: _search, hint: widget.searchHint ?? 'Ara', onChanged: _type),
            ),
          if (widget.top != null) widget.top!(context, ref, _filters),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(widget.title), actions: [...actions, const SizedBox(width: 4)], shape: const Border()),
      floatingActionButton: compared == 0 || map
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => context.push('/karsilastir'),
              backgroundColor: c.textStrong,
              foregroundColor: c.surface,
              icon: const Icon(AppIcons.swap, size: 20),
              label: Text('Karşılaştır ($compared)', style: context.tt.label.copyWith(color: c.surface)),
            ),
      body: map
          ? Column(
              children: [
                bar,
                Expanded(
                  child: _MarketMap(ListingQuery(text: query.text, kinds: query.kinds, filters: query.filters)),
                ),
              ],
            )
          : RefreshIndicator(
              onRefresh: () => _refresh(query),
              child: CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: head),
                  PinnedHeaderSliver(child: bar),
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.before != null)
                          for (final w in widget.before!(context, ref, _filters))
                            Padding(padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0), child: w),
                        if (widget.pills?.call(context, ref, _filters) case final pills? when pills.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: PillRow(children: pills),
                          ),
                        _ResultLine(
                          total: first.hasValue ? first.value!.totalLabel : (stale ? _lastTotal : null),
                          failed: first.hasError && !first.isLoading && !first.hasValue,
                          fuzzy: first.value?.fuzzy ?? false,
                          filtered: _filters.isFiltered,
                          onClear: () {
                            _search.clear();
                            _filters.clear();
                          },
                          // Boş listede "İlan Ver" düğmesi zaten açıklamanın altındadır.
                          onCreate: widget.onCreate == null || shown == null || shown.isEmpty
                              ? null
                              : () => widget.onCreate!(context),
                        ),
                      ],
                    ),
                  ),
                  if (shown == null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: kGutter),
                        child: AsyncBody(
                          first,
                          onRetry: () => ref.invalidate(listingSearchProvider(query)),
                          loading: widget.loading,
                          builder: (_) => const SizedBox.shrink(),
                        ),
                      ),
                    )
                  else if (shown.isEmpty)
                    SliverToBoxAdapter(child: _empty(context, query))
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: kGutter),
                      sliver: SliverOpacity(
                        opacity: stale ? 0.55 : 1,
                        sliver: SliverList.separated(
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) => KeyedSubtree(
                            key: ValueKey(shown[i].id),
                            child: widget.item?.call(context, _filters, shown[i]) ?? ListingTile(shown[i]),
                          ),
                        ),
                      ),
                    ),
                  if (!stale && shown != null && shown.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _NextPage(
                        key: ValueKey((query, _pages)),
                        page: pages.last,
                        // Sunucu en çok 2.400 sonucu sayfalar; gerisi için arama daraltılır.
                        more: (pages.last.value?.hasMore ?? false) && _pages * (first.value?.pageSize ?? 24) < 2400,
                        onVisible: () => setState(() => _pages++),
                        onRetry: () => ref.invalidate(listingSearchProvider(query.at(_pages))),
                      ),
                    ),
                  if (widget.after != null && shown != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(kGutter, 24, kGutter, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: widget.after!(context, ref, _filters, shown),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: SizedBox(height: (compared > 0 ? 88 : 24) + MediaQuery.paddingOf(context).bottom),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _empty(BuildContext context, ListingQuery query) => _filters.isFiltered
      ? EmptyState(
          title: 'Sonuç bulunamadı',
          text: 'Süzgeçleri azalt ya da başka bir kelime yaz. Aramanı kaydedersen uygun ilan gelince haber veririz.',
          icon: AppIcons.search,
          action: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton(
                onPressed: () {
                  _search.clear();
                  _filters.clear();
                },
                child: const Text('Süzgeçleri Temizle'),
              ),
              OutlinedButton(onPressed: () => _save(query), child: const Text('Aramayı Kaydet')),
            ],
          ),
        )
      : widget.empty ??
            EmptyState(
              title: 'Burada henüz ilan yok',
              text: 'İlk ilanı sen ver, arayanlar seni bulsun.',
              icon: kindIcon(widget.kind),
              action: CreateListingButton(widget.kind),
            );
}

/// Sonuç sayısı ve süzgeçleri temizleme bağlantısı.
class _ResultLine extends StatelessWidget {
  const _ResultLine({
    required this.total,
    required this.failed,
    required this.fuzzy,
    required this.filtered,
    required this.onClear,
    required this.onCreate,
  });

  final String? total;
  final bool failed;
  final bool fuzzy;
  final bool filtered;
  final VoidCallback onClear;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final muted = context.tt.bodySm.copyWith(color: c.textSecondary);
    // Boş pazarda alttaki açıklama yeter; sıfır yazmak onu yineler.
    if (failed || (total == '0' && !filtered)) return const SizedBox(height: 12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter + 2, 4, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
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
                if (filtered)
                  TextButton(
                    onPressed: onClear,
                    child: Text('Temizle', style: context.tt.label.copyWith(fontSize: 13.5, color: c.brandText)),
                  )
                else if (onCreate != null)
                  TextButton.icon(
                    onPressed: onCreate,
                    icon: Icon(AppIcons.add, size: 14, color: c.brandText),
                    label: Text('İlan Ver', style: context.tt.label.copyWith(fontSize: 13.5, color: c.brandText)),
                  ),
              ],
            ),
          ),
          if (fuzzy)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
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

/// Listenin sonu: görününce sıradaki sayfayı ister.
class _NextPage extends StatefulWidget {
  const _NextPage({super.key, required this.page, required this.more, required this.onVisible, required this.onRetry});

  final AsyncValue<ListingPage> page;
  final bool more;
  final VoidCallback onVisible;
  final VoidCallback onRetry;

  @override
  State<_NextPage> createState() => _NextPageState();
}

class _NextPageState extends State<_NextPage> {
  bool _asked = false;

  /// Uzun liste kurulur kurulmaz değil, sonuna yaklaşılınca istenir.
  void _check() {
    if (_asked || !widget.more || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    if (box.localToGlobal(Offset.zero).dy > MediaQuery.sizeOf(context).height + 500) return;
    _asked = true;
    widget.onVisible();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    // Kaydırdıkça yeniden bakar.
    final position = Scrollable.maybeOf(context)?.position;
    return ListenableBuilder(
      listenable: position ?? const AlwaysStoppedAnimation(0),
      builder: (context, _) {
        if (widget.more) WidgetsBinding.instance.addPostFrameCallback((_) => _check());
        if (widget.page.hasError && !widget.page.isLoading) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: OutlinedButton(onPressed: widget.onRetry, child: const Text('Devamını Yükle')),
            ),
          );
        }
        return widget.more || widget.page.isLoading ? const LoadingBox(height: 76) : const SizedBox(height: 4);
      },
    );
  }
}

/// Kaydırınca yerinde kalan satır: konum kutusu, sıralama ve süzgeç düğmesi.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.place,
    required this.placeLabel,
    required this.showPlace,
    required this.lead,
    required this.count,
    required this.onFilter,
    required this.onSort,
    required this.sorted,
  });

  final MarketFilters filters;
  final PlaceRef? place;
  final String placeLabel;
  final bool showPlace;
  final Widget? lead;
  final int count;
  final VoidCallback? onFilter;
  final VoidCallback? onSort;
  final bool sorted;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget button(IconData icon, String? label, bool on, VoidCallback onTap, String tooltip) => Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: ThRadius.brMd,
        child: Container(
          height: 50,
          constraints: const BoxConstraints(minWidth: 50),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 14),
          decoration: BoxDecoration(
            color: on ? c.brandSoft : c.surface,
            borderRadius: ThRadius.brMd,
            border: Border.all(color: on ? c.brandText : c.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: on ? c.brandText : c.text),
              if (label != null) ...[
                const SizedBox(width: 7),
                Text(label, style: tt.label.copyWith(color: on ? c.brandText : c.text)),
              ],
            ],
          ),
        ),
      ),
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Material(
        color: c.surface,
        shape: Border(bottom: BorderSide(color: c.borderSoft)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
          child: Row(
            spacing: 8,
            children: [
              if (lead != null)
                Expanded(child: lead!)
              else if (showPlace)
                Expanded(
                  child: InkWell(
                    borderRadius: ThRadius.brMd,
                    onTap: () async {
                      final picked = await pickPlace(context, title: 'Nerede arıyorsun?');
                      if (picked != null) filters.setPlace(picked);
                    },
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.only(left: 13),
                      decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brMd),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  placeLabel,
                                  style: tt.caption.copyWith(color: c.textMuted, fontSize: 11, height: 1.2),
                                ),
                                Text(
                                  place?.label ?? 'Türkiye Geneli',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.label.copyWith(color: c.textStrong, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                          if (place == null)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Icon(AppIcons.down, size: 15, color: c.textMuted),
                            )
                          else
                            IconButton(
                              tooltip: 'Konum süzgecini kaldır',
                              onPressed: () => filters.setPlace(null),
                              icon: Icon(AppIcons.close, size: 17, color: c.textMuted),
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (onSort != null) button(AppIcons.sort, null, sorted, onSort!, 'Sırala'),
              if (onFilter != null)
                button(
                  AppIcons.filter,
                  count > 0 ? 'Filtre ($count)' : 'Filtrele',
                  count > 0,
                  onFilter!,
                  'Süzgeçleri aç',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarketMap extends ConsumerWidget {
  const _MarketMap(this.query);

  final ListingQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
    ref.watch(listingMapProvider(query)),
    onRetry: () => ref.invalidate(listingMapProvider(query)),
    loading: const Center(child: LoadingBox()),
    builder: (points) => Stack(
      children: [
        ListingMap(points),
        if (points.isEmpty || points.length >= 300)
          Positioned(
            left: 12,
            right: 12,
            top: 34,
            child: Center(
              child: AppBadge(
                points.isEmpty
                    ? 'Bu süzgeçlerle haritada ilan yok'
                    : 'En yeni 300 ilan gösteriliyor; il seçerek daralt',
                tone: Tone.neutral,
                icon: AppIcons.info,
              ),
            ),
          ),
      ],
    ),
  );
}

/// İlan verme ekranını seçili türle açar.
class CreateListingButton extends StatelessWidget {
  const CreateListingButton(this.kind, {super.key, this.label = 'İlan Ver', this.extra = ''});

  final ListingKind kind;
  final String label;

  /// Adrese eklenen ön seçimler (`&side=seeker`).
  final String extra;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: () => context.push('/ilan-ver?tur=${kind.dbValue}$extra'),
    icon: const Icon(AppIcons.add, size: 17),
    label: Text(label),
  );
}

// ───────────────────────────────────────────────────────────── Filtrele sayfası
/// 'Filtrele' sayfası: seçimler anında uygulanır, düğme kaç ilan kaldığını söyler.
Future<void> showMarketFilters(
  BuildContext context,
  MarketFilters filters,
  List<Widget> Function(BuildContext context, WidgetRef ref, MarketFilters f) builder,
  ListingQuery Function(WidgetRef ref, MarketFilters f) query,
) => showAppSheet<void>(
  context,
  (context) => ListenableBuilder(
    listenable: filters,
    builder: (context, _) => Consumer(
      builder: (context, ref, _) {
        final page = ref.watch(listingSearchProvider(marketQuery(ref, query(ref, filters), filters))).value;
        return AppSheet(
          title: 'Filtrele',
          actions: [
            OutlinedButton(
              // `tur`, kelimenin hangi pazarda arandığıdır; kelime gibi o da kalır.
              onPressed: filters.isFiltered ? () => filters.clear(keep: const {'q', 'tur'}) : null,
              child: const Text('Temizle'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                page == null ? 'İlanları Göster' : '${page.totalLabel} İlanı Göster',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 22,
            children: builder(context, ref, filters),
          ),
        );
      },
    ),
  ),
);

/// Filtre sayfasındaki başlıklı bölüm.
class FilterGroup extends StatelessWidget {
  const FilterGroup({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: context.tt.label.copyWith(color: context.c.textStrong)),
      const SizedBox(height: 10),
      child,
    ],
  );
}

/// Tek seçimli süzgeç: çipler. Seçiliye yeniden dokununca kalkar.
class ChoiceFilter extends StatelessWidget {
  const ChoiceFilter(this.filters, {super.key, required this.title, required this.param, required this.labels});

  final MarketFilters filters;
  final String title;
  final String param;

  /// Sunucu değeri → ad; adreste adı durur (`misir-silaji`).
  final Map<String, String> labels;

  @override
  Widget build(BuildContext context) {
    final picked = filters.choice(param, labels)?.key;
    return FilterGroup(
      title: title,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, :value) in labels.entries)
            ChoicePill(
              label: value,
              selected: key == picked,
              onTap: () => filters.set({param: key == picked ? null : value.trSlug}),
            ),
        ],
      ),
    );
  }
}

/// Aç / kapa süzgeci.
class ToggleFilter extends StatelessWidget {
  const ToggleFilter(this.filters, {super.key, required this.param, required this.title, this.subtitle, this.icon});

  final MarketFilters filters;
  final String param;
  final String title;
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SwitchRow(
    title: title,
    subtitle: subtitle,
    icon: icon,
    value: filters.on(param),
    onChanged: (_) => filters.toggle(param),
  );
}

/// Hızlı süzgeç çipi (`param=1`).
class TogglePill extends StatelessWidget {
  const TogglePill(this.filters, this.param, this.label, {super.key, this.icon});

  final MarketFilters filters;
  final String param;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) =>
      ChoicePill(label: label, icon: icon, selected: filters.on(param), onTap: () => filters.toggle(param));
}

/// Yazılan sayı süzgeci (ör. en çok çalışma saati).
class NumberFilter extends StatefulWidget {
  const NumberFilter(this.filters, {super.key, required this.param, required this.title, this.hint, this.suffix});

  final MarketFilters filters;
  final String param;
  final String title;
  final String? hint;
  final String? suffix;

  @override
  State<NumberFilter> createState() => _NumberFilterState();
}

class _NumberFilterState extends State<NumberFilter> {
  late final _text = TextEditingController(text: '${widget.filters.number(widget.param) ?? ''}');
  Timer? _typing;
  String? _error;

  @override
  void didUpdateWidget(NumberFilter old) {
    super.didUpdateWidget(old);
    // 'Temizle' alanı da boşaltsın.
    if (widget.filters[widget.param] == null && _typing == null && _error == null && _text.text.isNotEmpty) {
      _text.clear();
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _apply() {
    _typing?.cancel();
    _typing = null;
    final raw = _text.text.trim();
    final n = raw.isEmpty ? null : Fmt.parse(raw)?.round();
    final (min, max) = MarketFilters.limitsOf(widget.param);
    final wrong = raw.isEmpty
        ? null
        : (n == null ? 'Rakamla yaz' : (n < min ? 'En az $min yaz' : (n > max ? 'En çok $max yaz' : null)));
    if (mounted) setState(() => _error = wrong);
    if (wrong == null && widget.filters[widget.param] != n?.toString()) {
      widget.filters.set({widget.param: n?.toString()});
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Sayıyı yazar yazmaz kapatılan sayfada da son yazılan uygulansın.
    onPopInvokedWithResult: (popped, _) {
      if (popped && _typing != null) _apply();
    },
    child: FilterGroup(
      title: widget.title,
      child: TextField(
        controller: _text,
        keyboardType: TextInputType.number,
        onChanged: (_) {
          _typing?.cancel();
          _typing = Timer(const Duration(milliseconds: 500), _apply);
        },
        decoration: InputDecoration(hintText: widget.hint, suffixText: widget.suffix, errorText: _error),
      ),
    ),
  );
}

/// Sürgülü aralık süzgeci. Sürgünün iki ucu "sınır yok" demektir; o uç yazılmaz.
class RangeFilter extends StatefulWidget {
  const RangeFilter(
    this.filters, {
    super.key,
    required this.title,
    required this.keys,
    required this.stops,
    required this.label,
  });

  final MarketFilters filters;
  final String title;

  /// Alt ve üst sınırın anahtarları.
  final (String, String) keys;

  /// Sürgünün durduğu değerler, küçükten büyüğe.
  final List<int> stops;
  final String Function(int value) label;

  @override
  State<RangeFilter> createState() => _RangeFilterState();
}

class _RangeFilterState extends State<RangeFilter> {
  /// Sürgü bırakılana kadar gösterilen alt ve üst sınır.
  (int?, int?)? _drag;

  @override
  Widget build(BuildContext context) {
    final RangeFilter(:filters, :stops, :label, keys: (lowKey, highKey)) = widget;
    final last = stops.length - 1;
    final (low, high) = _drag ?? (filters.number(lowKey), filters.number(highKey));
    final start = stops.lastIndexWhere((s) => s <= (low ?? 0));
    final end = high == null || high > stops.last ? last : stops.indexWhere((s) => s >= high);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(widget.title, style: context.tt.label.copyWith(color: context.c.textStrong)),
            ),
            Text(
              switch ((low, high)) {
                (null, null) => 'Fark etmez',
                (final low?, null) => '${label(low)} ve üstü',
                (null, final high?) => '${label(high)} ve altı',
                (final low?, final high?) => '${label(low)} – ${label(high)}',
              },
              style: context.tt.labelSm.copyWith(
                color: low == null && high == null ? context.c.textMuted : context.c.brandText,
              ),
            ),
          ],
        ),
        RangeSlider(
          values: RangeValues(math.max(0, start).toDouble(), math.max(start, end).toDouble()),
          max: last.toDouble(),
          divisions: last,
          semanticFormatterCallback: (v) => '${widget.title}: ${label(stops[v.round()])}',
          onChanged: (v) => setState(
            () => _drag = (
              v.start == 0 ? null : stops[v.start.round()],
              v.end == last ? null : stops[math.max(1, v.end.round())],
            ),
          ),
          onChangeEnd: (_) {
            if (_drag case (final low, final high)) filters.set({lowKey: low?.toString(), highKey: high?.toString()});
            _drag = null;
          },
        ),
      ],
    );
  }
}

/// İl ve ilçe süzgeci.
class PlaceFilter extends StatelessWidget {
  const PlaceFilter(this.filters, this.place, {super.key});

  final MarketFilters filters;
  final PlaceRef? place;

  @override
  Widget build(BuildContext context) => FilterGroup(
    title: 'İl ve ilçe',
    child: PlaceField(
      value: place,
      title: 'İl seç',
      hint: 'Türkiye Geneli',
      onChanged: filters.setPlace,
      onClear: () => filters.setPlace(null),
    ),
  );
}

/// Pazar başlığındaki küçük kategori karosu: altı tanesi yan yana sığar.
class MarketCategory extends StatelessWidget {
  const MarketCategory({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: ThMotion.fast,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: selected ? c.brand : c.brandSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 24, color: selected ? c.onBrand : c.brandText),
            ),
            const SizedBox(height: 6),
            // Her sözcük kendi satırında; yalnız sütuna sığmayan uzun sözcük küçülür.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label.replaceFirst(' ', '\n'),
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                style: context.tt.labelSm.copyWith(
                  fontSize: 12,
                  height: 1.2,
                  color: selected ? c.brandText : c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

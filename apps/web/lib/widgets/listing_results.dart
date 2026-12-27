import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import 'feedback.dart';
import 'form_dialog.dart';
import 'listing_map.dart';
import 'listing_widgets.dart';
import 'place_picker.dart';
import 'ui.dart';

/// Pazar sayfalarının durumu (süzgeç, sıralama, sayfa) adres çubuğundadır:
/// geri tuşu, yenileme, paylaşılan bağlantı ve kayıtlı arama aynı sonucu açar.
/// Değişiklik geçmişe eklenmez; geri tuşu bir önceki sayfaya götürür.
void setMarketParams(BuildContext context, Map<String, String?> changes) {
  final uri = GoRouter.of(context).state.uri;
  final next = <String, String?>{...uri.queryParameters, 'sayfa': null, ...changes}..removeWhere((_, v) => v == null || v.isEmpty);
  Router.neglect(context, () => context.go(_address(uri.path, next)));
}

String _address(String path, Map<String, String?> params) => Uri(path: path, queryParameters: params.isEmpty ? null : params).toString();

/// Görünümle ilgili parametreler; bunların dışındakiler süzgeçtir.
const _viewParams = {'sirala', 'gorunum', 'sayfa', 'sekme'};

/// Görünüm dışındaki bütün parametreleri kaldırır.
void clearMarketFilters(BuildContext context, Map<String, String> params) => setMarketParams(context, {
      for (final key in params.keys)
        if (!_viewParams.contains(key)) key: null,
    });

/// Sayı süzgeçlerinin sınırları; sunucu bunların dışındaki değeri hata sayar.
const _limits = {
  'ilce': (1, 9999999), 'yas_min': (0, 600), 'yas_max': (0, 600), 'kilo_min': (0, 5000), 'kilo_max': (0, 5000), //
  'yil': (1950, 2100), 'saat': (0, 1000000), 'protein': (0, 100),
};

(int, int) _limitsOf(String key) => _limits[key] ?? const (0, 999999999);

/// Adresteki sayı; okunamıyorsa ya da sınırın dışındaysa yok sayılır.
int? numberParam(Map<String, String> params, String key) {
  final n = int.tryParse(params[key] ?? '');
  final (min, max) = _limitsOf(key);
  return n == null || n < min || n > max ? null : n;
}

/// Adreste adıyla duran seçim (`urun=misir-silaji`) → [labels] içindeki değeri ve adı.
MapEntry<String, String>? choiceParam(Map<String, String> params, String key, Map<String, String> labels) => labels.entries.where((e) => e.value.trSlug == params[key]).firstOrNull;

/// Adresteki il ve ilçe. İlçenin adı ilçeler yüklenince gelir; ilçe o ile ait
/// değilse yalnızca il kalır.
PlaceRef? placeParam(WidgetRef ref, Map<String, String> params) {
  final province = TurkeyProvinces.byId(int.tryParse(params['il'] ?? ''));
  if (province == null) return null;
  final id = numberParam(params, 'ilce');
  if (id == null) return PlaceRef.of(province);
  final districts = ref.watch(districtsProvider(province.id)).value;
  if (districts == null) return PlaceRef(provinceId: province.id, provinceName: province.name, districtId: id);
  return PlaceRef.of(province, district: districts.where((d) => d.id == id).firstOrNull);
}

/// İl ile ilçe adrese birlikte yazılır; il değişince eski ilçe kalmaz.
void setPlaceParam(BuildContext context, PlaceRef? place) => setMarketParams(context, {'il': place?.provinceId.toString(), 'ilce': place?.districtId?.toString()});

/// [tab] sekmesinde anlamı olmayan süzgeçler ayıklanmış parametreler.
/// [only]: yalnızca bazı sekmelere özel süzgeçler ve o sekmelerin sırası.
Map<String, String> tabParams(Map<String, String> params, int tab, Map<String, List<int>> only) => {...params}..removeWhere((key, _) => !(only[key]?.contains(tab) ?? true));

/// Bütün pazarlarda ortak parametreler → arama süzgeçleri.
Map<String, Object?> commonFilters(WidgetRef ref, Map<String, String> params) {
  final place = placeParam(ref, params);
  return {
    'province_id': ?place?.provinceId,
    'district_id': ?place?.districtId,
    'min_price': ?numberParam(params, 'min'),
    'max_price': ?numberParam(params, 'max'),
    if (params['onayli'] == '1') 'verified': true,
  };
}

/// [base] ölçütüne adresteki sıralama ve sayfa ile kullanıcının konumunu ekler.
ListingQuery marketQuery(WidgetRef ref, ListingQuery base, Map<String, String> params) {
  final place = ref.watch(placeProvider);
  final sort = ListingSort.values.firstWhere((s) => s.dbValue == params['sirala'], orElse: () => ListingSort.recommended);
  final point = sort == ListingSort.nearest ? place?.effectivePoint : null;
  return ListingQuery(
    text: base.text,
    kinds: base.kinds,
    filters: {...base.filters, 'lat': ?point?.lat, 'lng': ?point?.lng},
    // Konum bilinmiyorken uzaklığa göre sıralanamaz.
    sort: sort == ListingSort.nearest && point == null ? ListingSort.recommended : sort,
    preferProvinceId: place?.provinceId,
    page: math.max(1, int.tryParse(params['sayfa'] ?? '') ?? 1),
  );
}

enum MarketView {
  grid('izgara', AppIcons.grid, 'Izgara görünümü'),
  list('liste', AppIcons.rows, 'Liste görünümü'),
  map('harita', AppIcons.map, 'Harita görünümü');

  const MarketView(this.param, this.icon, this.tooltip);

  final String param;
  final IconData icon;
  final String tooltip;
}

/// Arama sonuçları: sayı, sıralama, görünüm, kaydetme ve sayfalama.
class ListingResults extends ConsumerStatefulWidget {
  const ListingResults({super.key, required this.query, required this.params, this.views = MarketView.values, this.onFilter, this.saveName = 'İlan araması', this.empty});

  /// Tür, metin ve süzgeçler; gerisi [params] içindedir.
  final ListingQuery query;
  final Map<String, String> params;

  /// Sunulan görünümler (ilki varsayılan).
  final List<MarketView> views;
  final VoidCallback? onFilter;

  /// Arama kaydedilirken önerilen ad.
  final String saveName;

  /// Süzgeçsiz hâlde hiç ilan yokken gösterilen içerik.
  final Widget? empty;

  @override
  ConsumerState<ListingResults> createState() => _ListingResultsState();
}

class _ListingResultsState extends ConsumerState<ListingResults> {
  /// Yeni sonuç gelene kadar ekranda kalan son sonuç.
  ListingPage? _last;

  Future<void> _save(ListingQuery query) async {
    if (!requireSignIn(context, ref, 'Aramanı kaydetmek için giriş yapmalısın.')) return;
    final uri = GoRouter.of(context).state.uri;
    final form = await showFormDialog(
      context,
      title: 'Aramayı kaydet',
      subtitle: 'Yeni ilan gelince haber verelim',
      icon: AppIcons.bell,
      submit: 'Kaydet',
      fields: [FieldSpec('ad', 'Arama adı', initial: widget.saveName)],
    );
    if (form == null || !mounted) return;
    await runAction(context, () async {
      await ref.read(engagementRepositoryProvider).saveSearch(
            name: form['ad']!,
            query: query,
            route: _address(uri.path, {...uri.queryParameters}..remove('sayfa')),
          );
      ref.invalidate(savedSearchesProvider);
    }, success: 'Araman kaydedildi. Yeni ilan gelince haber vereceğiz.');
  }

  void _goToPage(int page) {
    setMarketParams(context, {'sayfa': page == 1 ? null : '$page'});
    Scrollable.ensureVisible(context, duration: ThMotion.slow, curve: ThMotion.standard);
  }

  Future<void> _sort(ListingSort sort) async {
    if (sort == ListingSort.nearest && ref.read(placeProvider) == null) {
      final place = await pickPlace(context, title: 'Neredesin?');
      if (place == null || !mounted) return;
      ref.read(placeProvider.notifier).select(place);
    }
    setMarketParams(context, {'sirala': sort == ListingSort.recommended ? null : sort.dbValue});
  }

  @override
  Widget build(BuildContext context) {
    final params = widget.params;
    final query = marketQuery(ref, widget.query, params);
    final view = widget.views.firstWhere((v) => v.param == params['gorunum'], orElse: () => widget.views.first);
    final value = ref.watch(listingSearchProvider(query));
    final page = value.value ?? (value.isLoading ? _last : null);
    _last = value.value ?? _last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultBar(
          count: page?.totalLabel,
          kinds: query.kinds,
          sort: query.sort,
          onSort: _sort,
          views: widget.views,
          view: view,
          onView: (v) => setMarketParams(context, {'gorunum': v == widget.views.first ? null : v.param}),
          onFilter: widget.onFilter,
          onSave: () => _save(query),
        ),
        if (page != null && page.fuzzy) ...[
          IconLabel(AppIcons.info, 'Tam eşleşme bulunamadı, yazımı benzeyen ilanlar gösteriliyor.', color: context.c.textMuted),
          const SizedBox(height: 14),
        ],
        if (page == null)
          AsyncBody(value, onRetry: () => ref.invalidate(listingSearchProvider(query)), loading: const LoadingBox(height: 360), builder: (_) => const SizedBox.shrink())
        else if (page.items.isEmpty)
          _empty(context, query)
        else
          AnimatedOpacity(duration: ThMotion.fast, opacity: value.isLoading ? 0.55 : 1, child: _items(context, view, page.items)),
        if (page != null && view != MarketView.map && page.total > page.pageSize) ...[
          const SizedBox(height: 24),
          // Sunucu en çok 2.400 sonucu sayfalar; gerisi için arama daraltılır.
          Pager(page: page.page, last: math.min((page.total / page.pageSize).ceil(), 2400 ~/ page.pageSize), onPage: _goToPage),
        ],
      ],
    );
  }

  Widget _items(BuildContext context, MarketView view, List<Listing> items) => switch (view) {
        MarketView.grid => ResponsiveGrid(minItemWidth: 236, maxColumns: 4, children: [for (final l in items) ListingCard(l)]),
        MarketView.list => ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final l in items) ListingRowCard(l)]),
        MarketView.map => _map(context),
      };

  Widget _map(BuildContext context) {
    // Sıralama ve sayfa haritayı değiştirmez; aynı süzgeçte yeniden istenmez.
    final query = ListingQuery(text: widget.query.text, kinds: widget.query.kinds, filters: widget.query.filters);
    return AsyncBody(
      ref.watch(listingMapProvider(query)),
      onRetry: () => ref.invalidate(listingMapProvider(query)),
      loading: const LoadingBox(height: 600),
      builder: (points) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListingMap(points, height: 600),
          if (points.length >= 300) ...[
            const SizedBox(height: 10),
            IconLabel(AppIcons.info, 'Haritada en yeni 300 ilan var. Daha dar bir alan için il ya da ilçe seç.', color: context.c.textMuted),
          ],
        ],
      ),
    );
  }

  Widget _empty(BuildContext context, ListingQuery query) {
    if (query.page > 1) {
      return EmptyState(
        title: 'Bu sayfada ilan kalmadı',
        text: 'İlanlar güncellendi, ilk sayfadan devam edebilirsin.',
        icon: AppIcons.search,
        action: OutlinedButton(onPressed: () => _goToPage(1), child: const Text('İlk Sayfaya Dön')),
      );
    }
    return widget.params.keys.every(_viewParams.contains)
        ? widget.empty ??
            EmptyState(
              title: 'Burada henüz ilan yok',
              text: 'İlk ilanı sen ver, arayanlar seni bulsun.',
              icon: AppIcons.listings,
              action: CreateListingButton(query.kinds.firstOrNull ?? ListingKind.animal),
            )
        : EmptyState(
            title: 'Sonuç bulunamadı',
            text: 'Filtreleri azalt ya da başka bir kelime yaz. Aramanı kaydedersen uygun ilan gelince haber veririz.',
            icon: AppIcons.search,
            action: OutlinedButton(onPressed: () => clearMarketFilters(context, widget.params), child: const Text('Filtreleri Temizle')),
          );
  }
}

/// Sonuç başlığı: sayı, kaydetme, sıralama ve görünüm anahtarı.
class ResultBar extends StatelessWidget {
  const ResultBar({super.key, required this.count, required this.kinds, required this.sort, required this.onSort, required this.views, required this.view, required this.onView, this.onFilter, this.onSave});

  /// Sonuç sayısı; ilk yüklemede `null`.
  final String? count;

  /// Aranan türler; sıralamanın adı buna göre değişir.
  final List<ListingKind> kinds;
  final ListingSort sort;
  final ValueChanged<ListingSort> onSort;
  final List<MarketView> views;
  final MarketView view;
  final ValueChanged<MarketView> onView;
  final VoidCallback? onFilter;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final muted = tt.body.copyWith(color: c.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 10,
        spacing: 12,
        children: [
          count == null ? Text('İlanlar aranıyor...', style: muted) : Text.rich(TextSpan(children: [TextSpan(text: count, style: tt.title.copyWith(color: c.brandText)), TextSpan(text: ' ilan bulundu', style: muted)])),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onFilter != null) OutlinedButton.icon(onPressed: onFilter, icon: const Icon(AppIcons.filter, size: 17), label: const Text('Filtrele')),
              if (onSave != null)
                IconButton(
                  tooltip: 'Aramayı kaydet, yeni ilan gelince haber ver',
                  onPressed: onSave,
                  style: IconButton.styleFrom(foregroundColor: c.textMuted),
                  icon: const Icon(AppIcons.bell, size: 20),
                ),
              PopupMenuButton<ListingSort>(
                tooltip: 'Sırala',
                offset: const Offset(0, 44),
                onSelected: onSort,
                itemBuilder: (context) => [for (final s in ListingSort.values) PopupMenuItem(value: s, child: Text(s.labelFor(kinds), style: tt.body.copyWith(color: s == sort ? c.brandText : c.text)))],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brSm, border: Border.all(color: c.border)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Text(sort.labelFor(kinds), style: tt.label.copyWith(fontSize: 13.5)), const SizedBox(width: 6), Icon(AppIcons.down, size: 13, color: c.textMuted)]),
                ),
              ),
              if (views.length > 1)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final v in views)
                      IconButton(
                        tooltip: v.tooltip,
                        isSelected: v == view,
                        onPressed: () => onView(v),
                        style: IconButton.styleFrom(backgroundColor: v == view ? c.brandSoft : Colors.transparent, foregroundColor: v == view ? c.brandText : c.textMuted),
                        icon: Icon(v.icon, size: 20),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Önceki / sonraki sayfa düğmeleri.
class Pager extends StatelessWidget {
  const Pager({super.key, required this.page, required this.last, required this.onPage});

  final int page;
  final int last;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => Center(
        // Dar telefonda ve büyük yazıda taşmasın, küçülsün.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              OutlinedButton.icon(onPressed: page > 1 ? () => onPage(page - 1) : null, icon: const Icon(AppIcons.left, size: 15), label: const Text('Önceki')),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('$page / $last', style: context.tt.label)),
              OutlinedButton.icon(onPressed: page < last ? () => onPage(page + 1) : null, iconAlignment: IconAlignment.end, icon: const Icon(AppIcons.right, size: 15), label: const Text('Sonraki')),
            ],
          ),
        ),
      );
}

/// Pazar sekmeleri. Yeni sekmede anlamı olmayan süzgeçler ([only], bkz. [tabParams])
/// sekme değişince adresten de kalkar.
class MarketTabs extends StatelessWidget {
  const MarketTabs(this.tabs, {super.key, required this.index, this.only = const {}});

  /// Adres değeri → sekme adı; açılıştaki sekme adrese yazılmıyorsa değeri null.
  final Map<String?, String> tabs;
  final int index;
  final Map<String, List<int>> only;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: PillTabs(
          labels: [...tabs.values],
          index: index,
          onChanged: (i) {
            if (i == index) return;
            setMarketParams(context, {
              'sekme': tabs.keys.elementAt(i),
              for (final MapEntry(:key, value: at) in only.entries)
                if (!at.contains(i)) key: null,
            });
          },
        ),
      );
}

/// Tek dokunuşluk il ve ilçe süzgeci: seçiliyken dokununca kalkar.
class ProvincePill extends ConsumerWidget {
  const ProvincePill(this.params, {super.key});

  final Map<String, String> params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = placeParam(ref, params);
    return ChoicePill(
      label: place?.label ?? 'Tüm Türkiye',
      icon: place == null ? AppIcons.pin : AppIcons.close,
      selected: place != null,
      onTap: () async {
        if (place != null) return setPlaceParam(context, null);
        final picked = await pickPlace(context, title: 'İl seç');
        if (picked != null && context.mounted) setPlaceParam(context, picked);
      },
    );
  }
}

/// Uygulanmış süzgeç; dokununca [keys] adresten kalkar.
class ActivePill extends StatelessWidget {
  const ActivePill(this.label, this.keys, {super.key});

  final String label;
  final List<String> keys;

  @override
  Widget build(BuildContext context) => ChoicePill(label: label, icon: AppIcons.close, selected: true, onTap: () => setMarketParams(context, {for (final k in keys) k: null}));
}

/// Aç / kapa süzgeç düğmesi (`param=1`).
class TogglePill extends StatelessWidget {
  const TogglePill(this.params, this.param, this.label, {super.key, this.icon});

  final Map<String, String> params;
  final String param;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final on = params[param] == '1';
    return ChoicePill(label: label, icon: icon, selected: on, onTap: () => setMarketParams(context, {param: on ? null : '1'}));
  }
}

/// 'Filtrele' penceresi: yazılanlar ve seçimler adrese geçer; boş bırakılan alan
/// ve ilk seçenek o süzgeci kaldırır.
Future<void> openFilterDialog(BuildContext context, List<FieldSpec> fields) async {
  final form = await showFormDialog(context, title: 'Filtrele', icon: AppIcons.filter, submit: 'Uygula', fields: fields);
  if (form == null || !context.mounted) return;
  setMarketParams(context, {
    for (final f in fields)
      f.key: switch (f.options?.indexOf(form[f.key]!)) {
        null => Fmt.parse(form[f.key])?.round().toString(),
        0 => null,
        // Markanın sabit listesi yok; sunucuya adıyla gider.
        _ => f.key == 'marka' ? form[f.key] : form[f.key]!.trSlug,
      },
  });
}

/// [openFilterDialog] sayı alanı.
FieldSpec numberField(Map<String, String> params, String key, String label, {String? suffix, String? hint, bool half = false}) {
  final (min, max) = _limitsOf(key);
  return FieldSpec(
    key,
    label,
    initial: '${numberParam(params, key) ?? ''}',
    hint: hint,
    suffix: suffix,
    required: false,
    half: half,
    keyboard: TextInputType.number,
    validator: (v) => numberError(v) ?? switch (Fmt.parse(v)!.round()) { final n when n < min => 'En az $min yaz', final n when n > max => 'En çok $max yaz', _ => null },
  );
}

/// [openFilterDialog] seçim alanı.
FieldSpec choiceField(Map<String, String> params, String key, String label, Map<String, String> labels) =>
    FieldSpec(key, label, initial: choiceParam(params, key, labels)?.value ?? '', options: ['Fark etmez', ...labels.values]);

/// İlan verme sayfasını seçili türle açar.
class CreateListingButton extends StatelessWidget {
  const CreateListingButton(this.kind, {super.key});

  final ListingKind kind;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: () => context.go('/ilan-ver?tur=${kind.dbValue}'),
        icon: const Icon(AppIcons.add, size: 17),
        label: const Text('İlan Ver'),
      );
}

/// Filtre paneli grubu.
class FilterGroup extends StatelessWidget {
  const FilterGroup({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Text(title, style: context.tt.label.copyWith(color: context.c.textStrong)), const SizedBox(height: 9), child],
        ),
      );
}

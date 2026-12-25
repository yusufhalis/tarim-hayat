import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;

/// Türkçe karakterleri sadeleştirir (arama için).
String foldTr(String s) {
  const from = 'çğıİöşüâîûÇĞIÖŞÜ';
  const to = 'cgiiosuaiucgiosu';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch.toLowerCase());
  }
  return b.toString();
}

/// Bir harf hatasına kadar hoşgörülü eşleşme ("simantal" → "Simental").
bool fuzzyHas(String text, String query) {
  final words = foldTr(text).split(RegExp(r'[^a-z0-9]+'));
  bool one(String q) => words.any((w) {
        if (w.startsWith(q) || (q.length > 3 && w.contains(q))) {
          return true;
        }
        if (q.length < 5 || (w.length - q.length).abs() > 1) {
          return false;
        }
        var i = 0, j = 0, miss = 0;
        while (i < q.length && j < w.length) {
          if (q[i] == w[j]) {
            i++;
            j++;
            continue;
          }
          if (++miss > 1) {
            return false;
          }
          if (q.length > w.length) {
            i++;
          } else if (q.length < w.length) {
            j++;
          } else {
            i++;
            j++;
          }
        }
        return true;
      });
  return foldTr(query).split(RegExp(r'\s+')).where((q) => q.isNotEmpty).every(one);
}

enum MarketView { grid, list, map }

/// Sonuç başlığı: sayı, sıralama ve görünüm anahtarı.
class ResultBar extends StatelessWidget {
  const ResultBar({super.key, required this.count, required this.sort, required this.onSort, required this.view, required this.onView, this.onFilter});

  final int count;
  final int sort;
  final ValueChanged<int> onSort;
  final MarketView view;
  final ValueChanged<MarketView> onView;
  final VoidCallback? onFilter;

  static const sorts = <String>['Önerilen', 'En yeni', 'Fiyat (artan)', 'Fiyat (azalan)'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget viewBtn(MarketView v, IconData icon, String tip) => IconButton(
          tooltip: tip,
          isSelected: view == v,
          onPressed: () => onView(v),
          style: IconButton.styleFrom(backgroundColor: view == v ? c.brandSoft : Colors.transparent, foregroundColor: view == v ? c.brandText : c.textMuted),
          icon: Icon(icon, size: 20),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 10,
        spacing: 12,
        children: [
          Text.rich(TextSpan(children: [TextSpan(text: '$count', style: tt.title.copyWith(color: c.brandText)), TextSpan(text: ' ilan bulundu', style: tt.body.copyWith(color: c.textSecondary))])),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onFilter != null) ...[OutlinedButton.icon(onPressed: onFilter, icon: const Icon(AppIcons.filter, size: 17), label: const Text('Filtrele')), const SizedBox(width: 8)],
              PopupMenuButton<int>(
                tooltip: 'Sırala',
                offset: const Offset(0, 44),
                onSelected: onSort,
                itemBuilder: (context) => [for (var i = 0; i < sorts.length; i++) PopupMenuItem<int>(value: i, child: Text(sorts[i], style: tt.body.copyWith(color: i == sort ? c.brandText : c.text)))],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brSm, border: Border.all(color: c.border)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Text(sorts[sort], style: tt.label.copyWith(fontSize: 13.5)), const SizedBox(width: 6), Icon(AppIcons.down, size: 13, color: c.textMuted)]),
                ),
              ),
              const SizedBox(width: 8),
              viewBtn(MarketView.grid, AppIcons.grid, 'Izgara görünümü'),
              viewBtn(MarketView.list, AppIcons.rows, 'Liste görünümü'),
              viewBtn(MarketView.map, AppIcons.map, 'Harita görünümü'),
            ],
          ),
        ],
      ),
    );
  }
}

List<Listing> sortListings(List<Listing> items, int sort) {
  final out = [...items];
  switch (sort) {
    case 1:
      out.sort((a, b) => a.days.compareTo(b.days));
    case 2:
      out.sort((a, b) => (a.price ?? 0).compareTo(b.price ?? 0));
    case 3:
      out.sort((a, b) => (b.price ?? 0).compareTo(a.price ?? 0));
    default:
      out.sort((a, b) => (b.featured ? 1 : 0).compareTo(a.featured ? 1 : 0));
  }
  return out;
}

/// Seçilen görünüme göre sonuçlar.
class ResultsView extends StatelessWidget {
  const ResultsView({super.key, required this.items, required this.view});

  final List<Listing> items;
  final MarketView view;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyState(title: 'Sonuç bulunamadı', text: 'Filtreleri gevşetmeyi veya farklı bir kelime denemeyi dene.', icon: AppIcons.search);
    }
    return switch (view) {
      MarketView.grid => ResponsiveGrid(minItemWidth: 236, maxColumns: 4, children: [for (final l in items) ListingCard(l)]),
      MarketView.list => ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final l in items) ListingRowCard(l)]),
      MarketView.map => ListingMap(items, height: 600),
    };
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.text, required this.icon, this.action});

  final String title;
  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Column(
        children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(color: c.brandSoft, shape: BoxShape.circle), child: Icon(icon, size: 34, color: c.brandText)),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: context.tt.h3),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: context.tt.body.copyWith(color: c.textSecondary)),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// Filtre paneli grubu.
class FilterGroup extends StatelessWidget {
  const FilterGroup({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Text(title, style: context.tt.label.copyWith(color: context.c.textStrong)), const SizedBox(height: 9), child],
      ),
    );
  }
}

/// Hayvan alım-satım pazaryeri.
class AnimalMarketPage extends StatefulWidget {
  const AnimalMarketPage({super.key, this.query, this.category});

  final String? query;
  final String? category;

  @override
  State<AnimalMarketPage> createState() => _AnimalMarketPageState();
}

class _AnimalMarketPageState extends State<AnimalMarketPage> {
  static const _cats = <(IconData, String)>[
    (AppIcons.cow, 'Büyükbaş'),
    (AppIcons.smallRuminant, 'Küçükbaş'),
    (AppIcons.breeding, 'Damızlık'),
    (AppIcons.sacrificial, 'Kurbanlık'),
    (AppIcons.dairy, 'Süt Hayvanı'),
    (AppIcons.fattening, 'Besilik'),
  ];
  static const _breeds = <String>['Simental', 'Holstein', 'Montofon', 'Angus', 'Akkaraman', 'Merinos', 'Saanen'];

  late final TextEditingController _q = TextEditingController(text: widget.query ?? '');
  late String? _cat = widget.category;
  final Set<String> _breed = <String>{};
  int _gender = 0;
  RangeValues _price = const RangeValues(0, 200000);
  bool _verified = false;
  bool _vaccinated = false;
  int _sort = 0;
  MarketView _view = MarketView.grid;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  List<Listing> get _results {
    final q = _q.text.trim();
    // Global aramada kelime yazıldıysa bütün pazarlar taranır.
    final base = widget.query != null && q.isNotEmpty ? allListings : listingsOf([ListingKind.animal]);
    return sortListings(
      base.where((l) {
        final irk = l.attrs['Irk'] ?? '';
        if (_cat != null && !l.tags.contains(_cat)) {
          return false;
        }
        if (_breed.isNotEmpty && !_breed.any(irk.contains)) {
          return false;
        }
        if (_gender != 0 && l.attrs['Cinsiyet'] != (_gender == 1 ? 'Dişi' : 'Erkek')) {
          return false;
        }
        if (l.kind == ListingKind.animal && ((l.price ?? 0) < _price.start || (l.price ?? 0) > _price.end)) {
          return false;
        }
        if (_verified && !l.verified) {
          return false;
        }
        if (_vaccinated && l.attrs['Aşı Durumu'] != 'Tam') {
          return false;
        }
        return q.isEmpty || fuzzyHas('${l.title} $irk ${l.city} ${l.district} ${l.tags.join(' ')}', q);
      }).toList(),
      _sort,
    );
  }

  void _reset() => setState(() {
        _cat = null;
        _breed.clear();
        _gender = 0;
        _price = const RangeValues(0, 200000);
        _verified = false;
        _vaccinated = false;
        _q.clear();
      });

  Widget _filters(BuildContext context, void Function(void Function()) update) {
    final c = context.c;
    final tt = context.tt;
    int breedCount(String b) => listingsOf([ListingKind.animal]).where((l) => (l.attrs['Irk'] ?? '').contains(b)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilterGroup(
          title: 'Irk',
          child: Column(
            children: [
              for (final b in _breeds)
                CheckboxListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _breed.contains(b),
                  onChanged: (v) => update(() => (v ?? false) ? _breed.add(b) : _breed.remove(b)),
                  title: Text(b, style: tt.body),
                  secondary: Text('${breedCount(b)}', style: tt.caption.copyWith(color: c.textMuted)),
                ),
            ],
          ),
        ),
        FilterGroup(title: 'Cinsiyet', child: PillTabs(labels: const ['Tümü', 'Dişi', 'Erkek'], index: _gender, expand: true, onChanged: (i) => update(() => _gender = i))),
        FilterGroup(
          title: 'Fiyat aralığı',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RangeSlider(values: _price, max: 200000, divisions: 40, onChanged: (v) => update(() => _price = v)),
              Text('${fmtTl(_price.start)} – ${fmtTl(_price.end)}', textAlign: TextAlign.center, style: tt.labelSm.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        FilterGroup(
          title: 'Güven',
          child: Column(
            children: [
              SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, value: _verified, onChanged: (v) => update(() => _verified = v), title: Text('Onaylı satıcı', style: tt.body)),
              SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, value: _vaccinated, onChanged: (v) => update(() => _vaccinated = v), title: Text('Aşıları tam', style: tt.body)),
            ],
          ),
        ),
        OutlinedButton(onPressed: () => update(_reset), child: const Text('Filtreleri Temizle')),
      ],
    );
  }

  Future<void> _openFilters() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.c.surface,
        builder: (context) => StatefulBuilder(
          builder: (context, setSheet) => ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Filtreler', style: context.tt.h3),
                  const SizedBox(height: 18),
                  _filters(context, (fn) {
                    setState(fn);
                    setSheet(() {});
                  }),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text('${_results.length} İlanı Göster')),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final desktop = context.isDesktop;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultBar(
          count: results.length,
          sort: _sort,
          onSort: (i) => setState(() => _sort = i),
          view: _view,
          onView: (v) => setState(() => _view = v),
          onFilter: desktop ? null : _openFilters,
        ),
        ResultsView(items: results, view: _view),
      ],
    );
    return PageBody(
      children: [
        PageHeader(
          title: 'Hayvan Alım-Satım',
          subtitle: 'Türkiye genelindeki canlı hayvan ilanları',
          icon: AppIcons.cow,
          actions: [
            OutlinedButton.icon(onPressed: () => context.go('/karsilastir'), icon: const Icon(AppIcons.swap, size: 18), label: const Text('Karşılaştır')),
            FilledButton.icon(onPressed: () => context.go('/ilan-ver'), icon: const Icon(AppIcons.add, size: 17), label: const Text('İlan Ver')),
          ],
        ),
        TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: 'Irk, tür veya şehir ara (ör. simental erzurum)', prefixIcon: Icon(AppIcons.search, size: 20, color: context.c.textMuted)),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoicePill(label: 'Tümü', selected: _cat == null, onTap: () => setState(() => _cat = null)),
              for (final (icon, label) in _cats) ...[
                const SizedBox(width: 8),
                ChoicePill(label: label, icon: icon, selected: _cat == label, onTap: () => setState(() => _cat = _cat == label ? null : label)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 272, child: Panel(title: 'Filtreler', icon: AppIcons.filter, child: _filters(context, setState))),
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

/// Tarım makinesi pazarı ve kiralama.
class MachineryMarketPage extends StatefulWidget {
  const MachineryMarketPage({super.key, this.rentalOnly = false});

  final bool rentalOnly;

  @override
  State<MachineryMarketPage> createState() => _MachineryMarketPageState();
}

class _MachineryMarketPageState extends State<MachineryMarketPage> {
  late int _tab = widget.rentalOnly ? 1 : 0;
  String? _type;
  int _sort = 0;
  MarketView _view = MarketView.grid;
  final Set<int> _days = <int>{8, 9, 10};

  @override
  Widget build(BuildContext context) {
    final kinds = switch (_tab) {
      0 => [ListingKind.machinery],
      1 => [ListingKind.rental],
      _ => [ListingKind.machinery, ListingKind.rental],
    };
    final items = sortListings(listingsOf(kinds).where((l) => _type == null || l.tags.contains(_type)).toList(), _sort);
    return PageBody(
      children: [
        PageHeader(
          title: widget.rentalOnly ? 'Kiralama Hizmetleri' : 'Tarım Makinesi Pazarı',
          subtitle: widget.rentalOnly ? 'Günlük, haftalık, sezonluk ve operatörlü kiralık makineler' : 'Traktör, biçerdöver, römork ve ekipman',
          icon: widget.rentalOnly ? AppIcons.rental : AppIcons.tractor,
          actions: [FilledButton.icon(onPressed: () => context.go('/ilan-ver'), icon: const Icon(AppIcons.add, size: 17), label: const Text('İlan Ver'))],
        ),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PillTabs(labels: const ['Satılık', 'Kiralık', 'Tüm İlanlar'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            for (final t in ['Traktör', 'Biçerdöver', 'Römork', 'Balya Makinesi', 'Ekipman']) ChoicePill(label: t, selected: _type == t, onTap: () => setState(() => _type = _type == t ? null : t)),
          ],
        ),
        const SizedBox(height: 22),
        ResultBar(count: items.length, sort: _sort, onSort: (i) => setState(() => _sort = i), view: _view, onView: (v) => setState(() => _view = v)),
        ResultsView(items: items, view: _view),
        if (_tab != 0) ...[
          const SizedBox(height: 34),
          LayoutBuilder(
            builder: (context, constraints) {
              final cal = Panel(
                title: 'Müsaitlik takvimi',
                icon: AppIcons.calendar,
                child: MonthGrid(
                  year: 2027,
                  month: 1,
                  selected: _days,
                  busy: const {3, 4, 5, 14, 15, 22, 23, 24, 25},
                  onTap: (d) => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                ),
              );
              final c = context.c;
              final tt = context.tt;
              final total = _days.length * 5000;
              final offer = Panel(
                title: 'Anlık kira teklifi',
                icon: AppIcons.handCoins,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Operatörlü Kiralık Traktör', style: tt.title),
                    const SizedBox(height: 4),
                    Text('Oltu Tarım Kooperatifi  •  Günlük 5.000 TL', style: tt.bodySm.copyWith(color: c.textSecondary)),
                    const SizedBox(height: 18),
                    _line(context, 'Seçilen gün', '${_days.length}'),
                    _line(context, 'Operatör', 'Dahil'),
                    _line(context, 'Depozito', 'Yok'),
                    const Divider(height: 26),
                    Row(children: [Expanded(child: Text('Toplam', style: tt.title)), Text(fmtTl(total), style: tt.priceLg.copyWith(color: c.brandText, fontSize: 26))]),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: _days.isEmpty ? null : () => showToast(context, 'Kira talebin hazırlandı: ${_days.length} gün, ${fmtTl(total)}'), child: const Text('Teklif İste')),
                  ],
                ),
              );
              return constraints.maxWidth > 820
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: cal), const SizedBox(width: 18), Expanded(flex: 2, child: offer)])
                  : Column(children: [cal, const SizedBox(height: 16), offer]);
            },
          ),
        ],
      ],
    );
  }

  Widget _line(BuildContext context, String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(a, style: context.tt.body.copyWith(color: context.c.textSecondary))), Text(b, style: context.tt.label)]),
      );
}

/// Ay ızgarası (pazartesi başlangıçlı).
class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.year, required this.month, this.selected = const <int>{}, this.busy = const <int>{}, this.events = const <int, Tone>{}, this.today, this.onTap});

  final int year;
  final int month;
  final Set<int> selected;
  final Set<int> busy;
  final Map<int, Tone> events;
  final int? today;
  final ValueChanged<int>? onTap;

  static const months = <String>['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
  static const _wd = <String>['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final first = DateTime(year, month).weekday - 1;
    final days = DateTime(year, month + 1, 0).day;
    final rows = ((first + days) / 7).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${months[month - 1]} $year', style: tt.title.copyWith(color: c.textStrong)),
        const SizedBox(height: 12),
        Row(children: [for (final w in _wd) Expanded(child: Center(child: Text(w, style: tt.caption.copyWith(color: c.textMuted))))]),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = r * 7 + d - first + 1;
                      if (day < 1 || day > days) {
                        return const SizedBox(height: 46);
                      }
                      final isBusy = busy.contains(day);
                      final isSel = selected.contains(day);
                      final ev = events[day];
                      return MouseRegion(
                        cursor: onTap != null && !isBusy ? SystemMouseCursors.click : MouseCursor.defer,
                        child: GestureDetector(
                          onTap: isBusy ? null : () => onTap?.call(day),
                          child: AnimatedContainer(
                            duration: ThMotion.fast,
                            height: 42,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: isSel ? c.brand : (isBusy ? c.fill : (ev != null ? toneColors(context, ev).$1 : Colors.transparent)),
                              borderRadius: ThRadius.brSm,
                              border: Border.all(color: day == today ? c.brandText : c.borderSoft),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  '$day',
                                  style: tt.label.copyWith(
                                    color: isSel ? c.onBrand : (isBusy ? c.textMuted : c.text),
                                    decoration: isBusy ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                                if (ev != null) Positioned(bottom: 4, child: Container(width: 5, height: 5, decoration: BoxDecoration(color: toneColors(context, ev).$2, shape: BoxShape.circle))),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Yem ve tarımsal ürün pazarı.
class FeedMarketPage extends StatefulWidget {
  const FeedMarketPage({super.key});

  @override
  State<FeedMarketPage> createState() => _FeedMarketPageState();
}

class _FeedMarketPageState extends State<FeedMarketPage> {
  int _tab = 0;
  bool _shipping = false;
  int _sort = 0;
  MarketView _view = MarketView.grid;
  double _tons = 10;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final tab = const ['Yem', 'Tarımsal Ürün', 'Diğer'][_tab];
    final items = sortListings(listingsOf([ListingKind.feed]).where((l) => l.tags.contains(tab) && (!_shipping || (l.attrs['Nakliye'] ?? '').startsWith('Dahil'))).toList(), _sort);
    const compare = <(String, String, double, String)>[
      ('Süt Yemi 21 Protein', '50 kg çuval • 720 TL', 14.40, '%21'),
      ('Arpa', 'Dökme • 9.500 TL/ton', 9.50, '%11'),
      ('Yonca Balyası', '25 kg balya • 180 TL', 7.20, '%17'),
      ('Mısır Silajı', 'Paketli • 3.200 TL/ton', 3.20, '%8'),
    ];
    return PageBody(
      children: [
        PageHeader(
          title: 'Yem ve Ürün Pazarı',
          subtitle: 'Fabrikadan ve üreticiden toptan, perakende yem ve ürün',
          icon: AppIcons.feed,
          actions: [FilledButton.icon(onPressed: () => context.go('/ilan-ver'), icon: const Icon(AppIcons.add, size: 17), label: const Text('İlan Ver'))],
        ),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PillTabs(labels: const ['Yem', 'Tarımsal Ürün', 'Diğer'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            ChoicePill(label: 'Nakliye dahil', icon: AppIcons.truck, selected: _shipping, onTap: () => setState(() => _shipping = !_shipping)),
          ],
        ),
        const SizedBox(height: 22),
        ResultBar(count: items.length, sort: _sort, onSort: (i) => setState(() => _sort = i), view: _view, onView: (v) => setState(() => _view = v)),
        ResultsView(items: items, view: _view),
        const SizedBox(height: 34),
        LayoutBuilder(
          builder: (context, constraints) {
            final table = Panel(
              title: 'Kilogram başına fiyat karşılaştırması',
              icon: AppIcons.scales,
              child: Column(
                children: [
                  for (final (name, pack, perKg, protein) in compare)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: tt.label.copyWith(color: c.textStrong)), Text(pack, style: tt.caption.copyWith(color: c.textMuted))]),
                          ),
                          Expanded(
                            flex: 3,
                            child: ClipRRect(borderRadius: ThRadius.brPill, child: LinearProgressIndicator(value: perKg / 15, minHeight: 8, backgroundColor: c.fill, color: c.brandText)),
                          ),
                          const SizedBox(width: 14),
                          SizedBox(width: 86, child: Text('${perKg.toStringAsFixed(2).replaceAll('.', ',')} TL/kg', textAlign: TextAlign.right, style: tt.label)),
                          const SizedBox(width: 10),
                          AppBadge('$protein protein', tone: Tone.gold),
                        ],
                      ),
                    ),
                ],
              ),
            );
            final bulk = Panel(
              title: 'Toplu sipariş teklifi',
              icon: AppIcons.package,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Süt Yemi 21 Protein', style: tt.title),
                  const SizedBox(height: 12),
                  Row(children: [Expanded(child: Text('Miktar', style: tt.body.copyWith(color: c.textSecondary))), Text('${_tons.round()} ton', style: tt.label)]),
                  Slider(value: _tons, min: 1, max: 50, divisions: 49, onChanged: (v) => setState(() => _tons = v)),
                  Row(children: [Expanded(child: Text('Tahmini tutar', style: tt.title)), Text(fmtTl(_tons.round() * 20 * 720), style: tt.priceLg.copyWith(fontSize: 24, color: c.brandText))]),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => showToast(context, 'Teklif talebin hazırlandı: ${_tons.round()} ton süt yemi'), child: const Text('Teklif İste')),
                ],
              ),
            );
            return constraints.maxWidth > 900
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: table), const SizedBox(width: 18), Expanded(flex: 2, child: bulk)])
                : Column(children: [table, const SizedBox(height: 16), bulk]);
          },
        ),
      ],
    );
  }
}

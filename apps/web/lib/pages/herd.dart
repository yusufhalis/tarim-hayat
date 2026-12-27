import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../app/herd_report.dart';
import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/month_grid.dart';
import '../widgets/ui.dart';
import 'dashboard.dart' show TaskRow;

/// Hayvan listesinin hazır süzgeçleri.
enum _View {
  all('Tümü'),
  milking('Sağmal', group: HerdGroup.milking),
  dry('Kuru', group: HerdGroup.dry),
  heifer('Düve', group: HerdGroup.heifer),
  fattening('Besi', group: HerdGroup.fattening),
  calf('Buzağı', group: HerdGroup.calf),
  other('Diğer', group: HerdGroup.other),
  pregnant('Gebe', status: HerdStatus.pregnant),
  treatment('Tedavide', status: HerdStatus.treatment),
  gone('Sürüden çıkanlar', exited: true);

  const _View(this.label, {this.group, this.status, this.exited = false});

  final String label;
  final HerdGroup? group;
  final HerdStatus? status;
  final bool exited;
}

Widget _twoCol(BuildContext context, Widget a, Widget b, {int fa = 3, int fb = 2}) => context.isDesktop
    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: fa, child: a), const SizedBox(width: 18), Expanded(flex: fb, child: b)])
    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 18), b]);

Future<bool> _confirmDelete(BuildContext context, String title) => confirmDialog(context, title: title, text: 'Bu işlem geri alınamaz.', action: 'Sil', icon: AppIcons.trash);

/// Sürü defterinde değişiklik yapar; bütün sürü ekranları kendiliğinden tazelenir.
Future<T> _write<T>(WidgetRef ref, Future<T> Function(HerdRepository repo) action) => ref.read(herdRevisionProvider.notifier).run(action);

/// Hayvan sağlık ve dijital sürü kayıt sistemi.
class HerdPage extends ConsumerStatefulWidget {
  const HerdPage({super.key, this.tab});

  /// Açılacak sekme: `hayvanlar`, `takvim` ya da `gelir-gider`; boşsa genel bakış.
  final String? tab;

  @override
  ConsumerState<HerdPage> createState() => _HerdPageState();
}

class _HerdPageState extends ConsumerState<HerdPage> {
  late int _tab = switch (widget.tab) { 'hayvanlar' => 1, 'takvim' => 2, 'gelir-gider' => 3, _ => 0 };
  _View _view = _View.all;
  String? _animal;

  /// Sekme her açılışta istenen süzgeç ve hayvanla başlasın.
  int _visit = 0;

  void _go(int tab, {_View view = _View.all, String? animal}) {
    setState(() {
      _tab = tab;
      _view = view;
      _animal = animal;
      _visit++;
    });
  }

  Future<void> _addAnimal() async {
    final added = await showDialog<HerdAnimal>(context: context, barrierDismissible: false, builder: (_) => const _AnimalForm());
    if (added != null && mounted) {
      _go(1, animal: added.id);
      showToast(context, '${added.displayName} sürü defterine eklendi.');
    }
  }

  /// Raporun içeriği: sürünün tamamı. Sürü boşsa null.
  Future<List<HerdAnimal>?> _all() async {
    var animals = const <HerdAnimal>[];
    final ok = await runAction(context, () async => animals = await ref.read(herdRepositoryProvider).export());
    if (ok && animals.isEmpty && mounted) {
      showToast(context, 'Rapor için önce hayvan ekle.', icon: AppIcons.info);
    }
    return animals.isEmpty ? null : animals;
  }

  Future<void> _excel(List<HerdAnimal> animals) async {
    if (await runAction(context, () => downloadBytes('tarimhayat-suru.xlsx', xlsxMime, buildHerdXlsx(animals))) && mounted) {
      showToast(context, 'Excel dosyası indiriliyor.', icon: AppIcons.xls);
    }
  }

  Future<void> _report() async {
    final animals = await _all();
    if (animals == null || !mounted) return;
    AppUser? user;
    if (!await runAction(context, () async => user = await ref.read(accountProvider.future)) || !mounted) return;
    final owner = user?.name ?? '';
    final place = user?.place?.label ?? '';
    final date = Fmt.date(DateTime.now());
    Future<void> pdf() async {
      final done = await runAction(context, () async => downloadBytes('tarimhayat-ciftlik-raporu.pdf', 'application/pdf', await buildHerdPdf(animals, owner: owner, place: place, date: date)));
      if (done && mounted) showToast(context, 'PDF raporu indiriliyor.', icon: AppIcons.pdf);
    }

    unawaited(
      showDialog<void>(
        context: context,
        builder: (dialog) => AppDialog(
          title: 'Çiftlik Raporu',
          subtitle: 'İndirmeden önce göz at',
          icon: AppIcons.pdf,
          width: 640,
          actions: [
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(dialog).pop();
                _excel(animals);
              },
              icon: const Icon(AppIcons.xls, size: 18),
              label: const Text('Excel İndir'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialog).pop();
                pdf();
              },
              icon: const Icon(AppIcons.download, size: 18),
              label: const Text('PDF İndir'),
            ),
          ],
          child: _ReportPreview(animals: animals, owner: owner, place: place, date: date),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(isSignedInProvider);
    return PageBody(
      children: [
        PageHeader(
          title: 'Sürü Yönetimi',
          subtitle: 'Hayvanlarının sağlığı, sütü ve gelir-gideri tek defterde',
          icon: AppIcons.herd,
          actions: [
            if (signedIn) ...[
              ActionButton(label: 'PDF Rapor', icon: AppIcons.pdf, outlined: true, onPressed: _report),
              ActionButton(
                label: 'Excel',
                icon: AppIcons.xls,
                outlined: true,
                onPressed: () async {
                  final animals = await _all();
                  if (animals != null) await _excel(animals);
                },
              ),
              FilledButton.icon(onPressed: _addAnimal, icon: const Icon(AppIcons.add, size: 16), label: const Text('Hayvan Ekle')),
            ],
          ],
        ),
        if (!signedIn)
          const SignInPanel(title: 'Sürü defterin seni bekliyor', text: 'Hayvanlarını, aşı takvimini, günlük sütü ve gelir-giderini tek yerde tutmak için giriş yap. Kayıtlarını yalnızca sen görürsün.')
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: PillTabs(
              labels: const ['Genel Bakış', 'Hayvanlar', 'Aşı Takvimi', 'Gelir-Gider'],
              index: _tab,
              onChanged: (i) {
                if (i != _tab) _go(i);
              },
            ),
          ),
          const SizedBox(height: 22),
          AnimatedSwitcher(
            duration: ThMotion.base,
            layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
            child: KeyedSubtree(
              key: ValueKey((_tab, _visit)),
              child: switch (_tab) {
                0 => _Overview(onAdd: _addAnimal, onOpen: _go),
                1 => _AnimalsTab(view: _view, animal: _animal, onAdd: _addAnimal),
                2 => _CalendarTab(onAnimal: (id) => _go(1, animal: id)),
                _ => const _FinanceTab(),
              },
            ),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Genel bakış

class _Overview extends ConsumerWidget {
  const _Overview({required this.onAdd, required this.onOpen});

  final VoidCallback onAdd;
  final void Function(int tab, {_View view}) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
        ref.watch(herdOverviewProvider),
        onRetry: () => ref.invalidate(herdOverviewProvider),
        builder: (o) => o.isEmpty
            ? EmptyState(
                title: 'Sürü defterin hazır',
                text: 'İlk hayvanını ekle; aşı takvimi, süt verimi, soy kaydı ve gelir-gider burada toplansın.',
                icon: AppIcons.cow,
                action: FilledButton.icon(onPressed: onAdd, icon: const Icon(AppIcons.add, size: 16), label: const Text('Hayvan Ekle')),
              )
            : _content(context, o),
      );

  Widget _content(BuildContext context, HerdOverview o) {
    final c = context.c;
    final tt = context.tt;
    final milk = o.milkShown == 0 ? null : Fmt.number(o.milkShown, decimals: 1);
    final modules = <(IconData, String, String, VoidCallback)>[
      (AppIcons.syringe, 'Aşı Takvimi', o.upcomingVaccineCount == 0 ? 'Yaklaşan aşı yok' : '${o.upcomingVaccineCount} yaklaşan aşı', () => onOpen(2)),
      (AppIcons.birth, 'Doğum Bilgisi', o.pregnantCount == 0 ? 'Gebe hayvan yok' : '${o.pregnantCount} gebe, ${o.nearBirthCount} yakın doğum', () => onOpen(1, view: _View.pregnant)),
      (AppIcons.illness, 'Hastalık Geçmişi', o.treatmentCount == 0 ? 'Tedavide hayvan yok' : '${o.treatmentCount} hayvan tedavide', () => onOpen(1, view: _View.treatment)),
      (AppIcons.dairy, 'Süt Verimi', milk == null ? 'Süt kaydı yok' : '${o.milkLabel}: $milk litre', () => onOpen(1, view: _View.milking)),
      (AppIcons.tree, 'Soy Bilgisi', o.pedigreeCount == 0 ? 'Soy kaydı yok' : '${o.pedigreeCount} hayvanın soyu kayıtlı', () => onOpen(1)),
      (AppIcons.receipt, 'Gider Takibi', o.expense == 0 ? 'Bu ay gider yok' : 'Bu ay ${Fmt.priceCompact(o.expense)}', () => onOpen(3)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            StatTile(label: 'Toplam hayvan', value: Fmt.count(o.animalCount), icon: AppIcons.cow, delta: o.animalDeltaPct),
            StatTile(label: o.milkLabel, value: milk == null ? Fmt.dash : '$milk lt', icon: AppIcons.dairy, delta: milk == null ? null : o.milkDeltaPct, tone: Tone.sky),
            StatTile(label: 'Gebe hayvan', value: '${o.pregnantCount}', icon: AppIcons.birth, tone: Tone.gold),
            StatTile(label: o.net < 0 ? 'Aylık net zarar' : 'Aylık net kâr', value: Fmt.priceCompact(o.net.abs()), icon: AppIcons.wallet, delta: o.netDeltaPct, tone: o.net < 0 ? Tone.danger : Tone.success),
          ],
        ),
        const SizedBox(height: 18),
        _twoCol(
          context,
          Panel(
            title: 'Süt verimi — son 30 gün (litre)',
            icon: AppIcons.market,
            trailing: o.milkDeltaPct == null ? null : DeltaBadge(o.milkDeltaPct!),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (o.milkDays.length > 1)
                  LineAreaChart(values: [for (final d in o.milkDays) d.liters], height: 270, labels: [for (final d in o.milkDays) '${d.day.day}'])
                else
                  const EmptyState(compact: true, title: 'Süt grafiği için kayıt gerekiyor', text: 'Günün toplam sütünü yaz; iki günlük kayıttan sonra değişim burada çizilir.', icon: AppIcons.dairy),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: () => _enterMilk(context, days: o.milkDays, summed: o.animalMilkDays), icon: const Icon(AppIcons.add, size: 15), label: const Text('Süt Gir'))),
              ],
            ),
          ),
          Panel(
            title: 'Yaklaşan işler',
            icon: AppIcons.calendar,
            trailing: o.tasks.length > 5 ? TextButton(onPressed: () => onOpen(2), child: const Text('Tümünü Gör')) : null,
            child: o.tasks.isEmpty
                ? EmptyState(
                    compact: true,
                    title: 'Yaklaşan iş yok',
                    text: 'Aşı, muayene ve bakım günlerini ekle, zamanı gelince haber verelim.',
                    icon: AppIcons.syringe,
                    action: OutlinedButton(onPressed: () => _addTask(context), child: const Text('İş Ekle')),
                  )
                : Column(children: [for (final t in o.tasks.take(5)) TaskRow(t)]),
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 300,
          maxColumns: 3,
          gap: 14,
          children: [
            for (final (icon, title, detail, onTap) in modules)
              HoverCard(
                onTap: onTap,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(width: 46, height: 46, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm), child: Icon(icon, color: c.brandText, size: 23)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text(title, style: tt.title.copyWith(color: c.textStrong)), Text(detail, style: tt.bodySm.copyWith(color: c.textSecondary))],
                      ),
                    ),
                    Icon(AppIcons.right, size: 17, color: c.textMuted),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Hayvanlar

Tone _statusTone(HerdStatus s) => switch (s) { HerdStatus.pregnant => Tone.gold, HerdStatus.treatment => Tone.danger, HerdStatus.dry => Tone.sky, HerdStatus.healthy => Tone.success };

/// Durum etiketi; sürüden çıkan hayvanda çıkış nedeni.
AppBadge _statusBadge(HerdAnimal a) => switch (HerdExit.tryFromDb(a.exitType)) {
      final exit? => AppBadge(exit.label, tone: Tone.neutral),
      null => AppBadge(a.status.label, tone: _statusTone(a.status)),
    };

class _AnimalsTab extends ConsumerStatefulWidget {
  const _AnimalsTab({required this.view, required this.animal, required this.onAdd});

  final _View view;

  /// Ayrıntısı açılacak hayvan; boşsa listenin ilki.
  final String? animal;
  final VoidCallback onAdd;

  @override
  ConsumerState<_AnimalsTab> createState() => _AnimalsTabState();
}

class _AnimalsTabState extends ConsumerState<_AnimalsTab> {
  final _search = TextEditingController();
  final _detail = GlobalKey();
  Timer? _typing;
  late _View _view = widget.view;
  late String? _selected = widget.animal;
  String _query = '';
  int _pages = 1;

  /// Süzgeç değişirken yeni sonuç gelene kadar ekranda kalan liste.
  ({List<HerdAnimal> items, int total})? _shown;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _filter({_View? view, String? query}) => setState(() {
        _view = view ?? _view;
        _query = query ?? _query;
        _pages = 1;
      });

  void _select(String id) {
    setState(() => _selected = id);
    if (context.isDesktop) return;
    // Dar ekranda ayrıntı listenin altındadır; seçince oraya inilir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _detail.currentContext;
      if (target != null) Scrollable.ensureVisible(target, duration: ThMotion.base);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    FutureProvider<Paged<HerdAnimal>> page(int p) => herdAnimalPageProvider((query: _query, group: _view.group, status: _view.status, exited: _view.exited, page: p));
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(page(p))];
    var list = pages.first.whenData((first) => (items: [for (final p in pages) ...?p.value?.items], total: first.total));
    if (list.hasValue) {
      _shown = list.value;
    } else if (list.isLoading && _shown != null) {
      list = AsyncData(_shown!);
    }
    final items = list.value?.items ?? const <HerdAnimal>[];
    // Liste tazelenirken ilk satır az önce silinen hayvan olabilir; ayrıntı yeni listeyi bekler.
    final id = _selected ?? (pages.first.isLoading ? null : items.firstOrNull?.id);

    final table = Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              onChanged: (v) {
                _typing?.cancel();
                _typing = Timer(const Duration(milliseconds: 350), () => _filter(query: v.trim()));
              },
              decoration: InputDecoration(hintText: 'Küpe no, isim veya ırk ara', prefixIcon: Icon(AppIcons.search, size: 19, color: c.textMuted)),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final v in _View.values) Padding(padding: const EdgeInsets.only(right: 8), child: ChoicePill(label: v.label, selected: _view == v, onTap: () => _filter(view: v))),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AsyncBody(
            list,
            compact: true,
            onRetry: () => ref.invalidate(page(1)),
            builder: (rows) => rows.items.isEmpty ? _nothing() : _table(context, rows.items, rows.total, id, pages.last, () => ref.invalidate(page(_pages))),
          ),
        ],
      ),
    );
    if (id == null && items.isEmpty) return table;
    return _twoCol(
      context,
      table,
      KeyedSubtree(
        key: _detail,
        child: id == null ? const LoadingBox(height: 320) : _AnimalDetail(key: ValueKey(id), id: id, onOpen: _select, onGone: () => setState(() => _selected = null)),
      ),
      fa: 5,
      fb: 3,
    );
  }

  Widget _nothing() => _query.isEmpty && _view == _View.all
      ? EmptyState(
          compact: true,
          title: 'Sürü defterin hazır',
          text: 'İlk hayvanını ekle; küpe, aşı, süt ve soy bilgileri burada dursun.',
          icon: AppIcons.cow,
          action: FilledButton.icon(onPressed: widget.onAdd, icon: const Icon(AppIcons.add, size: 16), label: const Text('Hayvan Ekle')),
        )
      : EmptyState(
          compact: true,
          title: 'Hayvan bulunamadı',
          text: _query.isEmpty ? '“${_view.label}” süzgecine uyan kayıt yok.' : '“$_query” aramasına uyan kayıt yok.',
          icon: AppIcons.search,
        );

  Widget _table(BuildContext context, List<HerdAnimal> items, int total, String? selected, AsyncValue<Object?> lastPage, VoidCallback onRetry) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final table = SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  showCheckboxColumn: false,
                  horizontalMargin: 16,
                  columnSpacing: 22,
                  columns: [for (final h in ['Küpe No', 'İsim', 'Irk', 'Yaş', 'Grup', 'Süt (lt)', 'Durum']) DataColumn(label: Text(h))],
                  rows: [
                    for (final a in items)
                      DataRow(
                        key: ValueKey(a.id),
                        selected: a.id == selected,
                        onSelectChanged: (_) => _select(a.id),
                        cells: [
                          DataCell(Text(a.tag, style: tt.numeric.copyWith(fontSize: 13))),
                          DataCell(Text(a.name ?? Fmt.dash, style: tt.label.copyWith(color: c.textStrong))),
                          DataCell(Text(a.breedLabel)),
                          DataCell(Text(a.ageLabel(now))),
                          DataCell(Text(a.group.label)),
                          DataCell(Text(a.dailyMilk == 0 ? Fmt.dash : milkText(a.dailyMilk))),
                          DataCell(_statusBadge(a)),
                        ],
                      ),
                  ],
                ),
              ),
            );
            // Masaüstünde uzun liste kendi içinde kayar; alttaki satır seçilince yandaki ayrıntı göz önünde kalır.
            return context.isDesktop
                ? ConstrainedBox(constraints: const BoxConstraints(maxHeight: 656), child: SingleChildScrollView(key: ValueKey((_view, _query)), child: table))
                : table;
          },
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(items.length < total ? '${Fmt.count(total)} hayvandan ${items.length} tanesi' : '${Fmt.count(total)} hayvan', style: tt.caption.copyWith(color: c.textMuted)),
              if (items.length < total)
                OutlinedButton(
                  onPressed: lastPage.isLoading ? null : (lastPage.hasError ? onRetry : () => setState(() => _pages++)),
                  child: Text(lastPage.isLoading ? 'Yükleniyor...' : (lastPage.hasError ? 'Yeniden Dene' : 'Daha Fazla Göster')),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Seçili hayvanın kimliği, laktasyonu, soyu ve sağlık geçmişi.
class _AnimalDetail extends ConsumerWidget {
  const _AnimalDetail({super.key, required this.id, required this.onOpen, required this.onGone});

  final String id;

  /// Soy ağacındaki bir hayvana geçer.
  final ValueChanged<String> onOpen;

  /// Kayıt silindi ya da hayvan sürüden çıktı.
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
        ref.watch(herdAnimalProvider(id)),
        loading: const LoadingBox(height: 320),
        onRetry: () => ref.invalidate(herdAnimalProvider(id)),
        builder: (d) => _content(context, ref, d),
      );

  Future<void> _edit(BuildContext context, HerdAnimalDetail d) async {
    final saved = await showDialog<HerdAnimal>(context: context, barrierDismissible: false, builder: (_) => _AnimalForm(detail: d));
    if (saved != null && context.mounted) showToast(context, '${saved.displayName} güncellendi.');
  }

  Future<void> _exit(BuildContext context, HerdAnimal a) async {
    final left = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _ExitForm(a));
    if (left != true || !context.mounted) return;
    onGone();
    showToast(context, '${a.displayName} sürüden çıkarıldı. Kaydı “Sürüden çıkanlar” süzgecinde durur.');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, HerdAnimal a) async {
    final sure = await confirmDialog(
      context,
      title: '${a.displayName} silinsin mi?',
      text: 'Hayvanın sağlık geçmişi ve süt kayıtları da silinir, geri alınamaz. Satılan ya da ölen hayvan için “Sürüden Çıkar” seçeneğini kullan.',
      action: 'Kaydı Sil',
      icon: AppIcons.trash,
    );
    if (!sure || !context.mounted) return;
    if (await runAction(context, () => _write(ref, (r) => r.deleteAnimal(a.id)), success: '${a.displayName} silindi.')) onGone();
  }

  Widget _content(BuildContext context, WidgetRef ref, HerdAnimalDetail d) {
    final c = context.c;
    final tt = context.tt;
    final a = d.animal;
    final inHerd = a.exitType == null;
    final small = OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 13));
    Widget row(String k, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [SizedBox(width: 84, child: Text(k, style: tt.bodySm.copyWith(color: c.textMuted))), Expanded(child: Text(v, style: tt.label.copyWith(color: c.text)))],
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InitialsAvatar(a.displayName, size: 54),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(a.displayName, style: tt.h3), Text('${a.breedLabel} • ${a.genderLabel} • ${a.ageLabel(DateTime.now())}', style: tt.bodySm.copyWith(color: c.textSecondary))],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _statusBadge(a),
                ],
              ),
              const SizedBox(height: 14),
              row('Küpe No', a.tag),
              row('Grup', a.group.label),
              row('Son aşı', a.lastVaccine == null ? 'Kayıt yok' : a.lastVaccineLabel),
              row('Doğum', a.birthDate == null || a.birthApproximate ? null : Fmt.date(a.birthDate!)),
              row('Ağırlık', a.weightKg == null ? null : Fmt.weightKg(a.weightKg!)),
              row('Beklenen doğum', a.expectedBirth == null ? null : Fmt.dateLong(a.expectedBirth!)),
              row('Yavru', d.offspringCount == 0 ? null : '${d.offspringCount} yavru'),
              row('Çıkış', a.exitDate == null ? null : Fmt.date(a.exitDate!)),
              row('Not', a.notes),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (inHerd) ...[
                    OutlinedButton.icon(style: small, onPressed: () => _edit(context, d), icon: const Icon(AppIcons.edit, size: 16), label: const Text('Düzenle')),
                    OutlinedButton.icon(style: small, onPressed: () => _addEvent(context, a), icon: const Icon(AppIcons.syringe, size: 16), label: const Text('İşlem Ekle')),
                    OutlinedButton.icon(style: small, onPressed: () => _addTask(context, animal: a), icon: const Icon(AppIcons.calendar, size: 16), label: const Text('İş Planla')),
                    if (a.isFemale) OutlinedButton.icon(style: small, onPressed: () => _enterMilk(context, animal: a), icon: const Icon(AppIcons.dairy, size: 16), label: const Text('Süt Gir')),
                    OutlinedButton.icon(style: small, onPressed: () => context.go('/ilan-ver?tur=animal&suru=${a.id}'), icon: const Icon(AppIcons.listings, size: 16), label: const Text('Satışa Çıkar')),
                    OutlinedButton.icon(style: small, onPressed: () => _exit(context, a), icon: const Icon(AppIcons.signOut, size: 16), label: const Text('Sürüden Çıkar')),
                  ],
                  OutlinedButton.icon(style: small, onPressed: () => _delete(context, ref, a), icon: const Icon(AppIcons.trash, size: 16), label: const Text('Sil')),
                ],
              ),
            ],
          ),
        ),
        if (d.lactation.length > 1)
          Panel(
            title: 'Laktasyon eğrisi (lt/gün)',
            icon: AppIcons.dairy,
            child: LineAreaChart(height: 180, values: [for (final m in d.lactation) m.liters], labels: [for (final (i, m) in d.lactation.indexed) i == 0 ? '${m.month}. ay' : '${m.month}']),
          )
        else if (inHerd && a.isFemale && a.dailyMilk > 0 && d.lactation.isEmpty && !d.events.any((e) => e.type == HerdEventType.birth))
          const Callout(title: 'Laktasyon eğrisi için doğum kaydı gerekiyor', text: 'Son doğumunu “İşlem Ekle” ile yaz; sütünün aylara göre değişimi burada çizilir.', icon: AppIcons.dairy),
        if (d.pedigree['mother'] == null && d.pedigree['father'] == null)
          const Callout(title: 'Soy bilgisi yok', text: 'Anne ve babasını “Düzenle” ile ekleyebilirsin.', icon: AppIcons.tree)
        else
          Panel(title: 'Soy ağacı', icon: AppIcons.tree, child: _Pedigree(d, onOpen: onOpen)),
        Panel(
          title: 'Sağlık geçmişi',
          icon: AppIcons.firstAid,
          child: d.events.isEmpty
              ? const EmptyState(compact: true, title: 'Henüz kayıt yok', text: 'Aşı, muayene, tedavi ve tartımları “İşlem Ekle” ile yaz.', icon: AppIcons.syringe)
              : Column(children: [for (final e in d.events) _EventRow(e)]),
        ),
      ],
    );
  }
}

class _EventRow extends ConsumerWidget {
  const _EventRow(this.event);

  final HerdEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final type = event.type.label;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(_eventIcon(event.type), size: 18, color: c.brandText)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, style: tt.label.copyWith(color: c.textStrong)),
                Text([Fmt.date(event.date), if (type != event.title) type, ?event.note].join(' • '), style: tt.caption.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Sil',
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              if (await _confirmDelete(context, 'Kayıt silinsin mi?') && context.mounted) await runAction(context, () => _write(ref, (r) => r.deleteEvent(event.id)));
            },
            icon: Icon(AppIcons.trash, size: 17, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

IconData _eventIcon(HerdEventType type) => switch (type) {
      HerdEventType.vaccination || HerdEventType.deworming => AppIcons.syringe,
      HerdEventType.illness => AppIcons.illness,
      HerdEventType.treatment || HerdEventType.hoofCare => AppIcons.firstAid,
      HerdEventType.exam => AppIcons.vet,
      HerdEventType.insemination => AppIcons.breeding,
      HerdEventType.pregnancyCheck || HerdEventType.birth => AppIcons.birth,
      HerdEventType.weighing => AppIcons.fattening,
      HerdEventType.shearing || HerdEventType.other => AppIcons.note,
    };

class _Pedigree extends StatelessWidget {
  const _Pedigree(this.detail, {required this.onOpen});

  final HerdAnimalDetail detail;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget node(String role, String? name, {String? id, bool main = false}) => InkWell(
          onTap: id == null ? null : () => onOpen(id),
          borderRadius: ThRadius.brSm,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(color: main ? c.brandSoft : c.fill, borderRadius: ThRadius.brSm, border: Border.all(color: main || id != null ? c.brandText : c.border)),
            child: Column(
              children: [
                Text(role, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11)),
                Text(name ?? Fmt.dash, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.labelSm.copyWith(color: main ? c.brandText : (name == null ? c.textMuted : c.text))),
              ],
            ),
          ),
        );
    Widget parent(String role, String key) => node(role, detail.pedigree[key]?.name, id: detail.pedigree[key]?.id);
    Widget line() => Container(width: 2, height: 14, color: c.border);
    const grandparents = [('Nine', 'maternal_grandmother'), ('Dede', 'maternal_grandfather'), ('Nine', 'paternal_grandmother'), ('Dede', 'paternal_grandfather')];
    return Column(
      children: [
        node('Hayvan', detail.animal.displayName, main: true),
        line(),
        Row(children: [Expanded(child: parent('Anne', 'mother')), const SizedBox(width: 10), Expanded(child: parent('Baba', 'father'))]),
        if (grandparents.any((g) => detail.pedigree[g.$2] != null)) ...[
          Row(children: [Expanded(child: Center(child: line())), const SizedBox(width: 10), Expanded(child: Center(child: line()))]),
          Row(
            children: [
              for (final (i, (role, key)) in grandparents.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: parent(role, key)),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Takvim

class _CalendarTab extends ConsumerStatefulWidget {
  const _CalendarTab({required this.onAnimal});

  final ValueChanged<String> onAnimal;

  @override
  ConsumerState<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends ConsumerState<_CalendarTab> {
  late DateTime _month;
  int? _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final now = DateTime.now();
    final day = _day == null ? null : DateTime(_month.year, _month.month, _day!);
    final calendar = ref.watch(herdCalendarProvider(_month));
    final overview = ref.watch(herdOverviewProvider);
    // Gün seçilmemişken bu ayda bekleyen bütün işler (gecikenler ve gelecek aydakiler dahil) listelenir.
    final upcoming = day == null && _month.year == now.year && _month.month == now.month;
    final tasks = upcoming ? overview.whenData((o) => o.tasks) : calendar.whenData((m) => [for (final t in m.tasks) if (day == null || t.dueDate.day == _day) t]);
    final month = calendar.value;
    final births = [for (final b in month?.births ?? const <({String animalId, String name, DateTime date})>[]) if (day == null || b.date.day == _day) b];
    final vaccine = overview.value?.tasks.where((t) => t.type == HerdEventType.vaccination && t.daysLeft <= 3).firstOrNull;

    return _twoCol(
      context,
      Panel(
        title: 'Aylık takvim',
        icon: AppIcons.calendar,
        trailing: TextButton.icon(onPressed: () => _addTask(context, date: day), icon: const Icon(AppIcons.add, size: 15), label: const Text('İş Ekle')),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MonthGrid(
              month: _month,
              today: now,
              selected: {?_day},
              events: {
                // Aynı günde birden çok kayıt varsa en acili (sonda yazılan) görünür.
                if (month != null) ...{
                  for (final b in month.births) b.date.day: Tone.sky,
                  for (final t in month.tasks) if (t.isDone) t.dueDate.day: Tone.success,
                  for (final t in month.tasks) if (!t.isDone) t.dueDate.day: t.daysLeft <= 2 ? Tone.danger : Tone.gold,
                },
              },
              onTap: (d) => setState(() => _day = _day == d ? null : d),
              onMonth: (m) => setState(() {
                _month = m;
                _day = null;
              }),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 16, runSpacing: 6, children: [LegendDot('Yaklaşan', c.goldText), LegendDot('Acil', c.danger), LegendDot('Yapıldı', c.success), LegendDot('Beklenen doğum', c.sky)]),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Panel(
            title: upcoming ? 'Yaklaşan' : (day == null ? Fmt.monthYear(_month) : Fmt.dateLong(day)),
            icon: AppIcons.syringe,
            child: AsyncBody(
              tasks,
              compact: true,
              onRetry: () => upcoming ? ref.invalidate(herdOverviewProvider) : ref.invalidate(herdCalendarProvider(_month)),
              builder: (list) => list.isEmpty && births.isEmpty
                  ? EmptyState(
                      compact: true,
                      title: day == null ? 'Planlanmış iş yok' : 'Bu gün boş',
                      text: 'Aşı, muayene ve bakım günlerini ekle, zamanı gelince haber verelim.',
                      icon: AppIcons.calendar,
                      action: OutlinedButton(onPressed: () => _addTask(context, date: day), child: const Text('İş Ekle')),
                    )
                  : Column(
                      children: [
                        for (final t in list) TaskRow(t, trailing: _TaskActions(t, key: ValueKey(t.id))),
                        for (final b in births) _BirthRow(name: b.name, date: b.date, onTap: () => widget.onAnimal(b.animalId)),
                        // Genel bakış en çok 50 iş getirir.
                        if (upcoming && list.length >= 50)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text('İlk 50 iş gösteriliyor. Diğerleri için takvimden gününe dokun.', style: context.tt.caption.copyWith(color: c.textMuted)),
                          ),
                      ],
                    ),
            ),
          ),
          if (vaccine != null)
            Callout(
              title: '${vaccine.title} ${switch (vaccine.daysLeft) { < 0 => '${-vaccine.daysLeft} gün gecikti', 0 => 'bugün', 1 => 'yarın', final d => '$d gün sonra' }}',
              text: vaccine.targetCount == 0
                  ? 'Veteriner randevusu oluşturabilirsin.'
                  : '${vaccine.animalIds.isNotEmpty ? vaccine.animalName ?? 'Seçtiğin hayvanlar' : '${vaccine.group == null ? 'Sürüdeki' : '${vaccine.group!.label} grubundaki'} ${Fmt.heads(vaccine.targetCount)}'} için veteriner randevusu oluşturabilirsin.',
              icon: AppIcons.warning,
              tone: Tone.danger,
              action: OutlinedButton(onPressed: () => context.go('/veteriner-hizmetleri'), child: const Text('Veteriner Bul')),
            ),
        ],
      ),
    );
  }
}

/// Takvimdeki işin "yapıldı" ve "sil" düğmeleri.
class _TaskActions extends ConsumerStatefulWidget {
  const _TaskActions(this.task, {super.key});

  final HerdTask task;

  @override
  ConsumerState<_TaskActions> createState() => _TaskActionsState();
}

class _TaskActionsState extends ConsumerState<_TaskActions> {
  bool _busy = false;

  Future<void> _complete() async {
    setState(() => _busy = true);
    try {
      await _done(widget.task);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _done(HerdTask task) async {
    // Doğum, gebelik kontrolü ve tartımın sonucu hayvanın kaydını değiştirir; işlem formunda sorulur.
    if (task.type.updatesAnimal && task.animalIds.length == 1 && task.targetCount == 1) {
      late HerdAnimalDetail d;
      final found = await runAction(context, () async => d = await ref.read(herdRepositoryProvider).animal(task.animalIds.first));
      if (found && mounted) await _addEvent(context, d.animal, task: task);
      return;
    }
    if (task.writesHistory && task.targetCount > 1) {
      final sure = await confirmDialog(
        context,
        title: '${task.title} yapıldı mı?',
        text: '${Fmt.count(task.targetCount)} hayvanın geçmişine bugünün tarihiyle “${task.title}” yazılır. Yanlış yazılırsa her hayvandan tek tek silmen gerekir.',
        action: 'Evet, Yapıldı',
        icon: AppIcons.check,
      );
      if (!sure || !mounted) return;
    }
    final written = switch (task) {
      HerdTask(writesHistory: false) => '',
      HerdTask(targetCount: 1, :final animalName?) => ', $animalName geçmişine yazıldı',
      _ => ', ${Fmt.count(task.targetCount)} hayvanın geçmişine yazıldı',
    };
    await runAction(
      context,
      () => _write(ref, (r) => r.completeTask(task.id)),
      success: '${task.title} tamamlandı$written.${task.repeatDays == null ? '' : ' Sonraki tarih takvime eklendi.'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final task = widget.task;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!task.isDone)
          IconButton(
            tooltip: 'Yapıldı',
            visualDensity: VisualDensity.compact,
            onPressed: _busy ? null : _complete,
            icon: Icon(AppIcons.check, size: 17, color: _busy ? c.textMuted : c.success),
          ),
        IconButton(
          tooltip: 'Sil',
          visualDensity: VisualDensity.compact,
          onPressed: () async {
            if (await _confirmDelete(context, '${task.title} takvimden silinsin mi?') && context.mounted) await runAction(context, () => _write(ref, (r) => r.deleteTask(task.id)));
          },
          icon: Icon(AppIcons.trash, size: 17, color: c.textMuted),
        ),
      ],
    );
  }
}

class _BirthRow extends StatelessWidget {
  const _BirthRow({required this.name, required this.date, required this.onTap});

  final String name;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(width: 48, height: 50, decoration: BoxDecoration(color: c.skySoft, borderRadius: ThRadius.brSm), child: Icon(AppIcons.birth, size: 22, color: c.sky)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.textStrong)),
                  Text('Beklenen doğum: ${Fmt.dateLong(date)}', style: context.tt.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Icon(AppIcons.right, size: 16, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Gelir ve gider

class _FinanceTab extends ConsumerStatefulWidget {
  const _FinanceTab();

  @override
  ConsumerState<_FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends ConsumerState<_FinanceTab> {
  late DateTime _month;
  int _pages = 1;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _show(DateTime month) => setState(() {
        _month = month;
        _pages = 1;
      });

  Future<void> _add() async {
    final day = await showDialog<DateTime>(context: context, barrierDismissible: false, builder: (_) => const _MoneyForm());
    if (day == null || !mounted) return;
    _show(DateTime(day.year, day.month));
    showToast(context, 'Kayıt eklendi.');
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          AsyncBody(ref.watch(herdOverviewProvider), onRetry: () => ref.invalidate(herdOverviewProvider), builder: _charts),
          _entries(context),
        ],
      );

  Widget _charts(HerdOverview o) {
    final c = context.c;
    final income = [for (final m in o.months) m.income / 1000];
    final expense = [for (final m in o.months) m.expense / 1000];
    return _twoCol(
      context,
      Panel(
        title: 'Aylık gelir ve gider (bin TL)',
        icon: AppIcons.chartBar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if ([...income, ...expense].every((v) => v == 0))
              const EmptyState(compact: true, title: 'Son 12 ayda kayıt yok', text: 'Gelir ve giderlerini yazdıkça ayların karşılaştırması burada çizilir.', icon: AppIcons.chartBar)
            else ...[
              Wrap(spacing: 16, children: [LegendDot('Gelir', c.brandText), LegendDot('Gider', c.gold)]),
              const SizedBox(height: 12),
              // Anahtar: yeni kayıt girilince çubuklar yeniden çizilsin.
              DualBarChart(a: income, b: expense, labels: [for (final m in o.months) Fmt.monthsShort[m.month.month - 1]], height: 270),
            ],
          ],
        ),
      ),
      Panel(
        title: 'Gider dağılımı',
        icon: AppIcons.chartPie,
        child: o.expense == 0
            ? const EmptyState(compact: true, title: 'Bu ay gider yok', text: 'Yem, işçilik ve veteriner giderlerini yazdıkça dağılımı burada görünür.', icon: AppIcons.chartPie)
            : DonutChart(
                centerLabel: 'Bu ay',
                centerValue: Fmt.compactCount(o.expense),
                segments: [
                  for (final (category, color) in [
                    (HerdFinanceCategory.feed, c.brandText),
                    (HerdFinanceCategory.labor, c.gold),
                    (HerdFinanceCategory.vet, c.sky),
                    (HerdFinanceCategory.energy, c.warning),
                    (HerdFinanceCategory.otherExpense, c.textMuted),
                  ])
                    DonutSegment(category.label, o.expenseByCategory[category] ?? 0, color),
                ],
              ),
      ),
    );
  }

  Widget _entries(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    FutureProvider<Paged<HerdFinanceEntry>> page(int p) => herdFinanceProvider((month: _month, page: p));
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(page(p))];
    final month = ref.watch(herdOverviewProvider).value?.months.where((m) => m.month == _month).firstOrNull;
    Widget total(String label, double value, Color color) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(label, style: tt.caption.copyWith(color: c.textMuted)), Text(Fmt.price(value), style: tt.title.copyWith(color: color))],
        );
    return Panel(
      title: 'Gelir ve gider kayıtları',
      icon: AppIcons.receipt,
      trailing: TextButton.icon(onPressed: _add, icon: const Icon(AppIcons.add, size: 15), label: const Text('Kayıt Ekle')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(Fmt.monthYear(_month), style: tt.title.copyWith(color: c.textStrong))),
              IconButton(tooltip: 'Önceki ay', onPressed: () => _show(DateTime(_month.year, _month.month - 1)), icon: const Icon(AppIcons.left, size: 17)),
              IconButton(tooltip: 'Sonraki ay', onPressed: _month.isBefore(DateTime(now.year, now.month)) ? () => _show(DateTime(_month.year, _month.month + 1)) : null, icon: const Icon(AppIcons.right, size: 17)),
            ],
          ),
          if (month != null && (month.income > 0 || month.expense > 0)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 28,
              runSpacing: 10,
              children: [
                total('Gelir', month.income, c.success),
                total('Gider', month.expense, c.goldText),
                total(month.income < month.expense ? 'Net zarar' : 'Net kâr', (month.income - month.expense).abs(), month.income < month.expense ? c.danger : c.brandText),
              ],
            ),
          ],
          const SizedBox(height: 10),
          AsyncBody(
            pages.first,
            compact: true,
            onRetry: () => ref.invalidate(page(1)),
            builder: (first) {
              final items = [for (final p in pages) ...?p.value?.items];
              if (items.isEmpty) {
                return EmptyState(
                  compact: true,
                  title: 'Bu ay kayıt yok',
                  text: 'Süt satışı, yem, veteriner gibi kalemleri yazdıkça kârını burada görürsün.',
                  icon: AppIcons.receipt,
                  action: OutlinedButton(onPressed: _add, child: const Text('Kayıt Ekle')),
                );
              }
              final last = pages.last;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final e in items) _EntryRow(e),
                  if (items.length < first.total) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: OutlinedButton(
                        onPressed: last.isLoading ? null : (last.hasError ? () => ref.invalidate(page(_pages)) : () => setState(() => _pages++)),
                        child: Text(last.isLoading ? 'Yükleniyor...' : (last.hasError ? 'Yeniden Dene' : 'Daha Fazla Göster')),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends ConsumerWidget {
  const _EntryRow(this.entry);

  final HerdFinanceEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final income = entry.category.isIncome;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
      child: Row(
        children: [
          Icon(income ? AppIcons.trendUp : AppIcons.trendDown, size: 17, color: income ? c.success : c.goldText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.category.label, style: tt.label.copyWith(color: c.textStrong)),
                Text([Fmt.date(entry.date), ?entry.note].join(' • '), maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text('${income ? '+' : '-'}${Fmt.price(entry.amount)}', style: tt.label.copyWith(color: income ? c.success : c.text)),
          IconButton(
            tooltip: 'Sil',
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              if (await _confirmDelete(context, 'Kayıt silinsin mi?') && context.mounted) await runAction(context, () => _write(ref, (r) => r.deleteFinance(entry.id)));
            },
            icon: Icon(AppIcons.trash, size: 17, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Formlar

/// Kayıt sunucuya yazılana kadar açık kalan form penceresi: hata olursa yazılanlar
/// kaybolmaz, nedeni pencerede görünür. Başarılı olunca [onSave] sonucuyla kapanır.
class _FormDialog<T> extends StatefulWidget {
  const _FormDialog({required this.title, required this.icon, required this.fields, required this.onSave, this.subtitle, this.submit = 'Kaydet'});

  final String title;
  final String? subtitle;
  final IconData icon;
  final String submit;
  final List<Widget> fields;
  final Future<T> Function() onSave;

  @override
  State<_FormDialog<T>> createState() => _FormDialogState<T>();
}

class _FormDialogState<T> extends State<_FormDialog<T>> {
  final _form = GlobalKey<FormState>();
  final _errorBox = GlobalKey();
  String? _error;

  void _reveal(BuildContext? target) {
    if (target != null) Scrollable.ensureVisible(target, duration: ThMotion.fast, alignment: 0.4);
  }

  Future<void> _save() async {
    setState(() => _error = null);
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) return _reveal(invalid.first.context);
    try {
      final result = await widget.onSave();
      if (mounted) Navigator.of(context).pop(result);
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (!mounted) return;
      setState(() => _error = AppFailure.from(e).message);
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(_errorBox.currentContext));
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: widget.title,
        subtitle: widget.subtitle,
        icon: widget.icon,
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
          ActionButton(label: widget.submit, onPressed: _save),
        ],
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              ...widget.fields,
              if (_error != null) Callout(key: _errorBox, title: 'Kaydedilemedi', text: _error!, icon: AppIcons.warning, tone: Tone.danger),
            ],
          ),
        ),
      );
}

/// Geniş ekranda yan yana iki alan.
class _Pair extends StatelessWidget {
  const _Pair(this.a, this.b);

  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) => context.isMobile
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [a, b])
      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 14), Expanded(child: b)]);
}

Widget _field(String label, Widget child, {bool optional = false}) => LabeledField(optional ? '$label (isteğe bağlı)' : label, child: child);

Widget _input(String label, TextEditingController controller, {String? hint, String? suffix, bool number = false, bool optional = false, int lines = 1, String? Function(String value)? validator}) => _field(
      label,
      optional: optional,
      TextFormField(
        controller: controller,
        maxLines: lines,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))] : null,
        decoration: InputDecoration(hintText: hint, suffixText: suffix, errorMaxLines: 3),
        validator: (v) {
          final s = (v ?? '').trim();
          if (s.isEmpty) return optional ? null : 'Bu alanı doldur';
          if (number && _number(s) == null) return 'Geçerli bir sayı yaz';
          return validator?.call(s);
        },
      ),
    );

/// Açılır liste. Kayıttaki değer seçeneklerde yoksa (ör. listeden kaldırılmış bir ırk) o da eklenir.
Widget _choice<T>(String label, T value, List<T> options, String Function(T value) text, ValueChanged<T> onChanged) => _field(
      label,
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        items: [for (final o in {...options, value}) DropdownMenuItem<T>(value: o, child: Text(text(o), maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => onChanged(v as T),
      ),
    );

/// Takvimden seçilen tarih alanı.
class _DateField extends StatelessWidget {
  const _DateField(this.label, this.value, this.onChanged, {this.first, this.last, this.optional = false});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  /// Seçilebilecek ilk gün; verilmezse on yıl öncesi.
  final DateTime? first;

  /// Seçilebilecek son gün; verilmezse bugün.
  final DateTime? last;
  final bool optional;

  Future<void> _pick(FormFieldState<DateTime> field) async {
    final now = DateTime.now();
    final from = first ?? DateTime(now.year - 10);
    final to = last ?? now;
    final start = field.value ?? now;
    final picked = await showDatePicker(context: field.context, firstDate: from, lastDate: to, initialDate: start.isBefore(from) ? from : (start.isAfter(to) ? to : start));
    if (picked == null) return;
    field.didChange(picked);
    onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => _field(
        label,
        optional: optional,
        FormField<DateTime>(
          initialValue: value,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) => v == null && !optional ? 'Bir tarih seç' : null,
          builder: (field) => InkWell(
            borderRadius: ThRadius.brSm,
            onTap: () => _pick(field),
            child: InputDecorator(
              isEmpty: field.value == null,
              decoration: InputDecoration(
                hintText: 'Tarih seç',
                errorText: field.errorText,
                suffixIcon: optional && field.value != null
                    ? IconButton(
                        tooltip: 'Tarihi kaldır',
                        onPressed: () {
                          field.didChange(null);
                          onChanged(null);
                        },
                        icon: Icon(AppIcons.close, size: 17, color: context.c.textMuted),
                      )
                    : Icon(AppIcons.calendar, size: 19, color: context.c.textMuted),
              ),
              child: field.value == null ? null : Text(Fmt.date(field.value!), style: context.tt.body.copyWith(color: context.c.text)),
            ),
          ),
        ),
      );
}

double? _number(String text) => Fmt.parse(text)?.toDouble();

/// `12.03.2023` kesin tarihtir; `3`, `2,5 yaş` ve `8 ay` yaklaşık doğum gününe çevrilir.
({DateTime date, bool approximate})? _birth(String text) {
  final s = text.trim().toLowerCase();
  final now = DateTime.now();
  if (RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$').firstMatch(s) case final m?) {
    final [d, month, y] = [for (var i = 1; i < 4; i++) int.parse(m[i]!)];
    final date = DateTime(y, month, d);
    return date.month == month && !date.isAfter(now) && y > now.year - 60 ? (date: date, approximate: false) : null;
  }
  final age = RegExp(r'^(\d{1,3}(?:[.,]\d)?)\s*(yaş|yaşında|yıl|ay|aylık)?$').firstMatch(s);
  if (age == null) return null;
  final value = double.parse(age[1]!.replaceAll(',', '.'));
  final months = (value * ((age[2] ?? '').startsWith('ay') ? 1 : 12)).round();
  return months > 720 ? null : (date: DateTime(now.year, now.month - months, now.day), approximate: true);
}

/// Anne ya da baba: sürüden seçilirse kayda bağlanır, elle yazılırsa yalnızca adı saklanır.
typedef _Parent = ({String? id, String name});

/// Yeni hayvan ya da ([detail] verilirse) düzenleme formu; kaydedilen hayvanla kapanır.
class _AnimalForm extends ConsumerStatefulWidget {
  const _AnimalForm({this.detail});

  final HerdAnimalDetail? detail;

  @override
  ConsumerState<_AnimalForm> createState() => _AnimalFormState();
}

class _AnimalFormState extends ConsumerState<_AnimalForm> {
  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse ikinci hayvan eklenmez.
  final _requestId = const Uuid().v4();
  late final HerdAnimal? _old = widget.detail?.animal;
  late final String _oldBirth = switch (_old) {
    HerdAnimal(:final birthDate?, birthApproximate: false) => Fmt.date(birthDate),
    HerdAnimal(birthDate: _?) => _old.ageLabel(DateTime.now()),
    _ => '',
  };
  late final _tag = TextEditingController(text: _old?.tag ?? 'TR');
  late final _name = TextEditingController(text: _old?.name);
  late final _born = TextEditingController(text: _oldBirth);
  late final _milk = TextEditingController(text: _numberText(_old?.dailyMilk));
  late final _weight = TextEditingController(text: _numberText(_old?.weightKg));
  late final _notes = TextEditingController(text: _old?.notes);
  final _vaccine = TextEditingController();
  DateTime? _vaccineDate;
  late String _species = _old?.species ?? 'cattle';
  late String? _breed = _old?.breed;
  late bool _female = _old?.isFemale ?? true;
  late HerdGroup _group = _old?.group ?? HerdGroup.milking;
  late HerdStatus _status = _old?.status ?? HerdStatus.healthy;
  late DateTime? _expected = _old?.expectedBirth;
  late _Parent _mother = _parentOf('mother');
  late _Parent _father = _parentOf('father');
  late bool _more = _old != null;

  static String _numberText(double? v) => v == null || v == 0 ? '' : Fmt.number(v, decimals: 1);

  _Parent _parentOf(String key) {
    final parent = widget.detail?.pedigree[key];
    return (id: parent?.id, name: parent?.name ?? '');
  }

  @override
  void dispose() {
    for (final t in [_tag, _name, _born, _milk, _weight, _notes, _vaccine]) {
      t.dispose();
    }
    super.dispose();
  }

  void _setGender(bool female) => setState(() {
        _female = female;
        if (female) return;
        // Erkek hayvanda süt, gebelik ve dişi grupları olmaz.
        if (!_maleGroups.contains(_group)) _group = HerdGroup.fattening;
        if (!_maleStatuses.contains(_status)) _status = HerdStatus.healthy;
      });

  /// Sağlıklı işaretlenen hayvan gebe değildir; gebe inek kuruda ya da tedavide de olabilir.
  bool get _mayCalve => _female && _status != HerdStatus.healthy;

  static const _maleGroups = [HerdGroup.fattening, HerdGroup.calf, HerdGroup.other];
  static const _maleStatuses = [HerdStatus.healthy, HerdStatus.treatment];

  Future<HerdAnimal> _save() {
    final birth = _born.text.trim() == _oldBirth ? null : _birth(_born.text);
    return _write(
      ref,
      (r) => r.saveAnimal({
        if (_old == null) 'client_id': _requestId else 'id': _old.id,
        'ear_tag': Validators.normalizeEarTag(_tag.text),
        'name': _name.text.trim(),
        'species': _species,
        'breed': _breed,
        'gender': _female ? 'female' : 'male',
        if (birth != null) ...{'birth_date': dateOnly(birth.date), 'birth_approximate': birth.approximate},
        'group': _group.dbValue,
        'status': _status.dbValue,
        'daily_milk_liters': _female ? _number(_milk.text) : null,
        'expected_birth': _mayCalve ? dateOnly(_expected) : null,
        'weight_kg': _number(_weight.text),
        for (final (key, parent) in [('mother', _mother), ('father', _father)]) ...{
          '${key}_id': parent.id,
          '${key}_name': parent.id == null ? parent.name.trim() : null,
        },
        'notes': _notes.text.trim(),
        if (_vaccine.text.trim().isNotEmpty) 'last_vaccine': {'title': _vaccine.text.trim(), 'date': dateOnly(_vaccineDate)},
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final breeds = [for (final b in ref.watch(breedsProvider).value ?? const <Breed>[]) if (b.species == _species) b.name];
    return _FormDialog<HerdAnimal>(
      title: _old == null ? 'Hayvan Ekle' : 'Hayvanı Düzenle',
      subtitle: _old == null ? 'Sürü defterine yeni kayıt' : _old.displayName,
      icon: AppIcons.cow,
      onSave: _save,
      fields: [
        _Pair(
          _input('Küpe No', _tag, hint: 'TR25 0001 4610', validator: Validators.earTag),
          _input('İsim', _name, hint: 'Örneğin: Sarıkız', optional: true),
        ),
        _Pair(
          _choice('Tür', _species, ListingLabels.species.keys.toList(), (s) => ListingLabels.species[s]!, (s) => setState(() {
            _species = s;
            _breed = null;
          })),
          _choice<String?>('Irk', _breed, [null, ...breeds], (b) => b ?? 'Belirtilmedi', (b) => setState(() => _breed = b)),
        ),
        _Pair(
          _choice('Cinsiyet', _female, const [true, false], (f) => f ? 'Dişi' : 'Erkek', _setGender),
          _input('Doğum tarihi ya da yaş', _born, hint: '12.03.2023 ya da 3', optional: _old != null && _oldBirth.isEmpty, validator: (s) => _birth(s) == null ? 'Örneğin 12.03.2023, 3 yaş ya da 8 ay' : null),
        ),
        _Pair(
          _choice('Grup', _group, _female ? HerdGroup.values : _maleGroups, (g) => g.label, (g) => setState(() => _group = g)),
          _choice('Durum', _status, _female ? HerdStatus.values : _maleStatuses, (s) => s.label, (s) => setState(() => _status = s)),
        ),
        if (_mayCalve) _DateField('Beklenen doğum', _expected, (d) => _expected = d, first: DateTime(now.year, now.month - 1, now.day), last: DateTime(now.year, now.month + 12, now.day), optional: true),
        if (_old == null) _Pair(_input('Son aşı', _vaccine, hint: 'Şap', optional: true), ListenableBuilder(listenable: _vaccine, builder: (_, _) => _DateField('Aşı tarihi', _vaccineDate, (d) => _vaccineDate = d, optional: _vaccine.text.trim().isEmpty))),
        if (_female) _Pair(_input('Günlük süt', _milk, hint: '0', suffix: 'lt', number: true, optional: true), _input('Ağırlık', _weight, hint: '0', suffix: 'kg', number: true, optional: true)) else _input('Ağırlık', _weight, hint: '0', suffix: 'kg', number: true, optional: true),
        if (_more) ...[
          _Pair(
            _ParentField(label: 'Anne', value: _mother, female: true, exclude: _old?.id, onChanged: (p) => _mother = p),
            _ParentField(label: 'Baba', value: _father, female: false, exclude: _old?.id, onChanged: (p) => _father = p),
          ),
          _input('Not', _notes, lines: 2, optional: true),
        ] else
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => _more = true), icon: const Icon(AppIcons.add, size: 15), label: const Text('Anne, baba ve not ekle'))),
      ],
    );
  }
}

/// Yazdıkça sürüdeki hayvanları önerir; listede yoksa yazılan ad saklanır.
class _ParentField extends ConsumerWidget {
  const _ParentField({required this.label, required this.value, required this.female, required this.onChanged, this.exclude});

  final String label;
  final _Parent value;
  final bool female;
  final String? exclude;
  final ValueChanged<_Parent> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var typed = '';
    return _field(
      label,
      optional: true,
      Autocomplete<HerdAnimal>(
        initialValue: TextEditingValue(text: value.name),
        displayStringForOption: (a) => a.name == null ? a.tag : '${a.name} (${a.tag})',
        optionsBuilder: (input) async {
          final query = typed = input.text.trim();
          if (query.length < 2) return const [];
          await Future<void>.delayed(const Duration(milliseconds: 300));
          if (query != typed) return const [];
          try {
            final found = await ref.read(herdRepositoryProvider).animals(query: query);
            return found.items.where((a) => a.isFemale == female && a.id != exclude).take(6);
          } on AppFailure {
            return const []; // Öneri gelmese de ad elle yazılabilir.
          }
        },
        onSelected: (a) => onChanged((id: a.id, name: a.displayName)),
        fieldViewBuilder: (context, controller, focus, _) => TextFormField(
          controller: controller,
          focusNode: focus,
          onChanged: (text) => onChanged((id: null, name: text)),
          decoration: const InputDecoration(hintText: 'Adı ya da küpesi'),
        ),
      ),
    );
  }
}

/// [animal] verilirse o hayvana, verilmezse gruba ya da sürüye yazılabilecek türler.
List<HerdEventType> _typesFor(HerdAnimal? animal) => [
      for (final t in HerdEventType.values)
        if (animal == null ? t.forGroups || t == HerdEventType.other : animal.isFemale || !const {HerdEventType.insemination, HerdEventType.pregnancyCheck, HerdEventType.birth}.contains(t)) t,
    ];

/// Aşının adı yazılmalı; diğer türlerde başlık türün adıyla dolu gelir.
String _defaultTitle(HerdEventType type) => type == HerdEventType.vaccination || type == HerdEventType.other ? '' : type.label;

/// Hayvana işlem yazar; [task] verilirse o takvim işinin sonucu sorulur ve iş de tamamlanır.
Future<void> _addEvent(BuildContext context, HerdAnimal a, {HerdTask? task}) async {
  final type = await showDialog<HerdEventType>(context: context, barrierDismissible: false, builder: (_) => _EventForm(a, task: task));
  if (type != null && context.mounted) {
    showToast(context, type == HerdEventType.birth ? 'Doğum kaydedildi. Yavruyu “Hayvan Ekle” ile deftere yazabilirsin.' : 'İşlem ${a.displayName} geçmişine yazıldı.');
  }
}

/// Aşı, muayene, doğum gibi yapılmış bir işlem; kaydedilen türle kapanır.
class _EventForm extends ConsumerStatefulWidget {
  const _EventForm(this.animal, {this.task});

  final HerdAnimal animal;

  /// Tamamlanan takvim işi; tür ondan gelir.
  final HerdTask? task;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  /// Yeniden denemede aynı kalır; işlem geçmişe iki kez yazılmaz.
  final _requestId = const Uuid().v4();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _note = TextEditingController(text: widget.task?.note);
  final _weight = TextEditingController();
  late HerdEventType _type = widget.task?.type ?? HerdEventType.vaccination;
  DateTime? _date = DateTime.now();
  DateTime? _expected;
  bool _pregnant = true;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _setType(HerdEventType type) => setState(() {
        if (_title.text.trim() == _defaultTitle(_type)) _title.text = _defaultTitle(type);
        _type = type;
      });

  /// Sunucu 30 günden eski işlemi yalnızca geçmişe yazar; hayvanın bugünkü durumu değişmez.
  bool get _historyOnly {
    final now = DateTime.now();
    return _date?.isBefore(DateTime(now.year, now.month, now.day - 30)) ?? false;
  }

  Future<HerdEventType> _save() async {
    final check = _type == HerdEventType.pregnancyCheck;
    final weight = _type == HerdEventType.weighing ? _number(_weight.text) : null;
    // Sonuç ve ağırlık geçmişte de okunabilsin.
    final note = [if (check) _pregnant ? 'Gebe' : 'Gebe değil', if (weight != null) Fmt.weightKg(weight), if (_note.text.trim().isNotEmpty) _note.text.trim()].join(' • ');
    await _write(
      ref,
      (r) => r.addEvent(
        widget.animal.id,
        _type,
        title: _title.text.trim(),
        date: _date,
        note: note.isEmpty ? null : note,
        weightKg: weight,
        pregnant: check ? _pregnant : null,
        expectedBirth: check && _pregnant && !_historyOnly ? _expected : null,
        taskId: widget.task?.id,
        clientId: _requestId,
      ),
    );
    return _type;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final date = _DateField('Tarih', _date, (d) => setState(() => _date = d));
    return _FormDialog<HerdEventType>(
      title: widget.task == null ? 'İşlem Ekle' : 'İşi Tamamla',
      subtitle: widget.animal.displayName,
      icon: AppIcons.syringe,
      onSave: _save,
      fields: [
        if (widget.task == null) _Pair(_choice('İşlem', _type, _typesFor(widget.animal), (t) => t.label, _setType), date) else date,
        _input(_type == HerdEventType.vaccination ? 'Aşının adı' : 'Başlık', _title, hint: _type == HerdEventType.vaccination ? 'Şap' : null, validator: (s) => s.length < 2 ? 'En az 2 harf yaz' : null),
        if (_type == HerdEventType.weighing) _input('Ağırlık', _weight, suffix: 'kg', number: true),
        if (_type == HerdEventType.pregnancyCheck)
          _Pair(
            _choice('Sonuç', _pregnant, const [true, false], (p) => p ? 'Gebe' : 'Gebe değil', (p) => setState(() => _pregnant = p)),
            _pregnant && !_historyOnly ? _DateField('Beklenen doğum', _expected, (d) => _expected = d, first: now, last: DateTime(now.year, now.month + 12, now.day), optional: true) : const SizedBox.shrink(),
          ),
        if (_historyOnly && _type.updatesAnimal)
          Text('30 günden eski kayıt yalnızca geçmişe yazılır; hayvanın bugünkü bilgileri değişmez. Onları “Düzenle” ile değiştirebilirsin.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
        _input('Not', _note, lines: 2, optional: true),
      ],
    );
  }
}

Future<void> _addTask(BuildContext context, {DateTime? date, HerdAnimal? animal}) async {
  final due = await showDialog<DateTime>(context: context, barrierDismissible: false, builder: (_) => _TaskForm(date: date, animal: animal));
  // Hatırlatma sabah gider; bugünün işine artık gelmez.
  if (due != null && context.mounted) showToast(context, due.isAfter(DateTime.now()) ? 'Takvime eklendi. Günü yaklaşınca haber vereceğiz.' : 'Takvime eklendi.');
}

/// Takvime yapılacak iş ekler; işin günüyle kapanır.
class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({this.date, this.animal});

  final DateTime? date;

  /// İş yalnızca bu hayvana planlanır; boşsa gruba ya da bütün sürüye.
  final HerdAnimal? animal;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  static const _repeats = <int?, String>{null: 'Tekrarlanmaz', 30: 'Ayda bir', 90: '3 ayda bir', 180: '6 ayda bir', 365: 'Yılda bir'};

  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse iş iki kez eklenmez.
  final _requestId = const Uuid().v4();
  final _title = TextEditingController();
  final _note = TextEditingController();
  HerdEventType _type = HerdEventType.vaccination;
  HerdGroup? _group;
  int? _repeat;
  late DateTime? _date = widget.date;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _setType(HerdEventType type) => setState(() {
        if (_title.text.trim() == _defaultTitle(_type)) _title.text = _defaultTitle(type);
        _type = type;
      });

  Future<DateTime> _save() async {
    final note = _note.text.trim();
    await _write(ref, (r) => r.addTask(_type, title: _title.text.trim(), dueDate: _date!, group: _group, animalId: widget.animal?.id, repeatDays: _repeat, note: note.isEmpty ? null : note, clientId: _requestId));
    return _date!;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = _date;
    final animal = widget.animal;
    final repeat = _choice<int?>('Tekrar', _repeat, _repeats.keys.toList(), (d) => _repeats[d]!, (d) => setState(() => _repeat = d));
    return _FormDialog<DateTime>(
      title: animal == null ? 'İş Ekle' : 'İş Planla',
      subtitle: animal == null ? 'Aşı ve bakım takvimi' : animal.displayName,
      icon: AppIcons.calendar,
      onSave: _save,
      fields: [
        _input('Yapılacak iş', _title, hint: 'Şap aşısı', validator: (s) => s.length < 2 ? 'En az 2 harf yaz' : null),
        _Pair(
          _choice('Tür', _type, [for (final t in _typesFor(animal)) if (t != HerdEventType.illness) t], (t) => t.label, _setType), // Hastalık planlanmaz.
          _DateField('Tarih', day, (d) => _date = d, first: day != null && day.isBefore(now) ? day : DateTime(now.year, now.month, now.day), last: DateTime(now.year + 3)),
        ),
        if (animal == null) ...[
          _Pair(
            _choice<HerdGroup?>('Hangi hayvanlar', _group, const [null, ...HerdGroup.values], (g) => g == null ? 'Tüm sürü' : '${g.label} grubu', (g) => setState(() => _group = g)),
            repeat,
          ),
          Text('Doğum, gebelik kontrolü ya da tedavi gibi tek hayvanın işini, o hayvanın sayfasındaki “İş Planla” ile ekle.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
        ] else
          repeat,
        _input('Not', _note, lines: 2, optional: true),
      ],
    );
  }
}

/// [animal] verilirse o hayvanın, verilmezse sürünün günlük sütü.
Future<void> _enterMilk(BuildContext context, {HerdAnimal? animal, List<({DateTime day, double liters})> days = const [], Set<DateTime> summed = const {}}) async {
  final done = await showDialog<String>(context: context, barrierDismissible: false, builder: (_) => _MilkForm(animal: animal, days: days, summed: summed));
  if (done != null && context.mounted) showToast(context, done);
}

class _MilkForm extends ConsumerStatefulWidget {
  const _MilkForm({this.animal, this.days = const [], this.summed = const {}});

  final HerdAnimal? animal;

  /// Son 30 günün sürü sütü; seçilen günün toplamı yazılmışsa alan dolu gelir.
  final List<({DateTime day, double liters})> days;

  /// [days] içinde sürü toplamı yazılmamış, hayvan kayıtlarından toplanan günler.
  final Set<DateTime> summed;

  @override
  ConsumerState<_MilkForm> createState() => _MilkFormState();
}

class _MilkFormState extends ConsumerState<_MilkForm> {
  final _liters = TextEditingController();
  DateTime? _date = DateTime.now();
  String? _error;

  ({DateTime day, double liters})? get _day => widget.days.where((d) => DateUtils.isSameDay(d.day, _date)).firstOrNull;

  /// Hayvan kayıtlarından toplanan miktar; silinecek bir sürü kaydı yoktur.
  double? get _summed => widget.summed.contains(_day?.day) ? _day!.liters : null;

  double? get _recorded => _summed == null ? _day?.liters : null;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    _liters.dispose();
    super.dispose();
  }

  void _fill() => _liters.text = _recorded == null ? '' : Fmt.number(_recorded!, decimals: 1);

  Future<String> _save() async {
    await _write(ref, (r) => r.recordMilk(_number(_liters.text), day: _date, animalId: widget.animal?.id));
    return 'Süt kaydı yazıldı.';
  }

  Future<void> _remove() async {
    setState(() => _error = null);
    try {
      await _write(ref, (r) => r.recordMilk(null, day: _date));
      if (mounted) Navigator.of(context).pop('Süt kaydı silindi.');
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => _FormDialog<String>(
        title: 'Süt Gir',
        subtitle: widget.animal == null ? 'Sürünün günlük toplamı' : widget.animal!.displayName,
        icon: AppIcons.dairy,
        onSave: _save,
        fields: [
          _Pair(
            _DateField('Gün', _date, (d) => setState(() {
              _date = d;
              _error = null;
              _fill();
            }), first: DateTime.now().subtract(const Duration(days: 720))),
            _input('Süt miktarı', _liters, suffix: 'lt', number: true),
          ),
          Text(
            _summed == null ? 'Aynı güne yeniden yazarsan kayıt güncellenir.' : 'Bu gün hayvanlara tek tek yazılan süt ${Fmt.number(_summed!, decimals: 1)} litre. Sürünün toplamını yazarsan o geçerli olur.',
            style: context.tt.caption.copyWith(color: context.c.textMuted),
          ),
          if (_recorded != null) Align(alignment: Alignment.centerLeft, child: ActionButton(label: 'Bu günün kaydını sil', icon: AppIcons.trash, outlined: true, onPressed: _remove)),
          if (_error != null) Callout(title: 'Silinemedi', text: _error!, icon: AppIcons.warning, tone: Tone.danger),
        ],
      );
}

/// Satış, kesim, ölüm ya da devir: hayvan listeden çıkar, geçmişi saklanır.
class _ExitForm extends ConsumerStatefulWidget {
  const _ExitForm(this.animal);

  final HerdAnimal animal;

  @override
  ConsumerState<_ExitForm> createState() => _ExitFormState();
}

class _ExitFormState extends ConsumerState<_ExitForm> {
  final _amount = TextEditingController();
  HerdExit _type = HerdExit.sold;
  DateTime? _date = DateTime.now();

  bool get _paid => _type == HerdExit.sold || _type == HerdExit.slaughtered;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    await _write(ref, (r) => r.exit(widget.animal.id, _type, date: _date, amount: _paid ? _number(_amount.text) : null));
    return true;
  }

  @override
  Widget build(BuildContext context) => _FormDialog<bool>(
        title: 'Sürüden Çıkar',
        subtitle: widget.animal.displayName,
        icon: AppIcons.signOut,
        submit: 'Sürüden Çıkar',
        onSave: _save,
        fields: [
          _Pair(
            _choice('Neden', _type, HerdExit.values, (t) => t.label, (t) => setState(() => _type = t)),
            _DateField('Tarih', _date, (d) => _date = d),
          ),
          if (_paid) ...[
            _input('Satış tutarı', _amount, suffix: 'TL', number: true, optional: true),
            Text('Tutar yazarsan gelirlerine hayvan satışı olarak eklenir.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
          ],
        ],
      );
}

/// Gelir ya da gider kaydı; kaydın günüyle kapanır.
class _MoneyForm extends ConsumerStatefulWidget {
  const _MoneyForm();

  @override
  ConsumerState<_MoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends ConsumerState<_MoneyForm> {
  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse tutar iki kez yazılmaz.
  final _requestId = const Uuid().v4();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  HerdFinanceCategory _category = HerdFinanceCategory.feed;
  DateTime? _date = DateTime.now();

  static List<HerdFinanceCategory> _options({required bool income}) => [for (final c in HerdFinanceCategory.values) if (c.isIncome == income) c];

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<DateTime> _save() async {
    final note = _note.text.trim();
    await _write(ref, (r) => r.addFinance(_category, _number(_amount.text)!, date: _date, note: note.isEmpty ? null : note, clientId: _requestId));
    return _date!;
  }

  @override
  Widget build(BuildContext context) => _FormDialog<DateTime>(
        title: 'Gelir / Gider Ekle',
        icon: AppIcons.receipt,
        onSave: _save,
        fields: [
          PillTabs(expand: true, labels: const ['Gider', 'Gelir'], index: _category.isIncome ? 1 : 0, onChanged: (i) => setState(() => _category = _options(income: i == 1).first)),
          _choice('Kalem', _category, _options(income: _category.isIncome), (c) => c.label, (c) => setState(() => _category = c)),
          _Pair(
            _input('Tutar', _amount, suffix: 'TL', number: true, validator: (s) => _number(s) == 0 ? 'Tutar sıfırdan büyük olmalı' : null),
            _DateField('Tarih', _date, (d) => _date = d),
          ),
          _input('Not', _note, optional: true),
        ],
      );
}

// ───────────────────────────────────────────────────────────── Rapor

/// PDF raporunun ekrandaki kâğıt görünümü.
class _ReportPreview extends StatelessWidget {
  const _ReportPreview({required this.animals, required this.owner, required this.place, required this.date});

  final List<HerdAnimal> animals;
  final String owner;
  final String place;
  final String date;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF17221B);
    const muted = Color(0xFF5E6B62);
    const green = Color(0xFF145C38);
    final tt = context.tt;
    final milk = animals.fold<double>(0, (s, a) => s + a.dailyMilk);
    Widget box(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(color: Color(0xFFE8F3EC), borderRadius: ThRadius.brSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: tt.title.copyWith(color: green))),
                Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: muted, fontSize: 11)),
              ],
            ),
          ),
        );
    Widget cell(String s, int flex, {bool head = false}) => Expanded(flex: flex, child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: head ? Colors.white : ink, fontSize: 11.5, fontWeight: head ? FontWeight.w700 : FontWeight.w500)));
    return Container(
      padding: EdgeInsets.all(context.isMobile ? 16 : 26),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: ThRadius.brSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 26, color: green)),
          const SizedBox(height: 14),
          Text('Çiftlik Raporu', style: tt.h2.copyWith(color: ink)),
          Text([owner, place, date].where((s) => s.isNotEmpty).join('  •  '), style: tt.caption.copyWith(color: muted)),
          const SizedBox(height: 16),
          Row(children: [box('${animals.length}', 'Listelenen'), const SizedBox(width: 8), box('${milkText(milk)} lt', 'Günlük süt'), const SizedBox(width: 8), box('${animals.where((a) => a.isPregnant).length}', 'Gebe')]),
          const SizedBox(height: 16),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), color: green, child: Row(children: [cell('Küpe No', 4, head: true), cell('İsim', 3, head: true), if (!context.isMobile) ...[cell('Irk', 3, head: true), cell('Grup', 2, head: true)], cell('Durum', 3, head: true)])),
          for (final a in animals.take(8))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE2E7E3)))),
              child: Row(children: [cell(a.tag, 4), cell(a.name ?? Fmt.dash, 3), if (!context.isMobile) ...[cell(a.breedLabel, 3), cell(a.group.label, 2)], cell(a.status.label, 3)]),
            ),
          if (animals.length > 8) Padding(padding: const EdgeInsets.only(top: 10), child: Text('+${animals.length - 8} hayvan daha dosyada', style: tt.caption.copyWith(color: muted))),
        ],
      ),
    );
  }
}

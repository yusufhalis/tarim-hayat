import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_state.dart';
import '../app/herd_report.dart';
import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/form_dialog.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'dashboard.dart' show TaskRow;
import 'markets.dart' show MonthGrid, foldTr;

/// Hayvan sağlık ve dijital sürü kayıt sistemi.
class HerdPage extends ConsumerStatefulWidget {
  const HerdPage({super.key});

  @override
  ConsumerState<HerdPage> createState() => _HerdPageState();
}

class _HerdPageState extends ConsumerState<HerdPage> {
  int _tab = 0;
  String _q = '';
  String? _group;
  int _selected = 0;

  String get _date {
    final n = DateTime.now();
    return '${'${n.day}'.padLeft(2, '0')}.${'${n.month}'.padLeft(2, '0')}.${n.year}';
  }

  Future<void> _addAnimal() async {
    final v = await showFormDialog(
      context,
      title: 'Hayvan Ekle',
      subtitle: 'Sürü defterine yeni kayıt',
      icon: AppIcons.cow,
      submit: 'Kaydet',
      fields: [
        FieldSpec(
          'tag',
          'Küpe No',
          initial: 'TR25 0001 ',
          hint: 'TR25 0001 4610',
          half: true,
          validator: (s) {
            final t = s.toUpperCase().replaceAll(RegExp(r'\s+'), '');
            if (!RegExp(r'^TR\d{10}$').hasMatch(t)) {
              return 'TR ve 10 rakam olmalı';
            }
            return allAnimals.any((a) => a.tag.replaceAll(' ', '') == t) ? 'Bu küpe zaten kayıtlı' : null;
          },
        ),
        const FieldSpec('name', 'İsim', hint: 'Örneğin: Sarıkız', half: true),
        const FieldSpec('breed', 'Irk', options: ['Simental', 'Holstein', 'Montofon', 'Angus', 'Diğer'], half: true),
        const FieldSpec('gender', 'Cinsiyet', options: ['Dişi', 'Erkek'], half: true),
        FieldSpec('age', 'Yaş', hint: '3', suffix: 'yaş', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.allow(RegExp('[0-9,]'))], half: true),
        const FieldSpec('group', 'Grup', options: ['Sağmal', 'Kuru', 'Düve', 'Besi', 'Buzağı'], half: true),
        FieldSpec('milk', 'Günlük süt', hint: '0', suffix: 'lt', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.allow(RegExp('[0-9,]'))], required: false, half: true),
        const FieldSpec('status', 'Durum', options: ['Sağlıklı', 'Gebe', 'Kuruda', 'Tedavide'], half: true),
        const FieldSpec('vaccine', 'Son aşı', hint: 'Şap • 12.11.2026', required: false),
      ],
    );
    if (v == null || !mounted) {
      return;
    }
    final d = v['tag']!.toUpperCase().replaceAll(RegExp(r'\s+'), '');
    setState(() {
      sessionAnimals.insert(
        0,
        HerdAnimal('${d.substring(0, 4)} ${d.substring(4, 8)} ${d.substring(8)}', v['name']!, v['breed']!, v['gender']!, '${v['age']} yaş', v['group']!, double.tryParse(v['milk']!.replaceAll(',', '.')) ?? 0, v['vaccine']!.isEmpty ? 'Kayıt yok' : v['vaccine']!, v['status']!),
      );
      _tab = 1;
      _group = null;
      _selected = 0;
    });
    showToast(context, '${v['name']} sürü listene eklendi.');
  }

  Future<void> _excel() async {
    await downloadBytes('tarimhayat-suru.xlsx', xlsxMime, buildHerdXlsx(allAnimals));
    if (mounted) {
      showToast(context, 'Excel dosyası indiriliyor.', icon: AppIcons.xls);
    }
  }

  Future<void> _pdf() async {
    final p = ref.read(profileProvider);
    final bytes = await buildHerdPdf(allAnimals, owner: p.name, place: p.place, date: _date);
    await downloadBytes('tarimhayat-ciftlik-raporu.pdf', 'application/pdf', bytes);
    if (mounted) {
      showToast(context, 'PDF raporu indiriliyor.', icon: AppIcons.pdf);
    }
  }

  void _report() => showDialog<void>(
        context: context,
        builder: (context) {
          final p = ref.read(profileProvider);
          return AppDialog(
            title: 'Çiftlik Raporu',
            subtitle: 'İndirmeden önce göz at',
            icon: AppIcons.pdf,
            width: 640,
            actions: [
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  _excel();
                },
                icon: const Icon(AppIcons.xls, size: 18),
                label: const Text('Excel İndir'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  _pdf();
                },
                icon: const Icon(AppIcons.download, size: 18),
                label: const Text('PDF İndir'),
              ),
            ],
            child: _ReportPreview(animals: allAnimals, owner: p.name, place: p.place, date: _date),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final body = switch (_tab) {
      0 => _overview(context),
      1 => _table(context),
      2 => _calendar(context),
      _ => _finance(context),
    };
    return PageBody(
      children: [
        PageHeader(
          title: 'Sürü Yönetimi',
          subtitle: 'Hayvan sağlık ve kayıt modülü',
          icon: AppIcons.herd,
          actions: [
            OutlinedButton.icon(onPressed: _report, icon: const Icon(AppIcons.pdf, size: 18), label: const Text('PDF Rapor')),
            OutlinedButton.icon(onPressed: _excel, icon: const Icon(AppIcons.xls, size: 18), label: const Text('Excel')),
            FilledButton.icon(onPressed: _addAnimal, icon: const Icon(AppIcons.add, size: 16), label: const Text('Hayvan Ekle')),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PillTabs(labels: const ['Genel Bakış', 'Hayvanlar', 'Aşı Takvimi', 'Gelir-Gider'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        const SizedBox(height: 22),
        AnimatedSwitcher(duration: ThMotion.base, child: KeyedSubtree(key: ValueKey<int>(_tab), child: body)),
      ],
    );
  }

  Widget _twoCol(Widget a, Widget b, {int fa = 3, int fb = 2}) => context.isDesktop
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: fa, child: a), const SizedBox(width: 18), Expanded(flex: fb, child: b)])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 18), b]);

  Widget _overview(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    const modules = <(IconData, String, String)>[
      (AppIcons.syringe, 'Aşı Takvimi', '3 yaklaşan aşı'),
      (AppIcons.birth, 'Doğum Bilgisi', '2 gebe, 1 yakın doğum'),
      (AppIcons.illness, 'Hastalık Geçmişi', '1 hayvan tedavide'),
      (AppIcons.dairy, 'Süt Verimi', 'Bugün 712 litre'),
      (AppIcons.tree, 'Soy Bilgisi', '38 hayvanın soyu kayıtlı'),
      (AppIcons.receipt, 'Gider Takibi', 'Bu ay 331 bin TL'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            StatTile(label: 'Toplam hayvan', value: '${42 + sessionAnimals.length}', icon: AppIcons.cow, delta: 5.0),
            const StatTile(label: 'Bugünkü süt', value: '712 lt', icon: AppIcons.dairy, delta: 4.2, tone: Tone.sky),
            const StatTile(label: 'Gebe hayvan', value: '7', icon: AppIcons.birth, tone: Tone.gold),
            const StatTile(label: 'Aylık net kâr', value: '197 bin TL', icon: AppIcons.wallet, delta: 6.8, tone: Tone.success),
          ],
        ),
        const SizedBox(height: 18),
        _twoCol(
          Panel(
            title: 'Süt verimi — son 30 gün (litre)',
            icon: AppIcons.market,
            trailing: const DeltaBadge(4.2),
            child: LineAreaChart(values: milkYield30, height: 270, labels: [for (var i = 1; i <= 30; i++) '$i']),
          ),
          Panel(title: 'Yaklaşan işler', icon: AppIcons.calendar, child: Column(children: [for (final t in vaccineTasks) TaskRow(t)])),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 300,
          maxColumns: 3,
          gap: 14,
          children: [
            for (var i = 0; i < modules.length; i++)
              HoverCard(
                onTap: () => setState(() => _tab = i == 0 ? 2 : (i == 5 ? 3 : 1)),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(width: 46, height: 46, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm), child: Icon(modules[i].$1, color: c.brandText, size: 23)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text(modules[i].$2, style: tt.title.copyWith(color: c.textStrong)), Text(modules[i].$3, style: tt.bodySm.copyWith(color: c.textSecondary))],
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

  Tone _statusTone(String s) => switch (s) { 'Gebe' => Tone.gold, 'Tedavide' => Tone.danger, 'Kuruda' => Tone.sky, _ => Tone.success };

  Widget _table(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final q = foldTr(_q);
    final rows = [
      for (final (i, a) in allAnimals.indexed)
        if ((_group == null || a.group == _group) && (q.isEmpty || foldTr('${a.tag} ${a.name} ${a.breed}').contains(q))) (i, a),
    ];
    final sel = allAnimals[_selected];
    final isNew = sessionAnimals.contains(sel);
    final table = Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(onChanged: (v) => setState(() => _q = v), decoration: InputDecoration(hintText: 'Küpe no, isim veya ırk ara', prefixIcon: Icon(AppIcons.search, size: 19, color: c.textMuted))),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final g in [null, 'Sağmal', 'Kuru', 'Düve', 'Besi', 'Buzağı']) Padding(padding: const EdgeInsets.only(right: 8), child: ChoicePill(label: g ?? 'Tümü', selected: _group == g, onTap: () => setState(() => _group = g))),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  showCheckboxColumn: false,
                  horizontalMargin: 16,
                  columnSpacing: 22,
                  columns: [for (final h in ['Küpe No', 'İsim', 'Irk', 'Yaş', 'Grup', 'Süt (lt)', 'Durum']) DataColumn(label: Text(h))],
                  rows: [
                    for (final (i, a) in rows)
                      DataRow(
                        selected: i == _selected,
                        onSelectChanged: (_) => setState(() => _selected = i),
                        cells: [
                          DataCell(Text(a.tag, style: tt.numeric.copyWith(fontSize: 13))),
                          DataCell(Text(a.name, style: tt.label.copyWith(color: c.textStrong))),
                          DataCell(Text(a.breed)),
                          DataCell(Text(a.age)),
                          DataCell(Text(a.group)),
                          DataCell(Text(a.milk == 0 ? '—' : a.milk.toStringAsFixed(1).replaceAll('.', ','))),
                          DataCell(AppBadge(a.status, tone: _statusTone(a.status))),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final milk = sel.milk;
    final detail = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InitialsAvatar(sel.name, size: 54),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(sel.name, style: tt.h3), Text('${sel.breed} • ${sel.gender} • ${sel.age}', style: tt.bodySm.copyWith(color: c.textSecondary))])),
                  AppBadge(sel.status, tone: _statusTone(sel.status)),
                ],
              ),
              const SizedBox(height: 14),
              _kv(context, 'Küpe No', sel.tag),
              _kv(context, 'Grup', sel.group),
              _kv(context, 'Son aşı', sel.lastVaccine),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (sel.milk > 0) ...[
          Panel(
            title: 'Laktasyon eğrisi (lt/gün)',
            icon: AppIcons.dairy,
            child: LineAreaChart(key: ValueKey<String>(sel.tag), height: 180, values: [for (final k in [0.62, 0.86, 1.08, 1.16, 1.12, 1.07, 1.02, 1.0, 0.95, 0.88]) milk * k], labels: const ['1. ay', '2', '3', '4', '5', '6', '7', '8', '9', '10']),
          ),
          const SizedBox(height: 14),
        ],
        if (isNew) const Callout(title: 'Soy bilgisi yok', text: 'Yeni eklenen hayvan için anne ve baba kaydı henüz girilmedi.', icon: AppIcons.tree) else Panel(title: 'Soy ağacı', icon: AppIcons.tree, child: _Pedigree(sel)),
      ],
    );
    return _twoCol(table, detail, fa: 5, fb: 3);
  }

  Widget _kv(BuildContext context, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [SizedBox(width: 84, child: Text(k, style: context.tt.bodySm.copyWith(color: context.c.textMuted))), Expanded(child: Text(v, style: context.tt.label.copyWith(color: context.c.text)))]),
      );

  Widget _calendar(BuildContext context) => _twoCol(
        const Panel(
          title: 'Aylık takvim',
          icon: AppIcons.calendar,
          child: MonthGrid(year: 2026, month: 12, today: 24, events: {3: Tone.success, 11: Tone.success, 18: Tone.success, 26: Tone.danger, 29: Tone.gold}),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Panel(title: 'Yaklaşan', icon: AppIcons.syringe, child: Column(children: [for (final t in vaccineTasks) TaskRow(t)])),
            const SizedBox(height: 14),
            const Callout(title: 'Şap aşısı 2 gün sonra', text: 'Sağmal gruptaki 18 baş için veteriner randevusu oluşturabilirsin.', icon: AppIcons.warning, tone: Tone.danger),
          ],
        ),
      );

  Widget _finance(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          Panel(
            title: 'Aylık gelir ve gider (bin TL)',
            icon: AppIcons.chartBar,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 16, children: [LegendDot('Gelir', c.brandText), LegendDot('Gider', c.gold)]),
                const SizedBox(height: 12),
                const DualBarChart(a: monthlyIncome, b: monthlyExpense, labels: monthNames, height: 270),
              ],
            ),
          ),
          Panel(
            title: 'Gider dağılımı',
            icon: AppIcons.chartPie,
            child: DonutChart(
              centerLabel: 'Bu ay',
              centerValue: '331 bin',
              segments: [
                DonutSegment('Yem', 198, c.brandText),
                DonutSegment('İşçilik', 62, c.gold),
                DonutSegment('Veteriner ve ilaç', 36, c.sky),
                DonutSegment('Enerji', 22, c.warning),
                DonutSegment('Diğer', 13, c.textMuted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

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
    final milk = animals.fold<double>(0, (s, a) => s + a.milk);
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
          Text('$owner  •  $place  •  $date', style: tt.caption.copyWith(color: muted)),
          const SizedBox(height: 16),
          Row(children: [box('${animals.length}', 'Listelenen'), const SizedBox(width: 8), box('${milk.toStringAsFixed(1).replaceAll('.', ',')} lt', 'Günlük süt'), const SizedBox(width: 8), box('${animals.where((a) => a.status == 'Gebe').length}', 'Gebe')]),
          const SizedBox(height: 16),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), color: green, child: Row(children: [cell('Küpe No', 4, head: true), cell('İsim', 3, head: true), if (!context.isMobile) ...[cell('Irk', 3, head: true), cell('Grup', 2, head: true)], cell('Durum', 3, head: true)])),
          for (final a in animals.take(8))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE2E7E3)))),
              child: Row(children: [cell(a.tag, 4), cell(a.name, 3), if (!context.isMobile) ...[cell(a.breed, 3), cell(a.group, 2)], cell(a.status, 3)]),
            ),
          if (animals.length > 8) Padding(padding: const EdgeInsets.only(top: 10), child: Text('+${animals.length - 8} hayvan daha dosyada', style: tt.caption.copyWith(color: muted))),
        ],
      ),
    );
  }
}

class _Pedigree extends StatelessWidget {
  const _Pedigree(this.animal);

  final HerdAnimal animal;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget node(String role, String name, {bool main = false}) => Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(color: main ? c.brandSoft : c.fill, borderRadius: ThRadius.brSm, border: Border.all(color: main ? c.brandText : c.border)),
          child: Column(
            children: [Text(role, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11)), Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.labelSm.copyWith(color: main ? c.brandText : c.text))],
          ),
        );
    Widget line() => Container(width: 2, height: 14, color: c.border);
    return Column(
      children: [
        node('Hayvan', animal.name, main: true),
        line(),
        Row(children: [Expanded(child: node('Anne', 'Nazlı')), const SizedBox(width: 10), Expanded(child: node('Baba', 'Boğa 214'))]),
        Row(children: [Expanded(child: Center(child: line())), const SizedBox(width: 10), Expanded(child: Center(child: line()))]),
        Row(
          children: [
            for (final (i, n) in ['Pamuk', 'Boğa 98', 'Elmas', 'Boğa 77'].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: node(i.isEven ? 'Nine' : 'Dede', n)),
            ],
          ],
        ),
      ],
    );
  }
}

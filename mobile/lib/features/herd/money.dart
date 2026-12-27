import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart' show NextPage, mergePages;
import 'fields.dart';

/// Ayın net sonucu; altında birbirine oranlı gelir ve gider çubukları.
class MonthResult extends StatelessWidget {
  const MonthResult({super.key, required this.income, required this.expense, this.delta});

  final double income;
  final double expense;

  /// Geçen aya göre değişim (%).
  final double? delta;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final net = income - expense;
    final most = income > expense ? income : expense;
    Widget line(String label, double value, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: tt.bodySm.copyWith(color: c.textSecondary)),
            ),
            Text(Fmt.price(value), style: tt.label.copyWith(color: c.text)),
          ],
        ),
        const SizedBox(height: 5),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: ThRadius.brPill,
            child: LinearProgressIndicator(
              value: most == 0 ? 0 : value / most,
              minHeight: 8,
              color: color,
              backgroundColor: c.fill,
            ),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(net < 0 ? 'Net zarar' : 'Net kâr', style: tt.bodySm.copyWith(color: c.textSecondary)),
        Row(
          children: [
            Expanded(
              child: FitText(
                Fmt.price(net.abs()),
                maxWidth: 320,
                style: tt.h2.copyWith(color: net < 0 ? c.danger : c.brandText),
              ),
            ),
            if (delta != null) ...[const SizedBox(width: 10), DeltaBadge(delta!)],
          ],
        ),
        const SizedBox(height: 14),
        line('Gelir', income, c.brandText),
        const SizedBox(height: 12),
        line('Gider', expense, c.gold),
      ],
    );
  }
}

/// Gelir-Gider sekmesi: ayın kayıtları ve grafikler (sliver).
class MoneyTab extends ConsumerStatefulWidget {
  const MoneyTab({super.key, required this.month, required this.onMonth});

  /// Gösterilen ayın ilk günü; yeni kayıt eklenince o aya geçilsin diye üstte tutulur.
  final DateTime month;
  final ValueChanged<DateTime> onMonth;

  @override
  ConsumerState<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends ConsumerState<MoneyTab> {
  int _part = 0;
  int _pages = 1;

  @override
  void didUpdateWidget(MoneyTab old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) {
      _part = 0;
      _pages = 1;
    }
  }

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 14),
        sliver: SliverToBoxAdapter(
          child: PillTabs(
            labels: const ['Kayıtlar', 'Grafikler'],
            index: _part,
            onChanged: (i) => setState(() => _part = i),
          ),
        ),
      ),
      if (_part == 0) ..._entries(context) else const _Charts(),
    ],
  );

  List<Widget> _entries(BuildContext context) {
    final c = context.c;
    final month = widget.month;
    final now = DateTime.now();
    final overview = ref.watch(herdOverviewProvider).value;
    final total = overview?.months.where((m) => m.month == month).firstOrNull;
    final current = DateUtils.isSameMonth(month, now);
    ({DateTime month, int page}) query(int page) => (month: month, page: page);
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(herdFinanceProvider(query(p)))];
    final (:items, :more) = mergePages(pages, (e) => e.id);
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: kGutter),
        sliver: SliverToBoxAdapter(
          child: Panel(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(Fmt.monthYear(month), style: context.tt.title.copyWith(color: c.textStrong)),
                    ),
                    IconButton(
                      tooltip: 'Önceki ay',
                      onPressed: () => widget.onMonth(DateTime(month.year, month.month - 1)),
                      icon: const Icon(AppIcons.left, size: 18),
                    ),
                    IconButton(
                      tooltip: 'Sonraki ay',
                      onPressed: current ? null : () => widget.onMonth(DateTime(month.year, month.month + 1)),
                      icon: const Icon(AppIcons.right, size: 18),
                    ),
                  ],
                ),
                if (total != null && (total.income > 0 || total.expense > 0))
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 10),
                    child: MonthResult(
                      income: total.income,
                      expense: total.expense,
                      delta: current ? overview!.netDeltaPct : null,
                    ),
                  ),
                if (pages.first.value?.items.isEmpty ?? false)
                  const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: EmptyState(
                      compact: true,
                      title: 'Bu ay kayıt yok',
                      text: 'Süt satışı, yem, veteriner gibi kalemleri yazdıkça kârını burada görürsün.',
                      icon: AppIcons.receipt,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      if (!pages.first.hasValue)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
          sliver: SliverToBoxAdapter(
            child: Panel(
              child: AsyncBody(
                pages.first,
                compact: true,
                onRetry: () => ref
                  ..invalidate(herdFinanceProvider(query(1)))
                  ..invalidate(herdOverviewProvider),
                loading: const SkeletonRows(count: 4),
                builder: (_) => const SizedBox.shrink(),
              ),
            ),
          ),
        )
      else if (items.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
          sliver: DecoratedSliver(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: ThRadius.brLg,
              border: Border.all(color: c.border),
              boxShadow: c.shadowSm,
            ),
            sliver: SliverList.separated(
              itemCount: items.length + (more || !pages.last.hasValue ? 1 : 0),
              separatorBuilder: (_, _) => Divider(height: 1, indent: 68, color: c.borderSoft),
              itemBuilder: (context, i) => i < items.length
                  ? _EntryRow(items[i], key: ValueKey(items[i].id))
                  : NextPage(
                      key: ValueKey((month, _pages)),
                      page: pages.last,
                      onNeeded: () => setState(() => _pages++),
                      onRetry: () => ref.invalidate(herdFinanceProvider(query(_pages))),
                    ),
            ),
          ),
        ),
    ];
  }
}

class _EntryRow extends ConsumerWidget {
  const _EntryRow(this.entry, {super.key});

  final HerdFinanceEntry entry;

  static IconData _icon(HerdFinanceCategory category) => switch (category) {
    HerdFinanceCategory.feed => AppIcons.feed,
    HerdFinanceCategory.labor => AppIcons.shepherd,
    HerdFinanceCategory.vet => AppIcons.vet,
    HerdFinanceCategory.energy => AppIcons.bolt,
    HerdFinanceCategory.otherExpense => AppIcons.receipt,
    HerdFinanceCategory.milkSale => AppIcons.dairy,
    HerdFinanceCategory.animalSale => AppIcons.cow,
    HerdFinanceCategory.subsidy => AppIcons.handCoins,
    HerdFinanceCategory.otherIncome => AppIcons.coins,
  };

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: 'Kayıt silinsin mi?',
      text: 'Bu işlem geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (sure && context.mounted) await runAction(context, () => writeHerd(ref, (r) => r.deleteFinance(entry.id)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final income = entry.category.isIncome;
    final amount = '${income ? '+' : '-'}${Fmt.price(entry.amount)}';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: ThRadius.brLg,
        onTap: () => showActions(
          context,
          title: '${entry.category.label}  $amount',
          subtitle: [Fmt.dateLongWithDay(entry.date), ?entry.note].join('\n'),
          actions: [SheetAction('Kaydı Sil', AppIcons.trash, () => _delete(context, ref), danger: true)],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              IconBox(_icon(entry.category), tone: income ? Tone.success : Tone.gold, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(entry.category.label, style: tt.label.copyWith(color: c.textStrong)),
                        ),
                        const SizedBox(width: 10),
                        Text(amount, style: tt.label.copyWith(color: income ? c.success : c.text)),
                      ],
                    ),
                    Text(
                      [Fmt.date(entry.date), ?entry.note].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Son 12 ayın karşılaştırması ve bu ayın gider dağılımı (sliver).
class _Charts extends ConsumerWidget {
  const _Charts();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: kGutter),
    sliver: SliverToBoxAdapter(
      child: AsyncBody(
        ref.watch(herdOverviewProvider),
        onRetry: () => ref.invalidate(herdOverviewProvider),
        loading: const Shimmer(
          child: Column(
            spacing: 16,
            children: [SkeletonBox(height: 320, radius: 18), SkeletonBox(height: 340, radius: 18)],
          ),
        ),
        builder: (o) => _content(context, o),
      ),
    ),
  );

  Widget _content(BuildContext context, HerdOverview o) {
    final c = context.c;
    final income = [for (final m in o.months) m.income / 1000];
    final expense = [for (final m in o.months) m.expense / 1000];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Panel(
          title: 'Aylık gelir ve gider (bin TL)',
          icon: AppIcons.chartBar,
          child: [...income, ...expense].every((v) => v == 0)
              ? const EmptyState(
                  compact: true,
                  title: 'Son 12 ayda kayıt yok',
                  text: 'Gelir ve giderlerini yazdıkça ayların karşılaştırması burada çizilir.',
                  icon: AppIcons.chartBar,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(spacing: 16, children: [LegendDot('Gelir', c.brandText), LegendDot('Gider', c.gold)]),
                    const SizedBox(height: 12),
                    DualBarChart(
                      a: income,
                      b: expense,
                      labels: [for (final m in o.months) Fmt.monthsShort[m.month.month - 1]],
                      height: 220,
                    ),
                  ],
                ),
        ),
        Panel(
          title: 'Gider dağılımı',
          icon: AppIcons.chartPie,
          child: o.expense == 0
              ? const EmptyState(
                  compact: true,
                  title: 'Bu ay gider yok',
                  text: 'Yem, işçilik ve veteriner giderlerini yazdıkça dağılımı burada görünür.',
                  icon: AppIcons.chartPie,
                )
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
      ],
    );
  }
}

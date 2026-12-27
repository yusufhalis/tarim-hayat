import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/photos.dart';
import '../../kit/kit.dart';
import 'animals.dart';
import 'calendar.dart';
import 'entries.dart';
import 'fields.dart';
import 'money.dart';
import 'report.dart';

/// 30 gün içinde beklenen (ve bir haftaya kadar geciken) doğumlar; sunucunun "yakın doğum"
/// sayısıyla aynı aralık.
final herdBirthsProvider = FutureProvider.autoDispose<List<HerdBirth>>((ref) async {
  ref
    ..watch(herdRevisionProvider)
    ..watch(currentUserIdProvider);
  final today = herdToday();
  final found = await ref
      .watch(herdRepositoryProvider)
      .calendar(DateTime(today.year, today.month, today.day - 7), DateTime(today.year, today.month, today.day + 30));
  return found.births;
});

/// Özet sekmesi: bugün bakılacak her şey (sliver).
class OverviewTab extends ConsumerWidget {
  const OverviewTab({super.key, required this.onAnimals, required this.onCalendar, required this.onMoney});

  /// Hayvanlar sekmesini süzülmüş açar.
  final ValueChanged<HerdView> onAnimals;
  final VoidCallback onCalendar;
  final VoidCallback onMoney;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
    sliver: SliverToBoxAdapter(
      child: AsyncBody(
        ref.watch(herdOverviewProvider),
        onRetry: () => ref.invalidate(herdOverviewProvider),
        loading: const _Skeleton(),
        builder: (o) => o.isEmpty ? const _Start() : _content(context, o),
      ),
    ),
  );

  Widget _content(BuildContext context, HerdOverview o) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      TileGrid(
        columns: 3,
        gap: 10,
        children: [
          StatTile(
            label: 'Hayvan',
            value: Fmt.count(o.animalCount),
            icon: AppIcons.cow,
            delta: o.animalDeltaPct,
            onTap: () => onAnimals(HerdView.all),
          ),
          StatTile(
            label: 'Gebe',
            value: Fmt.count(o.pregnantCount),
            icon: AppIcons.birth,
            tone: o.pregnantCount == 0 ? Tone.neutral : Tone.gold,
            onTap: () => onAnimals(HerdView.pregnant),
          ),
          StatTile(
            label: 'Tedavide',
            value: Fmt.count(o.treatmentCount),
            icon: AppIcons.firstAid,
            tone: o.treatmentCount == 0 ? Tone.neutral : Tone.danger,
            onTap: () => onAnimals(HerdView.treatment),
          ),
        ],
      ),
      _Milk(o),
      _Tasks(o.tasks, onAll: onCalendar),
      if (o.nearBirthCount > 0) _Births(onAll: () => onAnimals(HerdView.pregnant)),
      _Month(o, onTap: onMoney),
      MenuGroup(
        children: [
          MenuTile(
            icon: AppIcons.syringe,
            title: 'Aşı Takvimi',
            subtitle: o.upcomingVaccineCount == 0 ? 'Yaklaşan aşı yok' : '${o.upcomingVaccineCount} yaklaşan aşı',
            onTap: onCalendar,
          ),
          MenuTile(
            icon: AppIcons.dairy,
            title: 'Süt Verimi',
            subtitle: switch (o.groupCounts[HerdGroup.milking] ?? 0) {
              0 => 'Sağmal hayvan yok',
              final n => '${Fmt.count(n)} sağmal hayvan',
            },
            onTap: () => onAnimals(HerdView.milking),
          ),
          MenuTile(
            icon: AppIcons.tree,
            title: 'Soy Bilgisi',
            subtitle: o.pedigreeCount == 0 ? 'Soy kaydı yok' : '${Fmt.count(o.pedigreeCount)} hayvanın soyu kayıtlı',
            onTap: () => onAnimals(HerdView.all),
          ),
          MenuTile(
            icon: AppIcons.pdf,
            title: 'Çiftlik Raporu',
            subtitle: 'Sürünün PDF ya da Excel listesi',
            onTap: () => openHerdReport(context),
          ),
        ],
      ),
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Shimmer(
    child: Column(
      spacing: 16,
      children: [
        Row(
          spacing: 10,
          children: [
            Expanded(child: SkeletonBox(height: 118, radius: 18)),
            Expanded(child: SkeletonBox(height: 118, radius: 18)),
            Expanded(child: SkeletonBox(height: 118, radius: 18)),
          ],
        ),
        SkeletonBox(height: 250, radius: 18),
        SkeletonBox(height: 300, radius: 18),
      ],
    ),
  );
}

/// Günün sütü, son 30 günün çizgisi ve süt girişi.
class _Milk extends StatelessWidget {
  const _Milk(this.overview);

  final HerdOverview overview;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final o = overview;
    final known = o.milkShown > 0;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.milkLabel, style: tt.bodySm.copyWith(color: c.textSecondary)),
                    FitText(
                      known ? '${Fmt.number(o.milkShown, decimals: 1)} litre' : Fmt.dash,
                      style: tt.h2.copyWith(color: c.textStrong),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => enterHerdMilk(context, overview: o),
                icon: const Icon(AppIcons.add, size: 16),
                label: const Text('Süt Gir'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (o.milkDays.length > 1) ...[
            Row(
              children: [
                Expanded(
                  child: Text('Son 30 gün (litre)', style: tt.caption.copyWith(color: c.textMuted)),
                ),
                if (known && o.milkDeltaPct != null) DeltaBadge(o.milkDeltaPct!),
              ],
            ),
            const SizedBox(height: 8),
            LineAreaChart(
              values: [for (final d in o.milkDays) d.liters],
              labels: [for (final d in o.milkDays) '${d.day.day}'],
              height: 140,
              color: c.sky,
            ),
          ] else
            Text(
              'Günün toplam sütünü yaz; iki günlük kayıttan sonra değişim burada çizilir.',
              style: tt.bodySm.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
  }
}

/// Sıradaki beş iş; yapılanı buradan işaretlenir.
class _Tasks extends StatelessWidget {
  const _Tasks(this.tasks, {required this.onAll});

  final List<HerdTask> tasks;
  final VoidCallback onAll;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Yaklaşan işler',
    icon: AppIcons.calendar,
    trailing: tasks.length > _shown ? TextButton(onPressed: onAll, child: const Text('Tümünü Gör')) : null,
    child: tasks.isEmpty
        ? EmptyState(
            compact: true,
            title: 'Yaklaşan iş yok',
            text: 'Aşı, muayene ve bakım günlerini ekle, zamanı gelince haber verelim.',
            icon: AppIcons.syringe,
            action: OutlinedButton(onPressed: () => addHerdTask(context), child: const Text('İş Ekle')),
          )
        : Column(children: [for (final t in tasks.take(_shown)) HerdTaskTile(t, key: ValueKey(t.id))]),
  );
}

class _Births extends ConsumerWidget {
  const _Births({required this.onAll});

  final VoidCallback onAll;

  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final births = ref.watch(herdBirthsProvider);
    return Panel(
      title: 'Yaklaşan doğumlar',
      icon: AppIcons.birth,
      trailing: (births.value?.length ?? 0) > _shown
          ? TextButton(onPressed: onAll, child: const Text('Tümünü Gör'))
          : null,
      child: AsyncBody(
        births,
        compact: true,
        onRetry: () => ref.invalidate(herdBirthsProvider),
        loading: const SkeletonRows(count: 2),
        builder: (found) =>
            Column(children: [for (final b in found.take(_shown)) BirthTile(b, key: ValueKey(b.animalId))]),
      ),
    );
  }
}

/// Bu ayın geliri ve gideri; dokununca kayıtlar açılır.
class _Month extends StatelessWidget {
  const _Month(this.overview, {required this.onTap});

  final HerdOverview overview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = overview;
    return Panel(
      title: Fmt.monthYear(DateTime.now()),
      icon: AppIcons.wallet,
      trailing: Icon(AppIcons.right, size: 16, color: context.c.textMuted),
      onTap: onTap,
      child: o.income == 0 && o.expense == 0
          ? Text(
              'Bu ay kayıt yok. Süt satışı, yem, veteriner gibi kalemleri yazdıkça kârını burada görürsün.',
              style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
            )
          : MonthResult(income: o.income, expense: o.expense, delta: o.netDeltaPct),
    );
  }
}

/// Defter boşken: ne işe yaradığı ve ilk adım.
class _Start extends StatelessWidget {
  const _Start();

  static const _steps = [
    (AppIcons.cow, 'Hayvanlarını ekle', 'Küpe numarası ve yaşı yeter, gerisini sonra tamamlarsın.'),
    (AppIcons.syringe, 'Aşı ve bakım günlerini yaz', 'Zamanı gelince haber verelim.'),
    (AppIcons.wallet, 'Sütü, geliri ve gideri gir', 'Verimini ve kârını ay ay gör.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 150, child: AssetPhoto(Photos.herd, alignment: Alignment(-0.4, 0))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Sürü defterin hazır', style: tt.h3),
                const SizedBox(height: 6),
                Text(
                  'İlk hayvanını ekle; aşı takvimi, süt verimi, soy kaydı ve gelir-gider burada toplansın.',
                  style: tt.body.copyWith(color: c.textSecondary),
                ),
                const SizedBox(height: 18),
                for (final (icon, title, text) in _steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      children: [
                        IconBox(icon, size: 42),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: tt.label.copyWith(color: c.textStrong)),
                              Text(text, style: tt.bodySm.copyWith(color: c.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: () => context.push(addAnimalPath),
                  icon: const Icon(AppIcons.add, size: 17),
                  label: const Text('Hayvan Ekle'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

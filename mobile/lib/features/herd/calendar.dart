import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../home/home.dart' show TaskRow;
import 'animals.dart';
import 'entries.dart';
import 'fields.dart';

/// Beklenen doğum.
typedef HerdBirth = ({String animalId, String name, DateTime date});

// ───────────────────────────────────────────────────────────── İş satırı
/// Takvimdeki iş: sağdaki düğme "yapıldı" der, satıra dokununca diğer işlemler açılır.
class HerdTaskTile extends ConsumerStatefulWidget {
  const HerdTaskTile(this.task, {super.key, this.animalLink = true});

  final HerdTask task;

  /// Menüde hayvanın sayfasına geçiş olsun mu? (Kendi sayfasında gerekmez.)
  final bool animalLink;

  @override
  ConsumerState<HerdTaskTile> createState() => _HerdTaskTileState();
}

class _HerdTaskTileState extends ConsumerState<HerdTaskTile> {
  bool _busy = false;

  Future<void> _complete() async {
    if (_busy) return;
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
      final found = await runAction(
        context,
        () async => d = await ref.read(herdRepositoryProvider).animal(task.animalIds.first),
      );
      if (found && mounted) await addHerdEvent(context, d.animal, task: task);
      return;
    }
    if (task.writesHistory && task.targetCount > 1) {
      final sure = await confirmSheet(
        context,
        title: '${task.title} yapıldı mı?',
        text:
            '${Fmt.count(task.targetCount)} hayvanın geçmişine bugünün tarihiyle “${task.title}” yazılır. Yanlış yazılırsa her hayvandan tek tek silmen gerekir.',
        action: 'Evet, Yapıldı',
      );
      if (!sure || !mounted) return;
    }
    final written = switch (task) {
      HerdTask(writesHistory: false) => '',
      HerdTask(targetCount: 1, :final animalName?) => ', $animalName geçmişine yazıldı',
      _ => ', ${Fmt.count(task.targetCount)} hayvanın geçmişine yazıldı',
    };
    final ok = await runAction(
      context,
      () => writeHerd(ref, (r) => r.completeTask(task.id)),
      success: '${task.title} tamamlandı$written.${task.repeatDays == null ? '' : ' Sonraki tarih takvime eklendi.'}',
    );
    if (ok) unawaited(HapticFeedback.lightImpact());
  }

  Future<void> _delete() async {
    final task = widget.task;
    final sure = await confirmSheet(
      context,
      title: '${task.title} takvimden silinsin mi?',
      text: 'Bu işlem geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (sure && mounted) await runAction(context, () => writeHerd(ref, (r) => r.deleteTask(task.id)));
  }

  void _menu() {
    final task = widget.task;
    showActions(
      context,
      title: task.title,
      subtitle: [
        '${Fmt.dateLongWithDay(task.dueDate)} • ${task.dueLabel}',
        task.detail,
        if (task.repeatDays case final days?) '${repeatLabel(days)} tekrarlanır',
      ].join('\n'),
      actions: [
        if (!task.isDone) SheetAction('Yapıldı', AppIcons.check, _complete),
        if (task.animalIds case [final id] when widget.animalLink)
          SheetAction('Hayvanın Sayfası', AppIcons.cow, () => context.push(animalPath(id))),
        SheetAction('Sil', AppIcons.trash, _delete, danger: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final task = widget.task;
    return InkWell(
      onTap: _menu,
      borderRadius: ThRadius.brSm,
      child: TaskRow(
        task,
        trailing: task.isDone
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 8),
                child: IconButton(
                  tooltip: 'Yapıldı',
                  onPressed: _busy ? null : _complete,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(44),
                    foregroundColor: c.success,
                    side: BorderSide(color: c.border),
                  ),
                  icon: _busy
                      ? SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: c.textMuted),
                        )
                      : const Icon(AppIcons.check, size: 19),
                ),
              ),
      ),
    );
  }
}

/// Beklenen doğuma kalan gün: `20 gün kaldı`, `3 gün geçti`.
String birthLabel(int daysLeft) => switch (daysLeft) {
  < 0 => '${-daysLeft} gün geçti',
  0 => 'Bugün',
  1 => 'Yarın',
  _ => '$daysLeft gün kaldı',
};

/// Beklenen doğum satırı; dokununca hayvanın sayfası açılır.
class BirthTile extends StatelessWidget {
  const BirthTile(this.birth, {super.key});

  final HerdBirth birth;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final left = birth.date.difference(herdToday()).inDays;
    return InkWell(
      onTap: () => context.push(animalPath(birth.animalId)),
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 50,
              decoration: BoxDecoration(color: c.skySoft, borderRadius: ThRadius.brSm),
              child: Icon(AppIcons.birth, size: 23, color: c.sky),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(birth.name, style: tt.label.copyWith(color: c.textStrong)),
                  Text(
                    'Beklenen doğum: ${Fmt.dateLong(birth.date)}',
                    style: tt.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppBadge(birthLabel(left), tone: left <= 2 ? Tone.danger : Tone.sky),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Takvim
/// Takvim sekmesi: ay ızgarası, altında seçilen günün ya da yaklaşan işlerin listesi (sliver).
class CalendarTab extends ConsumerStatefulWidget {
  const CalendarTab({super.key, required this.day, required this.onDay});

  /// Seçili gün; seçim ekranın "İş Ekle" düğmesine de geçsin diye üstte tutulur.
  final DateTime? day;
  final ValueChanged<DateTime?> onDay;

  @override
  ConsumerState<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends ConsumerState<CalendarTab> {
  late DateTime _month = DateUtils.dateOnly(DateTime.now()).copyWith(day: 1);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final now = DateTime.now();
    final day = widget.day;
    final calendar = ref.watch(herdCalendarProvider(_month));
    final overview = ref.watch(herdOverviewProvider);
    // Gün seçilmemişken bu ayda bekleyen bütün işler (gecikenler ve gelecek aydakiler dahil) listelenir.
    final upcoming = day == null && DateUtils.isSameMonth(_month, now);
    bool shown(DateTime date) => day == null || DateUtils.isSameDay(date, day);
    final tasks = upcoming
        ? overview.whenData((o) => o.tasks)
        : calendar.whenData((m) => m.tasks.where((t) => shown(t.dueDate)).toList());
    final month = calendar.value;
    final births = [
      for (final b in month?.births ?? const <HerdBirth>[])
        if (shown(b.date)) b,
    ];
    final vaccine = overview.value?.tasks
        .where((t) => t.type == HerdEventType.vaccination && t.daysLeft <= 3)
        .firstOrNull;

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Panel(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MonthGrid(
                    month: _month,
                    today: now,
                    selected: {?day?.day},
                    events: {
                      // Aynı günde birden çok kayıt varsa en acili (sonda yazılan) görünür.
                      if (month != null) ...{
                        for (final b in month.births) b.date.day: Tone.sky,
                        for (final t in month.tasks)
                          if (t.isDone) t.dueDate.day: Tone.success,
                        for (final t in month.tasks)
                          if (!t.isDone) t.dueDate.day: t.daysLeft <= 2 ? Tone.danger : Tone.gold,
                      },
                    },
                    onTap: (d) {
                      unawaited(HapticFeedback.selectionClick());
                      widget.onDay(day?.day == d ? null : DateTime(_month.year, _month.month, d));
                    },
                    onMonth: (m) {
                      setState(() => _month = m);
                      widget.onDay(null);
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 4,
                    children: [
                      LegendDot('Yaklaşan', c.goldText),
                      LegendDot('Acil', c.danger),
                      LegendDot('Yapıldı', c.success),
                      LegendDot('Beklenen doğum', c.sky),
                    ],
                  ),
                ],
              ),
            ),
            Panel(
              title: upcoming ? 'Yaklaşan' : (day == null ? Fmt.monthYear(_month) : Fmt.dateLongWithDay(day)),
              icon: AppIcons.syringe,
              trailing: day == null
                  ? null
                  : IconButton(
                      tooltip: 'Gün seçimini kaldır',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.onDay(null),
                      icon: Icon(AppIcons.close, size: 18, color: c.textMuted),
                    ),
              child: AsyncBody(
                tasks,
                compact: true,
                onRetry: () => ref
                  ..invalidate(herdOverviewProvider)
                  ..invalidate(herdCalendarProvider(_month)),
                loading: const SkeletonRows(count: 3),
                builder: (list) => list.isEmpty && births.isEmpty
                    ? EmptyState(
                        compact: true,
                        title: day == null ? 'Planlanmış iş yok' : 'Bu gün boş',
                        text: 'Aşı, muayene ve bakım günlerini ekle, zamanı gelince haber verelim.',
                        icon: AppIcons.calendar,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final t in list) HerdTaskTile(t, key: ValueKey(t.id)),
                          for (final b in births) BirthTile(b, key: ValueKey(('doğum', b.animalId))),
                          // Genel bakış en çok 50 iş getirir.
                          if (upcoming && list.length >= 50)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                'İlk 50 iş gösteriliyor. Diğerleri için takvimden gününe dokun.',
                                style: context.tt.caption.copyWith(color: c.textMuted),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            if (vaccine != null) _VaccineCallout(vaccine),
          ],
        ),
      ),
    );
  }
}

/// Günü gelen aşı için veteriner bulmaya yönlendiren uyarı.
class _VaccineCallout extends StatelessWidget {
  const _VaccineCallout(this.task);

  final HerdTask task;

  @override
  Widget build(BuildContext context) {
    final when = switch (task.daysLeft) {
      < 0 => '${-task.daysLeft} gün gecikti',
      0 => 'bugün',
      1 => 'yarın',
      final d => '$d gün sonra',
    };
    final who = task.animalIds.isNotEmpty
        ? task.animalName ?? 'Seçtiğin hayvanlar'
        : '${task.group == null ? 'Sürüdeki' : '${task.group!.label} grubundaki'} ${Fmt.heads(task.targetCount)}';
    return Callout(
      title: '${task.title} $when',
      text: task.targetCount == 0
          ? 'Veteriner randevusu oluşturabilirsin.'
          : '$who için veteriner randevusu oluşturabilirsin.',
      icon: AppIcons.warning,
      tone: Tone.danger,
      action: OutlinedButton(
        onPressed: () => context.push('/veteriner-hizmetleri'),
        child: const Text('Veteriner Bul'),
      ),
    );
  }
}

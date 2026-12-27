import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart';
import 'calendar.dart';
import 'entries.dart';
import 'fields.dart';
import 'history.dart';

/// Hayvanın sayfası: kimliği, planlanan işleri, süt ve ağırlık grafikleri, soyu ve geçmişi.
class HerdAnimalScreen extends ConsumerWidget {
  const HerdAnimalScreen({super.key, required this.id});

  final String id;

  /// Kayıt silindi ya da hayvan sürüden çıktı: gelinen listeye dönülür.
  void _close(BuildContext context) =>
      context.canPop() ? context.pop() : context.pushReplacement('/suru-yonetimi?sekme=hayvanlar');

  Future<void> _exit(BuildContext context, HerdAnimal a) async {
    if (!await exitHerdAnimal(context, a) || !context.mounted) return;
    showToast(context, '${a.displayName} sürüden çıkarıldı. Kaydı “Sürüden çıkanlar” süzgecinde durur.');
    _close(context);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, HerdAnimal a) async {
    final sure = await confirmSheet(
      context,
      title: '${a.displayName} silinsin mi?',
      text: 'Hayvanın sağlık geçmişi ve süt kayıtları da silinir, geri alınamaz. Satılan ya da ölen hayvan için “Sürüden Çıkar” seçeneğini kullan.',
      action: 'Kaydı Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final done = await runAction(
      context,
      () => writeHerd(ref, (r) => r.deleteAnimal(a.id)),
      success: '${a.displayName} silindi.',
    );
    if (done && context.mounted) _close(context);
  }

  void _menu(BuildContext context, WidgetRef ref, HerdAnimal a) => unawaited(
    showActions(
      context,
      title: a.displayName,
      actions: [
        if (a.exitType == null) ...[
          SheetAction('İş Planla', AppIcons.calendar, () => addHerdTask(context, animal: a)),
          SheetAction(
            'Satışa Çıkar',
            AppIcons.listings,
            () => context.push('/ilan-ver?tur=animal&suru=${a.id}'),
            detail: 'Bilgileri dolu gelen ilan formu açılır',
          ),
          SheetAction(
            'Sürüden Çıkar',
            AppIcons.signOut,
            () => _exit(context, a),
            detail: 'Satıldı, kesildi, öldü ya da devredildi',
          ),
        ],
        SheetAction(
          'Kaydı Sil',
          AppIcons.trash,
          () => _delete(context, ref, a),
          detail: 'Yanlış girilen hayvan için',
          danger: true,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isSignedInProvider)) {
      return const AppPage(
        title: 'Hayvan',
        children: [
          SignInPanel(title: 'Sürü defterin seni bekliyor', text: 'Hayvanının kaydını görmek için giriş yap.'),
        ],
      );
    }
    final detail = ref.watch(herdAnimalProvider(id));
    final animal = detail.value?.animal;
    final inHerd = animal != null && animal.exitType == null;
    return AppPage(
      title: animal?.displayName ?? 'Hayvan',
      actions: [
        if (inHerd)
          IconButton(
            tooltip: 'Düzenle',
            onPressed: () => context.push('${animalPath(id)}/duzenle'),
            icon: const Icon(AppIcons.edit),
          ),
        if (animal != null)
          IconButton(
            tooltip: 'Diğer işlemler',
            onPressed: () => _menu(context, ref, animal),
            icon: const Icon(AppIcons.more),
          ),
      ],
      onRefresh: () async {
        ref.invalidate(herdAnimalProvider(id));
        try {
          await ref.read(herdAnimalProvider(id).future);
        } on Object {
          // Hata sayfada gösterilir.
        }
      },
      bottom: inHerd
          ? BottomActions(
              children: [
                if (animal.isFemale)
                  Expanded(
                    flex: 4,
                    child: OutlinedButton.icon(
                      onPressed: () => enterHerdMilk(context, animal: animal),
                      icon: const Icon(AppIcons.dairy, size: 18),
                      label: const Text('Süt Gir'),
                    ),
                  ),
                Expanded(
                  flex: 5,
                  child: FilledButton.icon(
                    onPressed: () => addHerdEvent(context, animal),
                    icon: const Icon(AppIcons.add, size: 17),
                    label: const Text('İşlem Ekle'),
                  ),
                ),
              ],
            )
          : null,
      children: [
        AsyncBody(
          detail,
          onRetry: () => ref.invalidate(herdAnimalProvider(id)),
          loading: const Shimmer(
            child: Column(
              spacing: 16,
              children: [SkeletonBox(height: 250, radius: 18), SkeletonBox(height: 200, radius: 18)],
            ),
          ),
          builder: (d) => _content(ref, d),
        ),
      ],
    );
  }

  Widget _content(WidgetRef ref, HerdAnimalDetail d) {
    final tasks = [
      for (final t in ref.watch(herdOverviewProvider).value?.tasks ?? const <HerdTask>[])
        if (t.animalIds.contains(id)) t,
    ];
    final weights = weighings(d.events);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _Identity(d),
        if (d.animal.expectedBirth case final date? when d.animal.exitType == null) _ExpectedBirth(d.animal, date),
        if (tasks.isNotEmpty)
          Panel(
            title: 'Planlanan işler',
            icon: AppIcons.calendar,
            child: Column(children: [for (final t in tasks) HerdTaskTile(t, key: ValueKey(t.id), animalLink: false)]),
          ),
        HistoryPanel(d.events),
        if (LactationPanel.useful(d)) LactationPanel(d),
        if (weights.length > 1) WeightPanel(weights),
        PedigreePanel(d.pedigree),
      ],
    );
  }
}

/// Küpesi, durumu ve hayvan hakkında bilinen her şey.
class _Identity extends StatelessWidget {
  const _Identity(this.detail);

  final HerdAnimalDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final a = detail.animal;
    final facts = [
      ('Grup', a.group.label),
      if (a.dailyMilk > 0) ('Günlük süt', '${Fmt.number(a.dailyMilk, decimals: 1)} litre'),
      if (a.weightKg != null) ('Ağırlık', Fmt.weightKg(a.weightKg!)),
      ('Son aşı', a.lastVaccine == null ? 'Kayıt yok' : a.lastVaccineLabel),
      if (a.birthDate != null && !a.birthApproximate) ('Doğum', Fmt.date(a.birthDate!)),
      if (detail.offspringCount > 0) ('Yavru', '${detail.offspringCount} yavru'),
      if (a.exitDate != null) ('Çıkış', Fmt.date(a.exitDate!)),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBox(speciesIcon(a.species), size: 56, tone: a.exitType == null ? Tone.brand : Tone.neutral),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HerdTag(a.tag, style: tt.title.copyWith(color: c.textSecondary)),
                    Text(
                      [a.breedLabel, a.genderLabel, if (a.birthDate != null) a.ageLabel(DateTime.now())].join(' • '),
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              statusBadge(a),
            ],
          ),
          Divider(height: 29, color: c.borderSoft),
          for (var i = 0; i < facts.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  for (final fact in [facts[i], if (i + 1 < facts.length) facts[i + 1] else null])
                    Expanded(
                      child: fact == null
                          ? const SizedBox.shrink()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(fact.$1, style: tt.caption.copyWith(color: c.textMuted)),
                                Text(fact.$2, style: tt.label.copyWith(color: c.text)),
                              ],
                            ),
                    ),
                ],
              ),
            ),
          if (a.notes case final notes? when notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Not', style: tt.caption.copyWith(color: c.textMuted)),
            Text(notes, style: tt.body.copyWith(color: c.text)),
          ],
        ],
      ),
    );
  }
}

/// Gebe hayvanda beklenen gün; yaklaşınca doğum buradan tek dokunuşla yazılır.
class _ExpectedBirth extends StatelessWidget {
  const _ExpectedBirth(this.animal, this.date);

  final HerdAnimal animal;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final left = date.difference(herdToday()).inDays;
    return Callout(
      title: 'Beklenen doğum: ${Fmt.dateLong(date)}',
      text: birthLabel(left),
      icon: AppIcons.birth,
      tone: left <= 2 ? Tone.danger : Tone.gold,
      action: left > 30
          ? null
          : OutlinedButton(
              onPressed: () => addHerdEvent(context, animal, type: HerdEventType.birth),
              child: const Text('Doğumu Yaz'),
            ),
    );
  }
}

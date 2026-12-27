import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';
import 'shared.dart';

/// Açık şikâyetler. Bir karar, aynı içerik hakkındaki bütün açık şikâyetleri kapatır.
class ReportQueuePage extends StatelessWidget {
  const ReportQueuePage({super.key});

  @override
  Widget build(BuildContext context) => QueuePage<ReportEntry>(
    title: 'Şikâyetler',
    noun: 'şikâyet',
    queue: adminReportsProvider,
    idOf: (r) => r.id,
    empty: const EmptyState(
      title: 'Açık şikâyet yok',
      text: 'Üyelerin bildirdiği ilan, yorum, soru ve mesajlar burada toplanır.',
      icon: AppIcons.checkCircle,
    ),
    card: _ReportCard.new,
  );
}

class _ReportCard extends ConsumerWidget {
  const _ReportCard(this.report, this.settle);

  final ReportEntry report;
  final Settle settle;

  /// Yapılabilecekleri sorar ve seçileni işler; karar işlendiyse true döner.
  Future<bool> _decide(BuildContext context, WidgetRef ref) async {
    final r = report;
    final listing = r.targetType == 'listing';
    String? action;
    await showActions(
      context,
      title: 'Şikâyeti sonuçlandır',
      subtitle: '${r.targetLabel}: ${r.reason.label}',
      actions: [
        SheetAction(
          'Yersiz',
          AppIcons.close,
          () => action = 'dismiss',
          detail: 'Şikâyet kapanır, içerik yerinde kalır',
        ),
        SheetAction(
          'Gereği Yapıldı',
          AppIcons.check,
          () => action = 'resolve',
          detail: 'İçerik yerinde kalır, bildiren üyeye haber gider',
        ),
        // Üye buradan kaldırılamaz; gerekirse Üyeler sayfasından askıya alınır.
        if (r.targetType != 'user')
          SheetAction(
            'Kaldır',
            AppIcons.trash,
            () => action = 'remove',
            detail: listing ? 'İlan yayından kalkar' : 'İçerik uygulamada görünmez olur',
            danger: true,
          ),
      ],
    );
    final picked = action;
    if (picked == null || !context.mounted) return false;
    final repo = ref.read(adminRepositoryProvider);
    if (picked != 'remove') {
      return runAction(
        context,
        () => repo.resolveReport(r.id, picked),
        success: picked == 'dismiss' ? 'Şikâyet yersiz olarak kapatıldı.' : 'Şikâyet sonuçlandı.',
      );
    }
    return reasonSheet(
      context,
      title: '${r.targetLabel} Kaldırılsın mı?',
      submit: 'Kaldır',
      subtitle: listing
          ? 'İlan yayından kalkar; yazdığın gerekçe sahibine gönderilir'
          : 'İçerik uygulamada görünmez olur; gerekçe yalnızca ekipte kalır',
      required: false,
      onSave: (note) => repo.resolveReport(r.id, picked, note: note),
      success: 'Şikâyet sonuçlandı.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = report;
    return RecordCard(
      leading: const IconBox(AppIcons.flag, tone: Tone.warning),
      title: '${r.targetLabel}: ${r.reason.label}',
      badges: [if (r.openCount > 1) AppBadge('${r.openCount} şikâyet', tone: Tone.danger)],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r.targetTitle case final text?)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: context.c.fill, borderRadius: ThRadius.brSm),
              child: Text('“$text”', style: context.tt.bodySm.copyWith(color: context.c.text)),
            ),
          if (r.detail case final detail?)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('Açıklama: $detail', style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
            ),
          Text(
            'Bildiren: ${r.reporter?.displayName ?? 'Üye'}  •  ${Fmt.dateTime(r.createdAt)}',
            style: context.tt.caption.copyWith(color: context.c.textMuted),
          ),
          const SizedBox(height: 12),
          Row(
            spacing: 10,
            children: [
              if (r.targetRoute case final route?)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openAddress(context, route),
                    icon: const Icon(AppIcons.eye, size: 19),
                    label: const Text('Gör'),
                  ),
                ),
              Expanded(
                child: ActionButton(label: 'Sonuçlandır', onPressed: () => settle(() => _decide(context, ref))),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

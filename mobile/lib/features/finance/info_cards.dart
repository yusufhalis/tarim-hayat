import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Personelin düzenlediği hibe ya da sigorta kartları ve altındaki sabit uyarı.
class InfoCards extends ConsumerWidget {
  const InfoCards({super.key, required this.pick, required this.note});

  final List<InfoCard> Function(FinanceContent content) pick;
  final Widget note;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      AsyncBody(
        ref.watch(financeContentProvider),
        onRetry: () => ref.invalidate(financeContentProvider),
        loading: Shimmer(
          child: Column(
            spacing: 14,
            children: [for (var i = 0; i < 3; i++) const SkeletonBox(height: 176, radius: 18)],
          ),
        ),
        builder: (content) {
          final cards = pick(content);
          return cards.isEmpty
              ? const EmptyState(
                  title: 'Bilgi kartı henüz yok',
                  text: 'Yayınlandığında burada görünür.',
                  icon: AppIcons.finance,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [for (final card in cards) _Card(card)],
                );
        },
      ),
      note,
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card(this.card);

  final InfoCard card;

  static IconData _icon(String? key) => switch (key) {
    'cow' => AppIcons.cow,
    'smallRuminant' => AppIcons.smallRuminant,
    'plant' => AppIcons.plant,
    'users' => AppIcons.users,
    'tractor' => AppIcons.tractor,
    'dairy' => AppIcons.dairy,
    'insurance' => AppIcons.trust,
    _ => AppIcons.finance,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final muted = tt.body.copyWith(color: c.textSecondary);
    return Panel(
      padding: EdgeInsets.fromLTRB(16, 16, 16, card.url == null ? 16 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBox(_icon(card.icon)),
              const SizedBox(width: 13),
              Expanded(child: Text(card.title, style: tt.title)),
            ],
          ),
          if (card.body != null) ...[const SizedBox(height: 11), Text(card.body!, style: muted)],
          if (card.items.isNotEmpty) const SizedBox(height: 6),
          for (final item in card.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Simge, büyük yazıda da ilk satırın ortasında dursun.
                  SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(muted.fontSize!) * muted.height!,
                    child: Icon(AppIcons.checkCircle, size: 18, color: c.success),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(item, style: muted)),
                ],
              ),
            ),
          if (card.tag != null || card.url != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: card.tag == null ? null : AppBadge(card.tag!, tone: Tone.gold),
                  ),
                ),
                if (card.url case final url?)
                  TextButton.icon(
                    onPressed: () => runAction(context, () => openLink(url)),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(AppIcons.arrowUpRight, size: 17),
                    label: const Text('Resmî sayfa'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

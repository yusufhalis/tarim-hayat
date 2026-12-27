import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Emanet işlemi ve bu adımda yapılabilecekler.
class EscrowCard extends ConsumerWidget {
  const EscrowCard(this.escrow, {super.key, required this.onProblem});

  final Escrow escrow;

  /// Bu işlem için uyuşmazlık kaydı açar.
  final VoidCallback onProblem;

  Future<void> _update(
    BuildContext context,
    WidgetRef ref,
    String action, {
    required String title,
    required String text,
    required String button,
    required String success,
  }) async {
    if (!await confirmSheet(context, title: title, text: text, action: button) || !context.mounted) return;
    final repo = ref.read(trustRepositoryProvider);
    final done = await runAction(context, () => repo.updateEscrow(escrow.id, action), success: success);
    if (done && context.mounted) ref.invalidate(escrowsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final e = escrow;
    final other = (e.isBuyer ? e.seller : e.buyer)?.displayName;
    final tone = switch (e.status) {
      EscrowStatus.awaitingPayment => Tone.warning,
      EscrowStatus.funded || EscrowStatus.delivered => Tone.sky,
      EscrowStatus.disputed => Tone.danger,
      EscrowStatus.released => Tone.success,
      EscrowStatus.refunded || EscrowStatus.cancelled => Tone.neutral,
    };
    final actions = [
      if (e.status == EscrowStatus.awaitingPayment)
        ActionButton(
          label: 'İptal Et',
          outlined: true,
          onPressed: () => _update(
            context,
            ref,
            'cancel',
            title: 'Emanet iptal edilsin mi?',
            text: 'Ödeme yapılmadığı için iki taraf da iptal edebilir.',
            button: 'İptal Et',
            success: 'Emanet iptal edildi.',
          ),
        ),
      if (e.status == EscrowStatus.funded && !e.isBuyer)
        ActionButton(
          label: 'Teslim Ettim',
          onPressed: () => _update(
            context,
            ref,
            'deliver',
            title: 'Teslim ettin mi?',
            text: 'Alıcı kontrol edip onaylayınca tutar sana aktarılır.',
            button: 'Teslim Ettim',
            success: 'Teslimat bildirildi.',
          ),
        ),
      if (e.status == EscrowStatus.delivered && e.isBuyer)
        ActionButton(
          label: 'Teslim Aldım, Onayla',
          onPressed: () => _update(
            context,
            ref,
            'approve',
            title: 'Teslimatı onaylıyor musun?',
            text: 'Onayından sonra tutar satıcıya aktarılır ve bu işlem geri alınamaz.',
            button: 'Onayla',
            success: 'Teslimat onaylandı.',
          ),
        ),
      if (e.status == EscrowStatus.funded || e.status == EscrowStatus.delivered)
        TextButton(onPressed: onProblem, child: const Text('Sorun Bildir')),
    ];
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text('Emanet #${e.publicNo}', style: tt.caption.copyWith(color: c.textMuted)),
              AppBadge(e.status.label, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          if (e.listing?.title case final title?)
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tt.subtitle.copyWith(color: c.textStrong),
            ),
          const SizedBox(height: 3),
          Text(Fmt.price(e.amount), style: tt.price.copyWith(color: c.brandText)),
          const SizedBox(height: 2),
          Text(
            [e.isBuyer ? 'Alıcı sensin' : 'Satıcı sensin', ?other].join('  •  '),
            style: tt.bodySm.copyWith(color: c.textSecondary),
          ),
          if (e.inspectionEndsAt case final ends? when e.status == EscrowStatus.delivered)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: IconLabel(
                AppIcons.clock,
                'İtiraz için son gün: ${Fmt.dateTime(ends)}',
                color: c.warning,
                maxLines: 2,
              ),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Emanet ödemenin beş adımı.
class EscrowFlow extends StatelessWidget {
  const EscrowFlow({super.key});

  static const _steps = [
    (AppIcons.handshake, 'Anlaşma', 'Alıcı ve satıcı fiyatta anlaşır.'),
    (AppIcons.wallet, 'Emanet', 'Alıcı tutarı emanet havuzuna yatırır.'),
    (AppIcons.truck, 'Teslimat', 'Hayvan veya ürün alıcıya ulaşır.'),
    (AppIcons.clipboard, 'Kontrol', 'Alıcı kontrol eder ve onaylar.'),
    (AppIcons.checkCircle, 'Aktarım', 'Ödeme satıcının hesabına geçer.'),
  ];

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        for (final (i, (icon, title, text)) in _steps.indexed)
          Row(
            spacing: 14,
            children: [
              IconBox(icon, size: 40),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}. $title', style: context.tt.subtitle.copyWith(color: context.c.textStrong)),
                    Text(text, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

Tone _tone(DisputeStatus status) => switch (status) {
  DisputeStatus.open => Tone.warning,
  DisputeStatus.inReview => Tone.sky,
  DisputeStatus.resolved => Tone.success,
  DisputeStatus.closed => Tone.neutral,
};

/// Uyuşmazlık listesindeki satır.
class DisputeRow extends StatelessWidget {
  const DisputeRow(this.dispute, {super.key, required this.onTap});

  final Dispute dispute;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final d = dispute;
    return InkWell(
      onTap: onTap,
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [if (d.listingNo != null) 'İlan ${d.listingNo}', d.reason.label].join('  •  '),
                    style: tt.label.copyWith(color: c.textStrong),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    d.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySm.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppBadge(d.status.label, tone: _tone(d.status)),
                      Text(
                        'Kayıt #${d.publicNo}  •  ${Fmt.date(d.createdAt)}',
                        style: tt.caption.copyWith(color: c.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(AppIcons.right, size: 16, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Uyuşmazlık kaydının ayrıntısı, yazışması ve kapatılması. Üyenin sayfasında da
/// yönetim ekranında da aynıdır.
class DisputeThread extends ConsumerWidget {
  const DisputeThread(this.id, {super.key});

  final String id;

  void _refresh(WidgetRef ref) => ref
    ..invalidate(disputeProvider(id))
    ..invalidate(disputesProvider)
    ..invalidate(adminDisputePageProvider)
    ..invalidate(adminOverviewProvider);

  /// Kaydı açan kişi kapatır; ekip çözümü yazarak sonuçlandırır.
  Future<void> _close(BuildContext context, WidgetRef ref, Dispute d) async {
    final repo = ref.read(trustRepositoryProvider);
    if (d.isMine) {
      final sure = await confirmSheet(
        context,
        title: 'Kayıt kapatılsın mı?',
        text: 'Sorun çözüldüyse kaydı kapatabilirsin. Kapanan kayda yeni mesaj yazılamaz.',
        action: 'Kaydı Kapat',
      );
      if (!sure || !context.mounted) return;
      if (await runAction(context, () => repo.closeDispute(d.id), success: 'Kayıt kapatıldı.') && context.mounted) {
        _refresh(ref);
      }
      return;
    }
    // Emaneti belirlenmemiş kayıt kapanmaz; yazılan sonuç kaybolmasın diye sayfa açık kalır.
    final done = await saveSheet(
      context,
      title: 'Kaydı Sonuçlandır',
      subtitle: 'Yazdığın sonuç iki tarafa da gönderilir',
      submit: 'Sonuçlandır',
      fields: [
        FieldSpec(
          'text',
          'Sonuç',
          hint: 'Neye karar verildi, taraflar ne yapacak?',
          lines: 5,
          formatters: [LengthLimitingTextInputFormatter(2000)],
        ),
      ],
      onSave: (v, _) => repo.closeDispute(d.id, resolution: v['text']),
    );
    if (!done || !context.mounted) return;
    showToast(context, 'Sonuç taraflara bildirildi.');
    _refresh(ref);
  }

  /// Yönetici, uyuşmazlıktaki emaneti satıcıya aktarır ya da alıcıya iade eder.
  Future<void> _settle(BuildContext context, WidgetRef ref, Dispute d) async {
    const release = 'Satıcıya aktar';
    final done = await saveSheet(
      context,
      title: 'Emaneti Sonuçlandır',
      subtitle: 'Bu karar geri alınamaz',
      submit: 'Kararı Uygula',
      fields: [
        const FieldSpec('to', 'Tutar', options: [release, 'Alıcıya iade et']),
        FieldSpec('note', 'Gerekçe', lines: 3, formatters: [LengthLimitingTextInputFormatter(1000)]),
      ],
      onSave: (v, _) =>
          ref.read(trustRepositoryProvider).settleEscrow(d.escrowId!, release: v['to'] == release, note: v['note']!),
    );
    if (!done || !context.mounted) return;
    showToast(context, 'Emanet sonuçlandırıldı.');
    _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final me = ref.watch(accountProvider).value;
    return AsyncBody(
      ref.watch(disputeProvider(id)),
      onRetry: () => ref.invalidate(disputeProvider(id)),
      loading: const SkeletonRows(count: 4),
      builder: (d) {
        Widget party(String label, SellerSummary p) => InkWell(
          onTap: () => context.push(p.routePath),
          borderRadius: ThRadius.brSm,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                InitialsAvatar(p.displayName, size: 38, verified: p.isVerified, photo: p.avatarPath),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: tt.caption.copyWith(color: c.textMuted)),
                      Text(
                        p.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tt.label.copyWith(color: c.textStrong),
                      ),
                    ],
                  ),
                ),
                Icon(AppIcons.right, size: 16, color: c.textMuted),
              ],
            ),
          ),
        );
        final canClose = d.status.isOpen && (d.isMine || (me?.isStaff ?? false));
        // Kapanmış kaydın emaneti de sonuçlandırılabilir; yoksa para sahipsiz kalır.
        final canSettle =
            !d.isMine &&
            d.escrowId != null &&
            (me?.isAdmin ?? false) &&
            (d.escrowStatus ?? EscrowStatus.disputed) == EscrowStatus.disputed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Kayıt #${d.publicNo}', style: tt.label.copyWith(color: c.textMuted)),
                      ),
                      AppBadge(d.status.label, tone: _tone(d.status)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(d.reason.label, style: tt.h3),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (d.listingNo != null) 'İlan ${d.listingNo}',
                      ?d.listingTitle,
                      Fmt.dateTime(d.createdAt),
                    ].join('  •  '),
                    style: tt.bodySm.copyWith(color: c.textSecondary),
                  ),
                  if (d.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SelectableText(d.description, style: tt.body.copyWith(color: c.text)),
                  ],
                  if (d.attachmentPaths.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (i, path) in d.attachmentPaths.indexed)
                          OutlinedButton.icon(
                            onPressed: () => showStoredDoc(
                              context,
                              bucket: FileBucket.escrowDocs,
                              path: path,
                              title: 'Kanıt ${i + 1}',
                            ),
                            icon: Icon(path.endsWith('.pdf') ? AppIcons.pdf : AppIcons.image, size: 17),
                            label: Text('Kanıt ${i + 1}'),
                          ),
                      ],
                    ),
                  ],
                  if (d.opener != null || d.other != null) const Divider(height: 26),
                  if (d.opener case final p?) party(d.isMine ? 'Kaydı açan (sen)' : 'Kaydı açan', p),
                  if (d.other case final p?) party('Karşı taraf', p),
                ],
              ),
            ),
            if (d.resolution case final text?) ...[
              const SizedBox(height: 12),
              Callout(title: 'Sonuç', text: text, icon: AppIcons.scales, tone: Tone.success),
            ],
            const SizedBox(height: 12),
            Panel(
              title: 'Yazışma',
              icon: AppIcons.messages,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (d.messages.isNotEmpty) ...[
                    ThreadMessages(d.messages),
                    const SizedBox(height: 14),
                  ] else if (d.status.isOpen) ...[
                    Text(
                      'Henüz mesaj yok. Ekibimiz kaydı inceleyip buradan yazacak; sen de ayrıntı ekleyebilirsin.',
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (d.status.isOpen)
                    ReplyBox(
                      onSend: (text) async {
                        final sent = await runAction(
                          context,
                          () => ref.read(trustRepositoryProvider).replyDispute(d.id, text),
                        );
                        if (sent && context.mounted) _refresh(ref);
                        return sent;
                      },
                    )
                  else
                    Text('Bu kayıt kapandı; yeni mesaj yazılamaz.', style: tt.bodySm.copyWith(color: c.textMuted)),
                ],
              ),
            ),
            if (canSettle || canClose) ...[
              const SizedBox(height: 14),
              if (canSettle)
                ActionButton(
                  label: 'Emaneti Sonuçlandır',
                  icon: AppIcons.wallet,
                  outlined: true,
                  onPressed: () => _settle(context, ref, d),
                ),
              if (canSettle && canClose) const SizedBox(height: 10),
              if (canClose)
                ActionButton(
                  label: d.isMine ? 'Kaydı Kapat' : 'Kaydı Sonuçlandır',
                  icon: AppIcons.checkCircle,
                  outlined: true,
                  onPressed: () => _close(context, ref, d),
                ),
            ],
          ],
        );
      },
    );
  }
}

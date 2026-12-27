import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/photos.dart';
import '../../kit/kit.dart';
import 'disputes.dart';
import 'escrow.dart';
import 'folded_list.dart';
import 'open_dispute.dart';
import 'verification.dart';

/// Güven sistemi: doğrulama adımları, emanet işlemleri, kontrol listesi ve uyuşmazlık kayıtları.
class TrustScreen extends ConsumerWidget {
  const TrustScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    ref
      ..invalidate(verificationsProvider)
      ..invalidate(escrowsProvider)
      ..invalidate(disputesProvider)
      ..invalidate(userPrefsProvider)
      ..invalidate(appConfigProvider);
    await runAction(context, () => ref.read(verificationsProvider.future));
  }

  Future<void> _openDispute(BuildContext context, WidgetRef ref, [Escrow? escrow]) async {
    if (!requireSignIn(context, ref, 'Uyuşmazlık kaydı açmak için önce giriş yapmalısın.')) return;
    final saved = await openDisputeSheet(context, escrow: escrow);
    if (saved == null || !context.mounted) return;
    ref
      ..invalidate(disputesProvider)
      ..invalidate(escrowsProvider);
    showToast(context, 'Uyuşmazlık kaydın oluşturuldu.');
    unawaited(context.push('/uyusmazlik/${saved.id}'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    // Ayar okunana kadar null: "kapalı" ya da "açık" diye kesin söz söylenmez.
    final escrowOpen = ref.watch(appConfigProvider).value?.escrowEnabled;
    final escrowOn = escrowOpen ?? false;
    final escrows = ref.watch(escrowsProvider).value ?? const <Escrow>[];
    final disputes = ref.watch(disputesProvider);
    return AppPage(
      title: 'Güven Sistemi',
      subtitle: escrowOn
          ? 'Doğrulanmış üyeler, emanet ödeme ve uyuşmazlık desteğiyle için rahat alıp sat.'
          : 'Doğrulanmış üyeler, kontrol listesi ve uyuşmazlık desteğiyle için rahat alıp sat.',
      photo: Photos.trust,
      photoAlignment: const Alignment(0, 0.5),
      onRefresh: () => _refresh(context, ref),
      children: [
        if (escrows.isNotEmpty) ...[
          const SectionHeader('Emanet işlemlerin'),
          FoldedList(
            children: [
              // Süren işlemler önde durur.
              for (final open in [true, false])
                for (final e in escrows)
                  if (_isRunning(e.status) == open) EscrowCard(e, onProblem: () => _openDispute(context, ref, e)),
            ],
          ),
          const SizedBox(height: 4),
        ],
        const VerificationPanel(),
        _Checklist(key: ValueKey(ref.watch(currentUserIdProvider)), escrowOn: escrowOn),
        Callout(
          title: 'Uyuşmazlık çözüm merkezi',
          text: escrowOn
              ? 'Teslim aldığın hayvan veya ürün ilandaki gibi değilse kayıt aç; ödeme çözülene kadar havuzda kalır.'
              : 'Teslim aldığın hayvan veya ürün ilandaki gibi değilse kayıt aç ve kanıtını ekle; '
                    'destek ekibimiz iki tarafı da dinler.',
          icon: AppIcons.headset,
          tone: Tone.sky,
          action: OutlinedButton(onPressed: () => _openDispute(context, ref), child: const Text('Kayıt Aç')),
        ),
        if (signedIn && (disputes.hasError || (disputes.value?.isNotEmpty ?? false)))
          Panel(
            title: 'Kayıtların',
            icon: AppIcons.clipboard,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: AsyncBody(
              disputes,
              compact: true,
              onRetry: () => ref.invalidate(disputesProvider),
              builder: (items) => FoldedList(
                divided: true,
                children: [
                  for (final open in [true, false])
                    for (final d in items)
                      if (d.status.isOpen == open) DisputeRow(d, onTap: () => context.push('/uyusmazlik/${d.id}')),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        SectionHeader(
          'Emanet ödeme nasıl çalışır?',
          subtitle: switch (escrowOpen) {
            null => 'Emanet ödemenin beş adımı.',
            true => 'Para, teslimat onaylanana kadar iki taraf adına korunur.',
            false => 'Henüz açık değil; açıldığında adımlar böyle olacak.',
          },
        ),
        if (escrowOpen == false)
          const Callout(
            title: 'Emanet ödeme henüz açık değil',
            text:
                'Bu hizmet, lisanslı bir ödeme kuruluşu bağlandığında açılacak. O güne kadar ödemeni hayvanı ya da '
                'ürünü görüp teslim alırken yap; görmeden para gönderme.',
            icon: AppIcons.clock,
            tone: Tone.gold,
          ),
        const EscrowFlow(),
        Text(
          escrowOn
              ? 'Emanet hizmeti lisanslı bir ödeme kuruluşu üzerinden sunulur; para TarımHayat hesabına girmez.'
              : 'Emanet hizmeti yayına alınırken lisanslı bir ödeme kuruluşu üzerinden sunulacaktır.',
          style: context.tt.caption.copyWith(color: context.c.textMuted),
        ),
      ],
    );
  }
}

/// Emanet hâlâ bir adım bekliyor mu?
bool _isRunning(EscrowStatus status) => switch (status) {
  EscrowStatus.awaitingPayment || EscrowStatus.funded || EscrowStatus.delivered || EscrowStatus.disputed => true,
  EscrowStatus.released || EscrowStatus.refunded || EscrowStatus.cancelled => false,
};

/// Güvenli ticaret kontrol listesi. Üyenin işaretleri hesabına yazılır; ziyaretçininki
/// yalnızca sayfa açıkken durur.
class _Checklist extends ConsumerStatefulWidget {
  const _Checklist({super.key, required this.escrowOn});

  final bool escrowOn;

  @override
  ConsumerState<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends ConsumerState<_Checklist> {
  static const _pref = 'guven_listesi';

  /// Bu ziyarette işaretlenenler; null ise hesaptaki liste geçerlidir.
  Set<String>? _checked;
  Future<void> _saving = Future<void>.value();

  Set<String> get _now =>
      _checked ??
      switch (ref.read(userPrefsProvider).value?[_pref]) {
        final List<dynamic> ids => {for (final id in ids) '$id'},
        _ => const <String>{},
      };

  Future<void> _toggle(String id) async {
    // Hesaptaki liste gelmeden yazılırsa eski işaretler silinirdi.
    if (!ref.read(userPrefsProvider).hasValue) {
      if (ref.read(userPrefsProvider).hasError) ref.invalidate(userPrefsProvider);
      if (!await runAction(context, () => ref.read(userPrefsProvider.future)) || !mounted) return;
    }
    unawaited(HapticFeedback.selectionClick());
    final now = _now;
    final next = now.contains(id) ? ({...now}..remove(id)) : {...now, id};
    setState(() => _checked = next);
    if (!ref.read(isSignedInProvider)) return;
    final repo = ref.read(profileRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    // Sırayla gönderilir: son işaretleme her zaman en son yazılır.
    _saving = _saving
        .then((_) => repo.setPref(_pref, [...next]))
        .then(
          (_) => container.invalidate(userPrefsProvider),
          onError: (Object e) {
            if (mounted) showToast(context, AppFailure.from(e).message, icon: AppIcons.warning);
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(userPrefsProvider);
    final c = context.c;
    final tt = context.tt;
    final checked = _now;
    final checks = {
      'rozet': 'Satıcının rozetlerine ve değerlendirmelerine bak',
      'kupe': 'Hayvanın küpe numarasını ve pasaportunu iste',
      'rapor': 'Veteriner sağlık raporunu gör',
      'yerinde': 'Mümkünse hayvanı yerinde incele',
      'kapora': widget.escrowOn
          ? 'Görmeden kapora gönderme, emanet ödeme kullan'
          : 'Görmeden kapora ya da ön ödeme gönderme',
      'nakliye': 'Nakliyecinin yetki belgesini doğrula',
    };
    return Panel(
      title: 'Güvenli ticaret kontrol listesi',
      icon: AppIcons.clipboard,
      trailing: Text(
        '${checks.keys.where(checked.contains).length}/${checks.length}',
        style: tt.label.copyWith(color: c.brandText),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          for (final MapEntry(key: id, value: text) in checks.entries)
            CheckboxListTile(
              value: checked.contains(id),
              onChanged: (_) => _toggle(id),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              horizontalTitleGap: 6,
              minVerticalPadding: 4,
              title: Text(text, style: tt.body.copyWith(color: checked.contains(id) ? c.textMuted : c.text)),
            ),
        ],
      ),
    );
  }
}

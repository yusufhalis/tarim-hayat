import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Doğrulama adımları: hangisi tamam, hangisi inceleniyor, sırada ne var. Ziyaretçi de
/// adımları görür; mesleki belgeler yalnızca ilgili role gösterilir.
class VerificationPanel extends ConsumerWidget {
  const VerificationPanel({super.key});

  Future<void> _upload(BuildContext context, WidgetRef ref, VerificationType type, String title) async {
    if (!requireSignIn(context, ref, 'Belge yüklemek için önce giriş yapmalısın.')) return;
    final doc = await pickDocument(context, title: title);
    if (doc == null || !context.mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final sent = await runAction(
      context,
      () => repo.submitVerification(type, doc.bytes, extension: doc.extension, contentType: doc.contentType),
      success: 'Belgen alındı. İncelenince haber vereceğiz.',
    );
    if (sent && context.mounted) ref.invalidate(verificationsProvider);
  }

  Future<void> _forget(BuildContext context, WidgetRef ref, VerificationEntry e) async {
    final sure = await confirmSheet(
      context,
      title: 'Belgen silinsin mi?',
      text: e.status.isApproved
          ? 'Dosya kalıcı olarak silinir. Doğrulaman ve rozetin kalır.'
          : 'Dosya kalıcı olarak silinir. Yeni belgeni istediğin zaman yükleyebilirsin.',
      action: 'Belgeyi Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final done = await runAction(
      context,
      () => repo.deleteVerificationDocument(e.type, e.documentPath!),
      success: 'Belgen silindi.',
    );
    if (done && context.mounted) ref.invalidate(verificationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Panel(
    title: 'Doğrulama adımların',
    icon: AppIcons.idCard,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AsyncBody(
          ref.watch(verificationsProvider),
          compact: true,
          onRetry: () => ref.invalidate(verificationsProvider),
          loading: const SkeletonRows(count: 3),
          builder: (entries) => _steps(context, ref, entries),
        ),
        const SizedBox(height: 14),
        Text(
          'Belgelerini yalnızca doğrulama ekibimiz görür; incelemesi bitince silebilirsin.',
          style: context.tt.caption.copyWith(color: context.c.textMuted),
        ),
      ],
    ),
  );

  Widget _steps(BuildContext context, WidgetRef ref, List<VerificationEntry> entries) {
    final role = ref.watch(accountProvider).value?.role;
    // SMS sağlayıcısı kurulmadıysa kod gönderilemez.
    final smsReady = ref.watch(authOptionsProvider).value?.phone ?? true;
    final byType = {for (final e in entries) e.type: e};
    final steps = [
      for (final type in VerificationType.values)
        if (byType[type] ?? (type: type, status: VerificationStatus.none, rejectReason: null, documentPath: null)
            case final e
            when e.status != VerificationStatus.none ||
                switch (type) {
                  VerificationType.vetDiploma => role == UserRole.vet,
                  VerificationType.vehiclePermit => role == UserRole.carrier,
                  _ => true,
                })
          e,
    ];
    // Kurumu olmayan üyeden işletme belgesi beklenmez, SMS kapalıyken telefon doğrulanamaz:
    // bu ikisi başlamadıkça ne sayıya katılır ne de "sıradaki" olur.
    final counted = [
      for (final e in steps)
        if (e.status != VerificationStatus.none ||
            switch (e.type) {
              VerificationType.company => role?.canOwnOrganization ?? false,
              VerificationType.phone => smsReady,
              _ => true,
            })
          e,
    ];
    final next = counted.where((e) => e.status.canApply).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ref.watch(isSignedInProvider)) ...[
          _Progress([for (final e in counted) e.status]),
          const SizedBox(height: 16),
        ],
        for (final (i, e) in steps.indexed)
          _Step(
            e,
            number: i + 1,
            smsReady: smsReady,
            isNext: e == next,
            isLast: i == steps.length - 1,
            onStart: (title) =>
                e.type == VerificationType.phone ? verifyPhone(context, ref) : _upload(context, ref, e.type, title),
            onForget: e.documentPath == null ? null : () => _forget(context, ref, e),
          ),
      ],
    );
  }
}

/// Her adıma bir parça düşen çubuk ve tamamlanan adım sayısı.
class _Progress extends StatelessWidget {
  const _Progress(this.steps);

  final List<VerificationStatus> steps;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = steps.where((s) => s.isApproved).length;
    return Row(
      spacing: 5,
      children: [
        for (final s in steps)
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                borderRadius: ThRadius.brPill,
                color: switch (s) {
                  VerificationStatus.approved => c.success,
                  VerificationStatus.pending => c.warning,
                  VerificationStatus.rejected => c.danger,
                  VerificationStatus.none => c.border,
                },
              ),
            ),
          ),
        const SizedBox(width: 4),
        Text('$done/${steps.length} tamam', style: context.tt.label.copyWith(color: c.brandText)),
      ],
    );
  }
}

/// Tek bir doğrulama adımı: durumu, ret nedeni, başlatma ve belgeyi silme düğmeleri.
class _Step extends StatelessWidget {
  const _Step(
    this.entry, {
    required this.number,
    required this.smsReady,
    required this.isNext,
    required this.isLast,
    required this.onStart,
    this.onForget,
  });

  final VerificationEntry entry;
  final int number;
  final bool smsReady;

  /// Üyenin şimdi yapması gereken adım; düğmesi dolu görünür.
  final bool isNext;
  final bool isLast;
  final Future<void> Function(String title) onStart;

  /// İncelemesi biten belge hâlâ duruyorsa siler.
  final VoidCallback? onForget;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final isPhone = entry.type == VerificationType.phone;
    final (title, todo, done) = switch (entry.type) {
      VerificationType.phone => (
        'Telefon',
        smsReady ? 'Numaranı SMS koduyla doğrula' : 'SMS ile doğrulama yakında açılacak',
        'SMS ile onaylandı',
      ),
      VerificationType.identity => ('Kimlik', 'Kimlik kartının ön yüzünü yükle', 'Kimliğin onaylandı'),
      VerificationType.cks => ('ÇKS belgesi', 'Belgeni yükle, rozetini al', 'Çiftçi kaydın onaylandı'),
      VerificationType.vetDiploma => (
        'Veteriner diploması',
        'Diplomanı veya oda kayıt belgeni yükle',
        'Diploman onaylandı',
      ),
      VerificationType.company => ('İşletme belgesi', 'Kurumsal hesaplar için: vergi levhası', 'İşletmen onaylandı'),
      VerificationType.vehiclePermit => (
        'Taşıma yetki belgesi',
        'Hayvan nakil yetki belgeni yükle',
        'Yetki belgen onaylandı',
      ),
    };
    final rejected = entry.status == VerificationStatus.rejected;
    final (note, badge) = switch (entry.status) {
      VerificationStatus.approved => (done, const AppBadge('Onaylı', tone: Tone.success)),
      VerificationStatus.pending => (
        'Belgen ekibimizde, sonucu bildireceğiz',
        const AppBadge('İnceleme bekliyor', tone: Tone.warning),
      ),
      VerificationStatus.rejected => (
        entry.rejectReason ?? 'Belge uygun bulunmadı',
        const AppBadge('Reddedildi', tone: Tone.danger),
      ),
      VerificationStatus.none => (todo, isPhone && !smsReady ? const AppBadge('Yakında', tone: Tone.neutral) : null),
    };
    final canStart = entry.status.canApply && (!isPhone || smsReady);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              _Dot(entry.status, number: number, isNext: isNext),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: entry.status.isApproved ? c.success.withValues(alpha: 0.45) : c.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: tt.subtitle.copyWith(color: c.textStrong)),
                      ?badge,
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(note, style: tt.bodySm.copyWith(color: rejected ? c.danger : c.textSecondary)),
                  if (canStart || onForget != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 18,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (canStart)
                            ActionButton(
                              label: isPhone ? 'Doğrula' : (rejected ? 'Yeniden Yükle' : 'Yükle'),
                              icon: isPhone ? null : AppIcons.camera,
                              outlined: !isNext,
                              style: ButtonStyle(
                                minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
                                padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18)),
                                textStyle: WidgetStatePropertyAll(tt.label),
                              ),
                              onPressed: () => onStart(title),
                            ),
                          if (onForget != null)
                            TextButton(
                              onPressed: onForget,
                              style: TextButton.styleFrom(padding: EdgeInsets.zero),
                              child: const Text('Belgemi sil'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Adımın solundaki yuvarlak: tamamsa onay işareti, bekliyorsa saat, yapılmadıysa sıra numarası.
class _Dot extends StatelessWidget {
  const _Dot(this.status, {required this.number, required this.isNext});

  final VerificationStatus status;
  final int number;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg, icon) = switch (status) {
      VerificationStatus.approved => (c.successSoft, c.success, AppIcons.check),
      VerificationStatus.pending => (c.warningSoft, c.warning, AppIcons.clock),
      VerificationStatus.rejected => (c.dangerSoft, c.danger, AppIcons.warning),
      VerificationStatus.none when isNext => (c.brand, c.onBrand, null),
      VerificationStatus.none => (c.fill, c.textMuted, null),
    };
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: icon == null
          ? Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: context.tt.label.copyWith(color: fg),
            )
          : Icon(icon, size: 18, color: fg),
    );
  }
}

import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';

/// Çağrıyı kapatır. Yanlış dokunuşla kapanmasın diye önce sorar.
Future<void> _closeCall(BuildContext context, WidgetRef ref, VetEmergency call) async {
  final sure = await confirmSheet(
    context,
    title: call.isOpen ? 'Acil çağrın iptal edilsin mi?' : 'Acil çağrı kapatılsın mı?',
    text: call.isOpen ? 'Haber verilen hekimler çağrını artık göremez.' : 'Yazışmanız mesajlarında kalır.',
    action: call.isOpen ? 'Çağrıyı İptal Et' : 'Çağrıyı Kapat',
    danger: call.isOpen,
  );
  if (!sure || !context.mounted) return;
  await runAction(context, () async {
    try {
      await ref.read(servicesRepositoryProvider).closeEmergency(call.id);
    } on NotFoundFailure {
      throw const NotFoundFailure('Bu çağrı zaten kapanmış.');
    }
  }, success: call.isOpen ? 'Acil çağrın iptal edildi.' : 'Acil çağrı kapatıldı.');
  // Çağrı bu arada başka yerden kapanmış ya da üstlenilmiş olabilir: kutu her durumda yenilenir.
  if (context.mounted) ref.invalidate(emergenciesProvider);
}

// ───────────────────────────────────────────────────────────── Çağıran üye
/// Acil çağrı kutusu; açık çağrı ([mine]) varken onun durumunu gösterir.
class EmergencyPanel extends ConsumerWidget {
  const EmergencyPanel(this.mine, {super.key});

  final VetEmergency? mine;

  Future<void> _call(BuildContext context, WidgetRef ref) async {
    if (!requireSignIn(context, ref, 'Acil hekim çağırmak için önce giriş yapmalısın.')) return;
    final call = await showAppSheet<VetEmergency>(context, (_) => const _EmergencySheet());
    if (!context.mounted) return;
    // Vazgeçilse de yenilenir: başka telefondan açılmış bir çağrı olabilir.
    ref.invalidate(emergenciesProvider);
    if (call == null) return;
    if (call.calledCount > 0) {
      showToast(
        context,
        '${call.calledCount} hekime haber verildi. Çağrını kabul eden seninle iletişime geçecek.',
        icon: AppIcons.phoneFill,
      );
    } else {
      await showAppSheet<void>(context, (_) => _NearestVets(call.nearest));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (mine case final call?) return _MyCall(call);
    final c = context.c;
    final tt = context.tt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.dangerSoft,
        borderRadius: ThRadius.brLg,
        border: Border.all(color: c.danger.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.danger, borderRadius: ThRadius.brMd),
                child: Icon(AppIcons.firstAid, size: 25, color: context.isDark ? c.bg : Colors.white),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Flexible(child: Text('Acil durum', style: tt.title)),
                        const AppBadge('7/24', tone: Tone.danger, icon: AppIcons.clock),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Güç doğum, zehirlenme, ani çökme… Bölgende 7/24 çalışan, diploması onaylı hekimlere '
                      'aynı anda haber verelim.',
                      style: tt.bodySm.copyWith(color: c.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => unawaited(_call(context, ref)),
            style: dangerStyle(context),
            icon: const Icon(AppIcons.phoneFill, size: 19),
            label: const Text('Acil Hekim Çağır'),
          ),
        ],
      ),
    );
  }
}

/// Açtığım acil çağrının durumu.
class _MyCall extends ConsumerWidget {
  const _MyCall(this.call);

  final VetEmergency call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final accepted = call.isAccepted;
    final vet = call.vet;
    return Panel(
      borderColor: accepted ? c.brandText : c.danger,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBox(
                accepted ? AppIcons.checkCircle : AppIcons.firstAid,
                tone: accepted ? Tone.brand : Tone.danger,
                size: 46,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    // Hekim çağrıyı kabul edince ekran okuyucu kendiliğinden söyler.
                    Semantics(
                      liveRegion: true,
                      child: Text(accepted ? 'Hekim çağrını kabul etti' : 'Hekimlere haber verildi', style: tt.title),
                    ),
                    if (!accepted) const AppBadge('Yanıt bekleniyor', tone: Tone.gold, icon: AppIcons.clock),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _CallText(call),
          const SizedBox(height: 14),
          if (accepted && vet != null) ...[
            _VetRow(
              name: vet.displayName,
              text: vet.subtitle,
              photo: vet.avatarPath,
              verified: vet.isVerified,
              onTap: () => context.push(vet.routePath),
            ),
            const SizedBox(height: 14),
            if (call.conversationId case final chat?) ...[
              FilledButton.icon(
                onPressed: () => context.push('/sohbet/$chat'),
                icon: const Icon(AppIcons.messages, size: 19),
                label: const Text('Hekimle Yazış'),
              ),
              const SizedBox(height: 10),
            ],
          ] else ...[
            Text(
              'Haber verilen ${call.calledCount} hekimden çağrını kabul eden seninle iletişime geçer. '
              'Beklemeden telefonla da arayabilirsin.',
              style: tt.bodySm.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 6),
            _CalledVets(call.vets),
            const SizedBox(height: 12),
          ],
          ActionButton(
            label: accepted ? 'Çağrıyı Kapat' : 'Çağrıyı İptal Et',
            outlined: true,
            onPressed: () => _closeCall(context, ref, call),
          ),
        ],
      ),
    );
  }
}

/// Çağrıda yazılan durum, yeri ve saati.
class _CallText extends StatelessWidget {
  const _CallText(this.call);

  final VetEmergency call;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(call.description, style: context.tt.body.copyWith(color: context.c.textStrong, height: 1.4)),
      IconLabel(AppIcons.pin, [?call.place?.label, 'saat ${Fmt.time(call.createdAt)}'].join('  •  '), maxLines: 2),
    ],
  );
}

/// Haber verilen hekimler; çoksa en yakın birkaçı görünür, gerisi düğmeyle açılır.
class _CalledVets extends StatefulWidget {
  const _CalledVets(this.vets);

  final List<EmergencyVet> vets;

  @override
  State<_CalledVets> createState() => _CalledVetsState();
}

class _CalledVetsState extends State<_CalledVets> {
  static const _few = 3;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final hidden = _all ? 0 : widget.vets.length - _few;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final v in widget.vets.take(hidden > 0 ? _few : widget.vets.length))
          _CalledVet(v, key: ValueKey(v.listing.id), onOpen: () => context.push(v.listing.routePath)),
        if (hidden > 0)
          TextButton(onPressed: () => setState(() => _all = true), child: Text('$hidden hekim daha göster')),
      ],
    );
  }
}

/// Hekim ilanının satırı: dokununca ilanı açılır, sağdaki düğme hekimi arar.
class _CalledVet extends ConsumerStatefulWidget {
  const _CalledVet(this.vet, {super.key, required this.onOpen});

  final EmergencyVet vet;
  final VoidCallback onOpen;

  @override
  ConsumerState<_CalledVet> createState() => _CalledVetState();
}

class _CalledVetState extends ConsumerState<_CalledVet> {
  bool _busy = false;

  /// Numara verilmediyse nedeni; hangi hekimin aranamadığı belli olsun diye satırında yazar.
  String? _refusal;

  Future<void> _phone() async {
    setState(() {
      _busy = true;
      _refusal = null;
    });
    String? refusal;
    try {
      await callPhone(await ref.read(listingRepositoryProvider).revealPhone(widget.vet.listing.id));
    } on AppFailure catch (e) {
      refusal = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refusal = refusal;
    });
  }

  @override
  Widget build(BuildContext context) {
    final (:listing, :distanceKm) = widget.vet;
    final seller = listing.seller;
    final name = seller?.displayName ?? listing.title;
    return _VetRow(
      name: name,
      text: [if (distanceKm != null) Fmt.distanceKm(distanceKm), listing.location].join('  •  '),
      warning: _refusal,
      photo: seller?.avatarPath,
      verified: seller?.isVerified ?? false,
      onTap: widget.onOpen,
      trailing: IconButton.filledTonal(
        tooltip: '$name adlı hekimi ara',
        onPressed: _busy ? null : _phone,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(46),
          backgroundColor: context.c.brandSoft,
          foregroundColor: context.c.brandText,
        ),
        icon: const Icon(AppIcons.phoneFill, size: 20),
      ),
    );
  }
}

/// Hekim satırı: fotoğrafı, adı, uzaklığı ya da unvanı.
class _VetRow extends StatelessWidget {
  const _VetRow({
    required this.name,
    required this.text,
    required this.photo,
    required this.verified,
    required this.onTap,
    this.warning,
    this.trailing,
  });

  final String name;
  final String text;
  final String? warning;
  final String? photo;
  final bool verified;
  final VoidCallback onTap;

  /// Ok işareti yerine geçen düğme.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            InitialsAvatar(name, size: 44, verified: verified, photo: photo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.label.copyWith(color: c.textStrong),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    warning ?? text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.caption.copyWith(color: warning == null ? c.textSecondary : c.danger),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? Icon(AppIcons.right, size: 16, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Acil çağrı formu. Çağrı gönderilemezse sayfa açık kalır, yazılanlar kaybolmaz.
class _EmergencySheet extends ConsumerStatefulWidget {
  const _EmergencySheet();

  @override
  ConsumerState<_EmergencySheet> createState() => _EmergencySheetState();
}

class _EmergencySheetState extends ConsumerState<_EmergencySheet> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  late final _phone = TextEditingController(text: ref.read(accountProvider).value?.account.phonePretty);
  late PlaceRef? _place = ref.read(placeProvider);
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _error = null);
    if (!checkForm(_form)) return;
    setState(() => _sending = true);
    try {
      final call = await ref
          .read(servicesRepositoryProvider)
          .callEmergency(place: _place!, description: _description.text.trim(), phone: _phone.text.trim());
      if (mounted) Navigator.of(context).pop(call);
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SheetLock(
    locked: _sending,
    child: AppSheet(
      title: 'Acil hekim çağır',
      subtitle: 'Yalnızca bölgendeki, diploması onaylı 7/24 hekimlere gider',
      actions: [
        ActionButton(label: 'Çağrıyı Gönder', icon: AppIcons.phoneFill, style: dangerStyle(context), onPressed: _send),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            LabeledField(
              'Ne oldu?',
              child: TextFormField(
                controller: _description,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                inputFormatters: noteLimit,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Örneğin: İneğim iki saattir doğuramıyor, buzağının ayağı göründü.',
                  hintMaxLines: 3,
                ),
                validator: (v) => (v ?? '').trim().length < 5 ? 'Durumu birkaç kelimeyle anlat' : null,
              ),
            ),
            LabeledField(
              'Hayvan nerede?',
              child: PlaceField(
                value: _place,
                title: 'Hayvan nerede?',
                onChanged: (p) => setState(() => _place = p),
                validator: (p) => p == null ? 'Hekimlerin sana ulaşabilmesi için konumunu seç.' : null,
              ),
            ),
            LabeledField(
              'Hekimin arayacağı telefon',
              child: TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(hintText: '05xx xxx xx xx'),
                validator: (v) => Validators.first([Validators.required(v, field: 'Telefon'), Validators.phone(v)]),
              ),
            ),
            if (_error != null) SheetError(_error!, title: 'Çağrı gönderilemedi'),
          ],
        ),
      ),
    ),
  );
}

/// Menzilde 7/24 hekim yokken aranabilecek en yakın hekimler.
class _NearestVets extends StatelessWidget {
  const _NearestVets(this.vets);

  final List<EmergencyVet> vets;

  @override
  Widget build(BuildContext context) => AppSheet(
    title: 'Çağrın kimseye ulaşmadı',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          vets.isEmpty
              ? 'Bölgende acil çağrıya açık, diploması onaylı hekim henüz yok. En yakın kliniği ya da ilçe tarım '
                    'müdürlüğünü ara.'
              : 'Bölgende acil çağrıya açık, diploması onaylı hekim yok. Sana en yakın 7/24 hekimleri buradan '
                    'kendin arayabilirsin.',
          style: context.tt.body.copyWith(color: context.c.textSecondary),
        ),
        const SizedBox(height: 10),
        for (final v in vets)
          _CalledVet(
            v,
            onOpen: () {
              final navigator = Navigator.of(context)..pop();
              unawaited(navigator.context.push(v.listing.routePath));
            },
          ),
      ],
    ),
  );
}

// ───────────────────────────────────────────────────────────── Çağrılan hekim
/// Hekime gelen ya da üstlendiği acil çağrı.
class IncomingCall extends ConsumerWidget {
  const IncomingCall(this.call, {super.key, required this.highlighted});

  final VetEmergency call;

  /// Bildirimden açılan çağrı.
  final bool highlighted;

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    VetEmergency? accepted;
    await runAction(
      context,
      () async => accepted = await ref.read(servicesRepositoryProvider).acceptEmergency(call.id),
      success: 'Çağrıyı üstlendin. Yetiştiriciyi hemen ara.',
    );
    if (!context.mounted) return;
    ref.invalidate(emergenciesProvider);
    if (accepted?.conversationId case final chat?) unawaited(context.push('/sohbet/$chat'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final phone = call.phone;
    final dial = phone == null ? null : () => unawaited(runAction(context, () => callPhone(phone)));
    final number = phone == null ? null : Text(Fmt.phonePretty(phone));
    const dialIcon = Icon(AppIcons.phoneFill, size: 19);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: ThRadius.brLg,
        border: Border.all(color: c.danger, width: highlighted ? 2 : 1),
        boxShadow: c.shadowSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(AppIcons.firstAid, tone: Tone.danger, size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(call.isAccepted ? 'Üstlendiğin acil çağrı' : 'Acil çağrı', style: context.tt.title)),
              if (call.distanceKm case final km?) ...[
                const SizedBox(width: 8),
                AppBadge(Fmt.distanceKm(km), tone: Tone.danger, icon: AppIcons.pin),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _CallText(call),
          if (call.requester case final from?) ...[
            const SizedBox(height: 6),
            IconLabel(AppIcons.profile, from.displayName, maxLines: 2),
          ],
          const SizedBox(height: 14),
          if (call.isOpen) ...[
            ActionButton(label: 'Çağrıyı Üstlen', icon: AppIcons.checkCircle, onPressed: () => _accept(context, ref)),
            if (number != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(onPressed: dial, icon: dialIcon, label: number),
            ],
          ] else ...[
            if (number != null) ...[
              FilledButton.icon(onPressed: dial, icon: dialIcon, label: number),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (call.conversationId case final chat?)
                  OutlinedButton.icon(
                    onPressed: () => context.push('/sohbet/$chat'),
                    icon: const Icon(AppIcons.messages, size: 18),
                    label: const Text('Yazış'),
                  ),
                ActionButton(label: 'Çağrıyı Kapat', outlined: true, onPressed: () => _closeCall(context, ref, call)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

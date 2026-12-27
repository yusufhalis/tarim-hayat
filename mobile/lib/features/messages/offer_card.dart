import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../kit/kit.dart';
import 'chat_actions.dart';
import 'offers.dart';
import 'talks.dart';

/// Sohbetin içindeki teklif ya da talep: ne istendiği, durumu ve sıradaki tarafın düğmeleri.
class OfferCard extends StatelessWidget {
  const OfferCard(this.message, {super.key, required this.talk, required this.actions, required this.onOffered});

  final ChatMessage message;
  final Conversation talk;
  final ChatActions actions;

  /// Karşı teklif gönderilince çalışır.
  final VoidCallback onOffered;

  /// Sunucunun kabul etmeyeceği teklifte "Kabul Et" yerine nedeni yazar.
  String? get _closed {
    if (talk.blocked) return 'Engellenmiş üyeyle anlaşma yapılamaz.';
    final live = talk.listing?.status.isLive ?? false;
    return message.offer!.kind == OfferKind.price && !talk.isListingOwner && !live
        ? 'Bu ilan artık satışta değil.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final o = message.offer!;
    final (icon, lines) = offerInfo(o);
    final state = offerState(o);
    final (bg, fg) = toneColors(context, o.canRespond ? Tone.gold : state.tone);
    final note = (o.note ?? '').trim();
    final answer = (o.responseNote ?? '').trim();
    final buttons = _buttons(context, o);
    return Align(
      alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: 330,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: ThRadius.brLg,
          border: Border.all(color: o.canRespond ? c.gold : c.border),
          boxShadow: c.shadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: bg,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  Icon(icon, color: fg, size: 24),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(offerTitle(o), style: tt.label.copyWith(color: c.textStrong)),
                        Text(state.label, style: tt.labelSm.copyWith(color: fg)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(Fmt.time(message.createdAt), style: tt.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ((o.amount ?? 0) > 0)
                    FitText(
                      Fmt.price(o.amount!),
                      style: tt.priceLg.copyWith(color: c.brandText, fontSize: 26),
                      maxWidth: 400,
                    ),
                  for (final line in lines) Text(line, style: tt.label.copyWith(color: c.text)),
                  if (note.isNotEmpty) _Note(note),
                  if (answer.isNotEmpty) _Note('Yanıt: $answer'),
                  if (buttons.isNotEmpty) ...[const SizedBox(height: 12), ...buttons],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buttons(BuildContext context, Offer o) {
    final small = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
      textStyle: WidgetStatePropertyAll(context.tt.label.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
    );
    Widget pair(Widget a, Widget b) => Row(
      spacing: 8,
      children: [
        Expanded(child: a),
        Expanded(child: b),
      ],
    );
    final reject = ActionButton(
      label: 'Reddet',
      outlined: true,
      style: small,
      onPressed: () => actions.act((r) => r.respond(o.id, accept: false), 'Reddedildi.'),
    );
    if (o.canRespond) {
      if (_closed case final reason?) {
        return [
          Text(reason, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
          const SizedBox(height: 10),
          reject,
        ];
      }
      return [
        pair(
          ActionButton(
            label: 'Kabul Et',
            style: small,
            onPressed: () => actions.act((r) => r.respond(o.id, accept: true), 'Kabul ettin; karşı tarafa bildirildi.'),
          ),
          reject,
        ),
        if (o.kind == OfferKind.price && talk.canOffer)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton(
              onPressed: () async {
                if (await actions.makeOffer(talk, title: 'Karşı Teklif Ver')) onOffered();
              },
              child: const Text('Karşı Teklif Ver'),
            ),
          ),
      ];
    }
    return [
      if (o.canWithdraw)
        ActionButton(
          label: 'Geri Çek',
          outlined: true,
          style: small,
          onPressed: () => actions.act((r) => r.withdraw(o.id), 'Teklifini geri çektin.'),
        ),
      if (o.canCancel)
        pair(
          ActionButton(label: 'Tamamlandı', style: small, onPressed: () => actions.completeOffer(o)),
          ActionButton(
            label: 'İptal Et',
            outlined: true,
            style: small,
            onPressed: () => actions.cancelOffer(o, blocked: talk.blocked),
          ),
        ),
    ];
  }
}

/// Teklif edenin ya da yanıtlayanın yazdığı not.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 9),
    padding: const EdgeInsets.fromLTRB(10, 1, 0, 1),
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: context.c.borderStrong, width: 3)),
    ),
    child: Text(text, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
  );
}

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';

class _Msg {
  const _Msg(this.text, this.time, {this.mine = false, this.offer});
  final String text;
  final String time;
  final bool mine;
  final int? offer;
}

/// Gerçek zamanlı mesajlaşma ve teklif merkezi.
class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  int _sel = 0;
  bool _open = false; // mobilde sohbet açık mı
  final _input = TextEditingController();
  final _scroll = ScrollController();
  String _offerState = 'pending';

  late final List<List<_Msg>> _chats = [
    [
      const _Msg('Merhaba, Simental düve hâlâ satılık mı?', '14:05'),
      const _Msg('Merhaba, evet satılık. Aşıları tam, 4 aylık gebe.', '14:08', mine: true),
      const _Msg('Yerinde görmem mümkün mü?', '14:10'),
      const _Msg('Tabii, Oltu merkezdeyiz. Hafta sonu uygun.', '14:12', mine: true),
      const _Msg('Teklif', '14:30', offer: 120000),
      const _Msg('120.000 TL olur mu? Yarın gelip görebilirim.', '14:32'),
    ],
    [const _Msg('Erzurum – İstanbul için araç var mı?', '10:41', mine: true), const _Msg('Cuma sabahı araç müsait, rampa hazır.', '11:05')],
    [const _Msg('Şap aşıları tamamlandı, teşekkürler hocam.', 'Dün', mine: true), const _Msg('Aşı kayıtlarını sürü defterinize işledim.', 'Dün')],
    [const _Msg('Referanslarımı gönderdim, müsaitseniz arayayım.', 'Dün')],
    [const _Msg('10 ton süt yemi için fiyat alabilir miyim?', 'Pzt', mine: true), const _Msg('10 ton için nakliye dahil teklifimiz ektedir.', 'Pzt')],
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final t = _input.text.trim();
    if (t.isEmpty) {
      return;
    }
    final now = TimeOfDay.now();
    setState(() => _chats[_sel].add(_Msg(t, '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}', mine: true)));
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: ThMotion.base, curve: ThMotion.standard);
      }
    });
  }

  Widget _list(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), child: Text('Mesajlar', style: tt.h3)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(decoration: InputDecoration(hintText: 'Sohbet ara', prefixIcon: Icon(AppIcons.search, size: 18, color: c.textMuted))),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            children: [
              for (final (i, p) in chatPreviews.indexed)
                InkWell(
                  onTap: () => setState(() {
                    _sel = i;
                    _open = true;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    decoration: BoxDecoration(
                      color: i == _sel && !context.isMobile ? c.brandSoft : null,
                      border: Border(left: BorderSide(width: 3, color: i == _sel && !context.isMobile ? c.brandText : Colors.transparent)),
                    ),
                    child: Row(
                      children: [
                        InitialsAvatar(p.name, size: 46, verified: i < 3),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong))), Text(p.time, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5))]),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Expanded(child: Text(p.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: p.unread > 0 ? c.text : c.textMuted))),
                                  if (p.unread > 0)
                                    Container(
                                      margin: const EdgeInsets.only(left: 8),
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill),
                                      child: Text('${p.unread}', style: tt.caption.copyWith(color: c.onBrand, fontSize: 11, fontWeight: FontWeight.w700)),
                                    ),
                                ],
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
        ),
      ],
    );
  }

  Widget _bubble(BuildContext context, _Msg m) {
    final c = context.c;
    final tt = context.tt;
    if (m.offer != null) {
      return Align(
        alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 310,
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.gold.withValues(alpha: 0.4))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [Icon(AppIcons.handCoins, color: c.goldText, size: 20), const SizedBox(width: 8), Text('Fiyat teklifi', style: tt.label.copyWith(color: c.goldText))]),
              const SizedBox(height: 6),
              Text(fmtTl(m.offer!), style: tt.priceLg.copyWith(color: c.textStrong, fontSize: 28)),
              const SizedBox(height: 10),
              if (_offerState == 'pending')
                Row(
                  children: [
                    Expanded(child: FilledButton(onPressed: () => setState(() => _offerState = 'ok'), child: const Text('Kabul Et'))),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton(onPressed: () => setState(() => _offerState = 'no'), child: const Text('Reddet'))),
                  ],
                )
              else
                AppBadge(_offerState == 'ok' ? 'Teklif kabul edildi' : 'Teklif reddedildi', tone: _offerState == 'ok' ? Tone.success : Tone.danger, icon: _offerState == 'ok' ? AppIcons.checkCircle : AppIcons.close),
            ],
          ),
        ),
      );
    }
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: m.mine ? c.brand : c.surfaceRaised,
          border: m.mine ? null : Border.all(color: c.border),
          borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16), bottomLeft: Radius.circular(m.mine ? 16 : 4), bottomRight: Radius.circular(m.mine ? 4 : 16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(m.text, style: tt.body.copyWith(color: m.mine ? c.onBrand : c.text)),
            const SizedBox(height: 3),
            Text(m.time, style: tt.caption.copyWith(fontSize: 11, color: m.mine ? c.onBrand.withValues(alpha: 0.75) : c.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _chat(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final p = chatPreviews[_sel];
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
          child: Row(
            children: [
              if (context.isMobile) IconButton(tooltip: 'Geri', onPressed: () => setState(() => _open = false), icon: const Icon(AppIcons.arrowLeft)),
              InitialsAvatar(p.name, size: 42, verified: true),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)), Text('${p.role} • Çevrim içi', style: tt.caption.copyWith(color: c.success))])),
              IconButton(tooltip: 'Ara', onPressed: () {}, icon: const Icon(AppIcons.phone, size: 20)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(18),
            children: [
              Center(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: AppBadge(_sel < 2 ? 'Bugün' : 'Önceki', tone: Tone.neutral))),
              for (final m in _chats[_sel]) _bubble(context, m),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
          child: Row(
            children: [
              Expanded(child: TextField(controller: _input, onSubmitted: (_) => _send(), decoration: const InputDecoration(hintText: 'Mesaj yaz...'))),
              const SizedBox(width: 10),
              FilledButton(onPressed: _send, style: FilledButton.styleFrom(minimumSize: const Size(52, 50), padding: EdgeInsets.zero), child: const Icon(AppIcons.send, size: 20, semanticLabel: 'Gönder')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _info(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final l = listingById(chatPreviews[_sel].listingId)!;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('İlgili ilan', style: tt.label.copyWith(color: c.textMuted)),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: ThRadius.brMd, child: SizedBox(height: 158, child: ListingVisual(l))),
        const SizedBox(height: 14),
        Text(l.title, style: tt.title.copyWith(color: c.textStrong)),
        const SizedBox(height: 4),
        IconLabel(AppIcons.pin, l.location),
        const SizedBox(height: 10),
        Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText)),
        const SizedBox(height: 14),
        OutlinedButton(onPressed: () => context.go('/ilan/${l.id}'), child: const Text('İlanı Gör')),
        const SizedBox(height: 18),
        const Callout(title: 'Numaran gizli', text: 'Telefonun, sen paylaşmadıkça karşı tarafa gösterilmez.', icon: AppIcons.lock),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (context.isMobile) {
      return ColoredBox(color: c.surface, child: _open ? _chat(context) : _list(context));
    }
    return Padding(
      padding: EdgeInsets.all(context.gutter * 0.75),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brLg, border: Border.all(color: c.border), boxShadow: c.shadowMd),
        child: Row(
          children: [
            SizedBox(width: context.isDesktop ? 330 : 270, child: _list(context)),
            VerticalDivider(width: 1, color: c.border),
            Expanded(child: _chat(context)),
            if (context.isDesktop) ...[VerticalDivider(width: 1, color: c.border), SizedBox(width: 290, child: _info(context))],
          ],
        ),
      ),
    );
  }
}

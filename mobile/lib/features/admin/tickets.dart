import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'shared.dart';

Tone _tone(TicketStatus status) => switch (status) {
  TicketStatus.open => Tone.warning,
  TicketStatus.answered => Tone.success,
  TicketStatus.closed => Tone.neutral,
};

String _nameOf(SupportTicket t) => t.user?.displayName ?? t.contactName ?? 'Ziyaretçi';

/// Yardım sayfasından yazılan destek talepleri.
class TicketListPage extends ConsumerStatefulWidget {
  const TicketListPage({super.key});

  @override
  ConsumerState<TicketListPage> createState() => _TicketListPageState();
}

class _TicketListPageState extends ConsumerState<TicketListPage> {
  TicketStatus _status = TicketStatus.open;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Destek',
    onRefresh: () => pullToRefresh(
      () => ref.invalidate(adminTicketPageProvider),
      () => ref.read(adminTicketPageProvider((status: _status, page: 1)).future),
    ),
    header: Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
      child: PillTabs(
        labels: [for (final s in TicketStatus.values) s.label],
        index: _status.index,
        onChanged: (i) => setState(() => _status = TicketStatus.values[i]),
      ),
    ),
    slivers: [
      PagedSliver<SupportTicket>(
        key: ValueKey(_status),
        page: (page) => adminTicketPageProvider((status: _status, page: page)),
        idOf: (t) => t.id,
        card: (t) => RecordCard(
          onTap: () => openSection<void>(context, _TicketPage(t)),
          leading: IconBox(t.isLive ? AppIcons.bolt : AppIcons.headset, tone: t.isLive ? Tone.danger : Tone.brand),
          title: '#${t.publicNo}  •  ${t.topic.label}',
          badges: [
            if (t.isLive) const AppBadge('Öncelikli', tone: Tone.danger),
            if (t.user == null) const AppBadge('Üye değil', tone: Tone.neutral),
          ],
          lines: [?t.preview, '${_nameOf(t)}  •  ${Fmt.dateTime(t.createdAt)}'],
          maxLines: 3,
          trailing: const OpenArrow(),
        ),
        empty: const EmptyState(
          title: 'Burada talep yok',
          text: 'Yardım sayfasından yazılanlar burada toplanır; öncelikli olanlar üstte durur.',
          icon: AppIcons.headset,
        ),
      ),
    ],
  );
}

/// Tek talebin yazışması.
class _TicketPage extends ConsumerStatefulWidget {
  const _TicketPage(this.ticket);

  /// Listedeki özet; yazışma ayrıca yüklenir.
  final SupportTicket ticket;

  @override
  ConsumerState<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends ConsumerState<_TicketPage> {
  /// İstek gönderilirken geri tuşu sayfayı kapatmaz; sonucu görülmeden kalmasın.
  bool _sending = false;

  Future<bool> _send(Future<void> Function(SupportRepository repository) action, String success) async {
    _sending = true;
    final done = await runAction(context, () => action(ref.read(supportRepositoryProvider)), success: success);
    _sending = false;
    if (done && mounted) {
      ref.invalidate(ticketProvider(widget.ticket.id));
      refreshQueues(ref);
    }
    return done;
  }

  Future<bool> _reply(SupportTicket t, String text) =>
      _send((r) => r.reply(t.id, text), t.user == null ? 'Yanıt kaydedildi.' : 'Yanıt gönderildi.');

  /// Kapanan talepten listeye dönülür; sıradaki talep orada en üsttedir.
  Future<void> _close(SupportTicket t) async {
    final closed = await _send((r) => r.close(t.id), 'Talep kapatıldı.');
    if (closed && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = ticketProvider(widget.ticket.id);
    return LeaveGuard(
      unsaved: () => false,
      busy: () => _sending,
      child: AppPage(
        title: 'Talep #${widget.ticket.publicNo}',
        onRefresh: () => pullToRefresh(() => ref.invalidate(provider), () => ref.read(provider.future)),
        children: [
          AsyncBody(
            ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            loading: const CardSkeletons(count: 2),
            builder: (t) => _content(context, t),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, SupportTicket t) {
    final c = context.c;
    final tt = context.tt;
    final contact = t.contact;
    final byMail = contact != null && contact.contains('@');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AppBadge(t.status.label, tone: _tone(t.status)),
                  if (t.isLive) const AppBadge('Öncelikli', tone: Tone.danger, icon: AppIcons.bolt),
                ],
              ),
              const SizedBox(height: 10),
              Text(t.topic.label, style: tt.h3.copyWith(color: c.textStrong)),
              const SizedBox(height: 3),
              Text('${_nameOf(t)}  •  ${Fmt.dateTime(t.createdAt)}', style: tt.bodySm.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        if (t.user == null)
          Callout(
            title: 'Bu kişi üye değil',
            text: contact == null
                ? 'İletişim bilgisi bırakmamış; buraya yazdığın yanıtı göremez.'
                : 'Buraya yazdığın yanıt ona ulaşmaz. Yanıtını $contact üzerinden de ilet.',
            tone: Tone.warning,
            action: contact == null
                ? null
                : OutlinedButton.icon(
                    onPressed: () => runAction(
                      context,
                      () => byMail ? openLink('${Uri(scheme: 'mailto', path: contact)}') : callPhone(contact),
                    ),
                    icon: Icon(byMail ? AppIcons.envelope : AppIcons.phone, size: 19),
                    label: Text(byMail ? 'E-posta Yaz' : 'Ara'),
                  ),
          ),
        Panel(
          title: 'Yazışma',
          icon: AppIcons.messages,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ThreadMessages(t.messages),
              const SizedBox(height: 14),
              ReplyBox(
                maxLength: 4000,
                hint: t.status == TicketStatus.closed ? 'Talep kapalı; yanıt yazarsan yeniden açılır' : 'Yanıtını yaz',
                onSend: (text) => _reply(t, text),
              ),
            ],
          ),
        ),
        if (t.status != TicketStatus.closed)
          ActionButton(label: 'Talebi Kapat', icon: AppIcons.checkCircle, outlined: true, onPressed: () => _close(t)),
      ],
    );
  }
}

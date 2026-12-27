import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'help.dart' show ticketTone;

/// Üyenin destek talebi: ekiple yazışması ve talebi kapatması.
class TicketScreen extends ConsumerWidget {
  const TicketScreen({super.key, required this.id});

  final String id;

  void _refresh(WidgetRef ref) => ref
    ..invalidate(ticketProvider(id))
    ..invalidate(ticketsProvider);

  Future<bool> _reply(BuildContext context, WidgetRef ref, String text) async {
    final repo = ref.read(supportRepositoryProvider);
    final sent = await runAction(context, () => repo.reply(id, text), success: 'Mesajın bize ulaştı.');
    if (sent && context.mounted) _refresh(ref);
    return sent;
  }

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(supportRepositoryProvider);
    final closed = await runAction(context, () => repo.close(id), success: 'Talebin kapatıldı.');
    if (closed && context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isSignedInProvider)) {
      return const AppPage(
        title: 'Destek Talebi',
        children: [SignInPanel(title: 'Talebin burada', text: 'Yazışmanı görmek için giriş yap.')],
      );
    }
    final ticket = ref.watch(ticketProvider(id));
    final no = ticket.value?.publicNo;
    return AppPage(
      title: no == null ? 'Destek Talebi' : 'Talep #$no',
      onRefresh: () {
        ref.invalidate(ticketProvider(id));
        return runAction(context, () => ref.read(ticketProvider(id).future));
      },
      children: [
        AsyncBody(
          ticket,
          onRetry: () => ref.invalidate(ticketProvider(id)),
          loading: const SkeletonRows(count: 4),
          builder: (t) => _thread(context, ref, t),
        ),
      ],
    );
  }

  Widget _thread(BuildContext context, WidgetRef ref, SupportTicket t) {
    final c = context.c;
    final tt = context.tt;
    final closed = t.status == TicketStatus.closed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppBadge(t.status.label, tone: ticketTone(t.status)),
              const SizedBox(height: 10),
              Text(t.topic.label, style: tt.h3.copyWith(color: c.textStrong)),
              const SizedBox(height: 3),
              Text('${Fmt.dateLong(t.createdAt)} tarihinde açıldı', style: tt.bodySm.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        Panel(
          title: 'Yazışma',
          icon: AppIcons.messages,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sunucu kimin yazdığını yalnızca ekip / üye diye ayırır; burada üye okuyanın kendisidir.
              ThreadMessages([
                for (final m in t.messages)
                  ThreadMessage(body: m.body, createdAt: m.createdAt, isStaff: m.isStaff, isMine: !m.isStaff),
              ]),
              const SizedBox(height: 14),
              ReplyBox(
                maxLength: 4000,
                hint: closed ? 'Yazarsan talebin yeniden açılır' : 'Eklemek istediğini yaz',
                onSend: (text) => _reply(context, ref, text),
              ),
            ],
          ),
        ),
        if (!closed)
          ActionButton(
            label: 'Sorunum Çözüldü',
            icon: AppIcons.checkCircle,
            outlined: true,
            onPressed: () => _close(context, ref),
          ),
      ],
    );
  }
}

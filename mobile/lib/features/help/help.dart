import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../trust/folded_list.dart';

Tone ticketTone(TicketStatus status) => switch (status) {
  TicketStatus.open => Tone.warning,
  TicketStatus.answered => Tone.success,
  TicketStatus.closed => Tone.neutral,
};

/// Yardım merkezi: destek talepleri, aranabilen sık sorulanlar ve iletişim yolları.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(faqsProvider)
      ..invalidate(ticketsProvider)
      ..invalidate(appConfigProvider);
    await runAction(context, () => ref.read(faqsProvider.future));
  }

  /// Destek talebi açar; [liveHours] verilirse öncelikli kuyruğa düşer.
  Future<void> _write({String? liveHours}) async {
    final live = liveHours != null;
    final member = ref.read(isSignedInProvider);
    late SupportTicket ticket;
    var contact = '';
    // Yanıtı yolda kaybolan istek yeniden gönderilirse ikinci talep açılmaz.
    final requestId = const Uuid().v4();
    final sent = await saveSheet(
      context,
      title: live ? 'Öncelikli Destek' : 'Bize Yaz',
      subtitle: live ? 'Yanıt saatleri: $liveHours' : 'Sorununu ayrıntılı anlat',
      submit: 'Talep Oluştur',
      note: member ? null : 'Adını ve iletişim bilgini yalnızca bu talebi yanıtlamak için kullanırız.',
      fields: [
        FieldSpec('topic', 'Konu', options: [for (final t in TicketTopic.values) t.label]),
        if (!member) ...[
          const FieldSpec('name', 'Ad soyad', keyboard: TextInputType.name),
          FieldSpec(
            'contact',
            'E-posta veya telefon',
            keyboard: TextInputType.emailAddress,
            validator: (s) => Validators.email(s) == null || Validators.isValidPhone(s)
                ? null
                : 'Geçerli bir e-posta ya da telefon yaz',
          ),
        ],
        FieldSpec(
          'text',
          'Mesajın',
          hint: 'Nasıl yardımcı olabiliriz?',
          lines: 4,
          formatters: [LengthLimitingTextInputFormatter(4000)],
          validator: (s) => s.length < 5 ? 'Biraz daha ayrıntı yaz' : null,
        ),
      ],
      onSave: (v, _) async {
        contact = v['contact'] ?? '';
        ticket = await ref
            .read(supportRepositoryProvider)
            .create(
              topic: TicketTopic.values.firstWhere((t) => t.label == v['topic']),
              body: v['text']!,
              isLive: live,
              contactName: v['name'],
              contact: v['contact'],
              clientId: requestId,
            );
      },
    );
    if (!sent || !mounted) return;
    if (member) {
      ref.invalidate(ticketsProvider);
      showToast(context, 'Talebin bize ulaştı. Yanıtlayınca haber vereceğiz.');
      unawaited(context.push('/talep/${ticket.id}'));
      return;
    }
    await showAppSheet<void>(
      context,
      (context) => AppSheet(
        title: 'Talebin Bize Ulaştı',
        subtitle: 'Talep no #${ticket.publicNo}',
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tamam'))],
        child: Text(
          'Yanıtımızı $contact üzerinden ileteceğiz.',
          style: context.tt.body.copyWith(color: context.c.textSecondary),
        ),
      ),
    );
  }

  Widget _questions(List<Faq> faqs) {
    if (faqs.isEmpty) {
      return const EmptyState(
        title: 'Henüz soru eklenmedi',
        text: 'Aklına takılanı aşağıdan bize yazabilirsin.',
        icon: AppIcons.help,
      );
    }
    final words = _search.text.trNormalized.split(' ').where((w) => w.isNotEmpty);
    final found = [
      for (final f in faqs)
        if ('${f.question} ${f.answer}'.trNormalized case final text when words.every(text.contains)) f,
    ];
    if (found.isEmpty) {
      return const EmptyState(
        title: 'Bu konuda soru yok',
        text: 'Başka bir kelime dene ya da aşağıdan bize yaz.',
        icon: AppIcons.search,
      );
    }
    return MenuGroup(
      title: 'Sık sorulan sorular',
      children: [
        Column(
          children: [
            for (final (i, f) in found.indexed) ...[
              if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: context.c.borderSoft),
              _Question(f, key: ValueKey(f.id), open: i == 0),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final faqs = ref.watch(faqsProvider);
    final config = ref.watch(appConfigProvider).value ?? const AppConfig();
    final tickets = ref.watch(ticketsProvider).value ?? const <SupportTicket>[];
    final searching = _search.text.trim().isNotEmpty;
    final contacts = [
      if (config.supportHours case final hours?)
        MenuTile(
          icon: AppIcons.headset,
          title: 'Öncelikli destek',
          subtitle: hours,
          onTap: () => _write(liveHours: hours),
        ),
      if (config.supportPhone case final phone?)
        MenuTile(
          icon: AppIcons.phone,
          title: 'Telefon',
          subtitle: Fmt.phonePretty(phone),
          onTap: () => runAction(context, () => callPhone(phone)),
        ),
      if (config.supportEmail case final email?)
        MenuTile(
          icon: AppIcons.envelope,
          title: 'E-posta',
          subtitle: email,
          onTap: () => runAction(context, () => openLink('${Uri(scheme: 'mailto', path: email)}')),
        ),
    ];
    return AppPage(
      title: 'Yardım Merkezi',
      spacing: 20,
      onRefresh: _refresh,
      header: faqs.value?.isEmpty ?? true
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
              child: SearchField(controller: _search, hint: 'Sorularda ara', onChanged: (_) => setState(() {})),
            ),
      bottom: BottomActions(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _write,
              icon: const Icon(AppIcons.envelope, size: 20),
              label: const Text('Bize Yaz'),
            ),
          ),
        ],
      ),
      children: [
        if (tickets.isNotEmpty && !searching)
          Panel(
            title: 'Destek taleplerin',
            icon: AppIcons.headset,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: FoldedList(divided: true, children: [for (final t in tickets) _TicketRow(t)]),
          ),
        AsyncBody(
          faqs,
          onRetry: () => ref.invalidate(faqsProvider),
          loading: const SkeletonRows(count: 5),
          builder: _questions,
        ),
        if (!searching) ...[
          if (contacts.isNotEmpty) MenuGroup(title: 'Bize ulaş', children: contacts),
          MenuGroup(
            children: [
              MenuTile(
                icon: AppIcons.trust,
                title: 'Güven Sistemi',
                subtitle: config.escrowEnabled ? 'Emanet ve doğrulama' : 'Doğrulama ve güvenli alışveriş',
                onTap: () => context.push('/guven-sistemi'),
              ),
              MenuTile(icon: AppIcons.shield, title: 'KVKK Aydınlatma Metni', onTap: () => context.push('/kvkk')),
            ],
          ),
        ],
      ],
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow(this.ticket);

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final t = ticket;
    return InkWell(
      onTap: () => context.push('/talep/${t.id}'),
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.topic.label, style: tt.label.copyWith(color: c.textStrong)),
                  if (t.preview case final preview?) ...[
                    const SizedBox(height: 2),
                    Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppBadge(t.status.label, tone: ticketTone(t.status)),
                      Text(
                        'Talep #${t.publicNo}  •  ${Fmt.date(t.createdAt)}',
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

/// Dokununca yanıtı açılan soru.
class _Question extends StatefulWidget {
  const _Question(this.faq, {super.key, required this.open});

  final Faq faq;

  /// Açılışta yanıtı görünür mü?
  final bool open;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      widget.faq.question,
                      style: tt.subtitle.copyWith(color: _open ? c.brandText : c.textStrong),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: ThMotion.base,
                    child: Icon(AppIcons.down, size: 17, color: _open ? c.brandText : c.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: ThMotion.base,
          curve: ThMotion.standard,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(widget.faq.answer, style: tt.body.copyWith(color: c.textSecondary, height: 1.5)),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

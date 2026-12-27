import 'dart:async';

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'bubbles.dart';
import 'chat_actions.dart';
import 'composer.dart';
import 'load_more.dart';
import 'offer_card.dart';
import 'outbox.dart';
import 'talks.dart';

/// Tek sohbet: karşı taraf, konuşulan ilan, mesajlar ve yazma satırı.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(isSignedInProvider)
      ? _Chat(id, key: ValueKey(id))
      : const AppPage(
          title: 'Sohbet',
          children: [
            SignInPanel(
              title: 'Mesajların burada',
              text: 'Satıcılarla yazışmak ve tekliflerini yönetmek için giriş yap.',
              icon: AppIcons.messages,
            ),
          ],
        );
}

class _Chat extends ConsumerStatefulWidget {
  const _Chat(this.id, {super.key});

  final String id;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  late final _actions = ChatActions(context, ref, widget.id);
  late final AppLifecycleListener _lifecycle;
  late final Timer _tick;
  final _scroll = ScrollController();

  /// Eski mesajlara bakılırken ekrandaki en yeni mesaj. Ondan sonra gelenler okunan yeri
  /// kaydırmasın diye listeye girmez; sayıları "en alta in" düğmesinde görünür.
  int? _pinned;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // "Çevrim içi / son görülme" bilgisi sohbet açıkken de doğru kalsın.
    _tick = Timer.periodic(const Duration(minutes: 2), (_) {
      if (_visible) unawaited(_actions.chat.refresh());
    });
    // Telefon cepteyken gelen mesaj okundu sayılmasın: sohbet canlı akışı bırakır,
    // uygulamaya dönülünce yeniden okunur.
    _lifecycle = AppLifecycleListener(onHide: () => ref.invalidate(chatProvider(widget.id)));
  }

  @override
  void dispose() {
    _tick.cancel();
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _visible {
    final state = WidgetsBinding.instance.lifecycleState;
    return (state == null || state == AppLifecycleState.resumed) && TickerMode.getValuesNotifier(context).value.enabled;
  }

  void _onScroll() {
    final away = _scroll.offset > 120;
    if (away == (_pinned != null)) return;
    final newest = ref.read(chatProvider(widget.id)).value?.messages.lastWhereOrNull((m) => !m.isSending)?.id;
    setState(() => _pinned = away ? newest : null);
  }

  void _toLatest() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    if (_pinned != null) setState(() => _pinned = null);
    // Uzaktan inerken yolun tamamı değil, yalnızca sonu kayar.
    if (_scroll.offset > 600) _scroll.jumpTo(600);
    unawaited(_scroll.animateTo(0, duration: ThMotion.base, curve: ThMotion.standard));
  });

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(chatProvider(widget.id));
    final unsent = ref.watch(outboxProvider(widget.id));
    final phoneShown = ref.watch(accountProvider.select((a) => a.value?.account.showPhoneOnListings ?? false));
    if (value case AsyncValue(hasValue: false, isLoading: false, error: NotFoundFailure())) return const _NoChat();
    final talk = value.value?.conversation;
    final blockedByMe =
        (talk?.blocked ?? false) &&
        (ref.watch(blockedUsersProvider).value?.any((u) => u.id == talk?.other?.id) ?? false);
    final messages = value.value?.messages ?? const <ChatMessage>[];
    final shown = _pinned == null ? messages : messages.where((m) => m.isMine || m.id <= _pinned!).toList();
    return Scaffold(
      backgroundColor: context.c.bg,
      appBar: AppBar(
        toolbarHeight: 62,
        centerTitle: false,
        titleSpacing: 0,
        title: talk == null ? const Text('Sohbet') : _Header(talk),
        actions: [
          if (talk != null && !talk.isGone) _PhoneButton(onPressed: () => _actions.showPhone(talk)),
          if (talk != null)
            IconButton(
              tooltip: 'Seçenekler',
              onPressed: () =>
                  _actions.showMenu(talk, blockedByMe: blockedByMe, phoneShown: phoneShown, onOffered: _toLatest),
              icon: const Icon(AppIcons.more, size: 25),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (talk?.listing != null)
            _ListingStrip(
              talk!,
              onOffer: () async {
                if (await _actions.makeOffer(talk)) _toLatest();
              },
            ),
          Expanded(
            child: AsyncBody(
              value,
              onRetry: () => ref.invalidate(chatProvider(widget.id)),
              loading: const _Skeleton(),
              builder: (s) => _messages(s, shown, unsent),
            ),
          ),
        ],
      ),
      floatingActionButton: _pinned == null ? null : _DownButton(messages.length - shown.length, onPressed: _toLatest),
      bottomNavigationBar: talk == null ? null : _bottom(talk, blockedByMe: blockedByMe),
    );
  }

  Widget _bottom(Conversation talk, {required bool blockedByMe}) {
    if (!talk.isGone && !talk.blocked) return Composer(widget.id, onSent: _toLatest);
    return ComposerBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            talk.isGone
                ? 'Bu üye artık TarımHayat’ta değil.'
                : (blockedByMe ? 'Bu üyeyi engelledin.' : 'Bu üyeyle mesajlaşamazsın.'),
            textAlign: TextAlign.center,
            style: context.tt.body.copyWith(color: context.c.textSecondary),
          ),
          if (blockedByMe && !talk.isGone)
            TextButton(
              onPressed: () => _actions.setBlocked(talk.other!, blocked: false),
              child: const Text('Engeli kaldır'),
            ),
        ],
      ),
    );
  }

  Widget _messages(ChatState s, List<ChatMessage> messages, List<Unsent> unsent) {
    final delivered = {for (final m in messages) m.clientId};
    final waiting = [
      for (final u in unsent)
        if (!delivered.contains(u.id)) u,
    ];
    if (messages.isEmpty && waiting.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyState(
            title: 'Sohbeti sen başlat',
            text: 'Aklındaki soruyu yaz; yanıt geldiğinde haber veririz.',
            icon: AppIcons.messages,
          ),
        ),
      );
    }
    // Liste ters çizilir: ilk satır en yeni mesajdır; eskiler sona eklenince görünen yer kaymaz.
    final rows = <Widget>[
      for (final u in waiting.reversed)
        Padding(
          key: ValueKey(u.id),
          padding: const EdgeInsets.only(top: 8),
          child: UnsentBubble(
            u,
            onRetry: () {
              unawaited(ref.read(outboxProvider(widget.id).notifier).retry(u));
              _toLatest();
            },
            onDiscard: () => ref.read(outboxProvider(widget.id).notifier).discard(u),
          ),
        ),
      ..._rows(s, messages).reversed,
      if (s.older != null)
        LoadMore(
          key: ValueKey('eski ${s.older}'),
          label: 'Daha eski mesajlar',
          onLoad: () => runAction(context, _actions.chat.loadOlder),
        ),
    ];
    final places = {for (final (i, row) in rows.indexed) row.key: i};
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      itemCount: rows.length,
      findChildIndexCallback: (key) => places[key],
      itemBuilder: (_, i) => rows[i],
    );
  }

  /// Mesaj satırları (eskiden yeniye); gün değişince önüne ayraç gelir.
  List<Widget> _rows(ChatState s, List<ChatMessage> messages) {
    final now = DateTime.now();
    final seen = s.conversation.otherLastReadId ?? 0;
    bool bubble(ChatMessage m) => m.type != MessageType.system && m.type != MessageType.offer;
    bool read(ChatMessage m) => m.isMine && !m.isSending && m.id <= seen;
    // Aynı kişinin art arda yazdıkları birbirine yakın durur.
    bool together(ChatMessage a, ChatMessage b) =>
        bubble(a) &&
        bubble(b) &&
        a.isMine == b.isMine &&
        DateUtils.isSameDay(a.createdAt, b.createdAt) &&
        b.createdAt.difference(a.createdAt).inMinutes < 5;
    final lastRead = messages.lastWhereOrNull((m) => bubble(m) && read(m));
    return [
      for (final (i, m) in messages.indexed)
        Column(
          key: ValueKey(m.clientId ?? m.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0 || !DateUtils.isSameDay(messages[i - 1].createdAt, m.createdAt))
              CenterNote(Fmt.chatDay(m.createdAt, now)),
            SizedBox(height: i > 0 && together(messages[i - 1], m) ? 3 : 9),
            switch (m.type) {
              MessageType.offer when m.offer != null => OfferCard(
                m,
                talk: s.conversation,
                actions: _actions,
                onOffered: _toLatest,
              ),
              MessageType.system => CenterNote(m.body ?? ''),
              _ => MessageBubble(
                m,
                read: read(m),
                lastRead: identical(m, lastRead),
                tail: i == messages.length - 1 || !together(m, messages[i + 1]),
                onLongPress: () => _actions.showMessageMenu(m),
              ),
            },
          ],
        ),
    ];
  }
}

/// Karşı tarafın adı ve çevrim içi bilgisi; dokununca profili açılır.
class _Header extends StatelessWidget {
  const _Header(this.talk);

  final Conversation talk;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final other = talk.isGone ? null : talk.other;
    final now = DateTime.now();
    final online = other?.isOnline(now) ?? false;
    final seen = other?.lastSeenAt;
    return InkWell(
      onTap: other == null ? null : () => context.push(other.routePath),
      borderRadius: ThRadius.brMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            InitialsAvatar(talk.name, size: 42, photo: other?.avatarPath, online: online),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          talk.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.title.copyWith(color: c.textStrong, height: 1.25),
                        ),
                      ),
                      if (other?.isVerified ?? false)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(AppIcons.verified, size: 17, color: c.brandText, semanticLabel: 'onaylı üye'),
                        ),
                    ],
                  ),
                  if (other != null)
                    Text(
                      [
                        if (online) 'Çevrim içi' else if (seen != null) Fmt.lastSeen(seen, now),
                        other.roleLabel,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.caption.copyWith(color: online ? c.success : c.textMuted, height: 1.25),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneButton extends StatefulWidget {
  const _PhoneButton({required this.onPressed});

  final Future<void> Function() onPressed;

  @override
  State<_PhoneButton> createState() => _PhoneButtonState();
}

class _PhoneButtonState extends State<_PhoneButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await widget.onPressed();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Telefonu göster',
    onPressed: _busy ? null : _run,
    icon: BusyIcon(AppIcons.phone, busy: _busy),
  );
}

/// Konuşulan ilan: fotoğrafı, fiyatı ve teklif düğmesi.
class _ListingStrip extends StatelessWidget {
  const _ListingStrip(this.talk, {required this.onOffer});

  final Conversation talk;
  final VoidCallback onOffer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final l = talk.listing!;
    // Yayından kalkan ilanın sayfasını yalnızca sahibi açabilir.
    const public = {ListingStatus.active, ListingStatus.reserved, ListingStatus.sold, ListingStatus.expired};
    final open = talk.isListingOwner || public.contains(l.status);
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: open ? () => context.push(l.routePath) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.borderSoft)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: ThRadius.brSm,
                child: SizedBox.square(dimension: 48, child: ListingVisual(l, iconSize: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySm.copyWith(color: c.text),
                    ),
                    const SizedBox(height: 1),
                    if (l.status.isLive)
                      FitText(
                        l.status == ListingStatus.active ? l.priceLabel : '${l.priceLabel} • ${l.status.label}',
                        style: tt.subtitle.copyWith(color: c.brandText, fontWeight: FontWeight.w700),
                      )
                    else
                      Text(l.status.label, style: tt.label.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (talk.canOffer && !talk.isListingOwner)
                FilledButton(
                  onPressed: onOffer,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    textStyle: tt.label.copyWith(fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Teklif Ver'),
                )
              else if (open)
                Icon(AppIcons.right, size: 16, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eski mesajlara bakarken en yeniye dönüş; arada gelen mesajların sayısı üstündedir.
class _DownButton extends StatelessWidget {
  const _DownButton(this.count, {required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => CountBadge(
    count,
    offset: const Offset(2, -4),
    child: DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: context.c.shadowMd),
      child: IconButton(
        tooltip: count > 0 ? '$count yeni mesaj' : 'En yeni mesajlar',
        onPressed: onPressed,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(46),
          backgroundColor: context.c.surfaceRaised,
          foregroundColor: context.c.text,
          shape: const CircleBorder(),
          side: BorderSide(color: context.c.border),
        ),
        icon: const Icon(AppIcons.down, size: 19),
      ),
    ),
  );
}

/// Olmayan ya da başkasına ait sohbet.
class _NoChat extends StatelessWidget {
  const _NoChat();

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Sohbet',
    children: [
      EmptyState(
        title: 'Sohbet bulunamadı',
        text: 'Bağlantı eski olabilir ya da sohbet başka bir hesaba aittir.',
        icon: AppIcons.messages,
        action: FilledButton(onPressed: () => context.go('/mesajlar'), child: const Text('Mesajlara Dön')),
      ),
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: ListView(
      reverse: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        for (final (mine, width, height) in const [
          (true, 170.0, 42.0),
          (false, 230.0, 64.0),
          (false, 140.0, 42.0),
          (true, 210.0, 64.0),
          (false, 190.0, 42.0),
        ])
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SkeletonBox(width: width, height: height, radius: 18),
            ),
          ),
      ],
    ),
  );
}

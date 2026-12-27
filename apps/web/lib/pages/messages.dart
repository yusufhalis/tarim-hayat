import 'dart:async';

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/browser.dart';
import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/requests.dart';
import '../widgets/ui.dart';

/// Kapanan hesapta karşı tarafın adı.
const _goneName = 'Ayrılmış üye';

/// Mesajlaşma ve teklif merkezi. Açık sohbet adrestedir: `?sohbet=<kimlik>`.
class MessagesPage extends ConsumerStatefulWidget {
  const MessagesPage({super.key, this.conversationId});

  final String? conversationId;

  @override
  ConsumerState<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends ConsumerState<MessagesPage> {
  final _search = TextEditingController();
  Timer? _typing;
  String _query = '';
  int _tab = 0;
  int _box = 0;

  /// Geniş ekranda kendiliğinden açılan ilk sohbet; başka sohbete mesaj gelince değişmez.
  String? _first;

  /// Arşivden sonra "daha fazla" ile yüklenenler de baştan okunsun diye.
  int _version = 0;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _open(String id) => context.go('/mesajlar?sohbet=$id');

  void _onSearch(String text) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  void _archiveChanged() {
    ref
      ..invalidate(conversationsProvider)
      ..invalidate(archivedConversationsProvider);
    setState(() {
      _first = null;
      _version++;
    });
    context.go('/mesajlar');
  }

  Widget _list(BuildContext context, String? selected) {
    final pending = ref.watch(badgesProvider.select((b) => b.value?.pendingOffers ?? 0));
    const side = EdgeInsets.symmetric(horizontal: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), child: Text('Mesajlar', style: context.tt.h3)),
        Padding(padding: side, child: PillTabs(labels: const ['Sohbet', 'Teklif', 'Arşiv'], index: _tab, expand: true, onChanged: (i) => setState(() => _tab = i))),
        const SizedBox(height: 10),
        Padding(
          padding: side,
          child: _tab == 1
              ? Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoicePill(label: pending > 0 ? 'Gelen ($pending)' : 'Gelen', selected: _box == 0, onTap: () => setState(() => _box = 0)),
                    ChoicePill(label: 'Gönderilen', selected: _box == 1, onTap: () => setState(() => _box = 1)),
                  ],
                )
              : TextField(controller: _search, onChanged: _onSearch, decoration: InputDecoration(hintText: 'Sohbet ara', prefixIcon: Icon(AppIcons.search, size: 18, color: context.c.textMuted))),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _tab == 1
              ? _OfferList(key: ValueKey(_box), box: _box == 0 ? 'received' : 'sent', onOpen: _open)
              : _ConversationList(key: ValueKey((_tab, _query, _version)), query: _query, archived: _tab == 2, selected: selected, onOpen: _open),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (!ref.watch(isSignedInProvider)) {
      return const PageBody(maxWidth: 760, children: [SignInPanel(title: 'Mesajların burada', text: 'Satıcılarla yazışmak ve tekliflerini yönetmek için giriş yap.')]);
    }
    final id = widget.conversationId;
    if (context.isMobile) {
      return ColoredBox(
        color: c.surface,
        child: Material(
          type: MaterialType.transparency,
          child: id == null ? _list(context, null) : _Chat(id, key: ValueKey(id), onBack: () => context.go('/mesajlar'), onArchiveChanged: _archiveChanged),
        ),
      );
    }
    if (id == null) _first ??= ref.watch(conversationsProvider('')).value?.items.firstOrNull?.id;
    final selected = id ?? _first;
    return Padding(
      padding: EdgeInsets.all(context.gutter * 0.75),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brLg, border: Border.all(color: c.border), boxShadow: c.shadowMd),
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            children: [
              SizedBox(width: context.isDesktop ? 330 : 270, child: _list(context, selected)),
              VerticalDivider(width: 1, color: c.border),
              Expanded(
                child: selected == null
                    ? const Center(child: EmptyState(title: 'Bir sohbet seç', text: 'Listeden bir sohbet açtığında mesajlar burada görünür.', icon: AppIcons.messages, compact: true))
                    : _Chat(selected, key: ValueKey(selected), onArchiveChanged: _archiveChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Listelerin sonundaki düğme.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onPressed});

  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(14), child: Center(child: ActionButton(label: 'Daha fazla', outlined: true, onPressed: onPressed)));
}

/// Sohbet listesi. İlk sayfa canlı yenilenir, eskiler düğmeyle eklenir.
class _ConversationList extends ConsumerStatefulWidget {
  const _ConversationList({super.key, required this.query, required this.archived, required this.selected, required this.onOpen});

  final String query;
  final bool archived;
  final String? selected;
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<_ConversationList> createState() => _ConversationListState();
}

class _ConversationListState extends ConsumerState<_ConversationList> {
  /// "Daha fazla" ile gelenler; ilk sayfa da içindedir ki yeni mesajla aşağı kayan sohbet kaybolmasın.
  List<Conversation> _older = const [];
  String? _cursor;

  /// Burada açılan (okunan) sohbetler.
  final _opened = <String>{};

  Future<void> _more(CursorPage<Conversation> first) => runAction(context, () async {
        final fresh = _older.isEmpty;
        final next = await ref.read(messagingRepositoryProvider).conversations(query: widget.query.isEmpty ? null : widget.query, archived: widget.archived, before: fresh ? first.nextCursor : _cursor);
        if (!mounted) return;
        setState(() {
          _older = [...fresh ? first.items : _older, ...next.items];
          _cursor = next.nextCursor;
        });
      });

  @override
  Widget build(BuildContext context) {
    if (widget.selected != null) _opened.add(widget.selected!);
    final provider = widget.archived ? archivedConversationsProvider(widget.query) : conversationsProvider(widget.query);
    return AsyncBody(
      ref.watch(provider),
      compact: true,
      onRetry: () => ref.invalidate(provider),
      builder: (first) {
        final live = {for (final x in first.items) x.id};
        final all = {for (final x in [..._older, ...first.items]) x.id: x}.values.sorted((a, b) => (b.lastMessageAt ?? b.createdAt).compareTo(a.lastMessageAt ?? a.createdAt));
        if (all.isEmpty) return ListView(children: [_empty(context)]);
        final more = (_older.isEmpty ? first.nextCursor : _cursor) != null;
        return ListView.builder(
          itemCount: all.length + (more ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == all.length) return _MoreButton(onPressed: () => _more(first));
            final x = all[i];
            final read = x.id == widget.selected || (_opened.contains(x.id) && !live.contains(x.id));
            return _row(context, x, read ? 0 : x.unreadCount);
          },
        );
      },
    );
  }

  Widget _empty(BuildContext context) {
    if (widget.query.isNotEmpty) return const EmptyState(title: 'Sohbet bulunamadı', text: 'Üyenin adıyla ya da ilan başlığıyla ara.', icon: AppIcons.search, compact: true);
    if (widget.archived) return const EmptyState(title: 'Arşivin boş', text: 'Arşivlediğin sohbetler burada durur.', icon: AppIcons.package, compact: true);
    return EmptyState(
      title: 'Henüz mesajın yok',
      text: 'Bir ilan sahibine yazdığında sohbetin burada görünür.',
      icon: AppIcons.messages,
      compact: true,
      action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Göz At')),
    );
  }

  Widget _row(BuildContext context, Conversation x, int unread) {
    final c = context.c;
    final tt = context.tt;
    final name = x.other?.displayName ?? _goneName;
    final active = x.id == widget.selected && !context.isMobile;
    return InkWell(
      onTap: () => widget.onOpen(x.id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: active ? c.brandSoft : null,
          border: Border(left: BorderSide(width: 3, color: active ? c.brandText : Colors.transparent)),
        ),
        child: Row(
          children: [
            InitialsAvatar(name, size: 46, verified: x.other?.isVerified ?? false, photo: x.other?.avatarPath),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong))),
                      const SizedBox(width: 8),
                      Text(x.timeLabel(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text('${x.lastMessageMine ? 'Sen: ' : ''}${x.lastMessage ?? 'Henüz mesaj yok'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: unread > 0 ? c.text : c.textMuted)),
                      ),
                      if (unread > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill),
                          child: Text(unread > 99 ? '99+' : '$unread', style: tt.caption.copyWith(color: c.onBrand, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                    ],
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

/// Gelen ya da gönderilen teklifler; dokununca teklifin sohbeti açılır.
class _OfferList extends ConsumerStatefulWidget {
  const _OfferList({super.key, required this.box, required this.onOpen});

  final String box;
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<_OfferList> createState() => _OfferListState();
}

class _OfferListState extends ConsumerState<_OfferList> {
  List<OfferEntry> _older = const [];
  int _page = 1;

  Future<void> _more(Paged<OfferEntry> first) => runAction(context, () async {
        final next = await ref.read(messagingRepositoryProvider).offers(box: widget.box, page: _page + 1);
        if (!mounted) return;
        setState(() {
          _older = [..._older.isEmpty ? first.items : _older, ...next.items];
          _page++;
        });
      });

  @override
  Widget build(BuildContext context) {
    return AsyncBody(
      ref.watch(offersProvider(widget.box)),
      compact: true,
      onRetry: () => ref.invalidate(offersProvider(widget.box)),
      builder: (first) {
        final all = {for (final x in [..._older, ...first.items]) x.offer.id: x}.values.sorted((a, b) => b.offer.createdAt.compareTo(a.offer.createdAt));
        if (all.isEmpty) {
          return ListView(
            children: [
              EmptyState(title: 'Teklif yok', text: widget.box == 'received' ? 'İlanlarına gelen teklif ve talepler burada görünür.' : 'Verdiğin teklif ve talepleri buradan izlersin.', icon: AppIcons.handCoins, compact: true),
            ],
          );
        }
        final more = _page * first.pageSize < first.total;
        return ListView.builder(
          itemCount: all.length + (more ? 1 : 0),
          itemBuilder: (context, i) => i == all.length ? _MoreButton(onPressed: () => _more(first)) : _row(context, all[i]),
        );
      },
    );
  }

  Widget _row(BuildContext context, OfferEntry x) {
    final c = context.c;
    final tt = context.tt;
    final name = x.other?.displayName ?? _goneName;
    return InkWell(
      onTap: () => widget.onOpen(x.offer.conversationId),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialsAvatar(name, size: 46, verified: x.other?.isVerified ?? false, photo: x.other?.avatarPath),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong))),
                      const SizedBox(width: 8),
                      Text(Fmt.relativeTime(x.offer.createdAt, DateTime.now()), style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(x.offer.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.text)),
                  if (x.listing != null) Text(x.listing!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                  const SizedBox(height: 7),
                  _offerBadge(x.offer),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

AppBadge _offerBadge(Offer o) => switch (o.status) {
      OfferStatus.pending => AppBadge(o.isMine ? 'Yanıt bekliyor' : 'Yanıtını bekliyor', tone: Tone.warning, icon: AppIcons.clock),
      OfferStatus.accepted || OfferStatus.completed => AppBadge(o.status.label, tone: Tone.success, icon: AppIcons.checkCircle),
      OfferStatus.rejected || OfferStatus.cancelled => AppBadge(o.status.label, tone: Tone.danger, icon: AppIcons.close),
      _ => AppBadge(o.status.label, tone: Tone.neutral),
    };

/// Teklif türünün simgesi ve kartta gösterilecek ayrıntıları (tutar ayrıca yazılır).
(IconData, List<String>) _offerInfo(Offer o) {
  final d = o.details;
  String? province(String key) => switch (d[key]) { final Map<dynamic, dynamic> m => m['province_name']?.toString(), _ => null };
  final start = o.startDate;
  final end = o.endDate;
  final at = o.scheduledAt;
  return switch (o.kind) {
    OfferKind.price => (AppIcons.handCoins, [if (d['listing_price'] case final num p when p > 0 && p != o.amount) 'İlan fiyatı ${Fmt.price(p)}']),
    OfferKind.rental => (AppIcons.calendar, [if (start != null && end != null) '${Fmt.dateLong(start)} – ${Fmt.dateLong(end)} (${(DateUtils.dateOnly(end).difference(DateUtils.dateOnly(start)).inHours / 24).round() + 1} gün)']),
    OfferKind.bulkOrder => (AppIcons.package, [o.summary.split(': ').last, if (d['delivery_included'] == true) 'Nakliye dahil']),
    OfferKind.appointment => (
        AppIcons.vet,
        [
          if (at != null) '${Fmt.dateLongWithDay(at)}, ${Fmt.time(at)}',
          if (ListingLabels.vetService[d['service']] case final String service) service,
          if (d['animal_count'] case final num n) '${Fmt.count(n)} hayvan',
        ]
      ),
    OfferKind.application => (AppIcons.briefcase, [if (start != null) 'Başlangıç ${Fmt.dateLong(start)}', if (d['experience_years'] case final num y) '${Fmt.count(y)} yıl deneyim']),
    OfferKind.transport => (
        AppIcons.truck,
        [
          if (province('from') != null && province('to') != null) '${province('from')} → ${province('to')}',
          if (start != null) Fmt.dateLong(start),
          if (d['distance_km'] case final num km) 'Yaklaşık ${Fmt.count(km)} km',
        ]
      ),
  };
}

/// Sohbet ekinin süreli adresi; açık kaldığı sürece süresi dolmadan yenilenir.
final _attachmentUrl = FutureProvider.autoDispose.family<String, String>((ref, path) {
  final timer = Timer(const Duration(minutes: 25), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(fileStoreProvider).signedUrl(FileBucket.chatMedia, path);
});

/// Açık sohbet; masaüstünde yanında ilgili ilan görünür.
class _Chat extends ConsumerStatefulWidget {
  const _Chat(this.id, {super.key, required this.onArchiveChanged, this.onBack});

  final String id;
  final VoidCallback onArchiveChanged;

  /// Mobilde listeye dönüş.
  final VoidCallback? onBack;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final Timer _tick;
  bool _uploading = false;
  bool _loadingOlder = false;
  bool _olderFailed = false;

  ChatNotifier get _chat => ref.read(chatProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // Liste ters çizilir: "son", en eski mesajdır.
      if (_scroll.position.extentAfter < 240 && !_olderFailed) unawaited(_loadOlder());
    });
    // "Çevrim içi / son görülme" bilgisi sohbet açıkken de doğru kalsın.
    _tick = Timer.periodic(const Duration(minutes: 2), (_) => unawaited(_chat.refresh()));
  }

  @override
  void dispose() {
    _tick.cancel();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || ref.read(chatProvider(widget.id)).value?.older == null) return;
    setState(() => _loadingOlder = true);
    final ok = await runAction(context, _chat.loadOlder);
    if (!mounted) return;
    setState(() {
      _loadingOlder = false;
      _olderFailed = !ok;
    });
  }

  void _toLatest() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) unawaited(_scroll.animateTo(0, duration: ThMotion.base, curve: ThMotion.standard));
      });

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    _focus.requestFocus();
    _toLatest();
    final ok = await runAction(context, () => _chat.send(text));
    if (!ok && mounted && _input.text.isEmpty) _input.text = text; // Yazdığı kaybolmasın.
  }

  Future<void> _attach() async {
    final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Fotoğraf veya PDF', extensions: ['pdf'], webWildCards: ['image/*'])]);
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    final ok = await runAction(context, () async {
      final bytes = await file.readAsBytes();
      final dot = file.name.lastIndexOf('.');
      if (file.name.toLowerCase().endsWith('.pdf')) {
        if (bytes.length > 10 * 1024 * 1024) throw const ValidationFailure(message: 'Belge en çok 10 MB olabilir.');
        await _chat.sendFile(bytes, name: file.name, extension: 'pdf', contentType: 'application/pdf');
      } else {
        final photo = await preparePhoto(bytes);
        await _chat.sendFile(photo.full, name: '${dot > 0 ? file.name.substring(0, dot) : file.name}.jpg', extension: 'jpg', contentType: 'image/jpeg');
      }
    });
    if (!mounted) return;
    setState(() => _uploading = false);
    if (ok) _toLatest();
  }

  Future<void> _act(Future<Object?> Function(MessagingRepository repo) action, String success) => runAction(context, () => _chat.act(action), success: success);

  /// İlanın sahibi sohbette karşı teklif verir, öteki taraf teklif verir.
  String _offerLabel(Listing l) => l.seller != null && l.seller!.id == ref.read(currentUserIdProvider) ? 'Karşı Teklif Ver' : 'Teklif Ver';

  Future<void> _makeOffer(Conversation s) async {
    final l = s.listing!;
    final ok = await saveDialog(
      context,
      title: _offerLabel(l),
      subtitle: '${l.title} • ${l.priceLabel}',
      icon: AppIcons.handCoins,
      submit: 'Teklifi Gönder',
      fields: [
        FieldSpec('amount', 'Teklif tutarı', keyboard: TextInputType.number, suffix: 'TL', validator: (v) => (Fmt.parse(v) ?? 0) <= 0 ? 'Geçerli bir tutar yaz' : null),
        FieldSpec('note', 'Not', hint: 'Ödeme ve teslim tercihini yazabilirsin', lines: 3, required: false, formatters: noteLimit),
      ],
      onSave: (v, _) => _chat.act((r) => r.offer(amount: Fmt.parse(v['amount'])!.toDouble(), conversationId: widget.id, note: v['note']!.isEmpty ? null : v['note'])),
    );
    if (!ok || !mounted) return;
    showToast(context, 'Teklifin gönderildi.');
    _toLatest();
  }

  Future<void> _cancelOffer(Offer o, {required bool blocked}) async {
    final ok = await saveDialog(
      context,
      title: '${o.kind.label} iptal edilsin mi?',
      subtitle: 'Karşı tarafa haber verilir; geri alınamaz.',
      icon: AppIcons.warning,
      submit: 'İptal Et',
      // Engelli üyeye not iletilmez.
      fields: [if (!blocked) FieldSpec('note', 'Neden', hint: 'Kısaca açıklarsan karşı taraf ona göre davranır', lines: 3, required: false, formatters: noteLimit)],
      onSave: (v, _) => _chat.act((r) => r.close(o.id, completed: false, note: v['note']?.isEmpty ?? true ? null : v['note'])),
    );
    if (ok && mounted) showToast(context, 'İptal edildi.');
  }

  Future<void> _completeOffer(Offer o) async {
    final ok = await confirmDialog(context, title: 'İş tamamlandı mı?', text: 'Onaylarsan kayıt "Tamamlandı" olarak kapanır; geri alınamaz.', action: 'Evet, Tamamlandı', icon: AppIcons.handshake);
    if (ok && mounted) await _act((r) => r.close(o.id, completed: true), 'Tamamlandı olarak işaretlendi.');
  }

  Future<void> _showPhone(String name) => runAction(context, () async {
        final phone = await ref.read(messagingRepositoryProvider).revealPhone(widget.id);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (context) => AppDialog(
            title: name,
            subtitle: 'Telefon numarası',
            icon: AppIcons.phone,
            width: 380,
            actions: [
              TextButton(
                onPressed: () {
                  unawaited(Clipboard.setData(ClipboardData(text: Fmt.phonePretty(phone))));
                  Navigator.of(context).pop();
                  showToast(this.context, 'Numara kopyalandı.');
                },
                child: const Text('Kopyala'),
              ),
              FilledButton(onPressed: () => launchUrl(Uri.parse(Fmt.phoneUri(phone)), webOnlyWindowName: '_self'), child: const Text('Ara')),
            ],
            child: SelectableText(Fmt.phonePretty(phone), style: context.tt.h2),
          ),
        );
      });

  Future<void> _setArchived(Conversation s) async {
    final ok = await runAction(context, () => ref.read(messagingRepositoryProvider).archive(widget.id, archived: !s.archived), success: s.archived ? 'Sohbet arşivden çıkarıldı.' : 'Sohbet arşivlendi.');
    if (ok && mounted) widget.onArchiveChanged();
  }

  Future<void> _block(SellerSummary other, {required bool blocked}) async {
    if (blocked && !await confirmDialog(context, title: '${other.displayName} engellensin mi?', text: 'Bu üye sana mesaj yazamaz ve teklif veremez. Engeli istediğin zaman kaldırabilirsin.', action: 'Engelle')) return;
    if (!mounted) return;
    await runAction(context, () async {
      await ref.read(profileRepositoryProvider).block(other.id, blocked: blocked);
      if (!mounted) return;
      ref.invalidate(blockedUsersProvider);
      await _chat.refresh();
    }, success: blocked ? 'Üye engellendi.' : 'Engel kaldırıldı.');
  }

  Future<void> _deleteMessage(ChatMessage m) async {
    if (!await confirmDialog(context, title: 'Mesaj silinsin mi?', text: 'Mesaj iki taraf için de silinir.', action: 'Sil', icon: AppIcons.trash) || !mounted) return;
    await _act((r) => r.deleteMessage(m.id), 'Mesaj silindi.');
  }

  /// Mesajın yanındaki küçük menü: kendi yeni mesajını silme, karşı tarafınkini şikâyet etme.
  Widget _messageMenu(BuildContext context, ChatMessage m) {
    if (m.deleted || m.isSending || (m.isMine && DateTime.now().difference(m.createdAt).inMinutes >= 60)) return const SizedBox.shrink();
    return PopupMenuButton<void>(
      tooltip: 'Mesaj seçenekleri',
      padding: EdgeInsets.zero,
      icon: Icon(AppIcons.more, size: 17, color: context.c.textMuted),
      itemBuilder: (_) => [
        if (m.isMine)
          PopupMenuItem<void>(onTap: () => _deleteMessage(m), child: const Text('Mesajı sil'))
        else
          PopupMenuItem<void>(onTap: () => reportDialog(context, ref, target: 'message', id: '${m.id}'), child: const Text('Mesajı şikâyet et')),
      ],
    );
  }

  Widget _offerCard(BuildContext context, ChatMessage m, Conversation s) {
    final c = context.c;
    final tt = context.tt;
    final o = m.offer!;
    final (icon, lines) = _offerInfo(o);
    final invite = o.kind == OfferKind.application && o.details['direction'] == 'invite';
    final note = (o.note ?? '').trim();
    final answer = (o.responseNote ?? '').trim();
    final reject = ActionButton(label: 'Reddet', outlined: true, onPressed: () => _act((r) => r.respond(o.id, accept: false), 'Reddedildi.'));
    // Sunucunun kabul etmeyeceği teklifte "Kabul Et" yerine nedeni yazar.
    final closed = s.blocked
        ? 'Engellenmiş üyeyle anlaşma yapılamaz.'
        : o.kind == OfferKind.price && !s.isListingOwner && !(s.listing?.status.isLive ?? false)
            ? 'Bu ilan artık satışta değil.'
            : null;
    Widget pair(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]);
    return Align(
      alignment: m.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: 310,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.gold.withValues(alpha: 0.4))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: c.goldText, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(invite ? 'İş teklifi' : o.kind.label, style: tt.label.copyWith(color: c.goldText))),
                Text(Fmt.time(m.createdAt), style: tt.caption.copyWith(fontSize: 11, color: c.textMuted)),
              ],
            ),
            const SizedBox(height: 6),
            if ((o.amount ?? 0) > 0) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Fmt.price(o.amount!), style: tt.priceLg.copyWith(color: c.textStrong, fontSize: 28))),
            for (final line in lines) Text(line, style: tt.label.copyWith(color: c.text)),
            if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: tt.bodySm.copyWith(color: c.textSecondary))),
            if (answer.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Yanıt: $answer', style: tt.bodySm.copyWith(color: c.textSecondary))),
            const SizedBox(height: 10),
            if (o.canRespond && closed != null) ...[
              Text(closed, style: tt.bodySm.copyWith(color: c.textSecondary)),
              const SizedBox(height: 8),
              reject,
            ] else if (o.canRespond)
              pair(ActionButton(label: 'Kabul Et', onPressed: () => _act((r) => r.respond(o.id, accept: true), 'Kabul ettin; karşı tarafa bildirildi.')), reject)
            else ...[
              Align(alignment: Alignment.centerLeft, child: _offerBadge(o)),
              if (o.canWithdraw) ...[const SizedBox(height: 10), ActionButton(label: 'Geri Çek', outlined: true, onPressed: () => _act((r) => r.withdraw(o.id), 'Teklifini geri çektin.'))],
              if (o.canCancel) ...[
                const SizedBox(height: 10),
                pair(ActionButton(label: 'Tamamlandı', onPressed: () => _completeOffer(o)), ActionButton(label: 'İptal Et', outlined: true, onPressed: () => _cancelOffer(o, blocked: s.blocked))),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatMessage m, {required bool read}) {
    final c = context.c;
    final tt = context.tt;
    final fg = m.isMine ? c.onBrand : c.text;
    final body = (m.body ?? '').trim();
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 440),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(
        color: m.isMine ? c.brand : c.surfaceRaised,
        border: m.isMine ? null : Border.all(color: c.border),
        borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16), bottomLeft: Radius.circular(m.isMine ? 16 : 4), bottomRight: Radius.circular(m.isMine ? 4 : 16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (m.deleted)
            Text('Mesaj silindi', style: tt.body.copyWith(color: fg.withValues(alpha: 0.7), fontStyle: FontStyle.italic))
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m.attachmentPath != null) _Attachment(m, color: fg),
                if (body.isNotEmpty) SelectableText(body, style: tt.body.copyWith(color: fg)),
              ],
            ),
          const SizedBox(height: 3),
          Text(m.isSending ? 'Gönderiliyor…' : '${Fmt.time(m.createdAt)}${read ? ' • Okundu' : ''}', style: tt.caption.copyWith(fontSize: 11, color: m.isMine ? c.onBrand.withValues(alpha: 0.75) : c.textMuted)),
        ],
      ),
    );
    final menu = _messageMenu(context, m);
    return Row(
      mainAxisAlignment: m.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: m.isMine ? [menu, Flexible(child: bubble)] : [Flexible(child: bubble), menu],
    );
  }

  Widget _messages(BuildContext context, ChatState s) {
    final c = context.c;
    if (s.messages.isEmpty) {
      return const Center(child: EmptyState(title: 'Sohbeti sen başlat', text: 'Aklındaki soruyu yaz; yanıt geldiğinde haber veririz.', icon: AppIcons.messages, compact: true));
    }
    final now = DateTime.now();
    final lastMine = s.messages.lastWhereOrNull((m) => m.isMine && !m.isSending && m.type != MessageType.system && m.type != MessageType.offer);
    final read = lastMine != null && lastMine.id <= (s.conversation.otherLastReadId ?? 0);
    final items = <Widget>[
      if (s.older != null) Center(child: TextButton(onPressed: _loadingOlder ? null : _loadOlder, child: Text(_loadingOlder ? 'Yükleniyor…' : 'Daha eski mesajlar'))),
    ];
    DateTime? day;
    for (final m in s.messages) {
      final d = DateUtils.dateOnly(m.createdAt);
      if (d != day) {
        items.add(Center(child: Padding(padding: EdgeInsets.only(top: day == null ? 0 : 12, bottom: 12), child: AppBadge(Fmt.chatDay(d, now), tone: Tone.neutral))));
        day = d;
      }
      items.add(
        KeyedSubtree(
          key: ValueKey(m.clientId ?? m.id),
          child: switch (m.type) {
            MessageType.offer when m.offer != null => _offerCard(context, m, s.conversation),
            MessageType.system => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
                child: Text(m.body ?? '', textAlign: TextAlign.center, style: context.tt.caption.copyWith(color: c.textMuted)),
              ),
            _ => _bubble(context, m, read: read && identical(m, lastMine)),
          },
        ),
      );
    }
    return ListView(controller: _scroll, reverse: true, padding: const EdgeInsets.all(18), children: items.reversed.toList());
  }

  Widget _header(BuildContext context, Conversation? s, {required bool blockedByMe}) {
    final c = context.c;
    final tt = context.tt;
    final other = s?.other;
    final name = other?.displayName ?? (s == null ? 'Sohbet' : _goneName);
    final now = DateTime.now();
    final online = other?.isOnline(now) ?? false;
    final seen = other?.lastSeenAt;
    final canOffer = s?.listing?.status == ListingStatus.active && !(s?.blocked ?? true);
    PopupMenuItem<void> item(String label, VoidCallback onTap) => PopupMenuItem<void>(onTap: onTap, child: Text(label));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.isMobile ? 8 : 18, vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
      child: Row(
        children: [
          if (widget.onBack != null) IconButton(tooltip: 'Geri', onPressed: widget.onBack, icon: const Icon(AppIcons.arrowLeft)),
          Expanded(
            child: MouseRegion(
              cursor: other == null ? MouseCursor.defer : SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: other == null ? null : () => context.go(other.routePath),
                child: Row(
                  children: [
                    InitialsAvatar(name, size: 42, verified: other?.isVerified ?? false, photo: other?.avatarPath),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                          if (other != null)
                            Text(
                              [other.roleLabel, if (online) 'Çevrim içi' else if (seen != null) Fmt.lastSeen(seen, now)].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.caption.copyWith(color: online ? c.success : c.textMuted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (s != null && other != null) ...[
            IconButton(tooltip: 'Telefonu göster', onPressed: () => _showPhone(name), icon: const Icon(AppIcons.phone, size: 20)),
            PopupMenuButton<void>(
              tooltip: 'Seçenekler',
              icon: const Icon(AppIcons.more, size: 22),
              itemBuilder: (_) => [
                item('Profili gör', () => context.go(other.routePath)),
                if (canOffer) item(_offerLabel(s.listing!), () => _makeOffer(s)),
                item(s.archived ? 'Arşivden çıkar' : 'Arşivle', () => _setArchived(s)),
                item('Üyeyi şikâyet et', () => reportDialog(context, ref, target: 'user', id: other.id)),
                item(blockedByMe ? 'Engeli kaldır' : 'Engelle', () => _block(other, blocked: !blockedByMe)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Dar ekranda yan panel sığmaz; hangi ilanın konuşulduğu bu satırda görünür.
  Widget _listingStrip(BuildContext context, Listing l, {required bool open}) {
    final c = context.c;
    final tt = context.tt;
    return InkWell(
      onTap: open ? () => context.go(l.routePath) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
        child: Row(
          children: [
            ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 40, height: 40, child: ListingVisual(l, iconSize: 20))),
            const SizedBox(width: 12),
            Expanded(child: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong))),
            const SizedBox(width: 10),
            Text(l.status.isLive ? l.priceLabel : l.status.label, style: tt.label.copyWith(color: c.brandText)),
          ],
        ),
      ),
    );
  }

  Widget _composer(BuildContext context, Conversation s, {required bool blockedByMe}) {
    final c = context.c;
    final frame = BoxDecoration(border: Border(top: BorderSide(color: c.border)));
    if (s.blocked || s.other == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: frame,
        child: Column(
          children: [
            Text(s.other == null ? 'Bu üye artık TarımHayat’ta değil.' : (blockedByMe ? 'Bu üyeyi engelledin.' : 'Bu üyeyle mesajlaşamazsın.'), textAlign: TextAlign.center, style: context.tt.bodySm.copyWith(color: c.textSecondary)),
            if (blockedByMe) TextButton(onPressed: () => _block(s.other!, blocked: false), child: const Text('Engeli kaldır')),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: frame,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 44,
            height: 50,
            child: _uploading
                ? Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.brandText)))
                : IconButton(tooltip: 'Fotoğraf veya PDF gönder', onPressed: _attach, icon: const Icon(AppIcons.attach, size: 21)),
          ),
          const SizedBox(width: 6),
          Expanded(
            // Enter gönderir, Shift+Enter alt satıra geçer.
            child: CallbackShortcuts(
              bindings: {const SingleActivator(LogicalKeyboardKey.enter): _send},
              child: TextField(controller: _input, focusNode: _focus, minLines: 1, maxLines: 5, inputFormatters: [LengthLimitingTextInputFormatter(4000)], decoration: const InputDecoration(hintText: 'Mesaj yaz...')),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(onPressed: _send, style: FilledButton.styleFrom(minimumSize: const Size(52, 50), padding: EdgeInsets.zero), child: const Icon(AppIcons.send, size: 20, semanticLabel: 'Gönder')),
        ],
      ),
    );
  }

  Widget _info(BuildContext context, Conversation s, {required bool open}) {
    final c = context.c;
    final tt = context.tt;
    final l = s.listing;
    final phoneShown = ref.watch(accountProvider.select((a) => a.value?.account.showPhoneOnListings ?? false));
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (l != null) ...[
          Text('İlgili ilan', style: tt.label.copyWith(color: c.textMuted)),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: ThRadius.brMd, child: SizedBox(height: 158, child: ListingVisual(l))),
          const SizedBox(height: 14),
          Text(l.title, style: tt.title.copyWith(color: c.textStrong)),
          const SizedBox(height: 4),
          IconLabel(AppIcons.pin, l.location),
          const SizedBox(height: 10),
          Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText)),
          if (l.status != ListingStatus.active) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerLeft, child: AppBadge(l.status.label, tone: Tone.neutral))],
          const SizedBox(height: 14),
          if (l.status == ListingStatus.active && !s.blocked) ...[FilledButton(onPressed: () => _makeOffer(s), child: Text(_offerLabel(l))), const SizedBox(height: 10)],
          if (open) OutlinedButton(onPressed: () => context.go(l.routePath), child: const Text('İlanı Gör')),
          const SizedBox(height: 18),
        ] else if (s.other != null) ...[SellerCard(s.other!), const SizedBox(height: 18)],
        if (phoneShown)
          Callout(
            title: 'Numaran açık',
            text: 'Telefonunu giriş yapmış üyeler görebilir.',
            icon: AppIcons.phone,
            tone: Tone.warning,
            action: OutlinedButton(onPressed: () => context.go('/profil?sekme=ayarlar'), child: const Text('Ayarlara Git')),
          )
        else
          const Callout(title: 'Numaran gizli', text: 'Telefonun, sen paylaşmadıkça karşı tarafa gösterilmez.', icon: AppIcons.lock),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(chatProvider(widget.id));
    final s = value.value;
    final talk = s?.conversation;
    final listing = talk?.listing;
    final blockedByMe = (talk?.blocked ?? false) && (ref.watch(blockedUsersProvider).value?.any((u) => u.id == talk?.other?.id) ?? false);
    // Yayından kalkan ilanın sayfasını yalnızca sahibi açabilir.
    final canOpen = listing != null && (talk!.isListingOwner || const {ListingStatus.active, ListingStatus.reserved, ListingStatus.sold, ListingStatus.expired}.contains(listing.status));
    final chat = Column(
      children: [
        _header(context, talk, blockedByMe: blockedByMe),
        if (listing != null && !context.isDesktop) _listingStrip(context, listing, open: canOpen),
        Expanded(
          child: AsyncBody(value, compact: true, onRetry: () => ref.invalidate(chatProvider(widget.id)), builder: (s) => _messages(context, s)),
        ),
        if (talk != null) _composer(context, talk, blockedByMe: blockedByMe),
      ],
    );
    if (!context.isDesktop) return chat;
    return Row(
      children: [
        Expanded(child: chat),
        VerticalDivider(width: 1, color: context.c.border),
        SizedBox(width: 290, child: talk == null ? null : _info(context, talk, open: canOpen)),
      ],
    );
  }
}

/// Sohbet eki: fotoğraf küçük görünür ve dokununca büyür, belge yeni sekmede açılır.
class _Attachment extends ConsumerWidget {
  const _Attachment(this.message, {required this.color});

  final ChatMessage message;
  final Color color;

  void _show(BuildContext context, String url, String name) => showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.all(18),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              InteractiveViewer(maxScale: 5, child: Image.network(url, fit: BoxFit.contain, semanticLabel: name)),
              Positioned(
                right: 8,
                top: 8,
                child: Row(
                  children: [
                    IconButton.filledTonal(tooltip: 'Yeni sekmede aç', onPressed: () => launchUrl(Uri.parse(url), webOnlyWindowName: '_blank'), icon: const Icon(AppIcons.arrowUpRight, size: 19)),
                    const SizedBox(width: 6),
                    IconButton.filledTonal(tooltip: 'Kapat', onPressed: () => Navigator.of(context).pop(), icon: const Icon(AppIcons.close, size: 19)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = message.attachmentPath!;
    final url = ref.watch(_attachmentUrl(path));
    void retry() => ref.invalidate(_attachmentUrl(path));
    if (message.type == MessageType.image) {
      final name = message.attachmentName ?? 'Fotoğraf';
      final failed = Center(child: IconButton(tooltip: 'Yeniden yükle', onPressed: retry, icon: Icon(AppIcons.image, color: color)));
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: ClipRRect(
          borderRadius: ThRadius.brSm,
          child: SizedBox(
            width: 240,
            height: 180,
            child: switch (url) {
              AsyncValue(value: final String link) => MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _show(context, link, name),
                    child: Image.network(link, fit: BoxFit.cover, gaplessPlayback: true, semanticLabel: name, errorBuilder: (_, _, _) => failed),
                  ),
                ),
              AsyncValue(hasError: true, isLoading: false) => failed,
              _ => Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: color))),
            },
          ),
        ),
      );
    }
    final link = url.value;
    return InkWell(
      onTap: link == null ? retry : () => launchUrl(Uri.parse(link), webOnlyWindowName: '_blank'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.pdf, color: color, size: 24),
            const SizedBox(width: 9),
            Flexible(child: Text(message.attachmentName ?? 'Belge', maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: color, decoration: TextDecoration.underline, decorationColor: color))),
          ],
        ),
      ),
    );
  }
}

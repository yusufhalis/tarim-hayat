import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';
import '../search/load_more.dart';

/// Bildirimin simgesi ve rengi; olayın türü, o bilinmiyorsa kategorisi belirler.
(IconData, Tone) _look(AppNotification n) => switch (n.type) {
  'listing.rejected' ||
  'offer.rejected' ||
  'verification.rejected' ||
  'account.suspension' => (AppIcons.warning, Tone.danger),
  'listing.expiring' || 'listing.expired' || 'offer.expired' => (AppIcons.clock, Tone.warning),
  'emergency.new' ||
  'emergency.accepted' ||
  'emergency.expired' ||
  'emergency.closed' => (AppIcons.firstAid, Tone.danger),
  'herd.birth_near' => (AppIcons.birth, Tone.gold),
  'review.new' => (AppIcons.star, Tone.gold),
  'search.match' => (AppIcons.search, Tone.brand),
  'webinar.soon' => (AppIcons.video, Tone.sky),
  _ => switch (n.category) {
    'messages' => (AppIcons.messages, Tone.sky),
    'offers' => (AppIcons.handCoins, Tone.gold),
    'appointments' => (AppIcons.calendar, Tone.brand),
    'reminders' => (AppIcons.syringe, Tone.danger),
    'price_drops' => (AppIcons.trendDown, Tone.success),
    'listing_updates' => (AppIcons.checkCircle, Tone.success),
    'campaigns' => (AppIcons.megaphone, Tone.brand),
    _ => (AppIcons.bell, Tone.neutral),
  },
};

/// Bildirimleri okundu yapıp menüdeki sayıyı yeniler. Sayfa kapanırken de yazabilsin diye
/// ekranın değil, uygulamanın ömrüne bağlıdır.
final _markReadProvider = Provider(
  (ref) => ([List<int>? ids]) async {
    await ref.read(engagementRepositoryProvider).markNotificationsRead(ids);
    if (!ref.mounted) return;
    ref.invalidate(badgesProvider);
    await ref.read(badgesProvider.future);
  },
);

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    if (me != null) return _Inbox(key: ValueKey(me));
    return const AppPage(
      title: 'Bildirimler',
      children: [
        SignInPanel(
          title: 'Bildirimlerini görmek için giriş yap',
          text: 'Tekliflerin, mesajların ve hatırlatmaların burada toplanır.',
          icon: AppIcons.bell,
        ),
      ],
    );
  }
}

class _Inbox extends ConsumerStatefulWidget {
  const _Inbox({super.key});

  @override
  ConsumerState<_Inbox> createState() => _InboxState();
}

class _InboxState extends ConsumerState<_Inbox> {
  late final Future<void> Function([List<int>? ids]) _markRead;

  /// Bu ziyarette görülenler; sayfa kapanana kadar "Yeni" kalır.
  final _fresh = <int>{};

  /// Görülenlerden menüdeki sayıya henüz yansımayanlar.
  final _waiting = <int>{};
  Timer? _writing;

  /// Numarası buna kadar olanlar "Tümünü okundu say" ile okundu.
  int _readUpTo = 0;

  /// Kaydırdıkça gelenler; ilk sayfa da içindedir ki yeni bildirimle aşağı kayan kaybolmasın.
  List<AppNotification> _older = const [];
  String? _cursor;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _markRead = ref.read(_markReadProvider);
  }

  @override
  void dispose() {
    _writing?.cancel();
    if (_waiting.isNotEmpty) _markRead([..._waiting]).ignore();
    super.dispose();
  }

  /// Satır ekrana geldi: okunmamışsa kısa bir süre sonra, birlikte görülenlerle tek seferde yazılır.
  void _see(AppNotification n) {
    if (!n.isUnread || n.id <= _readUpTo || !_fresh.add(n.id)) return;
    _waiting.add(n.id);
    if (_writing != null) return;
    _writing = Timer(const Duration(milliseconds: 600), _write);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _write() async {
    _writing = null;
    final ids = [..._waiting];
    try {
      await _markRead(ids);
      if (mounted) setState(() => _waiting.removeAll(ids));
    } on AppFailure {
      // Yazılamayanlar sıradaki görülenlerle ya da sayfa kapanırken yeniden denenir.
    }
  }

  Future<void> _readAll(int newest) async {
    if (!await runAction(context, _markRead) || !mounted) return;
    setState(() {
      _readUpTo = newest;
      _fresh.clear();
      _waiting.clear();
    });
  }

  Future<void> _more(CursorPage<AppNotification> first) async {
    if (_loading) return;
    _loading = true;
    setState(() => _failed = false);
    try {
      final next = await ref
          .read(engagementRepositoryProvider)
          .notifications(before: _older.isEmpty ? first.nextCursor : _cursor, limit: 50);
      if (!mounted) return;
      setState(() {
        _older = [..._older.isEmpty ? first.items : _older, ...next.items];
        _cursor = next.nextCursor;
      });
    } on AppFailure {
      if (mounted) setState(() => _failed = true);
    } finally {
      _loading = false;
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _older = const [];
      _cursor = null;
      _failed = false;
    });
    ref
      ..invalidate(notificationsProvider)
      ..invalidate(badgesProvider);
    await runAction(context, () => ref.read(notificationsProvider.future));
  }

  Widget _list(CursorPage<AppNotification> first, List<AppNotification> all) {
    final now = DateTime.now();
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadNotifications ?? 0));
    final cursor = _older.isEmpty ? first.nextCursor : _cursor;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: kGutter),
      sliver: SliverList.builder(
        itemCount: all.length + 1,
        itemBuilder: (context, i) {
          if (i == all.length) {
            return cursor == null
                ? const SizedBox.shrink()
                : LoadMore(key: ValueKey((cursor, _failed)), failed: _failed, onLoad: () => _more(first));
          }
          final n = all[i];
          _see(n);
          final day = Fmt.chatDay(n.createdAt, now);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (i == 0 || Fmt.chatDay(all[i - 1].createdAt, now) != day)
                _DayLine(day, onReadAll: i == 0 && unread > _waiting.length ? () => _readAll(all.first.id) : null),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _NotificationCard(n, isNew: _fresh.contains(n.id), now: now),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(notificationsProvider);
    final first = page.value;
    final all = {
      for (final n in [..._older, ...?first?.items]) n.id: n,
    }.values.toList()..sort((a, b) => b.id.compareTo(a.id));

    return AppPage(
      title: 'Bildirimler',
      actions: [
        IconButton(
          tooltip: 'Bildirim ayarları',
          onPressed: () => context.push('/ayarlar'),
          icon: const Icon(AppIcons.gear),
        ),
      ],
      onRefresh: _refresh,
      slivers: [if (first != null && all.isNotEmpty) _list(first, all)],
      children: [
        if (first == null)
          AsyncBody(
            page,
            onRetry: () => ref.invalidate(notificationsProvider),
            loading: const SkeletonRows(count: 7),
            builder: (_) => const SizedBox.shrink(),
          )
        else if (all.isEmpty)
          EmptyState(
            title: 'Henüz bildirimin yok',
            text: 'Teklif, mesaj, aşı hatırlatması ve ilanlarınla ilgili haberler burada toplanır.',
            icon: AppIcons.bell,
            action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Göz At')),
          ),
      ],
    );
  }
}

/// Gün başlığı; en üsttekinin yanında, aşağıda okunmamış bildirim kaldıysa "Tümünü okundu say" durur.
class _DayLine extends StatelessWidget {
  const _DayLine(this.day, {this.onReadAll});

  final String day;
  final VoidCallback? onReadAll;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 2, top: 4),
            child: Text(day, style: context.tt.title.copyWith(color: context.c.textStrong)),
          ),
        ),
        if (onReadAll != null) TextButton(onPressed: onReadAll, child: const Text('Tümünü okundu say')),
      ],
    ),
  );
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard(this.n, {required this.isNew, required this.now});

  final AppNotification n;
  final bool isNew;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final (icon, tone) = _look(n);
    final today = Fmt.chatDay(n.createdAt, now) == 'Bugün';
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
      color: isNew ? Color.alphaBlend(c.brandSoft.withValues(alpha: 0.5), c.surface) : null,
      borderColor: isNew ? c.brandText.withValues(alpha: 0.35) : null,
      // Sitede ilan listesi profilin içindedir; sunucu ilan haberlerinde oranın adresini yollar.
      onTap: () => openAddress(context, n.route == '/profil' ? '/ilanlarim' : n.route ?? '/profil'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          IconBox(icon, tone: tone),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.title,
                  style: tt.label.copyWith(
                    color: isNew ? c.textStrong : c.text,
                    fontWeight: isNew ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                if (n.body case final body?)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(body, style: tt.bodySm.copyWith(color: c.textSecondary)),
                  ),
                const SizedBox(height: 7),
                Row(
                  spacing: 8,
                  children: [
                    if (isNew) const AppBadge('Yeni', solid: true),
                    Text(
                      today ? Fmt.relativeTime(n.createdAt, now) : Fmt.time(n.createdAt),
                      style: tt.caption.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

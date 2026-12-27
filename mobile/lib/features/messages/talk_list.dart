import 'dart:async';

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'load_more.dart';
import 'outbox.dart';
import 'talks.dart';

/// Sohbetler ya da arşivdekiler; sola kaydırınca bir listeden ötekine geçer.
class TalkList extends ConsumerStatefulWidget {
  const TalkList({super.key, required this.query, required this.archived});

  final String query;
  final bool archived;

  @override
  ConsumerState<TalkList> createState() => _TalkListState();
}

class _TalkListState extends ConsumerState<TalkList> {
  /// Yeni arama sonucu gelene kadar ekranda kalan liste.
  List<Conversation>? _last;

  /// Burada açılan (okunan) sohbetler.
  final _opened = <String>{};

  /// Az önce arşive giden ya da çıkan sohbetler; taze liste gelene kadar gizlenir.
  final _moved = <String>{};

  FutureProvider<CursorPage<Conversation>> get _provider =>
      widget.archived ? archivedConversationsProvider(widget.query) : conversationsProvider(widget.query);

  @override
  void didUpdateWidget(TalkList old) {
    super.didUpdateWidget(old);
    if (old.archived != widget.archived) {
      _last = null;
      _moved.clear();
    }
  }

  void _open(Conversation x) {
    _opened.add(x.id);
    unawaited(context.push('/sohbet/${x.id}'));
  }

  void _hide(Conversation x) {
    setState(() => _moved.add(x.id));
    reloadTalks(ref);
  }

  void _menu(Conversation x) {
    unawaited(HapticFeedback.mediumImpact());
    unawaited(
      showActions(
        context,
        title: x.name,
        actions: [
          SheetAction(x.archived ? 'Arşivden çıkar' : 'Arşivle', AppIcons.package, () async {
            if (await toggleArchive(context, ref, x) && mounted) _hide(x);
          }),
          if (!x.isGone) SheetAction('Profili gör', AppIcons.profile, () => context.push(x.other!.routePath)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final box = (query: widget.query, archived: widget.archived);
    final value = ref.watch(_provider);
    final older = ref.watch(olderTalksProvider(box));
    ref.listen(_provider, (_, next) {
      if (next case AsyncData(isLoading: false)) _moved.clear();
    });
    final first = value.value;
    if (first != null) {
      _last = {
        for (final x in [...?older?.items, ...first.items]) x.id: x,
      }.values.sorted((a, b) => (b.lastMessageAt ?? b.createdAt).compareTo(a.lastMessageAt ?? a.createdAt));
    }
    final shown = first != null || value.isLoading ? _last : null;
    if (shown == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
          child: AsyncBody(
            value,
            onRetry: () => ref.invalidate(_provider),
            loading: const Panel(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4), child: SkeletonRows()),
            builder: (_) => const SizedBox.shrink(),
          ),
        ),
      );
    }
    final rows = [
      for (final x in shown)
        if (!_moved.contains(x.id)) x,
    ];
    if (rows.isEmpty) return SliverToBoxAdapter(child: _empty());
    final live = {for (final x in first?.items ?? const <Conversation>[]) x.id};
    final cursor = first == null ? null : (older ?? first).nextCursor;
    return SliverOpacity(
      opacity: first == null ? 0.55 : 1,
      sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: ThRadius.brLg,
            border: Border.all(color: c.border),
            boxShadow: c.shadowSm,
          ),
          sliver: SliverPadding(
            padding: const EdgeInsets.all(1),
            sliver: SliverList.builder(
              itemCount: rows.length + (cursor == null ? 0 : 1),
              itemBuilder: (context, i) {
                if (i == rows.length) {
                  return LoadMore(
                    key: ValueKey(cursor),
                    label: 'Daha fazla',
                    onLoad: () => runAction(context, () => ref.read(olderTalksProvider(box).notifier).load(first!)),
                  );
                }
                final x = rows[i];
                return _row(
                  x,
                  // Okunan sohbet ilk sayfada değilse sayısı kendiliğinden yenilenmez.
                  unread: _opened.contains(x.id) && !live.contains(x.id) ? 0 : x.unreadCount,
                  top: i == 0,
                  bottom: i == rows.length - 1 && cursor == null,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty() {
    if (widget.query.isNotEmpty) {
      return const EmptyState(
        title: 'Sohbet bulunamadı',
        text: 'Üyenin adıyla ya da ilan başlığıyla ara.',
        icon: AppIcons.search,
      );
    }
    if (widget.archived) {
      return const EmptyState(
        title: 'Arşivin boş',
        text: 'Arşivlediğin sohbetler burada durur.',
        icon: AppIcons.package,
      );
    }
    return EmptyState(
      title: 'Henüz mesajın yok',
      text: 'Bir ilan sahibine yazdığında sohbetin burada görünür.',
      icon: AppIcons.messages,
      action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Göz At')),
    );
  }

  Widget _row(Conversation x, {required int unread, required bool top, required bool bottom}) {
    final c = context.c;
    const corner = Radius.circular(ThRadius.lg - 1);
    return ClipRRect(
      key: ValueKey(x.id),
      borderRadius: BorderRadius.vertical(top: top ? corner : Radius.zero, bottom: bottom ? corner : Radius.zero),
      child: Dismissible(
        key: ValueKey(x.id),
        direction: DismissDirection.endToStart,
        background: Container(
          color: c.brand,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.package, color: c.onBrand, size: 24),
              const SizedBox(height: 4),
              Text(x.archived ? 'Arşivden çıkar' : 'Arşivle', style: context.tt.labelSm.copyWith(color: c.onBrand)),
            ],
          ),
        ),
        confirmDismiss: (_) => toggleArchive(context, ref, x),
        onDismissed: (_) => _hide(x),
        child: _TalkTile(x, unread: unread, line: !bottom, onTap: () => _open(x), onLongPress: () => _menu(x)),
      ),
    );
  }
}

class _TalkTile extends ConsumerWidget {
  const _TalkTile(
    this.talk, {
    required this.unread,
    required this.line,
    required this.onTap,
    required this.onLongPress,
  });

  final Conversation talk;
  final int unread;

  /// Altında bir sohbet daha varsa araya çizgi girer.
  final bool line;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    final other = talk.isGone ? null : talk.other;
    final listing = talk.listing;
    final failed = ref.watch(outboxProvider(talk.id).select((l) => l.any((u) => u.error != null)));
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Row(
                children: [
                  InitialsAvatar(talk.name, size: 54, photo: other?.avatarPath, online: other?.isOnline(now) ?? false),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      talk.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.subtitle.copyWith(
                                        color: other == null ? c.textSecondary : c.textStrong,
                                        fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (other?.isVerified ?? false)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: Icon(
                                        AppIcons.verified,
                                        size: 15,
                                        color: c.brandText,
                                        semanticLabel: 'onaylı üye',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              talk.timeLabel(now),
                              style: tt.caption.copyWith(
                                color: unread > 0 ? c.brandText : c.textMuted,
                                fontWeight: unread > 0 ? FontWeight.w700 : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: failed
                                  ? IconLabel(AppIcons.warning, 'Mesajın gönderilemedi', color: c.danger)
                                  : Text(
                                      '${talk.lastMessageMine ? 'Sen: ' : ''}${talk.lastMessage ?? 'Henüz mesaj yok'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.body.copyWith(
                                        color: unread > 0 ? c.text : c.textSecondary,
                                        fontWeight: unread > 0 ? FontWeight.w600 : null,
                                      ),
                                    ),
                            ),
                            if (unread > 0) _Unread(unread),
                          ],
                        ),
                        if (listing != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: ThRadius.brXs,
                                child: SizedBox.square(dimension: 22, child: ListingVisual(listing, iconSize: 13)),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  listing.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.caption.copyWith(color: c.textMuted),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (line) Positioned(left: 81, right: 0, bottom: 0, child: Divider(height: 1, color: c.borderSoft)),
          ],
        ),
      ),
    );
  }
}

/// Okunmamış mesaj sayısı.
class _Unread extends StatelessWidget {
  const _Unread(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 10),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    constraints: const BoxConstraints(minWidth: 23),
    decoration: BoxDecoration(color: context.c.brand, borderRadius: ThRadius.brPill),
    child: Text(
      count > 99 ? '99+' : '$count',
      semanticsLabel: '$count okunmamış mesaj',
      textAlign: TextAlign.center,
      style: context.tt.labelSm.copyWith(color: context.c.onBrand, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

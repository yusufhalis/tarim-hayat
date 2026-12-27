import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// İlanlarımın bir sayfası; kutu: `all`, `live`, `waiting` ya da `closed`.
final _minePage = FutureProvider.autoDispose.family<Paged<MyListing>, ({String box, int page})>((ref, q) {
  ref.watch(currentUserIdProvider);
  return ref.watch(listingRepositoryProvider).mine(box: q.box, page: q.page, pageSize: 20);
});

/// Üyenin ilanı eklenince, değişince ya da silinince onu gösteren yerler [invalidate] ile yeniden
/// yüklenir. Sekmeler arkada açık kaldığı için ana sayfa ve pazar da bunların içindedir; [page]
/// kapalıysa ilanın kendi sayfası dışarıda kalır.
void refreshMyListings(void Function(ProviderOrFamily provider) invalidate, {bool page = true}) => [
  _minePage,
  myListingsProvider,
  if (page) listingDetailProvider,
  profileStatsProvider,
  featuredListingsProvider,
  listingSearchProvider,
  listingMapProvider,
].forEach(invalidate);

/// İlanlarım: duruma göre sekmeler, düzenleme ve durum değiştirme.
class MyListingsScreen extends ConsumerStatefulWidget {
  const MyListingsScreen({super.key});

  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends ConsumerState<MyListingsScreen> {
  static const _boxes = [('all', 'Tümü'), ('live', 'Yayında'), ('waiting', 'Bekleyen'), ('closed', 'Kapanan')];

  final _scroll = ScrollController();
  int _box = 0;

  /// Sekmelerin açılmış sayfa sayısı.
  final _pages = [for (final _ in _boxes) 1];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(int box) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _box = box);
  }

  Future<void> _refresh() async {
    ref.invalidate(_minePage);
    try {
      await ref.read(_minePage((box: _boxes[_box].$1, page: 1)).future);
    } on Object {
      // Hata listede gösterilir.
    }
  }

  /// İlan sayfasında durum değişmiş olabilir; dönünce liste tazelenir.
  Future<void> _open(Listing l) async {
    await context.push(l.routePath);
    if (mounted) ref.invalidate(_minePage);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isSignedInProvider)) {
      return const AppPage(
        title: 'İlanlarım',
        children: [
          SignInPanel(
            title: 'İlanlarını görmek için giriş yap',
            text: 'Verdiğin ilanları burada izler, düzenler ve yayından kaldırırsın.',
            icon: AppIcons.listings,
          ),
        ],
      );
    }
    final firsts = [for (final (box, _) in _boxes) ref.watch(_minePage((box: box, page: 1)))];
    final value = firsts[_box];
    final pages = [
      value,
      for (var i = 2; i <= _pages[_box]; i++) ref.watch(_minePage((box: _boxes[_box].$1, page: i))),
    ];
    final items = <String, MyListing>{};
    var more = false;
    for (final page in pages) {
      final before = items.length;
      for (final m in page.value?.items ?? const <MyListing>[]) {
        items[m.listing.id] = m;
      }
      // Yeni ilan getirmeyen sayfadan sonrası istenmez.
      more = (page.value?.hasMore ?? false) && items.length > before;
    }
    final shown = items.values.toList();
    // Hiç ilanı olmayana sekmeler gösterilmez.
    final none = firsts.first.value?.total == 0;
    return AppPage(
      title: 'İlanlarım',
      controller: _scroll,
      onRefresh: _refresh,
      header: none && _box == 0
          ? null
          : LineTabs(
              labels: [for (final (_, label) in _boxes) label],
              index: _box,
              onChanged: _show,
              badges: {for (final (i, first) in firsts.indexed) i: first.value?.total ?? 0},
            ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
          sliver: shown.isEmpty
              ? SliverToBoxAdapter(
                  child: AsyncBody(
                    value,
                    onRetry: () => ref.invalidate(_minePage),
                    loading: const ListingSkeletons(),
                    builder: (_) => none ? _noListing(context) : _emptyBox,
                  ),
                )
              : SliverList.separated(
                  itemCount: shown.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => i < shown.length
                      ? _MyListingCard(shown[i], key: ValueKey(shown[i].listing.id), onOpen: _open)
                      : _ListEnd(
                          key: ValueKey((_box, _pages[_box])),
                          last: pages.last,
                          more: more,
                          onMore: () => setState(() => _pages[_box]++),
                          onRetry: () => ref.invalidate(_minePage((box: _boxes[_box].$1, page: _pages[_box]))),
                        ),
                ),
        ),
      ],
      bottom: none || !firsts.first.hasValue
          ? null
          : BottomActions(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/ilan-ver'),
                    icon: const Icon(AppIcons.add, size: 18),
                    label: const Text('İlan Ver'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _noListing(BuildContext context) => EmptyState(
    title: 'Henüz ilanın yok',
    text: 'İlk ilanını birkaç dakikada verebilirsin.',
    icon: AppIcons.listings,
    action: FilledButton.icon(
      onPressed: () => context.push('/ilan-ver'),
      icon: const Icon(AppIcons.add, size: 18),
      label: const Text('İlan Ver'),
    ),
  );

  static const _emptyBox = EmptyState(
    title: 'Burada ilan yok',
    text: 'Bu durumda bir ilanın bulunmuyor.',
    icon: AppIcons.listings,
  );
}

/// Listenin sonu: ekrana yaklaşınca sıradaki sayfayı ister.
class _ListEnd extends StatefulWidget {
  const _ListEnd({super.key, required this.last, required this.more, required this.onMore, required this.onRetry});

  final AsyncValue<Paged<MyListing>> last;
  final bool more;
  final VoidCallback onMore;
  final VoidCallback onRetry;

  @override
  State<_ListEnd> createState() => _ListEndState();
}

class _ListEndState extends State<_ListEnd> {
  bool _asked = false;

  @override
  Widget build(BuildContext context) {
    if (widget.more && !_asked) {
      _asked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? widget.onMore() : null);
    }
    if (widget.last.hasError && !widget.last.isLoading) {
      return Center(
        child: OutlinedButton(onPressed: widget.onRetry, child: const Text('Devamını Yükle')),
      );
    }
    return widget.more || widget.last.isLoading ? const LoadingBox(height: 64) : const SizedBox.shrink();
  }
}

/// İlan kartı; altında durumu, süresi, sayıları ve en çok gereken düğmeler. Gerisi üç noktadadır.
class _MyListingCard extends ConsumerStatefulWidget {
  const _MyListingCard(this.item, {super.key, required this.onOpen});

  final MyListing item;
  final ValueChanged<Listing> onOpen;

  @override
  ConsumerState<_MyListingCard> createState() => _MyListingCardState();
}

class _MyListingCardState extends ConsumerState<_MyListingCard> {
  bool _busy = false;

  Listing get _listing => widget.item.listing;

  /// Hizmet ve iş ilanları "satılmaz"; yalnızca yayından kalkar.
  bool get _isGoods =>
      const {ListingKind.animal, ListingKind.machinery, ListingKind.feed, ListingKind.other}.contains(_listing.kind);

  /// İşi yapar; bitene kadar kart soluk durur ve dokunulmaz. Kart bu sırada listeden çıksa da
  /// (başka sekme, kaydırma) sonuç söylenir ve listeler yenilenir.
  Future<void> _run(Future<String> Function(ListingRepository repository) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final page = Navigator.of(context).context;
    final container = ProviderScope.containerOf(context, listen: false);
    await runAction(page, () async {
      final text = await action(container.read(listingRepositoryProvider));
      refreshMyListings(container.invalidate);
      if (page.mounted) showToast(page, text);
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _set(ListingStatus status, String done) => _run((repository) async {
    final result = await repository.setStatus(_listing.id, status);
    final live = status == ListingStatus.pending && result.listing.status == ListingStatus.active;
    return live ? 'İlanın yayında.' : done;
  });

  Future<void> _publish() => _set(ListingStatus.pending, 'İlanın onaya gönderildi.');
  Future<void> _archive() => _set(ListingStatus.archived, 'İlanın yayından kaldırıldı.');

  Future<void> _sold() async {
    final ok = await confirmSheet(
      context,
      title: 'Satıldı olarak işaretlensin mi?',
      text: '"${_listing.title}" yayından kalkar ve satışlarının arasına eklenir.',
      action: 'Evet, Satıldı',
    );
    if (ok && mounted) await _set(ListingStatus.sold, 'Hayırlı olsun! İlanın satıldı olarak işaretlendi.');
  }

  Future<void> _delete() async {
    final ok = await confirmSheet(
      context,
      title: 'İlan silinsin mi?',
      text: '"${_listing.title}" ilanlarından kaldırılır; geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (!ok || !mounted) return;
    await _run((repository) async {
      await repository.delete(_listing.id);
      return 'İlan silindi.';
    });
  }

  void _edit() => context.push('/ilan-ver?duzenle=${_listing.slug}');

  void _more() {
    final status = _listing.status;
    unawaited(
      showActions(
        context,
        title: 'Seçenekler',
        subtitle: _listing.title,
        actions: [
          if (status == ListingStatus.active && _isGoods)
            SheetAction(
              'Ayrıldı olarak işaretle',
              AppIcons.bookmark,
              () => _set(ListingStatus.reserved, 'İlanın ayrıldı olarak görünüyor.'),
              detail: 'Kapora aldıysan ya da anlaştıysan; ilan yayında kalır',
            ),
          if (status == ListingStatus.reserved)
            SheetAction('Yeniden satışa aç', AppIcons.tag, () => _set(ListingStatus.active, 'İlanın yeniden satışta.')),
          // Satılan ilan da kaldırılabilir; yanlışlıkla "satıldı" denen ilan oradan yeniden yayınlanır.
          if (status.isLive && _isGoods || status == ListingStatus.sold)
            SheetAction('Yayından kaldır', AppIcons.download, _archive),
          if (status == ListingStatus.pending)
            SheetAction('Taslağa al', AppIcons.note, () => _set(ListingStatus.draft, 'İlanın taslağa alındı.')),
          if (status.isLive)
            SheetAction('Paylaş', AppIcons.share, () => runAction(context, () => shareListing(_listing))),
          SheetAction('Sil', AppIcons.trash, _delete, danger: true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: _busy,
    child: AnimatedOpacity(
      opacity: _busy ? 0.5 : 1,
      duration: ThMotion.fast,
      child: ListingTile(
        _listing,
        onTap: () => widget.onOpen(_listing),
        onMore: _more,
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [_state(context), ?_buttons(context)],
        ),
      ),
    ),
  );

  Widget _state(BuildContext context) {
    final c = context.c;
    final l = _listing;
    final reason = l.status == ListingStatus.rejected ? widget.item.rejectReason : null;
    final left = l.status.isLive ? _daysLeft(widget.item.expiresAt) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Divider(height: 1, color: c.borderSoft),
        const SizedBox(height: 1),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppBadge(
              l.status.label,
              tone: switch (l.status) {
                ListingStatus.active => Tone.success,
                ListingStatus.reserved => Tone.gold,
                ListingStatus.pending => Tone.warning,
                ListingStatus.rejected => Tone.danger,
                ListingStatus.sold => Tone.brand,
                _ => Tone.neutral,
              },
            ),
            if (l.status == ListingStatus.pending)
              Text('Onaylanınca haber vereceğiz', style: context.tt.bodySm.copyWith(color: c.textSecondary)),
            if (left != null)
              IconLabel(AppIcons.clock, switch (left) {
                <= 0 => 'Bugün bitiyor',
                1 => 'Yarın bitiyor',
                _ => '$left gün kaldı',
              }, color: left <= 7 ? c.warning : null),
          ],
        ),
        if (l.status.isLive)
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              IconLabel(AppIcons.eye, '${fmtInt(l.viewCount)} görüntülenme'),
              IconLabel(AppIcons.heart, '${fmtInt(l.favoriteCount)} favori'),
            ],
          ),
        if (reason != null) Text('Neden: $reason', style: context.tt.bodySm.copyWith(color: c.danger)),
      ],
    );
  }

  static int? _daysLeft(DateTime? end) {
    if (end == null) return null;
    final now = DateTime.now();
    final last = end.toLocal();
    return DateTime.utc(last.year, last.month, last.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  /// Duruma göre en çok gereken bir ya da iki iş.
  Widget? _buttons(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
      textStyle: WidgetStatePropertyAll(context.tt.label),
    );
    Widget button(String label, FutureOr<void> Function() onPressed, {bool main = false}) {
      final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
      return main
          ? FilledButton(onPressed: onPressed, style: style, child: text)
          : OutlinedButton(onPressed: onPressed, style: style, child: text);
    }

    final buttons = switch (_listing.status) {
      ListingStatus.active || ListingStatus.reserved => [
        button('Düzenle', _edit),
        _isGoods ? button('Satıldı', _sold) : button('Yayından Kaldır', _archive),
      ],
      ListingStatus.pending => [button('Düzenle', _edit)],
      ListingStatus.rejected => [button('Düzenle', _edit, main: true), button('Yeniden Gönder', _publish)],
      ListingStatus.draft => [button('Yayınla', _publish, main: true), button('Düzenle', _edit)],
      ListingStatus.expired => [button('Yeniden Yayınla', _publish, main: true), button('Düzenle', _edit)],
      ListingStatus.archived => [button('Yeniden Yayınla', _publish, main: true)],
      ListingStatus.sold => const <Widget>[],
    };
    if (buttons.isEmpty) return null;
    // Büyük yazıda düğmeler alt alta durur; adları kesilmez.
    return MediaQuery.textScalerOf(context).scale(14) > 17
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: buttons)
        : Row(spacing: 8, children: [for (final b in buttons) Expanded(child: b)]);
  }
}

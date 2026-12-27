import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';
import 'listing_contact.dart';
import 'listing_details.dart';
import 'listing_gallery.dart';
import 'listing_owner.dart';
import 'requests.dart';

/// İlan sayfası.
class ListingScreen extends ConsumerStatefulWidget {
  const ListingScreen({super.key, required this.slug, this.atPanel = false});

  final String slug;

  /// Açılınca kiralama takvimine, randevuya ya da siparişe kaydırılır.
  final bool atPanel;

  @override
  ConsumerState<ListingScreen> createState() => _ListingScreenState();
}

class _ListingScreenState extends ConsumerState<ListingScreen> {
  /// Kiralama takvimi, randevu ya da toplu sipariş bölümü.
  final _panel = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(_opened());
  }

  Future<void> _opened() async {
    try {
      final detail = await ref.read(listingDetailProvider(widget.slug).future);
      if (!mounted) return;
      if (widget.atPanel) WidgetsBinding.instance.addPostFrameCallback((_) => _showPanel());
      if (!detail.isOwner) await ref.read(listingRepositoryProvider).trackView(detail.listing.id);
    } on Object {
      // Yalnızca sayaç; ilan açılamadıysa nedenini sayfa gösterir.
    }
  }

  void _showPanel() {
    final target = _panel.currentContext;
    if (target != null) unawaited(Scrollable.ensureVisible(target, duration: ThMotion.slow, curve: ThMotion.standard));
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(listingDetailProvider(widget.slug))
      ..invalidate(similarListingsProvider)
      ..invalidate(rentalBusyProvider)
      ..invalidate(vetSlotsProvider);
    try {
      await ref.read(listingDetailProvider(widget.slug).future);
    } on Object {
      // Eldeki ilan ekranda kalır.
    }
  }

  void _back() => context.canPop() ? context.pop() : context.go('/ilanlar');

  void _more(ListingDetail detail) {
    final l = detail.listing;
    final list = ref.read(compareProvider);
    unawaited(
      showActions(
        context,
        title: 'Seçenekler',
        subtitle: l.publicNo > 0 ? 'İlan No: ${l.publicNo}' : null,
        actions: [
          SheetAction(
            list.contains(l.id) ? 'Karşılaştırmadan çıkar' : 'Karşılaştırmaya ekle',
            AppIcons.swap,
            () => toggleCompare(context, ref, l.id),
          ),
          if (list.isNotEmpty)
            SheetAction(
              'Karşılaştırma listesini aç',
              AppIcons.rows,
              () => context.push('/karsilastir'),
              detail: '${list.length} ilan seçili',
            ),
          SheetAction(
            l.kind.label,
            kindIcon(l.kind),
            () => openAddress(context, l.kind.marketPath),
            detail: 'Bu pazardaki bütün ilanlar',
          ),
          if (!detail.canEdit)
            SheetAction('Şikâyet et', AppIcons.flag, () => reportSheet(context, ref, target: 'listing', id: l.id)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(listingDetailProvider(widget.slug));
    if (value.value case final detail?) return _page(context, detail);
    final missing = value.hasError && AppFailure.from(value.error!) is NotFoundFailure;
    if (!missing && (value.isLoading || !value.hasError)) return _Loading(onBack: _back);
    return AppPage(
      title: 'İlan',
      onRefresh: _refresh,
      children: [
        if (missing)
          EmptyState(
            title: 'İlan bulunamadı',
            text: 'Bu ilan yayından kalkmış veya bağlantı hatalı olabilir.',
            icon: AppIcons.search,
            action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Dön')),
          )
        else
          AsyncBody(
            value,
            onRetry: () => ref.invalidate(listingDetailProvider(widget.slug)),
            builder: (_) => const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _page(BuildContext context, ListingDetail detail) {
    final c = context.c;
    final l = detail.listing;
    final top = MediaQuery.paddingOf(context).top;
    final photos = [for (final p in detail.photos) p.path];
    final height = _headerHeight(context, hasPhoto: photos.isNotEmpty);
    final favorite = ref.watch(favoritesProvider.select((f) => f.contains(l.id)));
    return Scaffold(
      backgroundColor: c.bg,
      bottomNavigationBar: detail.canEdit ? OwnerBar(l) : (l.status.isLive ? ContactBar(l, onPanel: _showPanel) : null),
      body: RefreshIndicator(
        edgeOffset: top + kToolbarHeight,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: ListingHeader(
                title: l.title,
                price: l.priceLabel,
                hasPhoto: photos.isNotEmpty,
                visual: photos.isEmpty
                    // Simge, düğmelerle yaprağın arasına ortalansın diye görsel alttan taşar.
                    ? OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: height + top + kToolbarHeight - ListingHeader.lip,
                        maxHeight: height + top + kToolbarHeight - ListingHeader.lip,
                        child: ListingVisual(l, iconSize: 76),
                      )
                    : PhotoGallery(photos),
                top: top,
                height: height,
                onBack: _back,
                actions: (solid) => [
                  GlassButton(
                    icon: favorite ? AppIcons.heartFill : AppIcons.heart,
                    tooltip: favorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
                    color: favorite ? c.heart : null,
                    solid: solid,
                    onTap: () => runAction(context, () => ref.read(favoritesProvider.notifier).toggle(l.id)),
                  ),
                  GlassButton(
                    icon: AppIcons.share,
                    tooltip: 'Paylaş',
                    solid: solid,
                    onTap: () => runAction(context, () => shareListing(l)),
                  ),
                  GlassButton(icon: AppIcons.more, tooltip: 'Seçenekler', solid: solid, onTap: () => _more(detail)),
                ],
              ),
            ),
            SliverToBoxAdapter(child: _body(context, detail)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ListingDetail detail) {
    final l = detail.listing;
    final active = l.status == ListingStatus.active;
    final similar = ref.watch(similarListingsProvider(l.id)).value ?? const <Listing>[];
    final escrow = ref.watch(appConfigProvider).value?.escrowEnabled ?? false;
    final sections = [
      if (detail.canEdit) OwnerPanel(detail),
      if (detail.description.isNotEmpty) ListingDescription(detail.description),
      if (l.kind == ListingKind.rental && active && (detail.isOwner || !detail.canEdit))
        RentalBooking(l, key: _panel)
      else if (l.kind == ListingKind.vet && active && (detail.isOwner || !detail.canEdit))
        VetBooking(l, key: _panel, title: detail.isOwner ? 'Randevu saatlerin' : 'Randevu al')
      else if (l.kind == ListingKind.feed && active && !detail.canEdit)
        Column(
          key: _panel,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BulkOrderPanel(l),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => offerPrice(context, ref, l),
              style: OutlinedButton.styleFrom(backgroundColor: context.c.surface),
              icon: const Icon(AppIcons.handCoins, size: 19),
              label: const Text('Birim Fiyata Teklif Ver'),
            ),
          ],
        ),
      if (l.specs.attributes.isNotEmpty) ListingFacts(l),
      if (l.seller case final seller?) SellerCard(seller),
      if (l.point ?? l.place?.effectivePoint case final point?) ListingPlace(point, l.location),
      Callout(
        title: 'Güvenli alışveriş',
        text: escrow
            ? 'Hayvanı veya ürünü görmeden kapora gönderme. Emanet ödeme ile para, sen teslimi onaylayana kadar havuzda bekler.'
            : 'Hayvanı veya ürünü görmeden kapora gönderme. Fiyatı ve teslimi sohbette yazılı konuş, satıcının rozetlerine ve değerlendirmelerine bak.',
        icon: AppIcons.trustFill,
        action: TextButton(
          onPressed: () => context.push('/guven-sistemi'),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text('Güven sistemi nasıl çalışır?'),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingSummary(detail),
        Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 14, kGutter, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: sections),
        ),
        if (similar.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(kGutter, 26, 6, 8),
            child: SectionHeader(
              'Benzer ilanlar',
              actionLabel: 'Tümünü Gör',
              onAction: () => openAddress(context, l.kind.marketPath),
            ),
          ),
          Rail(children: [for (final o in similar) ListingCard(o)]),
        ],
        const SizedBox(height: 16),
        if (!detail.canEdit)
          Center(
            child: TextButton.icon(
              onPressed: () => reportSheet(context, ref, target: 'listing', id: l.id),
              style: TextButton.styleFrom(foregroundColor: context.c.textSecondary),
              icon: const Icon(AppIcons.flag, size: 18),
              label: const Text('Bu ilanı şikâyet et'),
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// Fotoğraf ekranın en çok beşte ikisini kaplar ki başlık ve fiyat kaydırmadan görünsün.
double _headerHeight(BuildContext context, {required bool hasPhoto}) {
  final size = MediaQuery.sizeOf(context);
  return (hasPhoto ? math.min(size.width * 0.88, size.height * 0.4) : math.min(size.width * 0.58, size.height * 0.34))
      .roundToDouble();
}

/// Yüklenen ilanın iskeleti; geri düğmesi hemen çalışır.
class _Loading extends StatelessWidget {
  const _Loading({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.surface,
    body: Stack(
      children: [
        Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: _headerHeight(context, hasPhoto: true), radius: 0),
              const Padding(
                padding: EdgeInsets.all(kGutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    SkeletonBox(width: 150, height: 22, radius: 11),
                    SkeletonBox(height: 20),
                    SkeletonBox(width: 190, height: 28),
                    SkeletonBox(width: 220),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(child: SkeletonBox(height: 64, radius: 14)),
                        Expanded(child: SkeletonBox(height: 64, radius: 14)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 10,
          top: MediaQuery.paddingOf(context).top + 6,
          child: GlassButton(icon: AppIcons.arrowLeft, tooltip: 'Geri', onTap: onBack),
        ),
      ],
    ),
  );
}

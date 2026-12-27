import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import 'feedback.dart';
import 'ui.dart';

IconData kindIcon(ListingKind kind) => switch (kind) {
      ListingKind.animal => AppIcons.cow,
      ListingKind.machinery => AppIcons.tractor,
      ListingKind.rental => AppIcons.rental,
      ListingKind.feed => AppIcons.feed,
      ListingKind.job => AppIcons.shepherd,
      ListingKind.vet => AppIcons.vet,
      ListingKind.transport => AppIcons.truck,
      ListingKind.other => AppIcons.package,
    };

Tone badgeTone(String badge) => switch (badge) {
      'Çoban' => Tone.sky,
      '7/24 Acil' => Tone.danger,
      'Boş Dönüş' => Tone.gold,
      _ => Tone.brand,
    };

/// İlan görseli; fotoğraf yoksa ikonlu degrade karo.
class ListingVisual extends StatelessWidget {
  const ListingVisual(this.listing, {super.key, this.iconSize = 44});

  final Listing listing;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (listing.coverPath != null) {
      return StoredImage(listing.coverPath!, small: true);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.brandSoft, c.surfaceRaised],
        ),
      ),
      child: Center(child: Icon(kindIcon(listing.kind), size: iconSize, color: c.brandText)),
    );
  }
}

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton(this.id, {super.key, this.onPhoto = true});

  final String id;
  final bool onPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final fav = ref.watch(favoritesProvider).contains(id);
    return Tooltip(
      message: fav ? 'Favorilerden çıkar' : 'Favorilere ekle',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => runAction(context, () => ref.read(favoritesProvider.notifier).toggle(id)),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: onPhoto ? Colors.black.withValues(alpha: 0.38) : c.fill,
              shape: BoxShape.circle,
              border: Border.all(color: onPhoto ? Colors.white.withValues(alpha: 0.22) : c.border),
            ),
            child: AnimatedSwitcher(
              duration: ThMotion.fast,
              transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
              child: Icon(
                fav ? AppIcons.heartFill : AppIcons.heart,
                key: ValueKey<bool>(fav),
                size: 18,
                color: fav ? c.heart : (onPhoto ? Colors.white : c.textSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Karttaki fiyat; dar kartta sonu kesilmez, yazı küçülür.
Widget _price(Listing listing, TextStyle style) => Expanded(
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(listing.priceLabel, maxLines: 1, style: style)),
    );

/// Fotoğraflı ilan kartı (ızgara görünümü).
class ListingCard extends StatelessWidget {
  const ListingCard(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final badge = listing.specs.badge;
    return HoverCard(
      onTap: () => context.go(listing.routePath),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingVisual(listing),
                if (listing.coverPath != null)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: [Color(0x59000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Row(
                    children: [
                      if (listing.isFeatured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown, solid: true),
                      if (listing.isFeatured && listing.isUrgent) const SizedBox(width: 6),
                      if (listing.isUrgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt, solid: true),
                      if (badge != null && !listing.isUrgent && !listing.isFeatured) AppBadge(badge, tone: badgeTone(badge), solid: true),
                    ],
                  ),
                ),
                Positioned(right: 8, top: 8, child: FavoriteButton(listing.id)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(listing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                const SizedBox(height: 4),
                Text(listing.specs.summary.join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 8),
                IconLabel(AppIcons.pin, listing.location, color: c.textMuted),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _price(listing, tt.price.copyWith(color: c.brandText)),
                    const SizedBox(width: 6),
                    Text(listing.ago(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted)),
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

/// Yatay ilan satırı (çoban, veteriner, nakliye ve liste görünümü).
class ListingRowCard extends StatelessWidget {
  const ListingRowCard(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final badge = listing.specs.badge;
    final seller = listing.seller;
    final mobile = context.isMobile;
    return HoverCard(
      onTap: () => context.go(listing.routePath),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (listing.coverPath != null)
            ClipRRect(
              borderRadius: ThRadius.brSm,
              child: SizedBox(width: 104, height: 84, child: StoredImage(listing.coverPath!, small: true)),
            )
          else
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.brandSoftBorder)),
              child: Icon(kindIcon(listing.kind), color: c.brandText, size: 26),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(listing.title, maxLines: mobile ? 2 : 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                    ),
                    if (badge != null && !mobile) ...[const SizedBox(width: 8), AppBadge(badge, tone: badgeTone(badge))],
                  ],
                ),
                if (badge != null && mobile) ...[const SizedBox(height: 6), AppBadge(badge, tone: badgeTone(badge)), const SizedBox(height: 2)],
                const SizedBox(height: 4),
                Text(listing.specs.summary.join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Flexible(child: IconLabel(AppIcons.pin, listing.location, color: c.textMuted)),
                    if (seller != null && seller.hasRating) ...[const SizedBox(width: 12), Stars(seller.ratingAvg, count: seller.ratingCount)],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _price(listing, tt.price.copyWith(color: c.brandText, fontSize: 16.5)),
                    const SizedBox(width: 6),
                    Text(listing.ago(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted)),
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

/// Satıcı özeti kartı; dokununca satıcının herkese açık sayfası açılır.
class SellerCard extends StatelessWidget {
  const SellerCard(this.seller, {super.key, this.linked = true});

  final SellerSummary seller;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    return linked
        ? MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(onTap: () => context.go(seller.routePath), child: card),
          )
        : card;
  }

  Widget _card(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    final trust = seller.trust(now);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(seller.displayName, size: 52, verified: seller.isVerified, photo: seller.avatarPath),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(seller.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                    const SizedBox(height: 2),
                    Text(seller.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                    const SizedBox(height: 4),
                    if (seller.hasRating) Stars(seller.ratingAvg, count: seller.ratingCount) else Text(seller.ratingLabel, style: tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!seller.badges.isEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in seller.badges.labels) AppBadge(label, tone: label.startsWith('ÇKS') ? Tone.brand : Tone.success, icon: label.startsWith('ÇKS') ? AppIcons.verified : AppIcons.checkCircle),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brSm),
            child: Row(
              children: [
                Icon(AppIcons.trustFill, color: c.brandText, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Güven puanı ${trust.score} / 100', style: tt.label.copyWith(color: c.textStrong)),
                      Text([trust.label, if (seller.tenureLabel(now) != trust.label) seller.tenureLabel(now)].join(' • '), style: tt.caption.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

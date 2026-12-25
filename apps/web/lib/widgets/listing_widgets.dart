import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../data/data.dart';
import 'ui.dart';

IconData kindIcon(ListingKind kind) => switch (kind) {
      ListingKind.animal => AppIcons.cow,
      ListingKind.machinery => AppIcons.tractor,
      ListingKind.rental => AppIcons.rental,
      ListingKind.feed => AppIcons.feed,
      ListingKind.job => AppIcons.shepherd,
      ListingKind.vet => AppIcons.vet,
      ListingKind.transport => AppIcons.truck,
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
    if (listing.image != null) {
      return AppImage(listing.image!);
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
          onTap: () => ref.read(favoritesProvider.notifier).toggle(id),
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

/// Fotoğraflı ilan kartı (ızgara görünümü).
class ListingCard extends StatelessWidget {
  const ListingCard(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return HoverCard(
      onTap: () => context.go('/ilan/${listing.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingVisual(listing),
                if (listing.image != null)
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
                      if (listing.featured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown, solid: true),
                      if (listing.featured && listing.urgent) const SizedBox(width: 6),
                      if (listing.urgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt, solid: true),
                      if (listing.badge != null && !listing.urgent && !listing.featured) AppBadge(listing.badge!, tone: badgeTone(listing.badge!), solid: true),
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
                Text(listing.specs.join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 8),
                IconLabel(AppIcons.pin, listing.location, color: c.textMuted),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(listing.priceLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.price.copyWith(color: c.brandText)),
                    ),
                    Text(listing.ago, style: tt.caption.copyWith(color: c.textMuted)),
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
    final hasPhoto = listing.image != null;
    return HoverCard(
      onTap: () => context.go('/ilan/${listing.id}'),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasPhoto)
            ClipRRect(
              borderRadius: ThRadius.brSm,
              child: SizedBox(width: 104, height: 84, child: AppImage(listing.image!)),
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
                      child: Text(listing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                    ),
                    if (listing.badge != null) ...[const SizedBox(width: 8), AppBadge(listing.badge!, tone: badgeTone(listing.badge!))],
                  ],
                ),
                const SizedBox(height: 4),
                Text(listing.specs.join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Flexible(child: IconLabel(AppIcons.pin, listing.location, color: c.textMuted)),
                    const SizedBox(width: 12),
                    Stars(listing.rating, count: listing.reviews),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(listing.priceLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.price.copyWith(color: c.brandText, fontSize: 16.5)),
                    ),
                    Text(listing.ago, style: tt.caption.copyWith(color: c.textMuted)),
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

/// Satıcı özeti kartı.
class SellerCard extends StatelessWidget {
  const SellerCard(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(listing.seller, size: 52, verified: listing.verified),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing.seller, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                    const SizedBox(height: 2),
                    Text(listing.sellerRole, style: tt.bodySm.copyWith(color: c.textSecondary)),
                    const SizedBox(height: 4),
                    Stars(listing.rating, count: listing.reviews),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppBadge('Telefon onaylı', tone: Tone.success, icon: AppIcons.checkCircle),
              AppBadge('Kimlik onaylı', tone: Tone.success, icon: AppIcons.checkCircle),
              AppBadge('ÇKS kayıtlı', tone: Tone.brand, icon: AppIcons.verified),
            ],
          ),
          const SizedBox(height: 14),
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
                      Text('Güven puanı 94 / 100', style: tt.label.copyWith(color: c.textStrong)),
                      Text('Yüksek güven • 2 yıldır üye', style: tt.caption.copyWith(color: c.textSecondary)),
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

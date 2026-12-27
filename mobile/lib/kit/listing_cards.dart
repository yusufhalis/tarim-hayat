import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/device.dart';
import '../app/icons.dart';
import 'basics.dart';
import 'feedback.dart';
import 'layout.dart';
import 'sheets.dart';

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

/// İlan görseli; fotoğraf yoksa türün simgesi.
class ListingVisual extends StatelessWidget {
  const ListingVisual(this.listing, {super.key, this.iconSize = 40, this.small = true});

  final Listing listing;
  final double iconSize;
  final bool small;

  @override
  Widget build(BuildContext context) {
    if (listing.coverPath case final path?) return StoredImage(path, small: small);
    final c = context.c;
    final (bg, fg) = toneColors(context, listing.kind == ListingKind.job ? Tone.sky : Tone.brand);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bg, Color.lerp(bg, c.surface, 0.55)!],
        ),
      ),
      child: Center(
        child: Icon(kindIcon(listing.kind), size: iconSize, color: fg),
      ),
    );
  }
}

/// Favori kalbi. Fotoğraf üstünde koyu yuvarlakta, düz zeminde yalın durur.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton(this.id, {super.key, this.onPhoto = true});

  final String id;
  final bool onPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final fav = ref.watch(favoritesProvider.select((f) => f.contains(id)));
    return Semantics(
      button: true,
      selected: fav,
      label: fav ? 'Favorilerden çıkar' : 'Favorilere ekle',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          unawaited(HapticFeedback.lightImpact());
          runAction(context, () => ref.read(favoritesProvider.notifier).toggle(id));
        },
        // Parmakla rahat dokunulsun diye alan simgeden büyüktür.
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: onPhoto
                  ? BoxDecoration(color: Colors.black.withValues(alpha: 0.36), shape: BoxShape.circle)
                  : null,
              child: AnimatedSwitcher(
                duration: ThMotion.base,
                switchInCurve: ThMotion.spring,
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Icon(
                  fav ? AppIcons.heartFill : AppIcons.heart,
                  key: ValueKey(fav),
                  size: onPhoto ? 19 : 22,
                  color: fav ? c.heart : (onPhoto ? Colors.white : c.textMuted),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// İlana uzun basınca açılan işler.
void showListingActions(BuildContext context, WidgetRef ref, Listing listing) {
  unawaited(HapticFeedback.mediumImpact());
  final fav = ref.read(favoritesProvider).contains(listing.id);
  final compared = ref.read(compareProvider).contains(listing.id);
  unawaited(
    showActions(
      context,
      title: listing.title,
      subtitle: '${listing.priceLabel}  •  ${listing.location}',
      actions: [
        SheetAction(
          fav ? 'Favorilerden çıkar' : 'Favorilere ekle',
          fav ? AppIcons.heartFill : AppIcons.heart,
          () => runAction(context, () => ref.read(favoritesProvider.notifier).toggle(listing.id)),
        ),
        SheetAction(
          compared ? 'Karşılaştırmadan çıkar' : 'Karşılaştırmaya ekle',
          AppIcons.swap,
          () => toggleCompare(context, ref, listing.id),
        ),
        SheetAction('Paylaş', AppIcons.share, () => shareListing(listing)),
        SheetAction('Şikâyet et', AppIcons.flag, () => reportSheet(context, ref, target: 'listing', id: listing.id)),
      ],
    ),
  );
}

/// Karşılaştırma listesine ekler ya da çıkarır; sonucu söyler.
void toggleCompare(BuildContext context, WidgetRef ref, String id) {
  final had = ref.read(compareProvider).contains(id);
  if (!ref.read(compareProvider.notifier).toggle(id)) {
    return showToast(context, 'En fazla 4 ilan karşılaştırabilirsin.', icon: AppIcons.warning);
  }
  showToast(context, had ? 'Karşılaştırmadan çıkarıldı.' : 'Karşılaştırmaya eklendi.', icon: AppIcons.swap);
}

Future<void> shareListing(Listing l) =>
    shareText('${l.title}\n${l.priceLabel} • ${l.location}\nTarımHayat ilan no: ${l.publicNo}', path: l.routePath);

/// Fotoğraf üstündeki durum rozetleri.
class _PhotoBadges extends StatelessWidget {
  const _PhotoBadges(this.listing);

  final Listing listing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      if (listing.isUrgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt, solid: true),
      if (listing.isFeatured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown, solid: true),
    ],
  );
}

/// Liste satırı: solda görsel, sağda başlık, özet, konum ve fiyat.
class ListingTile extends ConsumerWidget {
  const ListingTile(this.listing, {super.key, this.footer, this.onTap, this.onMore});

  final Listing listing;

  /// Kartın altına eklenen bölüm (ör. ilanlarımda durum ve düğmeler).
  final Widget? footer;

  /// Verilmezse ilanın sayfası açılır.
  final VoidCallback? onTap;

  /// Verilirse (üyenin kendi ilanı) kalbin yerinde üç nokta durur; uzun basınca da bu çalışır.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final badge = listing.specs.badge;
    final seller = listing.seller;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: ThRadius.brMd,
          child: SizedBox(
            width: 116,
            height: 116,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingVisual(listing),
                Positioned(left: 6, bottom: 6, child: _PhotoBadges(listing)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 116),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              listing.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: tt.subtitle.copyWith(color: c.textStrong, height: 1.25),
                            ),
                          ),
                        ),
                        // Kalbin dokunma alanı başlığı itmesin.
                        Transform.translate(
                          offset: const Offset(6, -6),
                          child: SizedBox(
                            width: 36,
                            height: 34,
                            child: OverflowBox(
                              maxWidth: 44,
                              maxHeight: 44,
                              child: onMore == null
                                  ? FavoriteButton(listing.id, onPhoto: false)
                                  : IconButton(
                                      tooltip: 'Seçenekler',
                                      onPressed: onMore,
                                      icon: Icon(AppIcons.more, size: 24, color: c.textSecondary),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (listing.specs.summary.isNotEmpty)
                      Text(
                        listing.specs.summary.join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySm.copyWith(color: c.textSecondary),
                      ),
                    if (badge != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: AppBadge(badge, tone: badgeTone(badge)),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(child: IconLabel(AppIcons.pin, listing.location, color: c.textMuted, size: 14)),
                        if (seller != null && seller.isVerified) ...[
                          const SizedBox(width: 6),
                          Icon(AppIcons.verified, size: 14, color: c.brandText, semanticLabel: 'Onaylı satıcı'),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Büyük yazıda ikisi yan yana sığmazsa tarih alt satıra iner; fiyat küçülmez.
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      FitText(listing.priceLabel, style: tt.price.copyWith(color: c.brandText, fontSize: 17.5)),
                      Text(listing.ago(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return GestureDetector(
      onLongPress: onMore ?? () => showListingActions(context, ref, listing),
      child: Panel(
        padding: const EdgeInsets.all(10),
        onTap: onTap ?? () => context.push(listing.routePath),
        child: footer == null
            ? row
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [row, const SizedBox(height: 10), footer!],
              ),
      ),
    );
  }
}

/// Dikey ilan kartı (öne çıkanlar, benzer ilanlar, ızgara).
class ListingCard extends ConsumerWidget {
  const ListingCard(this.listing, {super.key, this.width = 218});

  final Listing listing;

  /// Izgarada genişliği dışarısı belirler; o zaman null verilir.
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return SizedBox(
      width: width,
      child: Pressable(
        onTap: () => context.push(listing.routePath),
        onLongPress: () => showListingActions(context, ref, listing),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: ThRadius.brLg,
            border: Border.all(color: c.border),
            boxShadow: c.shadowSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingVisual(listing, iconSize: 48),
                    Positioned(left: 8, bottom: 8, child: _PhotoBadges(listing)),
                    Positioned(right: 2, top: 2, child: FavoriteButton(listing.id)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.subtitle.copyWith(color: c.textStrong),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      listing.specs.summary.isEmpty ? listing.location : listing.specs.summary.join('  •  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.caption.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 7),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        listing.priceLabel,
                        maxLines: 1,
                        style: tt.price.copyWith(color: c.brandText, fontSize: 17),
                      ),
                    ),
                    const SizedBox(height: 5),
                    IconLabel(AppIcons.pin, listing.location, color: c.textMuted, size: 13),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yüklenen liste satırlarının iskeleti.
class ListingSkeletons extends StatelessWidget {
  const ListingSkeletons({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (var i = 0; i < count; i++)
        const Panel(
          padding: EdgeInsets.all(10),
          child: Shimmer(
            child: Row(
              children: [
                SkeletonBox(width: 116, height: 116, radius: 14),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 11,
                    children: [
                      SkeletonBox(height: 15),
                      SkeletonBox(width: 130, height: 11),
                      SkeletonBox(width: 96, height: 11),
                      SkeletonBox(width: 110, height: 17),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Yüklenen dikey kartların iskeleti; [Rail] içindeki kartlarla aynı boydadır.
class ListingCardSkeletons extends StatelessWidget {
  const ListingCardSkeletons({super.key});

  @override
  Widget build(BuildContext context) => Rail(
    children: [
      for (var i = 0; i < 3; i++)
        const SizedBox(
          width: 218,
          child: Panel(
            padding: EdgeInsets.zero,
            child: Shimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 163, radius: 0),
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        SkeletonBox(width: 150),
                        SkeletonBox(width: 110, height: 11),
                        SkeletonBox(width: 90, height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Satıcı özeti; dokununca satıcının herkese açık sayfası açılır.
class SellerCard extends StatelessWidget {
  const SellerCard(this.seller, {super.key, this.linked = true});

  final SellerSummary seller;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    final trust = seller.trust(now);
    return Panel(
      onTap: linked ? () => context.push(seller.routePath) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(seller.displayName, size: 56, verified: seller.isVerified, photo: seller.avatarPath),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seller.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.title.copyWith(color: c.textStrong),
                    ),
                    Text(
                      seller.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    if (seller.hasRating)
                      Stars(seller.ratingAvg, count: seller.ratingCount)
                    else
                      Text(seller.ratingLabel, style: tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
              if (linked) Icon(AppIcons.right, size: 16, color: c.textMuted),
            ],
          ),
          if (!seller.badges.isEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in seller.badges.labels)
                  AppBadge(
                    label,
                    tone: label.startsWith('ÇKS') ? Tone.brand : Tone.success,
                    icon: label.startsWith('ÇKS') ? AppIcons.verified : AppIcons.checkCircle,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd),
            child: Row(
              children: [
                Icon(AppIcons.trustFill, color: c.brandText, size: 24),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Güven puanı ${trust.score} / 100', style: tt.label.copyWith(color: c.textStrong)),
                      Text(
                        [trust.label, if (seller.tenureLabel(now) != trust.label) seller.tenureLabel(now)].join(' • '),
                        style: tt.caption.copyWith(color: c.textSecondary),
                      ),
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

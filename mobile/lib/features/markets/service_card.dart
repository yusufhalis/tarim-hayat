import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Hizmet ilanının kartı (çoban, hekim, nakliyeci): üstte kişi ve koşulları, altta ücreti ile
/// ilanı açmadan yapılabilen iş.
class ServiceCard extends ConsumerWidget {
  const ServiceCard(
    this.listing, {
    super.key,
    required this.action,
    required this.onAction,
    this.lead,
    this.headline,
    this.facts = const [],
    this.tags = const [],
  });

  final Listing listing;

  /// Kartın düğmesi ("Başvur"); kendi ilanında çıkmaz.
  final String action;
  final void Function(BuildContext context, WidgetRef ref) onAction;

  /// Soldaki görsel; verilmezse ilan sahibinin fotoğrafı ya da baş harfleri.
  final Widget? lead;

  /// Koyu yazılan en önemli bilgi (deneyim, güzergâh).
  final String? headline;

  /// [headline] altındaki kısa bilgiler.
  final List<String> facts;

  /// Koşullar ve sunulan hizmetler ("SSK", "Ultrason").
  final List<Widget> tags;

  /// Kullanıcının seçtiği konuma kuş uçuşu uzaklık; aynı yerdeyse ilçe adı yeter.
  String? _distance(WidgetRef ref) {
    final me = ref.watch(placeProvider)?.effectivePoint;
    final there = listing.point ?? listing.place?.effectivePoint;
    if (me == null || there == null) return null;
    final km = me.distanceKm(there);
    return km < 1 ? null : Fmt.distanceKm(km);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final seller = listing.seller;
    final mine = seller != null && seller.id == ref.watch(currentUserIdProvider);
    final badge = listing.specs.badge;
    final price = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FitText(
          listing.priceLabel,
          maxWidth: 400,
          style: tt.price.copyWith(color: c.brandText, fontSize: 17, height: 1.25),
        ),
        Text(listing.ago(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted)),
      ],
    );
    final button = mine
        ? const AppBadge('Senin ilanın', tone: Tone.neutral)
        : FilledButton(
            onPressed: () => onAction(context, ref),
            style: FilledButton.styleFrom(
              backgroundColor: c.brandSoft,
              foregroundColor: c.brandText,
              minimumSize: const Size(0, 46),
            ),
            child: Text(action),
          );
    // Büyük yazıda düğme alt satıra iner; ücret küçülmez.
    final stacked = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 300;

    return GestureDetector(
      onLongPress: () => showListingActions(context, ref, listing),
      child: Panel(
        padding: EdgeInsets.zero,
        onTap: () => context.push(listing.routePath),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      lead ??
                          InitialsAvatar(
                            seller?.displayName ?? listing.title,
                            size: 54,
                            verified: seller?.isVerified ?? false,
                            photo: seller?.avatarPath,
                          ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            Padding(
                              // Sağ üstteki kalbin yeri.
                              padding: const EdgeInsets.only(right: 32),
                              child: Text(
                                listing.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tt.subtitle.copyWith(color: c.textStrong, height: 1.25),
                              ),
                            ),
                            if (seller != null) _Person(seller, tick: lead != null),
                            if (headline != null) Text(headline!, style: tt.label.copyWith(color: c.text, height: 1.3)),
                            if (facts.isNotEmpty)
                              Text(facts.join('  •  '), style: tt.bodySm.copyWith(color: c.textSecondary)),
                            IconLabel(
                              AppIcons.pin,
                              [listing.location, ?_distance(ref)].join('  •  '),
                              color: c.textMuted,
                              size: 14,
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (listing.isUrgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt),
                      if (listing.isFeatured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown),
                      if (badge != null) AppBadge(badge, tone: badgeTone(badge)),
                      ...tags,
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.borderSoft),
                  const SizedBox(height: 10),
                  stacked
                      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [price, button])
                      : Row(
                          spacing: 12,
                          children: [
                            Expanded(child: price),
                            button,
                          ],
                        ),
                ],
              ),
            ),
            Positioned(top: 2, right: 2, child: FavoriteButton(listing.id, onPhoto: false)),
          ],
        ),
      ),
    );
  }
}

/// İlan sahibinin adı ve puanı; [tick] onay işaretini adın yanına koyar.
class _Person extends StatelessWidget {
  const _Person(this.seller, {required this.tick});

  final SellerSummary seller;
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    WidgetSpan icon(IconData icon, Color color, [String? label]) => WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Icon(icon, size: 14, color: color, semanticLabel: label),
      ),
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: seller.displayName),
          if (tick && seller.isVerified) icon(AppIcons.verified, c.brandText, 'Onaylı satıcı'),
          if (seller.hasRating) ...[
            icon(AppIcons.star, c.gold, 'Puan'),
            TextSpan(
              text: ' ${Fmt.ratingWithCount(seller.ratingAvg, seller.ratingCount)}',
              style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.tt.bodySm.copyWith(color: c.textSecondary),
    );
  }
}

/// [ServiceCard] listesi yüklenirken duran iskelet.
class ServiceSkeletons extends StatelessWidget {
  const ServiceSkeletons({super.key});

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (var i = 0; i < 4; i++)
        const Panel(
          padding: EdgeInsets.all(14),
          child: Shimmer(
            child: Column(
              spacing: 18,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 54, height: 54, radius: 27),
                    SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 11,
                        children: [
                          SkeletonBox(height: 15),
                          SkeletonBox(width: 130, height: 11),
                          SkeletonBox(width: 180, height: 11),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [SkeletonBox(width: 120, height: 18), SkeletonBox(width: 96, height: 44, radius: 14)],
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

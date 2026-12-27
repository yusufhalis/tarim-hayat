import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'listing_details.dart';
import 'member_reviews.dart';
import 'requests.dart';

ListingQuery _listingsOf(String id) => ListingQuery(filters: {'seller_id': id});

/// Üyenin herkese açık sayfası: tanıtım, ilanlar ve değerlendirmeler.
class MemberScreen extends ConsumerWidget {
  const MemberScreen({super.key, required this.id});

  final String id;

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(publicProfileProvider(id))
      ..invalidate(listingSearchProvider(_listingsOf(id)))
      ..invalidate(reviewsProvider)
      ..invalidate(blockedUsersProvider);
    try {
      await ref.read(publicProfileProvider(id).future);
    } on Object {
      // Hata ekranda gösterilir.
    }
  }

  Future<void> _block(BuildContext context, WidgetRef ref, SellerSummary seller, {required bool blocked}) async {
    if (!requireSignIn(context, ref, 'Üye engellemek için önce giriş yapmalısın.')) return;
    if (blocked) {
      final sure = await confirmSheet(
        context,
        title: '${seller.displayName} engellensin mi?',
        text: 'Birbirinize mesaj ve teklif gönderemezsiniz. Engeli istediğin zaman kaldırabilirsin.',
        action: 'Engelle',
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    final ok = await runAction(
      context,
      () => ref.read(profileRepositoryProvider).block(seller.id, blocked: blocked),
      success: blocked ? 'Üye engellendi.' : 'Engel kaldırıldı.',
    );
    if (ok && context.mounted) ref.invalidate(blockedUsersProvider);
  }

  void _more(BuildContext context, WidgetRef ref, SellerSummary seller, {required bool blocked}) => unawaited(
    showActions(
      context,
      title: seller.displayName,
      actions: [
        SheetAction('Şikâyet et', AppIcons.flag, () => reportSheet(context, ref, target: 'user', id: seller.id)),
        SheetAction(
          blocked ? 'Engeli kaldır' : 'Engelle',
          AppIcons.block,
          () => _block(context, ref, seller, blocked: !blocked),
          detail: blocked ? null : 'Birbirinize mesaj ve teklif gönderemezsiniz',
          danger: !blocked,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(publicProfileProvider(id));
    final profile = value.value;
    if (profile == null) {
      final missing = value.hasError && AppFailure.from(value.error!) is NotFoundFailure;
      return AppPage(
        title: 'Üye',
        children: [
          if (missing)
            EmptyState(
              title: 'Üye bulunamadı',
              text: 'Hesap kapatılmış ya da bağlantı hatalı olabilir.',
              icon: AppIcons.search,
              action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Dön')),
            )
          else
            AsyncBody(
              value,
              onRetry: () => ref.invalidate(publicProfileProvider(id)),
              loading: const _Skeleton(),
              builder: (_) => const SizedBox.shrink(),
            ),
        ],
      );
    }

    final seller = profile.summary;
    final isMe = ref.watch(currentUserIdProvider) == id;
    final blocked = ref.watch(blockedUsersProvider).value?.any((u) => u.id == id) ?? false;
    final contact = !isMe && !profile.isSuspended;
    final bio = (profile.bio ?? '').trim();
    return AppPage(
      title: isMe ? 'Herkese Açık Profilim' : 'Üye Profili',
      onRefresh: () => _refresh(ref),
      actions: [
        if (contact)
          IconButton(
            tooltip: 'Seçenekler',
            onPressed: () => _more(context, ref, seller, blocked: blocked),
            icon: const Icon(AppIcons.more),
          ),
      ],
      bottom: !isMe && !contact
          ? null
          : BottomActions(
              children: [
                Expanded(
                  child: isMe
                      ? FilledButton.icon(
                          onPressed: () => context.push('/profil/duzenle'),
                          icon: const Icon(AppIcons.edit, size: 18),
                          label: const Text('Profilimi Düzenle'),
                        )
                      : blocked
                      ? ActionButton(
                          label: 'Engeli Kaldır',
                          icon: AppIcons.block,
                          outlined: true,
                          onPressed: () => _block(context, ref, seller, blocked: false),
                        )
                      : ActionButton(
                          label: 'Mesaj Gönder',
                          icon: AppIcons.messages,
                          onPressed: () => openChat(context, ref, userId: id),
                        ),
                ),
              ],
            ),
      children: [
        if (profile.isSuspended)
          const Callout(
            title: 'Bu hesap askıya alındı',
            text: 'İnceleme bitene kadar bu üyeyle alışveriş yapma.',
            icon: AppIcons.warning,
            tone: Tone.danger,
          ),
        if (blocked && contact)
          const Callout(
            title: 'Bu üyeyi engelledin',
            text: 'Engel sürerken birbirinize mesaj ve teklif gönderemezsiniz.',
            icon: AppIcons.block,
            tone: Tone.neutral,
          ),
        _Identity(profile),
        if (bio.isNotEmpty) ListingDescription(bio, title: 'Hakkında'),
        _Listings(id, isMe: isMe),
        MemberReviews(seller, isMe: isMe),
      ],
    );
  }
}

/// Ad, rol, puan, rozetler, güven puanı; altında konum, üyelik ve yanıt bilgileri.
class _Identity extends StatelessWidget {
  const _Identity(this.profile);

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final now = DateTime.now();
    final seller = profile.summary;
    final trust = seller.trust(now);
    final tenure = seller.tenureLabel(now);
    final facts = <(IconData, String)>[
      if (profile.place case final place?) (AppIcons.pin, place.label),
      (AppIcons.calendar, Fmt.memberSince(seller.memberSince)),
      if (seller.lastSeenAt case final seen?) (AppIcons.clock, Fmt.lastSeen(seen, now)),
      if (profile.responseTimeLabel case final label?) (AppIcons.messages, label),
      if (profile.responseRateLabel case final label?) (AppIcons.check, label),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(
                seller.displayName,
                size: 76,
                verified: seller.isVerified,
                photo: seller.avatarPath,
                online: seller.isOnline(now),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(seller.displayName, style: tt.title.copyWith(color: c.textStrong, fontSize: 18.5)),
                    const SizedBox(height: 2),
                    Text(seller.subtitle, style: tt.bodySm.copyWith(color: c.textSecondary)),
                    const SizedBox(height: 7),
                    if (seller.hasRating)
                      Stars(seller.ratingAvg, count: seller.ratingCount, size: 17)
                    else
                      Text(seller.ratingLabel, style: tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          if (!seller.badges.isEmpty) ...[
            const SizedBox(height: 16),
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
          const SizedBox(height: 16),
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
                        [trust.label, if (tenure != trust.label) tenure].join(' • '),
                        style: tt.caption.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [for (final (icon, text) in facts) IconLabel(icon, text, size: 18, maxLines: 2)],
          ),
        ],
      ),
    );
  }
}

/// Yayındaki ilanların en öndekileri; hepsi [MemberListingsScreen]'de.
class _Listings extends ConsumerWidget {
  const _Listings(this.id, {required this.isMe});

  static const _shown = 3;

  final String id;
  final bool isMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = _listingsOf(id);
    final page = ref.watch(listingSearchProvider(query));
    void openAll() => unawaited(context.push('/uye/$id?gorunum=liste'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SectionHeader(
            isMe ? 'Yayındaki ilanların' : 'Yayındaki ilanları',
            subtitle: (page.value?.items.isEmpty ?? true) ? null : '${page.value!.totalLabel} ilan',
            actionLabel: (page.value?.items.isEmpty ?? true) ? null : 'Tümünü Gör',
            onAction: openAll,
          ),
        ),
        AsyncBody(
          page,
          compact: true,
          onRetry: () => ref.invalidate(listingSearchProvider(query)),
          loading: const ListingSkeletons(count: 2),
          builder: (page) => page.items.isEmpty
              ? Panel(child: _noListings(isMe: isMe, compact: true))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [for (final l in page.items.take(_shown)) ListingTile(l)],
                ),
        ),
      ],
    );
  }
}

EmptyState _noListings({required bool isMe, bool compact = false}) => EmptyState(
  compact: compact,
  title: 'Yayında ilan yok',
  text: isMe ? 'Şu an yayında olan bir ilanın bulunmuyor.' : 'Bu üyenin şu an yayında olan bir ilanı bulunmuyor.',
  icon: AppIcons.listings,
  action: isMe ? const CreateListingButton(ListingKind.animal) : null,
);

/// Üyenin yayındaki bütün ilanları; sıralanır, haritada açılır ve yeni ilanı için arama kaydedilir.
class MemberListingsScreen extends ConsumerWidget {
  const MemberListingsScreen({super.key, required this.id, this.params = const {}});

  final String id;
  final Map<String, String> params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seller = ref.watch(publicProfileProvider(id)).value?.summary;
    final isMe = ref.watch(currentUserIdProvider) == id;
    return MarketScreen(
      title: isMe ? 'Yayındaki İlanların' : 'Üyenin İlanları',
      path: '/uye/$id',
      kind: ListingKind.animal,
      params: params,
      query: (_, _) => _listingsOf(id),
      saveName: (_, _) => '${seller?.displayName ?? 'Üyenin'} ilanları',
      showPlace: false,
      lead: (context, _) => seller == null ? const SizedBox(height: 50) : _Owner(seller),
      empty: _noListings(isMe: isMe),
    );
  }
}

/// Listenin üstünde sabit duran üye adı.
class _Owner extends StatelessWidget {
  const _Owner(this.seller);

  final SellerSummary seller;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    child: Row(
      children: [
        InitialsAvatar(seller.displayName, verified: seller.isVerified, photo: seller.avatarPath),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            seller.displayName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.tt.label.copyWith(color: context.c.textStrong, height: 1.25),
          ),
        ),
      ],
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      Panel(
        child: Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Row(
                children: [
                  SkeletonBox(width: 76, height: 76, radius: 38),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 11,
                      children: [
                        SkeletonBox(width: 170, height: 17),
                        SkeletonBox(width: 120, height: 11),
                        SkeletonBox(width: 80, height: 11),
                      ],
                    ),
                  ),
                ],
              ),
              SkeletonBox(height: 62, radius: 14),
              SkeletonBox(width: 190, height: 11),
              SkeletonBox(width: 150, height: 11),
            ],
          ),
        ),
      ),
      ListingSkeletons(count: 2),
    ],
  );
}

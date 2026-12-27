import 'dart:async';

import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'load_more.dart';
import 'talks.dart';

// ───────────────────────────────────────────────────────────── Teklifin okunuşu
/// Teklifin adı; işverenin iş arayana verdiği teklif de "başvuru" türündedir.
String offerTitle(Offer o) =>
    o.kind == OfferKind.application && o.details['direction'] == 'invite' ? 'İş teklifi' : o.kind.label;

/// Durumun adı, rengi ve simgesi.
({String label, Tone tone, IconData? icon}) offerState(Offer o) => switch (o.status) {
  OfferStatus.pending => (
    label: o.isMine ? 'Yanıt bekliyor' : 'Yanıtını bekliyor',
    tone: Tone.warning,
    icon: AppIcons.clock,
  ),
  OfferStatus.accepted ||
  OfferStatus.completed => (label: o.status.label, tone: Tone.success, icon: AppIcons.checkCircle),
  OfferStatus.rejected || OfferStatus.cancelled => (label: o.status.label, tone: Tone.danger, icon: AppIcons.close),
  _ => (label: o.status.label, tone: Tone.neutral, icon: null),
};

/// Türün simgesi ve ayrıntıları (tutar ayrıca yazılır).
(IconData, List<String>) offerInfo(Offer o) {
  final d = o.details;
  String? province(String key) => switch (d[key]) {
    final Map<dynamic, dynamic> m => m['province_name']?.toString(),
    _ => null,
  };
  final start = o.startDate;
  final end = o.endDate;
  final at = o.scheduledAt;
  int days(DateTime a, DateTime b) =>
      (DateUtils.dateOnly(b).difference(DateUtils.dateOnly(a)).inHours / 24).round() + 1;
  return switch (o.kind) {
    OfferKind.price => (
      AppIcons.handCoins,
      [if (d['listing_price'] case final num p when p > 0 && p != o.amount) 'İlan fiyatı ${Fmt.price(p)}'],
    ),
    OfferKind.rental => (
      AppIcons.calendar,
      [if (start != null && end != null) '${Fmt.dateLong(start)} – ${Fmt.dateLong(end)} (${days(start, end)} gün)'],
    ),
    OfferKind.bulkOrder => (
      AppIcons.package,
      [o.summary.split(': ').last, if (d['delivery_included'] == true) 'Nakliye dahil'],
    ),
    OfferKind.appointment => (
      AppIcons.vet,
      [
        if (at != null) '${Fmt.dateLongWithDay(at)}, ${Fmt.time(at)}',
        if (ListingLabels.vetService[d['service']] case final String service) service,
        if (d['animal_count'] case final num n) '${Fmt.count(n)} hayvan',
      ],
    ),
    OfferKind.application => (
      AppIcons.briefcase,
      [
        if (start != null) 'Başlangıç ${Fmt.dateLong(start)}',
        if (d['experience_years'] case final num y) '${Fmt.count(y)} yıl deneyim',
      ],
    ),
    OfferKind.transport => (
      AppIcons.truck,
      [
        if (province('from') != null && province('to') != null) '${province('from')} → ${province('to')}',
        if (start != null) Fmt.dateLong(start),
        if (d['distance_km'] case final num km) 'Yaklaşık ${Fmt.count(km)} km',
      ],
    ),
  };
}

// ───────────────────────────────────────────────────────────── Teklif kutusu
/// Teklif kutusunun ilk sayfadan sonrası; bkz. [OlderTalks].
class OlderOffers extends Notifier<({List<OfferEntry> items, int page, bool more})?> {
  OlderOffers(this.box);

  final String box;

  @override
  ({List<OfferEntry> items, int page, bool more})? build() {
    ref.watch(currentUserIdProvider);
    return null;
  }

  Future<void> load(Paged<OfferEntry> first) async {
    final items = state?.items ?? first.items;
    final page = (state?.page ?? 1) + 1;
    final next = await ref.read(messagingRepositoryProvider).offers(box: box, page: page);
    if (!ref.mounted) return;
    final known = {for (final x in items) x.offer.id};
    final fresh = [
      for (final x in next.items)
        if (!known.contains(x.offer.id)) x,
    ];
    state = (items: [...items, ...fresh], page: page, more: fresh.isNotEmpty && page * next.pageSize < next.total);
  }
}

/// Bkz. [OlderOffers]; parametre `received` ya da `sent`.
final olderOffersProvider = NotifierProvider.autoDispose
    .family<OlderOffers, ({List<OfferEntry> items, int page, bool more})?, String>(OlderOffers.new);

/// Gelen ya da gönderilen teklifler; dokununca teklifin sohbeti açılır.
class OfferList extends ConsumerWidget {
  const OfferList(this.box, {super.key});

  final String box;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = offersProvider(box);
    final value = ref.watch(provider);
    final older = ref.watch(olderOffersProvider(box));
    final first = value.value;
    if (first == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: kGutter),
          child: AsyncBody(
            value,
            onRetry: () => ref.invalidate(provider),
            loading: const _Skeleton(),
            builder: (_) => const SizedBox.shrink(),
          ),
        ),
      );
    }
    final all = {
      for (final x in [...?older?.items, ...first.items]) x.offer.id: x,
    }.values.sorted((a, b) => b.offer.createdAt.compareTo(a.offer.createdAt));
    if (all.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyState(
          title: 'Teklif yok',
          text: box == 'received'
              ? 'İlanlarına gelen teklif ve talepler burada görünür.'
              : 'Verdiğin teklif ve talepleri buradan izlersin.',
          icon: AppIcons.handCoins,
          action: box == 'received'
              ? FilledButton(onPressed: () => context.push('/ilan-ver'), child: const Text('İlan Ver'))
              : FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Göz At')),
        ),
      );
    }
    final more = older?.more ?? first.pageSize < first.total;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: kGutter),
      sliver: SliverList.separated(
        itemCount: all.length + (more ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) => i == all.length
            ? LoadMore(
                key: ValueKey(older?.page),
                label: 'Daha fazla',
                onLoad: () => runAction(context, () => ref.read(olderOffersProvider(box).notifier).load(first)),
              )
            : _OfferTile(all[i], key: ValueKey(all[i].offer.id)),
      ),
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile(this.entry, {super.key});

  final OfferEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final (:offer, :listing, :other) = entry;
    final (icon, lines) = offerInfo(offer);
    final state = offerState(offer);
    final name = other?.displayName ?? goneName;
    void open() => unawaited(context.push('/sohbet/${offer.conversationId}'));
    return Panel(
      onTap: open,
      padding: const EdgeInsets.all(14),
      borderColor: offer.canRespond ? c.gold : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBox(icon, tone: Tone.gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(offerTitle(offer), style: tt.bodySm.copyWith(color: c.textSecondary)),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Fmt.relativeTime(offer.createdAt, DateTime.now()),
                          style: tt.caption.copyWith(color: c.textMuted),
                        ),
                      ],
                    ),
                    if ((offer.amount ?? 0) > 0)
                      FitText(Fmt.price(offer.amount!), style: tt.price.copyWith(color: c.brandText)),
                    for (final (i, line) in lines.indexed)
                      Text(
                        line,
                        style: i == 0 && (offer.amount ?? 0) == 0
                            ? tt.label.copyWith(color: c.textStrong)
                            : tt.bodySm.copyWith(color: c.text),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.borderSoft),
          const SizedBox(height: 12),
          Row(
            children: [
              InitialsAvatar(name, size: 34, photo: other?.avatarPath),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.label.copyWith(color: c.textStrong),
                    ),
                    if (listing != null)
                      Text(
                        listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.caption.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppBadge(state.label, tone: state.tone, icon: state.icon),
                ),
              ),
              if (offer.canRespond)
                FilledButton(
                  onPressed: open,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('Yanıtla'),
                )
              else
                Icon(AppIcons.right, size: 16, color: c.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      children: [
        for (var i = 0; i < 4; i++)
          const Padding(padding: EdgeInsets.only(bottom: 12), child: SkeletonBox(height: 176, radius: 18)),
      ],
    ),
  );
}

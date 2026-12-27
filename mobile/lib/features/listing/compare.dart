import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';

/// En çok dört ilanı yan yana gösterir. Sütunlar yana kayarken satır adları yerinde kalır.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  static const _title = 'Karşılaştırma';

  final _side = ScrollController();

  @override
  void dispose() {
    _side.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(compareProvider);
    final value = ref.watch(comparedListingsProvider);
    final found = {for (final l in value.value ?? const <Listing>[]) l.id: l};
    // Çıkarılan ilan, liste yeniden inmeden ekrandan kalkar.
    final items = [for (final id in selected) ?found[id]];
    // Seçilenlerin pazarı açılır; karşılaştırılan genellikle aynı tür ilanlardır.
    void add() => openAddress(context, items.firstOrNull?.kind.marketPath ?? '/ilanlar/hayvan');
    final actions = [
      if (selected.length < 4)
        IconButton(tooltip: 'İlan Ekle', onPressed: add, icon: const Icon(AppIcons.add, size: 21)),
      IconButton(
        tooltip: 'Listeyi Temizle',
        onPressed: ref.read(compareProvider.notifier).clear,
        icon: const Icon(AppIcons.trash),
      ),
    ];

    if (selected.isEmpty) {
      return AppPage(
        title: _title,
        children: [
          EmptyState(
            title: 'Henüz ilan seçmedin',
            text:
                'İlan sayfasındaki "Karşılaştır" düğmesine dokun ya da listedeki ilana uzun bas; '
                'seçtiğin ilanlar burada yan yana görünsün.',
            icon: AppIcons.swap,
            action: FilledButton.icon(
              onPressed: add,
              icon: const Icon(AppIcons.add, size: 17),
              label: const Text('İlan Ekle'),
            ),
          ),
        ],
      );
    }
    if (items.isEmpty) {
      return AppPage(
        title: _title,
        actions: actions,
        children: [
          AsyncBody(
            value,
            onRetry: () => ref.invalidate(comparedListingsProvider),
            loading: const _Loading(),
            builder: (_) => const EmptyState(
              title: 'Bu ilanlar yayından kalkmış',
              text: 'Listeyi temizleyip yeni ilanlar seçebilirsin.',
              icon: AppIcons.search,
            ),
          ),
        ],
      );
    }
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: AppBar(title: const Text(_title), actions: [...actions, const SizedBox(width: 4)]),
      body: RefreshIndicator(
        notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
        onRefresh: () async {
          ref.invalidate(comparedListingsProvider);
          try {
            await ref.read(comparedListingsProvider.future);
          } on Object {
            // Eldeki tablo ekranda kalır.
          }
        },
        child: _Table(items, side: _side, onAdd: add),
      ),
    );
  }
}

class _Table extends ConsumerWidget {
  const _Table(this.items, {required this.side, required this.onAdd});

  final List<Listing> items;

  /// Yana kaydırma; satır adları kaydırılan kadar geri itilir.
  final ScrollController side;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final attrs = [for (final l in items) l.specs.attributes];
    // Yalnızca aynı birimdeki fiyatlar karşılaştırılır.
    final priced = items.where((l) => (l.price ?? 0) > 0);
    final comparable = priced.length > 1 && {for (final l in priced) l.priceUnit}.length == 1;
    final cheapest = comparable ? priced.map((l) => l.price!).reduce(math.min) : null;

    Widget text(String? v) =>
        Text(v ?? '—', style: tt.label.copyWith(color: v == null ? c.textMuted : c.textStrong, height: 1.35));
    final rows = <(String, List<Widget>)>[
      (
        'Satıcı puanı',
        [
          for (final l in items)
            if (l.seller case final s? when s.hasRating)
              Stars(s.ratingAvg, count: s.ratingCount)
            else
              Text('Henüz yok', style: tt.label.copyWith(color: c.textMuted)),
        ],
      ),
      ('Konum', [for (final l in items) text(l.location)]),
      for (final k in {for (final a in attrs) ...a.keys}) (k, [for (final a in attrs) text(a[k])]),
    ];

    // Tek ilanın yanında ekleme sütunu durur.
    final count = math.max(items.length, 2);
    final width = MediaQuery.sizeOf(context).width;
    final fit = (width / 240).floor().clamp(2, count);
    // Sığmayan sütunun başı görünür ki yana kaydığı anlaşılsın.
    final column = math.max(width / (count > fit ? fit + 0.25 : fit), MediaQuery.textScalerOf(context).scale(128));
    Widget line(List<Widget> cells, {double gap = 14}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final cell in cells)
          Container(
            width: column,
            padding: EdgeInsets.only(left: gap, right: gap / 2),
            child: cell,
          ),
      ],
    );

    return SingleChildScrollView(
      controller: side,
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: SizedBox(
        width: column * count,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.only(top: 14),
                    sliver: SliverToBoxAdapter(
                      child: line(gap: 12, [
                        for (final l in items) _Cover(l),
                        if (items.length == 1) _AddTile(onTap: onAdd),
                      ]),
                    ),
                  ),
                  // Hangi sütunun hangi ilan olduğu aşağıda da unutulmasın.
                  PinnedHeaderSliver(
                    child: Container(
                      padding: const EdgeInsets.only(top: 10, bottom: 12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        border: Border(bottom: BorderSide(color: c.border)),
                      ),
                      child: line([
                        for (final l in items)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => context.push(l.routePath),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.label.copyWith(color: c.textStrong, height: 1.3),
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText)),
                                ),
                                if (cheapest != null && l.price == cheapest)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: AppBadge('En uygun', tone: Tone.success, icon: AppIcons.checkCircle),
                                  ),
                              ],
                            ),
                          ),
                      ]),
                    ),
                  ),
                  SliverList.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: c.borderSoft),
                    itemBuilder: (context, i) {
                      final (label, cells) = rows[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [_RowLabel(label, side), line(cells)],
                        ),
                      );
                    },
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(0, 10, 0, 10 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: line(gap: 12, [
                for (final l in items)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.push(l.routePath),
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                      child: const Text('İlana Git'),
                    ),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satırın adı; sütunlar yana kayarken ekranın solunda kalır.
class _RowLabel extends StatelessWidget {
  const _RowLabel(this.text, this.side);

  final String text;
  final ScrollController side;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: side,
    builder: (context, child) =>
        Transform.translate(offset: Offset(side.hasClients ? side.offset : 0, 0), child: child),
    child: Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Text(text, style: context.tt.caption.copyWith(color: context.c.textSecondary)),
    ),
  );
}

/// İlanın görseli ve üstünde listeden çıkarma düğmesi.
class _Cover extends ConsumerWidget {
  const _Cover(this.listing);

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AspectRatio(
    aspectRatio: 4 / 3,
    child: Stack(
      children: [
        Positioned.fill(
          child: Pressable(
            label: 'İlanı aç: ${listing.title}',
            onTap: () => context.push(listing.routePath),
            child: ClipRRect(borderRadius: ThRadius.brMd, child: ListingVisual(listing)),
          ),
        ),
        Align(
          alignment: Alignment.topRight,
          child: IconButton(
            tooltip: 'Karşılaştırmadan çıkar',
            onPressed: () => toggleCompare(context, ref, listing.id),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0x73000000),
              foregroundColor: Colors.white,
              minimumSize: const Size.square(32),
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
            ),
            icon: const Icon(AppIcons.close, size: 17),
          ),
        ),
      ],
    ),
  );
}

/// Tek ilan varken yanına ikincisini çağıran boş sütun.
class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Pressable(
        label: 'İlan Ekle',
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.brandSoft,
            borderRadius: ThRadius.brMd,
            border: Border.all(color: c.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Icon(AppIcons.add, size: 24, color: c.brandText),
              Text('İlan Ekle', style: context.tt.label.copyWith(color: c.brandText)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Row(
      spacing: 14,
      children: [
        for (var i = 0; i < 2; i++)
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                AspectRatio(aspectRatio: 4 / 3, child: SkeletonBox(radius: 14)),
                SkeletonBox(),
                SkeletonBox(width: 110, height: 20),
                SkeletonBox(width: 80),
                SkeletonBox(width: 120),
                SkeletonBox(width: 90),
                SkeletonBox(width: 130),
              ],
            ),
          ),
      ],
    ),
  );
}

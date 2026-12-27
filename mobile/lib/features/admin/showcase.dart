import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'shared.dart';

/// Ana sayfadaki öne çıkan ilanlar.
class ShowcasePage extends ConsumerStatefulWidget {
  const ShowcasePage({super.key});

  @override
  ConsumerState<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends ConsumerState<ShowcasePage> {
  final _listing = TextEditingController();
  int _days = 7;

  @override
  void dispose() {
    _listing.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    // Numara yerine ilan sayfasının bağlantısı da yapıştırılabilir.
    final key = _listing.text.trim().split('?').first.split('/').last.replaceFirst('#', '').trim();
    if (key.isEmpty) {
      showToast(context, 'Önce ilan numarasını yaz.', icon: AppIcons.info);
      return;
    }
    FocusScope.of(context).unfocus();
    final done = await runAction(context, () async {
      final detail = await ref.read(listingRepositoryProvider).detail(key);
      await ref
          .read(adminRepositoryProvider)
          .setFeatured(detail.listing.id, featured: true, until: DateTime.now().add(Duration(days: _days)));
    }, success: 'İlan $_days gün boyunca vitrinde kalacak.');
    if (!done || !mounted) return;
    _listing.clear();
    ref.invalidate(featuredListingsProvider);
  }

  Future<void> _remove(Listing listing) async {
    final done = await runAction(
      context,
      () => ref.read(adminRepositoryProvider).setFeatured(listing.id, featured: false),
      success: 'İlan vitrinden çıkarıldı.',
    );
    if (done && mounted) ref.invalidate(featuredListingsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(featuredListingsProvider);
    return AppPage(
      title: 'Vitrin',
      onRefresh: () => pullToRefresh(
        () => ref.invalidate(featuredListingsProvider),
        () => ref.read(featuredListingsProvider.future),
      ),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Vitrindeki ilanlar ana sayfada en önde görünür; süre dolunca kendiliğinden çıkar.',
                style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
              ),
              const SizedBox(height: 16),
              LabeledField(
                'İlan numarası ya da bağlantısı',
                child: TextField(controller: _listing, autocorrect: false, textInputAction: TextInputAction.done),
              ),
              const SizedBox(height: 14),
              LabeledField(
                'Vitrinde kalma süresi',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final days in const [7, 14, 30])
                      ChoicePill(
                        label: '$days gün',
                        selected: _days == days,
                        onTap: () => setState(() => _days = days),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ActionButton(label: 'Öne Çıkar', icon: AppIcons.crown, onPressed: _add),
            ],
          ),
        ),
        const SectionHeader('Öne çıkan ilanlar'),
        AsyncBody(
          list,
          onRetry: () => ref.invalidate(featuredListingsProvider),
          loading: const CardSkeletons(count: 2),
          builder: (all) {
            final featured = [
              for (final l in all)
                if (l.isFeatured) l,
            ];
            if (featured.isEmpty) {
              return const Panel(
                child: EmptyState(
                  title: 'Vitrin boş',
                  text: 'Vitrine ilan almazsan ana sayfada en yeni ilanlar görünür.',
                  icon: AppIcons.crown,
                  compact: true,
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                for (final l in featured)
                  RecordCard(
                    key: ValueKey(l.id),
                    onTap: () => context.push(l.routePath),
                    leading: ClipRRect(
                      borderRadius: ThRadius.brSm,
                      child: SizedBox(width: 76, height: 58, child: ListingVisual(l, iconSize: 26)),
                    ),
                    title: l.title,
                    lines: ['İlan ${l.publicNo}  •  ${l.location}', l.priceLabel],
                    trailing: const OpenArrow(),
                    footer: ActionButton(label: 'Vitrinden Çıkar', outlined: true, onPressed: () => _remove(l)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

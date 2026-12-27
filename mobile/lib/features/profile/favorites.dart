import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Favori ilanlar; ziyaretçide telefonda tutulanlar.
class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  /// İlk sayfayı [favoriteListingsProvider] getirir; sonrakiler de aynı boydadır.
  static const _pageSize = 50;

  /// Listenin sonuna gelindikçe eklenenler.
  final _more = <Listing>[];
  bool _hasMore = true;
  bool _loading = false;
  bool _failed = false;

  /// Sayfa açıkken kalbi kaldırılanlar; kaldırılamazsa ilan geri görünür.
  final _removed = <String>{};

  Future<void> _refresh() async {
    setState(() {
      _more.clear();
      _hasMore = true;
      _failed = false;
    });
    ref.invalidate(favoriteListingsProvider);
    try {
      await ref.read(favoriteListingsProvider.future);
    } on Object {
      // Hata sayfada gösterilir.
    }
  }

  Future<void> _loadMore(List<Listing> shown) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final ok = await runAction(context, () async {
      // Kaldırılan favori sırayı kaydırır; atlama olmasın diye sayfa, ekrandakilerin sayısından bulunur.
      final page = await ref
          .read(engagementRepositoryProvider)
          .favorites(page: shown.length ~/ _pageSize + 1, pageSize: _pageSize);
      if (!mounted) return;
      final known = {for (final l in shown) l.id};
      _more.addAll(page.items);
      _hasMore = page.hasMore && page.items.any((l) => !known.contains(l.id));
    });
    if (mounted) {
      setState(() {
        _loading = false;
        _failed = !ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final listings = ref.watch(favoriteListingsProvider);
    final signedIn = ref.watch(isSignedInProvider);
    final compared = ref.watch(compareProvider).length;
    ref.listen(favoritesProvider, (before, now) {
      setState(
        () => _removed
          ..addAll({...?before}.difference(now))
          ..removeAll(now),
      );
    });
    final first = listings.value ?? const <Listing>[];
    // Sıra kayınca aynı ilan iki sayfada da gelebilir.
    final items = {
      for (final l in [...first, ..._more.where((l) => !_removed.contains(l.id))]) l.id: l,
    }.values.toList();
    final more = signedIn && _hasMore && first.length >= _pageSize;

    return AppPage(
      title: 'Favorilerim',
      onRefresh: _refresh,
      floating: compared == 0
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => context.push('/karsilastir'),
              backgroundColor: c.textStrong,
              foregroundColor: c.surface,
              icon: const Icon(AppIcons.swap, size: 20),
              label: Text('Karşılaştır ($compared)', style: context.tt.label.copyWith(color: c.surface)),
            ),
      slivers: [
        if (items.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
            sliver: SliverList.separated(
              itemCount: items.length + (more ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i == items.length) {
                  return _NextPage(
                    key: ValueKey(items.length),
                    failed: _failed,
                    onLoad: () => unawaited(_loadMore(items)),
                  );
                }
                final l = items[i];
                return ListingTile(
                  l,
                  key: ValueKey(l.id),
                  footer: l.status.isLive
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: AppBadge(l.status.label, tone: Tone.neutral, icon: AppIcons.info),
                        ),
                );
              },
            ),
          ),
      ],
      children: [
        if (!signedIn && items.isNotEmpty)
          Callout(
            title: 'Bu telefonda saklanıyor',
            text: 'Giriş yapınca hesabına eklenir, telefonunu değiştirsen de kaybolmaz.',
            icon: AppIcons.heart,
            action: OutlinedButton(onPressed: () => context.push('/giris'), child: const Text('Giriş Yap')),
          ),
        if (items.length > 1 && compared == 0)
          IconLabel(AppIcons.swap, 'Karşılaştırmak istediğin ilanlara uzun bas.', color: c.textSecondary, maxLines: 2),
        if (items.isEmpty)
          AsyncBody(
            listings,
            onRetry: () => ref.invalidate(favoriteListingsProvider),
            loading: const ListingSkeletons(),
            builder: (_) => EmptyState(
              title: 'Henüz favorin yok',
              text: 'Beğendiğin ilanlardaki kalbe dokun, burada görünsün.',
              icon: AppIcons.heart,
              action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Göz At')),
            ),
          ),
      ],
    );
  }
}

/// Listenin sonu; göründüğü anda sonraki sayfayı ister.
class _NextPage extends StatefulWidget {
  const _NextPage({super.key, required this.failed, required this.onLoad});

  final bool failed;
  final VoidCallback onLoad;

  @override
  State<_NextPage> createState() => _NextPageState();
}

class _NextPageState extends State<_NextPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLoad();
    });
  }

  @override
  Widget build(BuildContext context) => widget.failed
      ? Center(
          child: OutlinedButton(onPressed: widget.onLoad, child: const Text('Devamını Yükle')),
        )
      : const LoadingBox(height: 76);
}

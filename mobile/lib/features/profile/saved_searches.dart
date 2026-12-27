import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/links.dart';
import '../../kit/kit.dart';

/// Aramanın kaydedildiği pazarın simgesi.
IconData _marketIcon(String route) => switch (Uri.parse(route).path) {
  '/ilanlar' || '/ilanlar/hayvan' => AppIcons.cow,
  '/makine-pazari' => AppIcons.tractor,
  '/kiralama' => AppIcons.rental,
  '/yem-ve-urunler' => AppIcons.feed,
  '/coban-ilanlari' => AppIcons.shepherd,
  '/veteriner-hizmetleri' => AppIcons.vet,
  '/nakliye-agi' => AppIcons.truck,
  _ => AppIcons.search,
};

/// Kayıtlı aramalar: dokununca pazar aynı süzgeçlerle açılır.
class SavedSearchesScreen extends ConsumerWidget {
  const SavedSearchesScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(savedSearchesProvider);
    try {
      await ref.read(savedSearchesProvider.future);
    } on Object {
      // Hata sayfada gösterilir.
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, SavedSearch search) async {
    final sure = await confirmSheet(
      context,
      title: 'Kayıtlı arama silinsin mi?',
      text: '"${search.name}" için yeni ilan haberi de gelmez.',
      action: 'Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(engagementRepositoryProvider).deleteSavedSearch(search.id);
      if (context.mounted) ref.invalidate(savedSearchesProvider);
    }, success: 'Kayıtlı arama silindi.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    return AppPage(
      title: 'Kayıtlı Aramalar',
      onRefresh: signedIn ? () => _refresh(ref) : null,
      children: [
        if (!signedIn)
          const SignInPanel(
            title: 'Kayıtlı aramaların burada',
            text: 'Aramanı kaydetmek ve yeni ilan çıkınca haber almak için giriş yap.',
            icon: AppIcons.bookmark,
          )
        else
          AsyncBody(
            ref.watch(savedSearchesProvider),
            onRetry: () => ref.invalidate(savedSearchesProvider),
            loading: const SkeletonRows(count: 4),
            builder: (searches) => searches.isEmpty
                ? EmptyState(
                    title: 'Kayıtlı araman yok',
                    text:
                        'Pazarda süzgeçlerini seçip sağ üstteki zile dokun; aradığın gibi ilan çıkınca haber verelim.',
                    icon: AppIcons.bookmark,
                    action: FilledButton(onPressed: () => context.go('/ilanlar'), child: const Text('İlanlara Göz At')),
                  )
                : MenuGroup(
                    children: [
                      for (final s in searches)
                        MenuTile(
                          key: ValueKey(s.id),
                          icon: _marketIcon(s.route),
                          title: s.name,
                          subtitle: s.notify ? 'Yeni ilan çıkınca haber veriyoruz' : null,
                          trailing: IconButton(
                            tooltip: 'Aramayı sil',
                            onPressed: () => _delete(context, ref, s),
                            icon: const Icon(AppIcons.trash, size: 20),
                          ),
                          onTap: () => openAddress(context, s.route),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}

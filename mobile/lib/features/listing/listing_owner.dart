import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../create/my_listings.dart';
import 'requests.dart';

/// Hizmet, iş ve kiralık ilanlar satılmaz.
const _goods = {ListingKind.animal, ListingKind.machinery, ListingKind.feed, ListingKind.other};

Future<void> _edit(BuildContext context, WidgetRef ref, Listing l) async {
  await context.push('/ilan-ver?duzenle=${l.slug}');
  // Düzenlenince ilanın durumu da değişebilir (yeniden inceleme).
  if (context.mounted) ref.invalidate(listingDetailProvider);
}

/// İlanı değiştirir. Yanıt beklenirken sayfadan çıkılsa da sonuç söylenir ve alttaki sayfalarda
/// duran listeler yenilenir.
Future<bool> _change(
  BuildContext context,
  Future<String> Function() action, {
  required void Function(ProviderContainer container) refresh,
}) {
  final page = Navigator.of(context).context;
  final container = ProviderScope.containerOf(context, listen: false);
  return runAction(page, () async {
    final done = await action();
    refresh(container);
    if (page.mounted) showToast(page, done);
  });
}

Future<void> _setStatus(BuildContext context, WidgetRef ref, Listing l, ListingStatus status) => _change(
  context,
  refresh: (container) => refreshMyListings(container.invalidate),
  () async => switch ((await ref.read(listingRepositoryProvider).setStatus(l.id, status)).listing.status) {
    ListingStatus.active => 'İlanın yayında.',
    ListingStatus.pending => 'İlanın incelemeye alındı. Onaylanınca haber vereceğiz.',
    ListingStatus.reserved => 'İlan ayrıldı olarak işaretlendi.',
    ListingStatus.sold => 'Hayırlı olsun! İlan satıldı olarak işaretlendi.',
    _ => 'İlan yayından kaldırıldı.',
  },
);

Future<void> _sold(BuildContext context, WidgetRef ref, Listing l) async {
  final sure = await confirmSheet(
    context,
    title: 'Satıldı olarak işaretlensin mi?',
    text: 'İlan aramalardan kalkar ve yeni teklif alamaz.',
    action: 'Evet, Satıldı',
  );
  if (sure && context.mounted) await _setStatus(context, ref, l, ListingStatus.sold);
}

Future<void> _delete(BuildContext context, WidgetRef ref, Listing l) async {
  final sure = await confirmSheet(
    context,
    title: 'İlan silinsin mi?',
    text: 'Bu işlem geri alınamaz. İlanı geçici olarak kapatmak için "Yayından Kaldır" düğmesini kullanabilirsin.',
    action: 'Sil',
    danger: true,
  );
  if (!sure || !context.mounted) return;
  // Açık duran bu sayfa yenilenmez: silinen ilanı bulamadığını yazardı.
  final done = await _change(
    context,
    refresh: (container) => refreshMyListings(container.invalidate, page: false),
    () async {
      await ref.read(listingRepositoryProvider).delete(l.id);
      return 'İlan silindi.';
    },
  );
  if (!done || !context.mounted) return;
  context.canPop() ? context.pop() : context.go('/profil');
}

/// İlan sahibinin altta sabit düğmeleri: o durumda en çok yapılan iş dolu, ikincisi çerçevelidir.
/// Satılmış ilanda yapılacak iş yoktur, çubuk da görünmez.
class OwnerBar extends ConsumerWidget {
  const OwnerBar(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = listing;
    ActionButton edit({bool outlined = false}) => ActionButton(
      label: 'Düzenle',
      icon: AppIcons.edit,
      outlined: outlined,
      onPressed: () => _edit(context, ref, l),
    );
    ActionButton sold({bool outlined = false}) => ActionButton(
      label: 'Satıldı',
      icon: AppIcons.checkCircle,
      outlined: outlined,
      onPressed: () => _sold(context, ref, l),
    );
    ActionButton publish(String label, ListingStatus to, {bool outlined = false}) => ActionButton(
      label: label,
      icon: AppIcons.megaphone,
      outlined: outlined,
      onPressed: () => _setStatus(context, ref, l, to),
    );
    final buttons = switch (l.status) {
      ListingStatus.sold => const <Widget>[],
      ListingStatus.active when _goods.contains(l.kind) => [sold(outlined: true), edit()],
      ListingStatus.reserved => [
        publish('Satışa Aç', ListingStatus.active, outlined: true),
        if (_goods.contains(l.kind)) sold(),
      ],
      ListingStatus.draft || ListingStatus.expired => [edit(outlined: true), publish('Yayınla', ListingStatus.pending)],
      ListingStatus.archived => [publish('Yayınla', ListingStatus.pending)],
      ListingStatus.active || ListingStatus.pending || ListingStatus.rejected => [edit()],
    };
    return buttons.isEmpty
        ? const SizedBox.shrink()
        : BottomActions(children: [for (final b in buttons) Expanded(child: b)]);
  }
}

/// İlan sahibinin gördüğü bölüm: ilanın durumu, sayıları ve daha seyrek yapılan işler.
class OwnerPanel extends ConsumerStatefulWidget {
  const OwnerPanel(this.detail, {super.key});

  final ListingDetail detail;

  @override
  ConsumerState<OwnerPanel> createState() => _OwnerPanelState();
}

class _OwnerPanelState extends ConsumerState<OwnerPanel> {
  bool _busy = false;

  /// İş bitene kadar satırları kilitler (aynı istek iki kez gitmez).
  VoidCallback? _once(Future<void> Function() action) => _busy
      ? null
      : () async {
          setState(() => _busy = true);
          await action();
          if (mounted) setState(() => _busy = false);
        };

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final l = detail.listing;
    final status = l.status;
    final until = detail.expiresAt?.toLocal();
    final (tone, icon, title, text) = switch (status) {
      ListingStatus.active => (
        Tone.success,
        AppIcons.checkCircle,
        'İlanın yayında',
        until == null
            ? '${fmtInt(l.favoriteCount)} kişi favorisine ekledi.'
            : '${Fmt.dateLong(until)} tarihine kadar görünür.',
      ),
      ListingStatus.reserved => (
        Tone.gold,
        AppIcons.handshake,
        'Ayrıldı',
        'Alıcıyla anlaşamazsan yeniden satışa açabilirsin.',
      ),
      ListingStatus.pending => (
        Tone.gold,
        AppIcons.clock,
        'Onay bekliyor',
        'Ekibimiz ilanını inceliyor. Yayına girince haber vereceğiz.',
      ),
      ListingStatus.rejected => (
        Tone.danger,
        AppIcons.warning,
        'İlan reddedildi',
        '${detail.rejectReason ?? 'Kurallara uymayan bilgi var.'} Düzeltip kaydedersen yeniden incelenir.',
      ),
      ListingStatus.sold => (
        Tone.brand,
        AppIcons.handshake,
        'Satıldı',
        'İlan arama sonuçlarında görünmüyor. Yanlışlıkla işaretlediysen önce "Yayından Kaldır"a, sonra "Yayınla"ya dokun.',
      ),
      ListingStatus.expired => (
        Tone.warning,
        AppIcons.clock,
        'Süresi doldu',
        'Hâlâ satılıksa yeniden yayınlayabilirsin.',
      ),
      ListingStatus.draft => (Tone.neutral, AppIcons.edit, 'Taslak', 'Henüz yayınlanmadı.'),
      ListingStatus.archived => (Tone.neutral, AppIcons.eye, 'Yayında değil', 'İlanı yalnızca sen görüyorsun.'),
    };
    final seen = status.isLive || l.viewCount > 0 || l.favoriteCount > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Callout(title: title, text: text, icon: icon, tone: tone),
        if (detail.isOwner &&
            l.kind == ListingKind.vet &&
            l.specs.flag('emergency_247') &&
            status.isLive &&
            !(ref.watch(accountProvider).value?.badges.vet ?? true))
          const DiplomaNote(),
        if (seen)
          TileGrid(
            columns: 2,
            children: [
              StatTile(label: 'Görüntülenme', value: fmtInt(l.viewCount), icon: AppIcons.eye, tone: Tone.sky),
              StatTile(
                label: 'Favoriye ekleyen',
                value: fmtInt(l.favoriteCount),
                icon: AppIcons.heart,
                tone: Tone.danger,
              ),
            ],
          ),
        MenuGroup(
          title: 'İlan yönetimi',
          children: [
            if (status == ListingStatus.reserved)
              MenuTile(
                icon: AppIcons.edit,
                title: 'Düzenle',
                subtitle: 'Fiyatı, fotoğrafları ve bilgileri değiştir',
                onTap: () => _edit(context, ref, l),
              ),
            if (_goods.contains(l.kind) && status == ListingStatus.active)
              MenuTile(
                icon: AppIcons.handshake,
                title: 'Ayrıldı',
                subtitle: 'Bir alıcı için tut, yeni teklif gelmesin',
                tone: Tone.gold,
                onTap: _once(() => _setStatus(context, ref, l, ListingStatus.reserved)),
              ),
            if (status.isLive || status == ListingStatus.pending || status == ListingStatus.sold)
              MenuTile(
                icon: AppIcons.close,
                title: 'Yayından Kaldır',
                subtitle: 'Geçici olarak kapat, sonra yeniden yayınla',
                tone: Tone.neutral,
                onTap: _once(() => _setStatus(context, ref, l, ListingStatus.archived)),
              ),
            MenuTile(
              icon: AppIcons.trash,
              title: 'Sil',
              subtitle: 'Geri alınamaz',
              tone: Tone.danger,
              onTap: _once(() => _delete(context, ref, l)),
            ),
          ],
        ),
      ],
    );
  }
}

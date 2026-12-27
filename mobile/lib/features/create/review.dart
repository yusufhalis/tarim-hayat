import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'draft.dart';
import 'photos.dart';

/// 3. adım: ilanın listede nasıl görüneceği, konumu, iletişim ve özet.
class ReviewStep extends ConsumerWidget {
  const ReviewStep({super.key, required this.draft, required this.tray, required this.onEdit});

  final ListingDraft draft;
  final PhotoTray tray;

  /// Düzeltmek için adıma döner.
  final ValueChanged<int> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(accountProvider).value;
    return ListenableBuilder(
      listenable: Listenable.merge([draft, tray]),
      builder: (context, _) {
        final listing = draft.preview(cover: tray.cover, seller: me?.profile.summary);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Alıcılar böyle görecek'),
                IgnorePointer(child: ListingTile(listing)),
              ],
            ),
            if (tray.photos.isEmpty)
              Callout(
                title: 'Fotoğraf eklemedin',
                text: 'Fotoğraflı ilanlar çok daha fazla ilgi görür.',
                icon: AppIcons.camera,
                tone: Tone.gold,
                action: OutlinedButton(onPressed: () => onEdit(1), child: const Text('Fotoğraf Ekle')),
              ),
            _PlacePanel(draft),
            if (me != null) _ContactPanel(me.account),
            _Summary(draft: draft, listing: listing, photos: tray.photos.length, onEdit: () => onEdit(0)),
          ],
        );
      },
    );
  }
}

class _PlacePanel extends StatelessWidget {
  const _PlacePanel(this.draft);

  final ListingDraft draft;

  Future<void> _moveMarker(BuildContext context, GeoPoint from) async {
    final picked = await Navigator.of(context)
        .push<GeoPoint>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _MarkerPage(from)));
    if (picked != null && picked != from) draft.marker = picked;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final point = draft.point;
    return Panel(
      title: 'Konum',
      icon: AppIcons.pin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          PlaceField(value: draft.place, title: 'Konum Seç', onChanged: (p) => draft.place = p),
          if (point == null)
            Text(
              'İlanın hangi il ve ilçede görüneceğini seç.',
              style: context.tt.bodySm.copyWith(color: c.textSecondary),
            )
          else ...[
            PointMap(
              key: ValueKey((point.lat, point.lng)),
              lat: point.lat,
              lng: point.lng,
              height: 160,
              onTap: () => _moveMarker(context, point),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tam adresin ilanda gösterilmez.',
                    style: context.tt.bodySm.copyWith(color: c.textSecondary),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(onPressed: () => _moveMarker(context, point), child: const Text('İşareti Taşı')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Tam ekran harita: işaret, dokunulan yere taşınır.
class _MarkerPage extends StatefulWidget {
  const _MarkerPage(this.from);

  final GeoPoint from;

  @override
  State<_MarkerPage> createState() => _MarkerPageState();
}

class _MarkerPageState extends State<_MarkerPage> {
  late GeoPoint _point = widget.from;

  void _pick(GeoPoint p) {
    if (!p.isInTurkey) {
      return showToast(context, 'İşareti Türkiye içinde bir yere koy.', icon: AppIcons.warning);
    }
    setState(() => _point = p);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    appBar: AppBar(title: const Text('İşareti Taşı')),
    body: Padding(
      padding: const EdgeInsets.all(kGutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            'İşareti taşımak için haritaya dokun. Tam adresin ilanda gösterilmez.',
            style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) =>
                  PointMap(lat: _point.lat, lng: _point.lng, height: box.maxHeight, zoom: 11, onPick: _pick),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: BottomActions(
      children: [
        Expanded(
          child: FilledButton(onPressed: () => Navigator.of(context).pop(_point), child: const Text('Bu Yeri Kullan')),
        ),
      ],
    ),
  );
}

class _ContactPanel extends ConsumerWidget {
  const _ContactPanel(this.account);

  final AccountDetails account;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Panel(
    title: 'İletişim',
    icon: AppIcons.phone,
    child: account.phone == null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text(
                'Alıcılar sana mesajla ulaşır. Aranmak da istiyorsan telefonunu profil ayarlarından ekleyebilirsin.',
                style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
              ),
              OutlinedButton(onPressed: () => context.push('/ayarlar'), child: const Text('Telefon Ekle')),
            ],
          )
        : SwitchRow(
            title: 'Telefon numaram ilanlarımda görünsün',
            subtitle: '${account.phonePretty}  •  Yalnızca giriş yapmış üyeler görebilir.',
            value: account.showPhoneOnListings,
            onChanged: (on) =>
                runAction(context, () => ref.read(accountProvider.notifier).apply((repo) => repo.setShowPhone(on: on))),
          ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.draft, required this.listing, required this.photos, required this.onEdit});

  final ListingDraft draft;
  final Listing listing;
  final int photos;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final about = draft.about.text.trim();
    return Panel(
      title: 'İlan özeti',
      icon: AppIcons.clipboard,
      trailing: TextButton(onPressed: onEdit, child: const Text('Düzenle')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailLine('İlan tipi', draft.spec.label),
          DetailLine('Başlık', listing.title),
          DetailLine(draft.spec.price ?? 'Ücret', listing.priceLabel),
          if (listing.negotiable) const DetailLine('Pazarlık payı', 'Var'),
          for (final MapEntry(:key, :value) in listing.specs.attributes.entries) DetailLine(key, value),
          DetailLine('Fotoğraf', photos == 0 ? 'Yok' : '$photos adet'),
          if (about.isNotEmpty) ...[
            Divider(height: 21, color: context.c.borderSoft),
            Text('Açıklama', style: context.tt.body.copyWith(color: context.c.textSecondary)),
            const SizedBox(height: 4),
            Text(about, style: context.tt.body),
          ],
        ],
      ),
    );
  }
}

/// Kaydedilen yeni ilanın sonucu: yayında mı, incelemede mi ve sırada ne var.
class SavedListingPage extends StatelessWidget {
  const SavedListingPage(this.listing, {super.key});

  final Listing listing;

  /// Form İlanlarım'dan açıldıysa oraya dönülür; aynı liste üst üste binmez.
  void _openMine(BuildContext context) {
    final pages = GoRouter.of(context).routerDelegate.currentConfiguration.matches;
    if (pages.length > 1 && pages[pages.length - 2].matchedLocation == '/ilanlarim') return context.pop();
    context.pushReplacement('/ilanlarim');
  }

  @override
  Widget build(BuildContext context) {
    final live = listing.status.isLive;
    return AppPage(
      title: 'İlan Ver',
      bottom: BottomActions(
        children: [
          if (live)
            Expanded(
              child: OutlinedButton(
                onPressed: () => unawaited(runAction(context, () => shareListing(listing))),
                child: const Text('Paylaş'),
              ),
            ),
          Expanded(
            child: FilledButton(
              onPressed: () => context.pushReplacement(listing.routePath),
              child: const Text('İlanı Gör'),
            ),
          ),
        ],
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          child: Column(
            children: [
              IconBox(
                live ? AppIcons.checkCircle : AppIcons.clock,
                tone: live ? Tone.success : Tone.warning,
                size: 84,
                round: true,
              ),
              const SizedBox(height: 18),
              Text(live ? 'İlanın yayında' : 'İlanın incelemede', style: context.tt.h3),
              const SizedBox(height: 6),
              Text(
                live
                    ? 'İlan No: ${listing.publicNo}'
                    : 'İlanın kaydedildi ve incelemeye alındı. Onaylanınca haber vereceğiz.',
                textAlign: TextAlign.center,
                style: context.tt.body.copyWith(color: context.c.textSecondary),
              ),
            ],
          ),
        ),
        ListingTile(listing),
        MenuGroup(
          children: [
            MenuTile(
              icon: AppIcons.listings,
              title: 'İlanlarım',
              subtitle: 'Durumunu izle, düzenle, yayından kaldır',
              onTap: () => _openMine(context),
            ),
            MenuTile(
              icon: AppIcons.add,
              title: 'Yeni İlan Ver',
              subtitle: 'Satacak ya da kiraya verecek bir şeyin daha varsa',
              onTap: () => context.pushReplacement('/ilan-ver'),
            ),
          ],
        ),
      ],
    );
  }
}

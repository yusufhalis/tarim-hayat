import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/requests.dart';
import '../widgets/ui.dart';

/// İlan detay sayfası.
class ListingDetailPage extends ConsumerStatefulWidget {
  const ListingDetailPage({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends ConsumerState<ListingDetailPage> {
  /// Kiralama takvimi ya da randevu bölümü.
  final _booking = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(_countView());
  }

  Future<void> _countView() async {
    try {
      final detail = await ref.read(listingDetailProvider(widget.slug).future);
      if (mounted && !detail.isOwner) await ref.read(listingRepositoryProvider).trackView(detail.listing.id);
    } on Object {
      // Yalnızca sayaç; ilan açılamadıysa nedenini sayfa gösterir.
    }
  }

  static IconData _attrIcon(String label, String value) => switch (label) {
        'Yaş' || 'Model Yılı' || 'Deneyim' || 'Mahsul Yılı' || 'Tarih' || 'Başlangıç' => AppIcons.calendar,
        'Canlı Ağırlık' || 'Kapasite' || 'Ambalaj' => AppIcons.scales,
        'Irk' || 'Tür' || 'Hizmetler' => AppIcons.breeding,
        'Cinsiyet' => value == ListingLabels.gender['male'] ? AppIcons.male : AppIcons.female,
        'Çalışma Saati' => AppIcons.clock,
        'Motor Gücü' => AppIcons.engine,
        'Marka' || 'Model' || 'Araç' => AppIcons.tractor,
        'Hayvan Sayısı' => AppIcons.cow,
        'Maaş' || 'Beklenen Maaş' || 'Muayene Ücreti' || 'Depozito' => AppIcons.money,
        'Sigorta' => AppIcons.shield,
        'Konaklama' => AppIcons.bed,
        'Hizmet Alanı' || 'Güzergâh' => AppIcons.route,
        'Aşı Durumu' => AppIcons.syringe,
        'Günlük Süt' => AppIcons.dairy,
        _ => AppIcons.checkCircle,
      };

  Future<void> _offer(Listing listing) async {
    if (!requireSignIn(context, ref, 'Teklif vermek için önce giriş yapmalısın.')) return;
    final offer = await showDialog<Offer>(context: context, builder: (context) => _OfferDialog(listing));
    if (offer != null && mounted) openOffer(context, offer, 'Teklifin satıcıya iletildi.');
  }

  void _showBooking() {
    final target = _booking.currentContext;
    if (target != null) unawaited(Scrollable.ensureVisible(target, duration: ThMotion.slow, curve: ThMotion.standard));
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(listingDetailProvider(widget.slug));
    final detail = value.value;
    if (detail == null) {
      final missing = value.hasError && AppFailure.from(value.error!) is NotFoundFailure;
      return PageTitle(
        missing ? 'İlan bulunamadı' : 'İlan',
        child: PageBody(
          children: [
            if (missing)
              EmptyState(
                title: 'İlan bulunamadı',
                text: 'Bu ilan yayından kalkmış veya bağlantı hatalı olabilir.',
                icon: AppIcons.search,
                action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Dön')),
              )
            else
              AsyncBody(value, onRetry: () => ref.invalidate(listingDetailProvider(widget.slug)), loading: const LoadingBox(height: 520), builder: (_) => const SizedBox.shrink()),
          ],
        ),
      );
    }
    return PageTitle(detail.listing.title, child: _page(context, detail));
  }

  Widget _page(BuildContext context, ListingDetail detail) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    final similar = ref.watch(similarListingsProvider(l.id)).value ?? const <Listing>[];
    final gallery = detail.photos.isEmpty
        ? ClipRRect(
            borderRadius: ThRadius.brLg,
            child: AspectRatio(
              aspectRatio: context.isMobile ? 4 / 3 : 16 / 7,
              child: Stack(fit: StackFit.expand, children: [ListingVisual(l, iconSize: 84), Positioned(right: 14, top: 14, child: FavoriteButton(l.id))]),
            ),
          )
        : PhotoGallery([for (final p in detail.photos) p.path], favoriteId: l.id);

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _summary(context, detail),
        if (l.kind == ListingKind.vet && l.status == ListingStatus.active && (detail.isOwner || !detail.canEdit)) ...[const SizedBox(height: 16), VetBooking([l], key: _booking, title: detail.isOwner ? 'Randevu saatlerin' : 'Randevu al')],
        if (l.kind == ListingKind.feed && l.status == ListingStatus.active && !detail.canEdit) ...[const SizedBox(height: 16), BulkOrderPanel([l])],
        if (l.seller != null) ...[const SizedBox(height: 16), SellerCard(l.seller!)],
        const SizedBox(height: 16),
        Callout(
          title: 'Güvenli alışveriş',
          text: ref.watch(appConfigProvider).value?.escrowEnabled ?? false
              ? 'Hayvanı veya ürünü görmeden kapora gönderme. Emanet ödeme ile para, sen teslimi onaylayana kadar havuzda bekler.'
              : 'Hayvanı veya ürünü görmeden kapora gönderme. Fiyatı ve teslimi sohbette yazılı konuş, satıcının rozetlerine ve değerlendirmelerine bak.',
          icon: AppIcons.trustFill,
          action: TextButton(onPressed: () => context.go('/guven-sistemi'), child: const Text('Güven sistemi nasıl çalışır?')),
        ),
      ],
    );
    final body = _body(context, detail);

    return PageBody(
      children: [
        Row(
          children: [
            TextButton.icon(onPressed: () => context.go(l.kind.marketPath), icon: const Icon(AppIcons.arrowLeft, size: 17), label: Text(l.kind.label)),
            Icon(AppIcons.right, size: 14, color: c.textMuted),
            const SizedBox(width: 8),
            Expanded(child: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary))),
          ],
        ),
        const SizedBox(height: 12),
        if (context.isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [gallery, const SizedBox(height: 18), body])),
              const SizedBox(width: 24),
              SizedBox(width: 380, child: side),
            ],
          )
        else ...[
          gallery,
          const SizedBox(height: 16),
          side,
          const SizedBox(height: 16),
          body,
        ],
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 38),
          SectionHeader('Benzer ilanlar', actionLabel: 'Tümünü Gör', onAction: () => context.go(l.kind.marketPath)),
          ResponsiveGrid(minItemWidth: 238, maxColumns: 4, children: [for (final o in similar) ListingCard(o)]),
        ],
      ],
    );
  }

  Widget _summary(BuildContext context, ListingDetail detail) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    final compared = ref.watch(compareProvider).contains(l.id);
    return Panel(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppBadge(l.kind.label, icon: kindIcon(l.kind)),
              if (l.isFeatured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown),
              if (l.isUrgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt),
              if (l.negotiable) const AppBadge('Pazarlık Payı Var', tone: Tone.sky),
              if (l.status != ListingStatus.active) AppBadge(l.status.label, tone: Tone.warning),
            ],
          ),
          const SizedBox(height: 14),
          Text(l.title, style: tt.h2),
          const SizedBox(height: 8),
          IconLabel(AppIcons.pin, l.location),
          const SizedBox(height: 16),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(l.priceLabel, style: tt.priceLg.copyWith(color: c.brandText))),
          const SizedBox(height: 4),
          Text(
            ['İlan No: ${l.publicNo}', l.ago(DateTime.now()), if (l.viewCount > 0) '${fmtInt(l.viewCount)} görüntülenme'].join('  •  '),
            style: tt.caption.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: 20),
          if (detail.canEdit)
            _OwnerPanel(detail)
          else if (l.status.isLive)
            ..._contact(context, l)
          else
            Text('Bu ilan artık yayında değil. Aşağıdaki benzer ilanlara bakabilirsin.', style: tt.body.copyWith(color: c.textSecondary)),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () {
                  final ok = ref.read(compareProvider.notifier).toggle(l.id);
                  showToast(context, ok ? (compared ? 'Karşılaştırmadan çıkarıldı.' : 'Karşılaştırmaya eklendi.') : 'En fazla 4 ilan karşılaştırabilirsin.');
                },
                icon: Icon(compared ? AppIcons.checkCircle : AppIcons.swap, size: 17),
                label: Text(compared ? 'Eklendi' : 'Karşılaştır'),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: Uri.base.resolve(l.routePath).toString()));
                  if (context.mounted) showToast(context, 'İlan bağlantısı kopyalandı.');
                },
                icon: const Icon(AppIcons.share, size: 17),
                label: const Text('Paylaş'),
              ),
              if (!detail.canEdit) TextButton.icon(onPressed: () => reportDialog(context, ref, target: 'listing', id: l.id), icon: const Icon(AppIcons.flag, size: 17), label: const Text('Şikâyet Et')),
              FavoriteButton(l.id, onPhoto: false),
            ],
          ),
        ],
      ),
    );
  }

  /// Alıcının eylemleri: mesaj, türe göre talep ve telefon.
  List<Widget> _contact(BuildContext context, Listing l) {
    final (label, icon, action) = switch (l.kind) {
      ListingKind.job => (l.specs.isJobSeeker ? 'İş Teklif Et' : 'Başvur', AppIcons.briefcase, () async => applyToJob(context, ref, l)),
      ListingKind.transport => ('Taşıma Talebi', AppIcons.truck, () async => requestTransport(context, ref, l)),
      ListingKind.rental => ('Gün Seç', AppIcons.calendar, () async => _showBooking()),
      ListingKind.vet => ('Randevu Al', AppIcons.calendar, () async => _showBooking()),
      _ => ('Teklif Ver', AppIcons.handCoins, () => _offer(l)),
    };
    // Ayrılmış ilana yeni teklif verilemez, soru sorulabilir.
    final open = l.status == ListingStatus.active;
    final request = ActionButton(label: label, icon: icon, outlined: true, style: _wide, onPressed: action);
    final call = _PhoneButton(l.id);
    return [
      ActionButton(label: 'Mesaj Gönder', icon: AppIcons.messages, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: () => openChat(context, ref, listingId: l.id)),
      const SizedBox(height: 10),
      if (!open)
        call
      else if (context.isMobile) ...[
        // Yarım genişliğe telefon numarası sığmaz.
        request,
        const SizedBox(height: 10),
        call,
      ] else
        Row(children: [Expanded(child: request), const SizedBox(width: 10), Expanded(child: call)]),
    ];
  }

  Widget _body(BuildContext context, ListingDetail detail) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    final attrs = l.specs.attributes.entries.toList();
    final point = l.point ?? l.place?.effectivePoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attrs.isNotEmpty) ...[
          ResponsiveGrid(
            minItemWidth: 130,
            maxColumns: 4,
            gap: 12,
            children: [
              for (final e in attrs.take(4))
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brMd, border: Border.all(color: c.border)),
                  child: Column(
                    children: [
                      Container(width: 42, height: 42, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm), child: Icon(_attrIcon(e.key, e.value), color: c.brandText, size: 22)),
                      const SizedBox(height: 10),
                      FitText(e.value, style: tt.label.copyWith(color: c.textStrong), alignment: Alignment.center),
                      Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        if (detail.description.isNotEmpty) ...[
          Panel(title: 'Açıklama', icon: AppIcons.article, child: SelectableText(detail.description, style: tt.bodyLg.copyWith(color: c.textSecondary, height: 1.65))),
          const SizedBox(height: 18),
        ],
        if (l.kind == ListingKind.rental && l.status == ListingStatus.active && (detail.isOwner || !detail.canEdit)) ...[RentalBooking([l], key: _booking), const SizedBox(height: 18)],
        if (attrs.isNotEmpty) ...[
          Panel(
            title: 'Tüm özellikler',
            icon: AppIcons.clipboard,
            child: ResponsiveGrid(
              minItemWidth: 280,
              maxColumns: 2,
              gap: 0,
              children: [
                for (final e in attrs)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
                    child: Row(
                      children: [
                        SizedBox(width: 118, child: Text(e.key, style: tt.body.copyWith(color: c.textMuted))),
                        Expanded(child: Text(e.value, style: tt.label.copyWith(color: c.text))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (point != null)
          Panel(
            title: 'Konum',
            icon: AppIcons.map,
            trailing: Text(l.location, style: tt.bodySm.copyWith(color: c.textSecondary)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PointMap(lat: point.lat, lng: point.lng),
                const SizedBox(height: 8),
                Text('Harita yaklaşık yeri gösterir; açık adresi satıcı paylaşır.', style: tt.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Satır boyunca uzanan düğme.
final _wide = OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), padding: const EdgeInsets.symmetric(horizontal: 10));

/// Satıcının telefonu: ilk dokunuşta numarayı gösterir, sonra arar.
class _PhoneButton extends ConsumerStatefulWidget {
  const _PhoneButton(this.listingId);

  final String listingId;

  @override
  ConsumerState<_PhoneButton> createState() => _PhoneButtonState();
}

class _PhoneButtonState extends ConsumerState<_PhoneButton> {
  String? _phone;

  Future<void> _press() async {
    if (_phone != null) {
      await launchUrl(Uri.parse(Fmt.phoneUri(_phone!)), webOnlyWindowName: '_self');
      return;
    }
    if (!requireSignIn(context, ref, 'Telefon numarasını görmek için önce giriş yapmalısın.')) return;
    String? phone;
    await runAction(context, () async => phone = await ref.read(listingRepositoryProvider).revealPhone(widget.listingId));
    if (mounted) setState(() => _phone = phone);
  }

  @override
  Widget build(BuildContext context) => ActionButton(
        label: _phone == null ? 'Ara' : Fmt.phonePretty(_phone!),
        icon: AppIcons.phone,
        outlined: true,
        style: _wide,
        onPressed: _press,
      );
}

/// İlan sahibinin eylemleri: durum, düzenleme, satıldı, silme.
class _OwnerPanel extends ConsumerWidget {
  const _OwnerPanel(this.detail);

  final ListingDetail detail;

  Future<void> _setStatus(BuildContext context, WidgetRef ref, ListingStatus status) async {
    ListingStatus? now;
    final ok = await runAction(context, () async => now = (await ref.read(listingRepositoryProvider).setStatus(detail.listing.id, status)).listing.status);
    if (!ok || !context.mounted) return;
    ref
      ..invalidate(listingDetailProvider(detail.listing.slug))
      ..invalidate(myListingsProvider);
    showToast(context, switch (now!) {
      ListingStatus.active => 'İlanın yayında.',
      ListingStatus.pending => 'İlanın incelemeye alındı. Onaylanınca haber vereceğiz.',
      ListingStatus.reserved => 'İlan ayrıldı olarak işaretlendi.',
      ListingStatus.sold => 'Hayırlı olsun! İlan satıldı olarak işaretlendi.',
      _ => 'İlan yayından kaldırıldı.',
    });
  }

  Future<void> _sold(BuildContext context, WidgetRef ref) async {
    if (await confirmDialog(context, title: 'Satıldı olarak işaretlensin mi?', text: 'İlan aramalardan kalkar ve yeni teklif alamaz.', action: 'Evet, Satıldı', icon: AppIcons.handshake) && context.mounted) {
      await _setStatus(context, ref, ListingStatus.sold);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmDialog(context, title: 'İlan silinsin mi?', text: 'Bu işlem geri alınamaz. İlanı geçici olarak kapatmak için "Yayından Kaldır" düğmesini kullanabilirsin.', action: 'Sil', icon: AppIcons.trash) || !context.mounted) return;
    if (!await runAction(context, () => ref.read(listingRepositoryProvider).delete(detail.listing.id), success: 'İlan silindi.') || !context.mounted) return;
    ref.invalidate(myListingsProvider);
    context.go('/profil');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = detail.listing;
    final status = l.status;
    // Hizmet, iş ve kiralık ilanlar satılmaz.
    final goods = const {ListingKind.animal, ListingKind.machinery, ListingKind.feed, ListingKind.other}.contains(l.kind);
    final (tone, title, text) = switch (status) {
      ListingStatus.active => (Tone.success, 'İlanın yayında', [if (detail.expiresAt != null) '${Fmt.dateLong(detail.expiresAt!.toLocal())} tarihine kadar görünür.', '${fmtInt(l.favoriteCount)} kişi favorisine ekledi.'].join(' ')),
      ListingStatus.reserved => (Tone.gold, 'Ayrıldı', 'Alıcıyla anlaşamazsan yeniden satışa açabilirsin.'),
      ListingStatus.pending => (Tone.gold, 'Onay bekliyor', 'Ekibimiz ilanını inceliyor. Yayına girince haber vereceğiz.'),
      ListingStatus.rejected => (Tone.danger, 'İlan reddedildi', '${detail.rejectReason ?? 'Kurallara uymayan bilgi var.'} Düzeltip kaydedersen yeniden incelenir.'),
      ListingStatus.sold => (Tone.brand, 'Satıldı', 'İlan arama sonuçlarında görünmüyor. Yanlışlıkla işaretlediysen önce "Yayından Kaldır"a, sonra "Yayınla"ya dokun.'),
      ListingStatus.expired => (Tone.warning, 'Süresi doldu', 'Hâlâ satılıksa yeniden yayınlayabilirsin.'),
      ListingStatus.draft => (Tone.neutral, 'Taslak', 'Henüz yayınlanmadı.'),
      ListingStatus.archived => (Tone.neutral, 'Yayında değil', 'İlanı yalnızca sen görüyorsun.'),
    };
    Widget button(String label, IconData icon, Future<void> Function() onPressed, {bool outlined = true}) => ActionButton(label: label, icon: icon, outlined: outlined, onPressed: onPressed);
    Future<void> set(ListingStatus to) => _setStatus(context, ref, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Callout(title: title, text: text, tone: tone),
        if (detail.isOwner && l.kind == ListingKind.vet && l.specs.flag('emergency_247') && status.isLive && !(ref.watch(accountProvider).value?.badges.vet ?? true)) ...[const SizedBox(height: 14), const DiplomaNote()],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (status != ListingStatus.sold && status != ListingStatus.archived) button('Düzenle', AppIcons.edit, () async => context.go('/ilan-ver?duzenle=${l.slug}'), outlined: false),
            if (goods && status.isLive) button('Satıldı', AppIcons.checkCircle, () => _sold(context, ref)),
            if (goods && status == ListingStatus.active) button('Ayrıldı', AppIcons.handshake, () => set(ListingStatus.reserved)),
            if (status == ListingStatus.reserved) button('Satışa Aç', AppIcons.megaphone, () => set(ListingStatus.active)),
            if (const {ListingStatus.draft, ListingStatus.expired, ListingStatus.archived}.contains(status)) button('Yayınla', AppIcons.megaphone, () => set(ListingStatus.pending), outlined: false),
            if (status.isLive || status == ListingStatus.pending || status == ListingStatus.sold) button('Yayından Kaldır', AppIcons.close, () => set(ListingStatus.archived)),
            button('Sil', AppIcons.trash, () => _delete(context, ref)),
          ],
        ),
      ],
    );
  }
}

/// Fotoğraf galerisi: büyük görsel, sayaç, küçük resimler, tam ekran.
class PhotoGallery extends StatefulWidget {
  const PhotoGallery(this.photos, {super.key, this.favoriteId});

  /// Fotoğrafların depodaki yolları (en az bir tane).
  final List<String> photos;
  final String? favoriteId;

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  int _i = 0;

  void _go(int d) => setState(() => _i = (_i + d + widget.photos.length) % widget.photos.length);

  Future<void> _fullscreen() => showDialog<void>(
        context: context,
        barrierColor: const Color(0xF2040A07),
        builder: (context) => _Lightbox(widget.photos, start: _i),
      );

  @override
  void didUpdateWidget(PhotoGallery old) {
    super.didUpdateWidget(old);
    _i = math.min(_i, widget.photos.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final photo = widget.photos[_i];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: ThRadius.brLg,
          child: AspectRatio(
            aspectRatio: context.isMobile ? 4 / 3 : 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.zoomIn,
                  child: GestureDetector(
                    onTap: _fullscreen,
                    onHorizontalDragEnd: (d) => _go((d.primaryVelocity ?? 0) < 0 ? 1 : -1),
                    child: AnimatedSwitcher(
                      duration: ThMotion.slow,
                      // Büyük dosya inerken kartlardan bilinen küçük kopya görünür.
                      child: Stack(key: ValueKey<String>(photo), fit: StackFit.expand, children: [StoredImage(photo, small: true), StoredImage(photo, quiet: true)]),
                    ),
                  ),
                ),
                if (widget.photos.length > 1) Positioned(left: 14, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.left, 'Önceki', () => _go(-1)))),
                if (widget.photos.length > 1) Positioned(right: 14, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.right, 'Sonraki', () => _go(1)))),
                if (widget.favoriteId != null) Positioned(right: 14, top: 14, child: FavoriteButton(widget.favoriteId!)),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: ThRadius.brPill),
                    child: Text('${_i + 1}/${widget.photos.length}', style: context.tt.labelSm.copyWith(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.photos.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => setState(() => _i = i),
                  child: AnimatedContainer(
                    duration: ThMotion.fast,
                    width: 104,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(borderRadius: ThRadius.brSm, border: Border.all(color: i == _i ? c.brandText : c.border, width: i == _i ? 2.4 : 1)),
                    child: StoredImage(widget.photos[i], small: true),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn(this.icon, this.tip, this.onTap);

  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tip,
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.42), foregroundColor: Colors.white, hoverColor: Colors.black.withValues(alpha: 0.2)),
        icon: Icon(icon, size: 20, color: Colors.white),
      );
}

class _Lightbox extends StatefulWidget {
  const _Lightbox(this.photos, {required this.start});

  final List<String> photos;
  final int start;

  @override
  State<_Lightbox> createState() => _LightboxState();
}

class _LightboxState extends State<_Lightbox> {
  late int _i = widget.start;

  void _go(int d) => setState(() => _i = (_i + d + widget.photos.length) % widget.photos.length);

  @override
  Widget build(BuildContext context) {
    // Telefonda fotoğraf ekranın bütün genişliğini kaplar; düğmeler üstüne biner.
    final mobile = context.isMobile;
    final edge = mobile ? 8.0 : 20.0;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: mobile ? const EdgeInsets.symmetric(vertical: 72) : const EdgeInsets.all(48),
                child: InteractiveViewer(maxScale: 5, child: Center(child: StoredImage(widget.photos[_i], fit: BoxFit.contain))),
              ),
            ),
            Positioned(right: edge, top: 20, child: _RoundBtn(AppIcons.close, 'Kapat', () => Navigator.of(context).pop())),
            if (widget.photos.length > 1) Positioned(left: edge, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.left, 'Önceki', () => _go(-1)))),
            if (widget.photos.length > 1) Positioned(right: edge, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.right, 'Sonraki', () => _go(1)))),
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: Center(child: Text('${_i + 1} / ${widget.photos.length}', style: context.tt.label.copyWith(color: Colors.white, decoration: TextDecoration.none))),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fiyat teklifi: tutar yazılır ya da sürgüyle seçilir. Teklif sunucuya ulaşınca kapanır.
class _OfferDialog extends ConsumerStatefulWidget {
  const _OfferDialog(this.listing);

  final Listing listing;

  @override
  ConsumerState<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends ConsumerState<_OfferDialog> {
  /// İstenen fiyat; ilanda yazmıyorsa 0.
  late final double _price = widget.listing.price ?? 0;
  late final _amount = TextEditingController(text: _price > 0 ? _text(_price * 0.95) : '');
  final _note = TextEditingController();
  String? _error;

  Future<void> _send(double amount) async {
    setState(() => _error = null);
    final note = _note.text.trim();
    try {
      final offer = await ref.read(messagingRepositoryProvider).offer(listingId: widget.listing.id, amount: amount, note: note.isEmpty ? null : note);
      if (mounted) Navigator.of(context).pop(offer);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Büyük tutarda kuruş sorulmaz.
  static String _text(double v) => priceText(v >= 1000 ? v.roundToDouble() : (v * 100).round() / 100);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final amount = Fmt.parse(_amount.text)?.toDouble() ?? 0;
    final diff = _price > 0 ? ((amount / _price - 1) * 100).round() : 0;
    final unit = widget.listing.priceUnit.suffix;
    return AlertDialog(
      title: const Text('Teklif Ver'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.listing.title}  •  ${widget.listing.priceLabel}', style: tt.body.copyWith(color: c.textSecondary)),
            const SizedBox(height: 22),
            TextField(
              controller: _amount,
              autofocus: true,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              style: tt.priceLg.copyWith(color: c.brandText, fontSize: 32),
              decoration: InputDecoration(hintText: 'Tutar', suffixText: unit == null ? 'TL' : 'TL / $unit'),
            ),
            if (_price > 0) ...[
              const SizedBox(height: 8),
              Text(diff == 0 ? 'İstenen fiyat' : 'İstenen fiyattan %${diff.abs()} ${diff < 0 ? 'düşük' : 'yüksek'}', textAlign: TextAlign.center, style: tt.caption.copyWith(color: c.textMuted)),
              Slider(
                value: amount.clamp(_price * 0.7, _price * 1.1).toDouble(),
                min: _price * 0.7,
                max: _price * 1.1,
                divisions: 40,
                semanticFormatterCallback: (_) => 'Teklif: ${Fmt.price(amount)}',
                onChanged: (v) => setState(() => _amount.text = _text(v)),
              ),
            ],
            const SizedBox(height: 8),
            LabeledField('Not (isteğe bağlı)', child: TextField(controller: _note, maxLines: 2, inputFormatters: noteLimit, decoration: const InputDecoration(hintText: 'Örneğin: Yarın gelip görebilirim.'))),
            if (_error != null) DialogError(_error!),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Teklifi Gönder', onPressed: amount < 1 ? null : () => _send(amount)),
      ],
    );
  }
}

/// Yan yana ilan karşılaştırma (en fazla 4).
class ComparePage extends ConsumerWidget {
  const ComparePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(compareProvider);
    return PageBody(
      children: [
        PageHeader(
          title: 'İlanları Karşılaştır',
          subtitle: 'En fazla 4 ilanı yan yana incele',
          icon: AppIcons.swap,
          actions: [
            if (selected.isNotEmpty) OutlinedButton(onPressed: () => ref.read(compareProvider.notifier).clear(), child: const Text('Listeyi Temizle')),
            FilledButton.icon(onPressed: () => context.go('/ilanlar/hayvan'), icon: const Icon(AppIcons.add, size: 16), label: const Text('İlan Ekle')),
          ],
        ),
        if (selected.isEmpty)
          const EmptyState(title: 'Henüz ilan seçmedin', text: 'İlan sayfasındaki "Karşılaştır" düğmesine dokun; seçtiğin ilanlar burada yan yana görünsün.', icon: AppIcons.swap)
        else
          AsyncBody(
            ref.watch(comparedListingsProvider),
            onRetry: () => ref.invalidate(comparedListingsProvider),
            loading: const LoadingBox(height: 420),
            builder: (items) => items.isEmpty ? const EmptyState(title: 'Bu ilanlar yayından kalkmış', text: 'Listeyi temizleyip yeni ilanlar seçebilirsin.', icon: AppIcons.search) : _table(context, ref, items),
          ),
      ],
    );
  }

  Widget _table(BuildContext context, WidgetRef ref, List<Listing> items) {
    final c = context.c;
    final tt = context.tt;
    final attrs = [for (final l in items) l.specs.attributes];
    final keys = {for (final a in attrs) ...a.keys};
    // Yalnızca aynı birimdeki fiyatlar karşılaştırılır.
    final priced = items.where((l) => (l.price ?? 0) > 0);
    final comparable = priced.length > 1 && {for (final l in priced) l.priceUnit}.length == 1;
    final cheapest = comparable ? priced.map((l) => l.price!).reduce(math.min) : null;

    // Telefonda en az bir ilan ile ikincisinin başı görünsün diye sütunlar dardır.
    final mobile = context.isMobile;
    final labelWidth = mobile ? 108.0 : 170.0;
    final itemWidth = mobile ? 172.0 : 220.0;

    Widget cell(Widget child) => Container(padding: EdgeInsets.symmetric(horizontal: mobile ? 10 : 16, vertical: 14), alignment: Alignment.centerLeft, child: child);
    TableRow row(String label, List<Widget> cells) => TableRow(children: [cell(Text(label, style: tt.label.copyWith(color: c.textMuted))), ...cells.map(cell)]);

    return Panel(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(constraints.maxWidth, labelWidth + items.length * itemWidth),
            child: Table(
              columnWidths: {0: FixedColumnWidth(labelWidth)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: TableBorder(horizontalInside: BorderSide(color: c.borderSoft), verticalInside: BorderSide(color: c.borderSoft)),
              children: [
                row('İlan', [
                  for (final l in items)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(height: 128, width: double.infinity, child: ListingVisual(l))),
                        const SizedBox(height: 10),
                        Text(l.title, maxLines: mobile ? 2 : 1, overflow: TextOverflow.ellipsis, style: tt.title),
                        const SizedBox(height: 3),
                        IconLabel(AppIcons.pin, l.location),
                      ],
                    ),
                ]),
                row('Fiyat', [
                  for (final l in items)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText)), if (cheapest != null && l.price == cheapest) const AppBadge('En uygun', tone: Tone.success)],
                    ),
                ]),
                row('Satıcı puanı', [
                  for (final l in items)
                    if (l.seller case final s? when s.hasRating) Stars(s.ratingAvg, count: s.ratingCount) else Text('Henüz yok', style: tt.body.copyWith(color: c.textMuted)),
                ]),
                for (final k in keys) row(k, [for (final a in attrs) Text(a[k] ?? '—', style: tt.body.copyWith(color: c.text))]),
                row('', [
                  for (final l in items)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(onPressed: () => context.go(l.routePath), child: const Text('İlana Git')),
                        IconButton(tooltip: 'Karşılaştırmadan çıkar', onPressed: () => ref.read(compareProvider.notifier).toggle(l.id), icon: Icon(AppIcons.close, size: 18, color: c.textMuted)),
                      ],
                    ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

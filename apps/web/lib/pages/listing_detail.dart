import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'auth.dart' show FieldLabel, showToast;
import 'markets.dart' show EmptyState;

/// İlan detay sayfası.
class ListingDetailPage extends ConsumerWidget {
  const ListingDetailPage({super.key, required this.slug});

  final String slug;

  IconData _attrIcon(String k) => switch (k) {
        'Yaş' || 'Model Yılı' || 'Deneyim' || 'Mahsul Yılı' || 'Tarih' => AppIcons.calendar,
        'Canlı Ağırlık' || 'Kapasite' || 'Balya Ağırlığı' || 'Ambalaj' => AppIcons.scales,
        'Irk' || 'Tür' || 'Uzmanlık' => AppIcons.breeding,
        'Cinsiyet' => AppIcons.female,
        'Çalışma Saati' => AppIcons.clock,
        'Motor Gücü' => AppIcons.engine,
        'Marka' || 'Model' || 'Araç' => AppIcons.tractor,
        'Hayvan Sayısı' => AppIcons.cow,
        'Maaş' || 'Beklenen Maaş' || 'Ücret' => AppIcons.money,
        'Sigorta' => AppIcons.shield,
        'Konaklama' => AppIcons.bed,
        'Hizmet Alanı' || 'Güzergâh' => AppIcons.route,
        'Aşı Durumu' || 'Aşılar' => AppIcons.syringe,
        'Günlük Süt' => AppIcons.dairy,
        _ => AppIcons.checkCircle,
      };

  Future<void> _offer(BuildContext context, Listing l) => showDialog<void>(
        context: context,
        builder: (context) => _OfferDialog(l),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final l = listingById(slug);
    if (l == null) {
      return PageBody(
        children: [
          EmptyState(title: 'İlan bulunamadı', text: 'Bu ilan yayından kalkmış veya bağlantı hatalı olabilir.', icon: AppIcons.search, action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Dön'))),
        ],
      );
    }
    final compared = ref.watch(compareProvider).contains(l.id);
    final attrs = l.attrs.entries.toList();
    final similar = sampleListings.where((o) => o.kind == l.kind && o.id != l.id).take(4).toList();
    final coords = cityCoords[l.city];
    final photos = l.photos.isNotEmpty ? l.photos : galleryOf(l);

    final buy = Panel(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppBadge(l.kindLabel, icon: kindIcon(l.kind)),
              if (l.featured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown),
              if (l.urgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt),
            ],
          ),
          const SizedBox(height: 14),
          Text(l.title, style: tt.h2),
          const SizedBox(height: 8),
          IconLabel(AppIcons.pin, l.location),
          const SizedBox(height: 16),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(l.priceLabel, style: tt.priceLg.copyWith(color: c.brandText))),
          const SizedBox(height: 4),
          Text('İlan No: ${l.id.split('-').last}  •  ${l.ago}', style: tt.caption.copyWith(color: c.textMuted)),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: () => context.go('/mesajlar'), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), icon: const Icon(AppIcons.messages, size: 19), label: const Text('Mesaj Gönder')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _offer(context, l), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), icon: const Icon(AppIcons.handCoins, size: 18), label: const Text('Teklif Ver'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(onPressed: () => showToast(context, 'Satıcının numarası, üye girişi yapınca gösterilir.', icon: AppIcons.phoneFill), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), icon: const Icon(AppIcons.phone, size: 18), label: const Text('Ara'))),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  await Clipboard.setData(ClipboardData(text: Uri.base.toString()));
                  if (context.mounted) {
                    showToast(context, 'İlan bağlantısı kopyalandı.');
                  }
                },
                icon: const Icon(AppIcons.share, size: 17),
                label: const Text('Paylaş'),
              ),
              FavoriteButton(l.id, onPhoto: false),
            ],
          ),
        ],
      ),
    );

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        buy,
        const SizedBox(height: 16),
        SellerCard(l),
        const SizedBox(height: 16),
        Callout(
          title: 'Güvenli alışveriş',
          text: 'Hayvanı veya ürünü görmeden kapora gönderme. Emanet ödeme ile para, sen teslimi onaylayana kadar havuzda bekler.',
          icon: AppIcons.trustFill,
          action: TextButton(onPressed: () => context.go('/guven-sistemi'), child: const Text('Emanet nasıl çalışır?')),
        ),
      ],
    );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PhotoGallery(photos, favoriteId: l.id),
        const SizedBox(height: 18),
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
                    Container(width: 42, height: 42, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm), child: Icon(_attrIcon(e.key), color: c.brandText, size: 22)),
                    const SizedBox(height: 10),
                    Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: tt.label.copyWith(color: c.textStrong)),
                    Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Panel(title: 'Açıklama', icon: AppIcons.article, child: Text(l.description, style: tt.bodyLg.copyWith(color: c.textSecondary, height: 1.65))),
        const SizedBox(height: 18),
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
        if (coords != null) ...[
          const SizedBox(height: 18),
          Panel(title: 'Konum', icon: AppIcons.map, trailing: Text(l.location, style: tt.bodySm.copyWith(color: c.textSecondary)), child: PointMap(lat: coords.$1, lng: coords.$2)),
        ],
      ],
    );

    return PageBody(
      children: [
        Row(
          children: [
            TextButton.icon(onPressed: () => context.go(l.marketPath), icon: const Icon(AppIcons.arrowLeft, size: 17), label: Text(l.kindLabel)),
            Icon(AppIcons.right, size: 14, color: c.textMuted),
            const SizedBox(width: 8),
            Expanded(child: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary))),
          ],
        ),
        const SizedBox(height: 12),
        if (context.isDesktop)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: main), const SizedBox(width: 24), SizedBox(width: 380, child: side)])
        else ...[
          PhotoGallery(photos, favoriteId: l.id),
          const SizedBox(height: 16),
          side,
          const SizedBox(height: 16),
          main,
        ],
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 38),
          SectionHeader('Benzer ilanlar', actionLabel: 'Tümünü Gör', onAction: () => context.go(l.marketPath)),
          ResponsiveGrid(minItemWidth: 238, maxColumns: 4, children: [for (final o in similar) ListingCard(o)]),
        ],
      ],
    );
  }
}

/// Fotoğraf galerisi: büyük görsel, sayaç, küçük resimler, tam ekran.
class PhotoGallery extends StatefulWidget {
  const PhotoGallery(this.photos, {super.key, this.favoriteId});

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
  Widget build(BuildContext context) {
    final c = context.c;
    if (widget.photos.isEmpty) {
      return const SizedBox.shrink();
    }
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
                      child: SizedBox.expand(key: ValueKey<int>(_i), child: AppImage(widget.photos[_i])),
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
                  child: AppImage(widget.photos[i]),
                ),
              ),
            ),
          ),
        ),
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
                padding: const EdgeInsets.all(48),
                child: InteractiveViewer(maxScale: 5, child: Center(child: AppImage(widget.photos[_i], fit: BoxFit.contain))),
              ),
            ),
            Positioned(right: 20, top: 20, child: _RoundBtn(AppIcons.close, 'Kapat', () => Navigator.of(context).pop())),
            if (widget.photos.length > 1) Positioned(left: 20, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.left, 'Önceki', () => _go(-1)))),
            if (widget.photos.length > 1) Positioned(right: 20, top: 0, bottom: 0, child: Center(child: _RoundBtn(AppIcons.right, 'Sonraki', () => _go(1)))),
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

class _OfferDialog extends StatefulWidget {
  const _OfferDialog(this.listing);

  final Listing listing;

  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  late double _v = (widget.listing.price ?? 0) * 0.95;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final price = (widget.listing.price ?? 1).toDouble();
    final diff = ((_v / price - 1) * 100).round();
    return AlertDialog(
      title: const Text('Teklif Ver'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.listing.title}  •  ${widget.listing.priceLabel}', style: tt.body.copyWith(color: c.textSecondary)),
            const SizedBox(height: 22),
            Text(fmtTl(_v), textAlign: TextAlign.center, style: tt.priceLg.copyWith(color: c.brandText, fontSize: 38)),
            Text(diff == 0 ? 'İstenen fiyat' : 'İstenen fiyattan %${diff.abs()} ${diff < 0 ? 'düşük' : 'yüksek'}', textAlign: TextAlign.center, style: tt.caption.copyWith(color: c.textMuted)),
            Slider(value: _v, min: price * 0.7, max: price * 1.1, divisions: 40, onChanged: (v) => setState(() => _v = v)),
            const SizedBox(height: 8),
            const FieldLabel('Not (isteğe bağlı)'),
            const TextField(maxLines: 2, decoration: InputDecoration(hintText: 'Örneğin: Yarın gelip görebilirim.')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            showToast(context, '${fmtTl(_v)} teklifin hazırlandı.');
          },
          child: const Text('Teklifi Gönder'),
        ),
      ],
    );
  }
}

/// Yan yana ilan karşılaştırma (en fazla 4).
class ComparePage extends ConsumerWidget {
  const ComparePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    var ids = ref.watch(compareProvider);
    final suggested = ids.isEmpty;
    if (suggested) {
      ids = listingsOf([ListingKind.animal]).where((l) => l.tags.contains('Büyükbaş')).take(3).map((l) => l.id).toList();
    }
    final items = [for (final id in ids) ?listingById(id)];
    final keys = <String>{for (final l in items) ...l.attrs.keys}.toList();
    final cheapest = items.map((l) => l.price ?? 1 << 30).reduce((a, b) => a < b ? a : b);

    Widget cell(Widget child, {bool head = false, Color? color}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          alignment: Alignment.centerLeft,
          color: color,
          child: child,
        );

    return PageBody(
      children: [
        PageHeader(
          title: 'İlanları Karşılaştır',
          subtitle: 'En fazla 4 ilanı yan yana incele',
          icon: AppIcons.swap,
          actions: [
            if (!suggested) OutlinedButton(onPressed: () => ref.read(compareProvider.notifier).clear(), child: const Text('Listeyi Temizle')),
            FilledButton.icon(onPressed: () => context.go('/ilanlar/hayvan'), icon: const Icon(AppIcons.add, size: 16), label: const Text('İlan Ekle')),
          ],
        ),
        if (suggested) ...[
          const Callout(title: 'Örnek karşılaştırma', text: 'Henüz ilan seçmedin. İlan sayfasındaki "Karşılaştır" düğmesiyle kendi listeni oluşturabilirsin.'),
          const SizedBox(height: 18),
        ],
        Panel(
          padding: EdgeInsets.zero,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minW = 170.0 + items.length * 220;
              final w = constraints.maxWidth > minW ? constraints.maxWidth : minW;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: w,
                  child: Table(
                    columnWidths: const {0: FixedColumnWidth(170)},
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: TableBorder(horizontalInside: BorderSide(color: c.borderSoft), verticalInside: BorderSide(color: c.borderSoft)),
                    children: [
                      TableRow(
                        children: [
                          cell(Text('İlan', style: tt.label.copyWith(color: c.textMuted))),
                          for (final l in items)
                            cell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(height: 128, width: double.infinity, child: ListingVisual(l))),
                                  const SizedBox(height: 10),
                                  Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title),
                                  const SizedBox(height: 3),
                                  IconLabel(AppIcons.pin, l.location),
                                ],
                              ),
                            ),
                        ],
                      ),
                      TableRow(
                        children: [
                          cell(Text('Fiyat', style: tt.label.copyWith(color: c.textMuted))),
                          for (final l in items)
                            cell(
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText)), if (l.price == cheapest) const AppBadge('En uygun', tone: Tone.success)],
                              ),
                            ),
                        ],
                      ),
                      TableRow(
                        children: [cell(Text('Satıcı puanı', style: tt.label.copyWith(color: c.textMuted))), for (final l in items) cell(Stars(l.rating, count: l.reviews))],
                      ),
                      for (final k in keys)
                        TableRow(
                          children: [cell(Text(k, style: tt.label.copyWith(color: c.textMuted))), for (final l in items) cell(Text(l.attrs[k] ?? '—', style: tt.body.copyWith(color: c.text)))],
                        ),
                      TableRow(
                        children: [
                          const SizedBox.shrink(),
                          for (final l in items) cell(FilledButton(onPressed: () => context.go('/ilan/${l.id}'), child: const Text('İlana Git'))),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

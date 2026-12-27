import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

IconData _iconOf(String label, String value) => switch (label) {
  'Yaş' || 'Model Yılı' || 'Mahsul Yılı' || 'Tarih' || 'Başlangıç' || 'En Az Süre' || 'Süre' => AppIcons.calendar,
  'Canlı Ağırlık' || 'Ambalaj' || 'Kapasite' => AppIcons.scales,
  'Irk' || 'Tür' => AppIcons.breeding,
  'Cinsiyet' => value == ListingLabels.gender['male'] ? AppIcons.male : AppIcons.female,
  'Çalışma Saati' => AppIcons.clock,
  'Motor Gücü' || 'Yakıt' || 'Çekiş' => AppIcons.engine,
  'Marka' || 'Model' => AppIcons.tractor,
  'Araç' || 'Nakliye' => AppIcons.truck,
  'Hayvan Sayısı' || 'Adet' => AppIcons.cow,
  'Depozito' => AppIcons.money,
  'Deneyim' => AppIcons.briefcase,
  'Sigorta' => AppIcons.shield,
  'Konaklama' => AppIcons.bed,
  'Hizmet Alanı' || 'Güzergâh' => AppIcons.route,
  'Aşı Durumu' => AppIcons.syringe,
  'Günlük Süt' || 'Laktasyon' => AppIcons.dairy,
  'Gebelik' => AppIcons.birth,
  'Küpe No' => AppIcons.tag,
  'Sağlık Raporu' => AppIcons.clipboard,
  'Soy Kütüğü' => AppIcons.tree,
  'Operatör' || 'Kişi Sayısı' => AppIcons.users,
  'Ham Protein' => AppIcons.percent,
  'En Az Sipariş' || 'Stok' => AppIcons.package,
  'Klinik' => AppIcons.buildings,
  'Acil' => AppIcons.bolt,
  _ => AppIcons.checkCircle,
};

/// Türe göre en çok bakılan özellikler; ilanda yazmayanın yerine sıradaki geçer.
const _important = <ListingKind, List<String>>{
  ListingKind.animal: ['Yaş', 'Canlı Ağırlık', 'Irk', 'Cinsiyet', 'Günlük Süt', 'Adet'],
  ListingKind.machinery: ['Model Yılı', 'Çalışma Saati', 'Motor Gücü', 'Marka', 'Çekiş', 'Kapasite'],
  ListingKind.rental: ['Operatör', 'En Az Süre', 'Yakıt', 'Depozito', 'Motor Gücü', 'Kapasite'],
  ListingKind.feed: ['Ambalaj', 'Ham Protein', 'En Az Sipariş', 'Nakliye', 'Stok', 'Tür'],
  ListingKind.job: ['Hayvan Sayısı', 'Deneyim', 'Konaklama', 'Sigorta', 'Yemek', 'Başlangıç'],
  ListingKind.vet: ['Hizmet Alanı', 'Deneyim', 'Acil', 'Diploma', 'Klinik'],
  ListingKind.transport: ['Güzergâh', 'Tarih', 'Kapasite', 'Araç'],
  ListingKind.other: [],
};

/// Fiyatın yanında zaten görünen ya da kutuya sığmayacak kadar uzun olanlar.
const _notInGrid = {'Maaş', 'Beklenen Maaş', 'Muayene Ücreti', 'Hizmetler', 'Ekipman', 'Yetki Belgesi'};

/// Hayvanın sağlık ve kayıt bilgileri kendi bölümünde durur.
const _health = {'Aşı Durumu', 'Sağlık Raporu', 'Gebelik', 'Laktasyon', 'Küpe No', 'Soy Kütüğü'};

/// İlanın başı: rozetler, ad, fiyat, yer ve en çok bakılan dört özellik.
class ListingSummary extends ConsumerWidget {
  const ListingSummary(this.detail, {super.key});

  final ListingDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    final all = l.specs.attributes;
    final grid = {
      ..._important[l.kind]!,
      ...all.keys,
    }.where((k) => all.containsKey(k) && !_notInGrid.contains(k)).take(4);
    final services = l.specs.serviceLabels;
    final compared = ref.watch(compareProvider);
    final picked = compared.contains(l.id);
    return Container(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppBadge(l.kind.label, icon: kindIcon(l.kind)),
              if (l.isFeatured) const AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown),
              if (l.isUrgent) const AppBadge('Acil', tone: Tone.danger, icon: AppIcons.bolt),
              if (l.negotiable) const AppBadge('Pazarlık Payı Var', tone: Tone.sky),
              // Sahibi durumu hemen altta, açıklamasıyla görür.
              if (l.status != ListingStatus.active && !detail.canEdit) AppBadge(l.status.label, tone: Tone.warning),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text(l.title, style: tt.h3.copyWith(fontSize: 19.5, height: 1.3))),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(l.priceLabel, style: tt.priceLg.copyWith(color: c.brandText, fontSize: 28)),
          ),
          const SizedBox(height: 8),
          IconLabel(AppIcons.pin, l.location, size: 17, maxLines: 2),
          const SizedBox(height: 5),
          Text(
            [
              l.ago(DateTime.now()),
              if (l.viewCount > 0 && !detail.canEdit) '${fmtInt(l.viewCount)} görüntülenme',
              if (l.publicNo > 0) 'İlan No: ${l.publicNo}',
            ].join('  •  '),
            style: tt.caption.copyWith(color: c.textMuted),
          ),
          if (!detail.canEdit && l.status != ListingStatus.active) ...[
            const SizedBox(height: 14),
            if (l.status.isLive)
              const Callout(
                title: 'Bir alıcıya ayrıldı',
                text: 'Yeni teklif verilemez, satıcıya soru sorabilirsin.',
                icon: AppIcons.handshake,
                tone: Tone.gold,
              )
            else
              const Callout(
                title: 'Bu ilan artık yayında değil',
                text: 'Aşağıdaki benzer ilanlara bakabilirsin.',
                tone: Tone.warning,
              ),
          ],
          if (grid.isNotEmpty && !detail.canEdit) ...[
            const SizedBox(height: 16),
            // Büyük yazıda sözcükler bölünmesin diye kutular alt alta iner.
            TileGrid(
              columns: MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 320 ? 1 : 2,
              gap: 10,
              children: [for (final k in grid) _Fact(k, all[k]!)],
            ),
          ],
          if (services.isNotEmpty && !detail.canEdit) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final s in services) AppBadge(s, icon: AppIcons.check)]),
          ],
          if (!detail.canEdit) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoicePill(
                  label: picked ? 'Eklendi' : 'Karşılaştır',
                  icon: picked ? AppIcons.checkCircle : AppIcons.swap,
                  selected: picked,
                  onTap: () => toggleCompare(context, ref, l.id),
                ),
                if (compared.isNotEmpty)
                  TextButton(
                    onPressed: () => context.push('/karsilastir'),
                    child: Text('Listeyi aç (${compared.length})'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: ThRadius.brMd,
        border: Border.all(color: c.borderSoft),
      ),
      child: Row(
        children: [
          IconBox(_iconOf(label, value), size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: context.tt.label.copyWith(color: c.textStrong, height: 1.25)),
                Text(label, style: context.tt.caption.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satıcının yazdığı bütün özellikler; hayvanda sağlık ve kayıt bilgileri ayrı bölümdedir.
class ListingFacts extends StatelessWidget {
  const ListingFacts(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final all = listing.specs.attributes.entries;
    final health = [
      for (final e in all)
        if (_health.contains(e.key)) e,
    ];
    final rest = [
      for (final e in all)
        if (!_health.contains(e.key)) e,
    ];
    final line = Divider(height: 1, color: context.c.borderSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (health.isNotEmpty)
          Panel(
            title: 'Sağlık ve kayıt',
            icon: AppIcons.herd,
            child: Column(
              spacing: 12,
              children: [
                for (final e in health)
                  Row(
                    children: [
                      IconBox(_iconOf(e.key, e.value), size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        // Yan yana sığmayan uzun değer alt satıra iner.
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          children: [
                            Text(e.key, style: context.tt.body.copyWith(color: context.c.textSecondary)),
                            Text(e.value, style: context.tt.label),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        if (rest.isNotEmpty)
          Panel(
            title: health.isEmpty ? 'Tüm özellikler' : 'Diğer özellikler',
            icon: AppIcons.clipboard,
            child: Column(
              children: [
                for (final (i, e) in rest.indexed) ...[
                  if (i > 0) line,
                  Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: DetailLine(e.key, e.value)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Açıklama; uzunsa baştaki satırları görünür, devamı dokununca açılır.
class ListingDescription extends StatefulWidget {
  const ListingDescription(this.text, {super.key, this.title = 'Açıklama'});

  final String text;
  final String title;

  @override
  State<ListingDescription> createState() => _ListingDescriptionState();
}

class _ListingDescriptionState extends State<ListingDescription> {
  static const _lines = 7;

  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = context.tt.body.copyWith(color: context.c.textSecondary, height: 1.6);
    return Panel(
      title: widget.title,
      icon: AppIcons.article,
      child: LayoutBuilder(
        builder: (context, box) {
          final text = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            maxLines: _lines,
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: box.maxWidth);
          final long = text.didExceedMaxLines;
          text.dispose();
          if (!long) return SelectableText(widget.text, style: style);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_open)
                SelectableText(widget.text, style: style)
              else
                Text(widget.text, maxLines: _lines, overflow: TextOverflow.ellipsis, style: style),
              TextButton(
                onPressed: () => setState(() => _open = !_open),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(_open ? 'Daha az göster' : 'Devamını göster'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// İlanın yaklaşık yeri; dokununca telefonun harita uygulaması açılır.
class ListingPlace extends StatelessWidget {
  const ListingPlace(this.point, this.location, {super.key});

  final GeoPoint point;
  final String location;

  Future<void> _open() async {
    final at = '${point.lat},${point.lng}';
    try {
      await openLink('geo:$at?q=$at');
    } on ValidationFailure {
      // iPhone ve harita uygulaması olmayan telefon: tarayıcıdaki harita.
      await openLink('https://www.google.com/maps/search/?api=1&query=$at');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    void open() => runAction(context, _open);
    return Panel(
      title: 'Konum',
      icon: AppIcons.map,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PointMap(lat: point.lat, lng: point.lng, height: 170, onTap: open),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(location, style: context.tt.label.copyWith(color: c.textStrong)),
              ),
              TextButton.icon(
                onPressed: open,
                icon: const Icon(AppIcons.navigation, size: 18),
                label: const Text('Haritada Aç'),
              ),
            ],
          ),
          Text(
            'Harita yaklaşık yeri gösterir; açık adresi satıcı paylaşır.',
            style: context.tt.caption.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

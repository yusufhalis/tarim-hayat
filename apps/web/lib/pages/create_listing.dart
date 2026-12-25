import 'package:core_theme/core_theme.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'auth.dart' show FieldLabel, showToast;

/// 3 adımlı ilan verme sihirbazı.
class CreateListingPage extends ConsumerStatefulWidget {
  const CreateListingPage({super.key});

  @override
  ConsumerState<CreateListingPage> createState() => _CreateListingPageState();
}

class _CreateListingPageState extends ConsumerState<CreateListingPage> {
  static const _types = <(IconData, String, ListingKind)>[
    (AppIcons.cow, 'Hayvan Satışı', ListingKind.animal),
    (AppIcons.shepherd, 'Çoban İlanı', ListingKind.job),
    (AppIcons.tractor, 'Tarım Makinesi', ListingKind.machinery),
    (AppIcons.rental, 'Kiralama', ListingKind.rental),
    (AppIcons.feed, 'Yem ve Ürün', ListingKind.feed),
    (AppIcons.vet, 'Veteriner', ListingKind.vet),
    (AppIcons.truck, 'Nakliye', ListingKind.transport),
    (AppIcons.all, 'Diğer', ListingKind.animal),
  ];
  static const _maxPhotos = 6;
  static const _maxBytes = 10 * 1024 * 1024;

  /// Türe göre başlık, fiyat ve kapak fotoğrafı önerisi.
  static const _samples = <(String, String, String, String)>[
    ('Satılık Simental Düve', '125000', 'cattle/simental_01.jpg', 'Aşıları tam, küpe ve pasaportu mevcut. Yerinde görülebilir.'),
    ('Çoban Aranıyor', '42000', 'farm/shepherd_01.jpg', 'Sigorta ve konaklama sağlanır. Deneyimli çoban arıyoruz.'),
    ('Satılık Traktör', '1250000', 'machinery/tractor_field_01.jpg', 'Bakımları düzenli yapılmıştır, masrafsızdır.'),
    ('Kiralık Traktör', '5000', 'machinery/tractor_blue_01.jpg', 'Günlük veya sezonluk kiralanır, operatör dahildir.'),
    ('Yonca Balyası', '180', 'feed/hay_bales_01.jpg', 'Kuru ve temiz. Toplu alımda nakliye konuşulur.'),
    ('Veteriner Hizmeti', '1200', 'vet/cattle_exam_01.jpg', 'Yerinde muayene, aşılama ve gebelik kontrolü.'),
    ('Hayvan Nakliyesi', '48', 'transport/livestock_truck_01.jpg', 'Rampalı ve havalandırmalı araçla güvenli taşıma.'),
    ('İlan başlığını yaz', '1000', 'hero/pasture_sunrise_01.jpg', 'Ürününü veya hizmetini anlat.'),
  ];

  int _step = 0;
  int _type = 0;
  final _title = TextEditingController(text: 'Satılık Simental Düve');
  final _price = TextEditingController(text: '125000');
  final _age = TextEditingController(text: '2');
  final _kg = TextEditingController(text: '450');
  final _desc = TextEditingController(text: 'Aşıları tam, küpe ve pasaportu mevcut. Yerinde görülebilir.');
  String _breed = 'Simental';
  int _gender = 0;
  final List<String> _photos = [_samples[0].$3];

  /// Tür değişince, kullanıcının elle değiştirmediği örnek alanlar yenilenir.
  void _setType(int i) => setState(() {
        final (t, p, img, d) = _samples[_type];
        final (nt, np, nimg, nd) = _samples[i];
        if (_title.text == t) {
          _title.text = nt;
        }
        if (_price.text == p) {
          _price.text = np;
        }
        if (_desc.text == d) {
          _desc.text = nd;
        }
        final at = _photos.indexOf(img);
        if (at >= 0) {
          _photos[at] = nimg;
        }
        _type = i;
      });

  Future<void> _pickPhotos() async {
    final files = await openFiles(acceptedTypeGroups: const [XTypeGroup(label: 'Fotoğraf', extensions: ['jpg', 'jpeg', 'png', 'webp'])]);
    if (files.isEmpty) {
      return;
    }
    var skipped = 0;
    final added = <String>[];
    for (final f in files) {
      if (await f.length() > _maxBytes) {
        skipped++;
        continue;
      }
      final key = 'yukleme:${uploadedImages.length + 1}';
      uploadedImages[key] = await f.readAsBytes();
      added.add(key);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      // İlk gerçek fotoğraf gelince örnek kapak kalkar.
      if (added.isNotEmpty) {
        _photos.removeWhere((p) => !uploadedImages.containsKey(p));
      }
      final room = _maxPhotos - _photos.length;
      skipped += added.length > room ? added.length - room : 0;
      _photos.addAll(added.take(room));
    });
    if (skipped > 0) {
      showToast(context, '$skipped fotoğraf eklenmedi. En fazla $_maxPhotos adet ve 10 MB.', icon: AppIcons.warning);
    }
  }

  bool get _isAnimal => _type == 0;

  List<String> get _tags => switch (_types[_type].$3) {
        ListingKind.animal => [if (_type == 0) const {'Akkaraman', 'Merinos', 'Kıl Keçisi'}.contains(_breed) ? 'Küçükbaş' : 'Büyükbaş' else 'Diğer'],
        ListingKind.job => const ['İş Veren'],
        ListingKind.machinery => const ['Satılık'],
        ListingKind.rental => const ['Kiralık'],
        ListingKind.feed => const ['Yem', 'Tarımsal Ürün', 'Diğer'],
        ListingKind.vet => const ['Veteriner', 'Hizmet'],
        ListingKind.transport => const ['Hayvan Nakli', 'Ürün Nakli'],
      };

  Listing _build(String id) {
    final place = ref.read(locationProvider).split(' / ');
    return Listing(
      id: id,
      kind: _types[_type].$3,
      title: _title.text.trim().isEmpty ? 'İlan başlığı' : _title.text.trim(),
      price: _priceValue,
      unit: switch (_types[_type].$3) { ListingKind.job => 'ay', ListingKind.feed => 'balya', ListingKind.vet => 'muayene', ListingKind.transport => 'km', ListingKind.rental => 'gün', _ => null },
      city: place.first,
      district: place.length > 1 ? place[1] : 'Merkez',
      seller: ref.read(profileProvider).name,
      sellerRole: ref.read(profileProvider).role,
      rating: 4.9,
      reviews: 32,
      image: _photos.isEmpty ? null : _photos.first,
      photos: List<String>.of(_photos),
      specs: _isAnimal ? ['${_age.text} yaşında', '${_kg.text} kg'] : [_types[_type].$2],
      tags: _tags,
      days: 0,
      description: _desc.text.trim(),
      attrs: _isAnimal ? {'Irk': _breed, 'Cinsiyet': _gender == 0 ? 'Dişi' : 'Erkek', 'Yaş': '${_age.text} yaşında', 'Canlı Ağırlık': '${_kg.text} kg'} : {'İlan Tipi': _types[_type].$2},
    );
  }

  void _publish() {
    final no = 90001 + sessionListings.length;
    final l = _build('yeni-ilan-$no');
    sessionListings.insert(0, l);
    showToast(context, 'İlanın pazara eklendi. İlan No: $no');
    context.go('/ilan/${l.id}');
  }
  double _lat = 40.55;
  double _lng = 41.99;

  @override
  void dispose() {
    for (final c in [_title, _price, _age, _kg, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _priceValue => int.tryParse(_price.text.replaceAll(RegExp(r'[^0-9]'), ''));


  bool get _valid => _title.text.trim().length >= 5 && (_priceValue ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final body = switch (_step) { 0 => _info(context), 1 => _photoStep(context), _ => _confirm(context) };
    final nav = Row(
      children: [
        if (_step > 0) OutlinedButton.icon(onPressed: () => setState(() => _step--), icon: const Icon(AppIcons.arrowLeft, size: 17), label: const Text('Geri')),
        const Spacer(),
        FilledButton(
          onPressed: _step == 0 && !_valid
              ? null
              : () {
                  if (_step < 2) {
                    setState(() => _step++);
                  } else {
                    _publish();
                  }
                },
          style: FilledButton.styleFrom(minimumSize: const Size(170, 52)),
          child: Text(_step < 2 ? 'Devam Et' : 'İlanı Yayınla'),
        ),
      ],
    );
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [body, const SizedBox(height: 20), nav]);
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Canlı önizleme', style: context.tt.label.copyWith(color: context.c.textMuted)),
        const SizedBox(height: 10),
        IgnorePointer(child: ListingCard(_build('onizleme'))),
        const SizedBox(height: 16),
        const Callout(title: 'İpucu', text: 'Net, gündüz çekilmiş 4-6 fotoğraf ve doğru ağırlık bilgisi ilanını öne çıkarır.', icon: AppIcons.sparkle, tone: Tone.gold),
      ],
    );
    return PageBody(
      maxWidth: 1240,
      children: [
        PageHeader(
          title: 'İlan Ver',
          subtitle: 'Üç adımda ilanını hazırla',
          icon: AppIcons.add,
          actions: [OutlinedButton.icon(onPressed: () => context.go('/kurumsal'), icon: const Icon(AppIcons.xls, size: 18), label: const Text('Toplu Yükle (Excel/CSV)'))],
        ),
        StepBar(labels: const ['İlan Bilgileri', 'Fotoğraflar', 'Onay'], current: _step),
        const SizedBox(height: 24),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: form), const SizedBox(width: 26), SizedBox(width: 300, child: preview)]) else form,
      ],
    );
  }

  Widget _info(BuildContext context) {
    final animal = _isAnimal;
    Widget two(Widget a, Widget b) => context.isMobile
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 16), b])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 16), Expanded(child: b)]);
    Widget field(String label, TextEditingController ctl, {String? suffix, int lines = 1}) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(label),
            TextField(controller: ctl, maxLines: lines, onChanged: (_) => setState(() {}), decoration: InputDecoration(suffixText: suffix)),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          title: 'İlan tipi',
          icon: AppIcons.all,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 560 ? 4 : 2;
              final w = (constraints.maxWidth - 12 * (cols - 1)) / cols;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < _types.length; i++) SizedBox(width: w.floorToDouble(), child: CategoryTile(icon: _types[i].$1, label: _types[i].$2, selected: i == _type, onTap: () => _setType(i))),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          title: 'Bilgiler',
          icon: AppIcons.edit,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field('İlan başlığı', _title),
              const SizedBox(height: 16),
              if (animal) ...[
                two(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('Irk'),
                      DropdownButtonFormField<String>(
                        initialValue: _breed,
                        items: [for (final b in ['Simental', 'Holstein', 'Montofon', 'Angus', 'Akkaraman', 'Merinos', 'Kıl Keçisi']) DropdownMenuItem<String>(value: b, child: Text(b))],
                        onChanged: (v) => setState(() => _breed = v ?? _breed),
                      ),
                    ],
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const FieldLabel('Cinsiyet'), PillTabs(labels: const ['Dişi', 'Erkek'], index: _gender, expand: true, onChanged: (i) => setState(() => _gender = i))]),
                ),
                const SizedBox(height: 16),
                two(field('Yaş', _age, suffix: 'yaş'), field('Canlı ağırlık', _kg, suffix: 'kg')),
                const SizedBox(height: 16),
              ],
              field('Fiyat', _price, suffix: 'TL'),
              const SizedBox(height: 16),
              field('Açıklama', _desc, lines: 4),
            ],
          ),
        ),
      ],
    );
  }

  Widget _photoStep(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final full = _photos.length >= _maxPhotos;
    final onlySample = _photos.every((p) => !uploadedImages.containsKey(p));
    return Panel(
      title: 'Fotoğraf Ekle',
      icon: AppIcons.camera,
      trailing: Text('${_photos.length}/$_maxPhotos', style: tt.label.copyWith(color: c.textMuted)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HoverCard(
            onTap: full ? null : _pickPhotos,
            lift: 0,
            color: c.brandSoft,
            borderColor: c.brandSoftBorder,
            padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
            child: Column(
              children: [
                Icon(AppIcons.upload, size: 46, color: c.brandText),
                const SizedBox(height: 12),
                Text('Bilgisayarından fotoğraf seç', textAlign: TextAlign.center, style: tt.title.copyWith(color: c.textStrong)),
                const SizedBox(height: 4),
                Text(full ? 'Fotoğraf sınırına ulaştın.' : 'JPG veya PNG, en fazla $_maxPhotos adet, her biri 10 MB', textAlign: TextAlign.center, style: tt.bodySm.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ResponsiveGrid(
            minItemWidth: 150,
            maxColumns: 4,
            gap: 12,
            children: [
              for (var i = 0; i < _photos.length; i++)
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: ThRadius.brSm,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AppImage(_photos[i]),
                        if (i == 0) Positioned(left: 8, top: 8, child: Row(children: [AppBadge(onlySample ? 'Örnek kapak' : 'Kapak', solid: true)])),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: IconButton(
                            tooltip: 'Kaldır',
                            onPressed: () => setState(() => _photos.removeAt(i)),
                            style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white, minimumSize: const Size(32, 32)),
                            icon: const Icon(AppIcons.close, size: 15, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _confirm(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 130, child: Text(a, style: tt.body.copyWith(color: c.textMuted))), Expanded(child: Text(b, style: tt.label.copyWith(color: c.text)))]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          title: 'Konum Seç',
          icon: AppIcons.pin,
          trailing: Text(ref.watch(locationProvider), style: tt.label.copyWith(color: c.brandText)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PointMap(
                lat: _lat,
                lng: _lng,
                height: 300,
                interactive: true,
                onTap: (a, b) => setState(() {
                  _lat = a;
                  _lng = b;
                }),
              ),
              const SizedBox(height: 10),
              Text('Haritada tıklayarak işareti taşıyabilirsin. Tam adresin ilanda gösterilmez.', style: tt.caption.copyWith(color: c.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          title: 'İlan özeti',
          icon: AppIcons.clipboard,
          child: Column(
            children: [
              row('İlan tipi', _types[_type].$2),
              row('Başlık', _title.text),
              if (_type == 0) row('Özellikler', '$_breed • ${_gender == 0 ? 'Dişi' : 'Erkek'} • ${_age.text} yaşında • ${_kg.text} kg'),
              row('Fiyat', fmtTl(_priceValue ?? 0)),
              row('Fotoğraf', '${_photos.length} adet'),
              row('Açıklama', _desc.text),
            ],
          ),
        ),
      ],
    );
  }
}

/// Yatay adım göstergesi.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.labels, required this.current});

  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Expanded(
                child: AnimatedContainer(duration: ThMotion.slow, height: 2.5, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: i <= current ? c.brandText : c.border, borderRadius: ThRadius.brPill)),
              ),
            AnimatedContainer(
              duration: ThMotion.base,
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: i <= current ? c.brand : c.fill, shape: BoxShape.circle, border: Border.all(color: i <= current ? c.brand : c.border)),
              child: i < current ? Icon(AppIcons.check, size: 16, color: c.onBrand) : Text('${i + 1}', style: tt.label.copyWith(color: i <= current ? c.onBrand : c.textMuted)),
            ),
            if (!context.isMobile || i == current) ...[
              const SizedBox(width: 10),
              Text(labels[i], style: tt.label.copyWith(color: i <= current ? c.textStrong : c.textMuted)),
            ],
          ],
        ],
      ),
    );
  }
}

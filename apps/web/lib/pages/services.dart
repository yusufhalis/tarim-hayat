import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'markets.dart' show EmptyState;

/// Fotoğraflı üst bant.
class PhotoBand extends StatelessWidget {
  const PhotoBand({super.key, required this.image, required this.title, required this.text, this.actions = const <Widget>[], this.badge, this.height = 230, this.alignment = Alignment.center});

  final String image;
  final String title;
  final String text;
  final List<Widget> actions;
  final Widget? badge;
  final double height;

  /// Fotoğrafın kadraj noktası (özne kesilmesin diye).
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return ClipRRect(
      borderRadius: ThRadius.brXl,
      child: Stack(
        children: [
          Positioned.fill(child: AppImage(image, alignment: alignment)),
          const Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF206100A), Color(0xB306100A), Color(0x2606100A)], stops: [0, 0.5, 1]))),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
            child: Padding(
              padding: EdgeInsets.all(context.isMobile ? 22 : 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (badge != null) ...[badge!, const SizedBox(height: 12)],
                  Text(title, style: (context.isMobile ? tt.h2 : tt.displaySm.copyWith(fontSize: 38)).copyWith(color: Colors.white)),
                  const SizedBox(height: 8),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Text(text, style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.85)))),
                  if (actions.isNotEmpty) ...[const SizedBox(height: 20), Wrap(spacing: 10, runSpacing: 10, children: actions)],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

ButtonStyle bandPrimary() => FilledButton.styleFrom(backgroundColor: const Color(0xFF2BC47A), foregroundColor: const Color(0xFF06100A));
ButtonStyle bandOutline() => OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: 0.5)));

/// Çoban ve tarım işçisi ilanları.
class JobsPage extends StatefulWidget {
  const JobsPage({super.key});

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  int _tab = 1;
  final Set<String> _f = <String>{};

  @override
  Widget build(BuildContext context) {
    final want = const ['İş Arayan', 'İş Veren'][_tab];
    final items = listingsOf([ListingKind.job]).where((l) {
      if (!l.tags.contains(want)) {
        return false;
      }
      final all = '${l.attrs.values.join(' ')} ${l.specs.join(' ')} ${l.description}';
      return _f.every((f) => switch (f) { 'SSK' => all.contains('SSK'), 'Konaklama' => all.contains('Lojman') || all.contains('ile evi'), 'Aile evi' => all.contains('ile evi'), _ => all.contains('5 yıl') || all.contains('12 yıl') });
    }).toList();
    return PageBody(
      children: [
        PhotoBand(
          image: 'farm/shepherd_01.jpg',
          alignment: const Alignment(0, 0.62),
          title: 'Çoban İlanları',
          text: 'Sürü sahipleri ile deneyimli çobanları ve tarım işçilerini şeffaf koşullarla buluşturuyoruz.',
          actions: [
            FilledButton.icon(onPressed: () => context.go('/ilan-ver'), style: bandPrimary(), icon: const Icon(AppIcons.add, size: 16), label: const Text('Çoban Arıyorum')),
            OutlinedButton(onPressed: () => context.go('/ilan-ver'), style: bandOutline(), child: const Text('İş Arıyorum')),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PillTabs(labels: const ['İş Arayan', 'İş Veren'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            for (final f in _tab == 1 ? const ['SSK', 'Konaklama', 'Aile evi'] : const ['5 yıl ve üzeri deneyim']) ChoicePill(label: f, selected: _f.contains(f), onTap: () => setState(() => _f.contains(f) ? _f.remove(f) : _f.add(f))),
          ],
        ),
        const SizedBox(height: 22),
        if (items.isEmpty)
          const EmptyState(title: 'Bu koşullara uygun ilan yok', text: 'Filtrelerden birini kaldırmayı dene.', icon: AppIcons.shepherd)
        else
          ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final l in items) ListingRowCard(l)]),
        const SizedBox(height: 32),
        const ResponsiveGrid(
          minItemWidth: 280,
          maxColumns: 3,
          children: [
            Callout(title: 'Doğrulanmış işverenler', text: 'Kimlik ve ÇKS kaydı onaylı işletmeler rozetle gösterilir.', icon: AppIcons.verified),
            Callout(title: 'Referans sistemi', text: 'Önceki işverenler çobanın çalışmasını değerlendirebilir.', icon: AppIcons.star, tone: Tone.gold),
            Callout(title: 'Şeffaf koşullar', text: 'Maaş, sigorta, konaklama ve yemek ilanda açıkça yazar.', icon: AppIcons.clipboard, tone: Tone.sky),
          ],
        ),
      ],
    );
  }
}

/// Veteriner hizmetleri.
class VetPage extends StatefulWidget {
  const VetPage({super.key});

  @override
  State<VetPage> createState() => _VetPageState();
}

class _VetPageState extends State<VetPage> {
  int _tab = 0;
  int _slot = 1;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final items = listingsOf([ListingKind.vet]).where((l) => l.tags.contains(_tab == 0 ? 'Veteriner' : 'Hizmet')).toList();
    const services = <(IconData, String, String)>[
      (AppIcons.syringe, 'Toplu Aşılama', 'Sürüye yerinde'),
      (AppIcons.birth, '7/24 Acil Doğum', 'Güç doğum'),
      (AppIcons.herd, 'Ultrason', 'Gebelik kontrolü'),
      (AppIcons.breeding, 'Suni Tohumlama', 'Kayıtlı sperma'),
    ];
    final emergency = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFC8382F), Color(0xFF8E1F1B)]),
        borderRadius: ThRadius.brLg,
        boxShadow: c.shadowLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(AppIcons.firstAid, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text('Acil durum', style: tt.h3.copyWith(color: Colors.white))),
              const AppBadge('7/24', tone: Tone.neutral, solid: false),
            ],
          ),
          const SizedBox(height: 10),
          Text('Güç doğum, zehirlenme, ani çökme… En yakın nöbetçi hekim ortalama 40 dakikada yanında.', style: tt.body.copyWith(color: Colors.white.withValues(alpha: 0.9))),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => showToast(context, 'Bölgendeki nöbetçi hekimlere çağrı hazırlandı.', icon: AppIcons.phoneFill),
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF8E1F1B), minimumSize: const Size.fromHeight(50)),
            icon: const Icon(AppIcons.phoneFill, size: 18),
            label: const Text('Acil Hekim Çağır'),
          ),
        ],
      ),
    );
    final booking = Panel(
      title: 'Hızlı randevu',
      icon: AppIcons.calendar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const InitialsAvatar('Ayşe Demir', size: 44, verified: true),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Vet. Hek. Ayşe Demir', style: tt.label.copyWith(color: c.textStrong)), const Stars(4.9, count: 126)])),
            ],
          ),
          const SizedBox(height: 16),
          Text('26 Aralık Cumartesi', style: tt.label),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, s) in ['09:00', '10:30', '13:00', '14:30', '16:00'].indexed) ChoicePill(label: s, selected: i == _slot, onTap: () => setState(() => _slot = i)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => showToast(context, 'Randevu talebin hazırlandı.'), child: const Text('Randevu Al')),
        ],
      ),
    );
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(minItemWidth: 150, maxColumns: 4, gap: 14, children: [for (final (icon, l, s) in services) CategoryTile(icon: icon, label: l, subtitle: s, onTap: () => setState(() => _tab = 1))]),
        const SizedBox(height: 24),
        Align(alignment: Alignment.centerLeft, child: PillTabs(labels: const ['Veterinerler', 'Hizmetler'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
        const SizedBox(height: 18),
        for (final l in items) Padding(padding: const EdgeInsets.only(bottom: 14), child: ListingRowCard(l)),
        const SizedBox(height: 10),
        ListingMap(listingsOf([ListingKind.vet]), height: 340),
      ],
    );
    final side = Column(children: [emergency, const SizedBox(height: 16), booking]);
    return PageBody(
      children: [
        const PageHeader(title: 'Veteriner Hizmetleri', subtitle: 'Yakınındaki hekim ve klinikler, 7/24 acil saha desteği', icon: AppIcons.vet),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: main), const SizedBox(width: 22), SizedBox(width: 350, child: side)]) else ...[side, const SizedBox(height: 22), main],
      ],
    );
  }
}

/// Nakliye ağı.
class TransportPage extends StatefulWidget {
  const TransportPage({super.key});

  @override
  State<TransportPage> createState() => _TransportPageState();
}

class _TransportPageState extends State<TransportPage> {
  int _tab = 0;
  bool _empty = false;
  String _from = 'Erzurum';
  String _to = 'Konya';

  static const _km = <String, int>{'Erzurum-Konya': 1010, 'Erzurum-Ankara': 880, 'Erzurum-İzmir': 1460, 'Konya-Ankara': 260, 'Konya-İzmir': 550, 'Ankara-İzmir': 590, 'Erzurum-Kars': 205, 'Kars-Konya': 1210, 'Ankara-Kars': 1080, 'İzmir-Kars': 1660};

  int? get _dist => _km['$_from-$_to'] ?? _km['$_to-$_from'];

  Widget _pick(BuildContext context, String label, String value, ValueChanged<String> onChanged) => Expanded(
        child: DropdownButtonFormField<String>(
          key: ValueKey<String>('$label$value'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, prefixIcon: context.isMobile ? null : Icon(AppIcons.pin, size: 19, color: context.c.textMuted)),
          items: [for (final x in ['Erzurum', 'Kars', 'Konya', 'Ankara', 'İzmir']) DropdownMenuItem<String>(value: x, child: Text(x))],
          onChanged: (v) => onChanged(v ?? value),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final want = _tab == 0 ? 'Hayvan Nakli' : 'Ürün Nakli';
    final items = listingsOf([ListingKind.transport]).where((l) => l.tags.contains(want) && (!_empty || l.tags.contains('Boş Dönüş'))).toList();
    final dist = _dist;
    return PageBody(
      children: [
        const PhotoBand(image: 'transport/livestock_truck_03.jpg', title: 'Nakliye Ağı', text: 'Hayvan refahına uygun, belgeli araçlar. Güzergâhını seç, boş dönüş fırsatlarıyla daha uygun taşı.'),
        const SizedBox(height: 18),
        Panel(
          title: 'Güzergâh ara',
          icon: AppIcons.route,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _pick(context, 'Çıkış ili', _from, (v) => setState(() => _from = v)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: IconButton(
                      tooltip: 'Yer değiştir',
                      onPressed: () => setState(() {
                        final t = _from;
                        _from = _to;
                        _to = t;
                      }),
                      icon: const Icon(AppIcons.swap),
                    ),
                  ),
                  _pick(context, 'Varış ili', _to, (v) => setState(() => _to = v)),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brSm),
                child: dist == null
                    ? Text('Farklı iki il seç.', style: tt.body.copyWith(color: c.textSecondary))
                    : Wrap(
                        spacing: 28,
                        runSpacing: 12,
                        children: [
                          _kv(context, 'Yaklaşık mesafe', '${fmtInt(dist)} km'),
                          _kv(context, 'Tahmini süre', '${(dist / 70).ceil()} saat'),
                          _kv(context, 'Tahmini ücret', '${fmtTl(dist * 32)} – ${fmtTl(dist * 48)}'),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PillTabs(labels: const ['Hayvan Nakli', 'Ürün Nakli'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            ChoicePill(label: 'Boş dönüş fırsatları', icon: AppIcons.sparkle, selected: _empty, onTap: () => setState(() => _empty = !_empty)),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final l in items) ListingRowCard(l)]),
      ],
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(k, style: context.tt.caption.copyWith(color: context.c.textMuted)), Text(v, style: context.tt.title.copyWith(color: context.c.textStrong))],
      );
}

import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../app/shell.dart';
import '../data/data.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

const _heroDark = Color(0xFF06100A);

/// Kurumsal tanıtım ve karşılama sayfası.
class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _scroll = ScrollController();
  bool _solid = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final s = _scroll.offset > 40;
      if (s != _solid) {
        setState(() => _solid = s);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.c.bg,
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scroll,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Hero(),
                _PriceTicker(),
                _Stats(),
                _Modules(),
                _FeaturedSection(),
                _HerdShowcase(),
                _EscrowSteps(),
                _Audiences(),
                _MobileApp(),
                _Cta(),
                _Footer(),
              ],
            ),
          ),
          Positioned(left: 0, right: 0, top: 0, child: _LandingHeader(solid: _solid)),
        ],
      ),
    );
  }
}

/// Ortalanmış, en fazla 1240 px genişliğinde bölüm.
class _Section extends StatelessWidget {
  const _Section({required this.child, this.vertical = 88, this.color});

  final Widget child;
  final double vertical;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final v = context.isMobile ? vertical * 0.62 : vertical;
    return ColoredBox(
      color: color ?? Colors.transparent,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: v, horizontal: context.gutter),
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: ThBreakpoints.contentMax), child: SizedBox(width: double.infinity, child: child)),
        ),
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.solid});

  final bool solid;

  static const _links = <(String, String)>[
    ('Hayvan Pazarı', '/ilanlar/hayvan'),
    ('Makine', '/makine-pazari'),
    ('Çoban İlanları', '/coban-ilanlari'),
    ('Veteriner', '/veteriner-hizmetleri'),
    ('Sürü Yönetimi', '/suru-yonetimi'),
    ('Piyasa', '/piyasa-raporlari'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = solid ? c.text : Colors.white;
    return AnimatedContainer(
      duration: ThMotion.base,
      height: 76,
      decoration: BoxDecoration(
        color: solid ? c.surface.withValues(alpha: 0.97) : Colors.transparent,
        border: Border(bottom: BorderSide(color: solid ? c.border : Colors.transparent)),
        boxShadow: solid ? c.shadowMd : null,
      ),
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: ThBreakpoints.contentMax),
          child: Row(
            children: [
              TarimLogo(height: context.isMobile ? 32 : 40, color: solid ? null : Colors.white),
              if (context.isDesktop) ...[
                const SizedBox(width: 36),
                for (final (label, path) in _links)
                  TextButton(
                    onPressed: () => context.go(path),
                    style: TextButton.styleFrom(foregroundColor: fg.withValues(alpha: 0.88), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    child: Text(label),
                  ),
              ],
              const Spacer(),
              ThemeToggle(color: fg),
              if (!context.isMobile) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: () => context.go('/giris'),
                  style: TextButton.styleFrom(foregroundColor: fg),
                  child: const Text('Giriş Yap'),
                ),
              ],
              const SizedBox(width: 8),
              FilledButton(onPressed: () => context.go('/kayit'), child: Text(context.isMobile ? 'Kayıt Ol' : 'Hesap Oluştur')),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Kahraman alanı
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final desktop = context.isDesktop;
    final minH = desktop ? math.max(760.0, math.min(context.screenHeight, 920.0)) : 0.0;
    final tt = context.tt;
    final headline = desktop ? tt.display.copyWith(fontSize: 62, height: 1.06) : tt.displaySm.copyWith(fontSize: context.isMobile ? 36 : 50, height: 1.1);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: ThRadius.brPill,
              border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(AppIcons.leaf, size: 16, color: Color(0xFF7CF0AE)),
                const SizedBox(width: 8),
                Flexible(child: Text('Üreticiden alıcıya, aracısız ve güvenli', style: tt.labelSm.copyWith(color: Colors.white))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Reveal(delay: 90, child: Text('Hayvancılık ve Tarımın', style: headline.copyWith(color: Colors.white))),
        Reveal(
          delay: 170,
          child: GradientText('Dijital Buluşma Noktası', style: headline, colors: const [Color(0xFF5BE89B), Color(0xFFD9E77A), Color(0xFFF4C95D)]),
        ),
        const SizedBox(height: 20),
        Reveal(
          delay: 250,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(
              'Hayvanını sat, yemini bul, çobanını ve veterinerini seç, sürünü tek ekrandan yönet. '
              'Çiftliğin ihtiyacı olan her şey tek çatı altında.',
              style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.84), height: 1.55),
            ),
          ),
        ),
        const SizedBox(height: 30),
        const Reveal(delay: 330, child: _HeroSearch()),
      ],
    );

    return Container(
      constraints: BoxConstraints(minHeight: minH),
      color: _heroDark,
      child: Stack(
        children: [
          const Positioned.fill(child: ClipRect(child: KenBurns(child: AppImage(Img.heroSunrise)))),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xF006100A), Color(0xBF06100A), Color(0x4006100A), Color(0x2006100A)],
                  stops: [0, 0.38, 0.74, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [const Color(0x9906100A), const Color(0x0006100A), const Color(0x0006100A), context.isDark ? context.c.bg : const Color(0xCC06100A)],
                  stops: const [0, 0.22, 0.80, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(context.gutter, desktop ? 128 : 116, context.gutter, desktop ? 72 : 56),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: ThBreakpoints.contentMax),
                child: desktop
                    ? Row(
                        children: [
                          Expanded(flex: 13, child: copy),
                          const SizedBox(width: 32),
                          const Expanded(flex: 8, child: _HeroCards()),
                        ],
                      )
                    : copy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSearch extends StatefulWidget {
  const _HeroSearch();

  @override
  State<_HeroSearch> createState() => _HeroSearchState();
}

class _HeroSearchState extends State<_HeroSearch> {
  static const _tabs = <(String, IconData, String)>[
    ('Hayvan', AppIcons.cow, '/ilanlar/hayvan'),
    ('Makine', AppIcons.tractor, '/makine-pazari'),
    ('Yem', AppIcons.feed, '/yem-ve-urunler'),
    ('Çoban', AppIcons.shepherd, '/coban-ilanlari'),
    ('Veteriner', AppIcons.vet, '/veteriner-hizmetleri'),
    ('Nakliye', AppIcons.truck, '/nakliye-agi'),
  ];
  static const _hints = <String>['Irk, tür veya şehir: Simental düve', 'Marka veya tür: traktör, römork', 'Süt yemi, arpa, yonca balyası', 'Çoban, sağımcı, tarım işçisi', 'Aşı, doğum, ultrason, klinik', 'Güzergâh veya araç tipi'];

  int _tab = 0;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _go() {
    final path = _tabs[_tab].$3;
    final q = _q.text.trim();
    context.go(q.isEmpty || _tab != 0 ? path : '$path?q=${Uri.encodeQueryComponent(q)}');
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final mobile = context.isMobile;
    final field = TextField(
      controller: _q,
      onSubmitted: (_) => _go(),
      style: tt.body.copyWith(color: Colors.white),
      cursorColor: const Color(0xFF5BE89B),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.10),
        hintText: _hints[_tab],
        hintStyle: tt.body.copyWith(color: Colors.white.withValues(alpha: 0.60)),
        prefixIcon: const Icon(AppIcons.search, size: 20, color: Colors.white70),
        enabledBorder: OutlineInputBorder(borderRadius: ThRadius.brMd, borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
        focusedBorder: const OutlineInputBorder(borderRadius: ThRadius.brMd, borderSide: BorderSide(color: Color(0xFF5BE89B), width: 1.6)),
      ),
    );
    final button = FilledButton.icon(
      onPressed: _go,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF2BC47A),
        foregroundColor: _heroDark,
        minimumSize: const Size(132, 54),
        shape: const RoundedRectangleBorder(borderRadius: ThRadius.brMd),
      ),
      icon: const Icon(AppIcons.search, size: 18),
      label: const Text('İlan Ara'),
    );
    return Container(
      constraints: const BoxConstraints(maxWidth: 680),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xCC0B1710),
        borderRadius: ThRadius.brLg,
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = i),
                        child: AnimatedContainer(
                          duration: ThMotion.fast,
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                          decoration: BoxDecoration(
                            color: i == _tab ? const Color(0xFF2BC47A) : Colors.white.withValues(alpha: 0.07),
                            borderRadius: ThRadius.brPill,
                          ),
                          child: Row(
                            children: [
                              Icon(_tabs[i].$2, size: 17, color: i == _tab ? _heroDark : Colors.white),
                              const SizedBox(width: 6),
                              Text(_tabs[i].$1, style: tt.label.copyWith(color: i == _tab ? _heroDark : Colors.white, fontSize: 13.5)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (mobile) ...[field, const SizedBox(height: 10), button] else Row(children: [Expanded(child: field), const SizedBox(width: 10), button]),
        ],
      ),
    );
  }
}

class _HeroCards extends StatelessWidget {
  const _HeroCards();

  @override
  Widget build(BuildContext context) {
    final a = listingById('satilik-simental-duve-erzurum-oltu-10482')!;
    final b = listingById('kuzulu-koyun-20-bas-sivas-zara-10562')!;
    return SizedBox(
      height: 560,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(right: 0, top: 0, child: Reveal(delay: 420, dy: 40, child: FloatDrift(child: _GlassListing(a, width: 296)))),
          Positioned(left: 0, bottom: 16, child: Reveal(delay: 560, dy: 40, child: FloatDrift(phase: 0.45, child: _GlassListing(b, width: 238)))),
          const Positioned(right: 0, bottom: 34, child: Reveal(delay: 820, dy: 30, child: FloatDrift(phase: 0.2, amplitude: 6, child: _MilkChip()))),
          Positioned(
            right: 0,
            top: 318,
            child: Reveal(
              delay: 700,
              dy: 30,
              child: FloatDrift(
                phase: 0.75,
                amplitude: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xF20F1C14),
                    borderRadius: ThRadius.brMd,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                    boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 14))],
                  ),
                  child: Row(
                    children: [
                      const Icon(AppIcons.trustFill, color: Color(0xFF5BE89B), size: 26),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Emanet ödeme', style: context.tt.label.copyWith(color: Colors.white)),
                          Text('Teslim alınca para aktarılır', style: context.tt.caption.copyWith(color: Colors.white70)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kahraman alanındaki küçük süt verimi kartı.
class _MilkChip extends StatelessWidget {
  const _MilkChip();

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Container(
      width: 206,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xF20F1C14),
        borderRadius: ThRadius.brMd,
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.dairy, size: 17, color: Color(0xFF7DB7FF)),
              const SizedBox(width: 7),
              Expanded(child: Text('Bugünkü süt', style: tt.caption.copyWith(color: Colors.white70))),
              Text('+%4,2', style: tt.caption.copyWith(color: const Color(0xFF5BE89B), fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 6),
          Text('712 litre', style: tt.h3.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          const Sparkline(milkYield30, width: 174, height: 38, color: Color(0xFF5BE89B)),
        ],
      ),
    );
  }
}

class _GlassListing extends StatelessWidget {
  const _GlassListing(this.listing, {required this.width});

  final Listing listing;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => context.go('/ilan/${listing.id}'),
        child: Container(
          width: width,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xF20F1C14),
            borderRadius: ThRadius.brLg,
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 44, offset: Offset(0, 22))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: width * 0.62,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingVisual(listing),
                    const Positioned(left: 10, top: 10, child: Row(children: [AppBadge('Öne Çıkan', tone: Tone.gold, icon: AppIcons.crown, solid: true)])),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: Colors.white)),
                    const SizedBox(height: 3),
                    Text(listing.specs.join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: Colors.white70)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: Text(listing.priceLabel, maxLines: 1, style: tt.price.copyWith(color: const Color(0xFF5BE89B), fontSize: 17))),
                        const Icon(AppIcons.pin, size: 14, color: Colors.white60),
                        const SizedBox(width: 3),
                        Text(listing.city, style: tt.caption.copyWith(color: Colors.white60)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Fiyat bandı
class _PriceTicker extends StatelessWidget {
  const _PriceTicker();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.symmetric(horizontal: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          if (!context.isMobile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              height: 58,
              decoration: BoxDecoration(border: Border(right: BorderSide(color: c.border))),
              child: Row(
                children: [
                  Icon(AppIcons.marketFill, size: 18, color: c.brandText),
                  const SizedBox(width: 8),
                  Text('Piyasa Endeksi', style: context.tt.label),
                  const SizedBox(width: 10),
                  const SampleNote(),
                ],
              ),
            ),
          Expanded(
            child: Ticker2(
              itemWidth: 262,
              height: 58,
              children: [
                for (final m in marketPrices)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(m.name, style: context.tt.bodySm.copyWith(color: c.textSecondary)),
                      const SizedBox(width: 8),
                      Text('${priceText(m.price)} ${m.unit.split('/').first}', style: context.tt.label.copyWith(color: c.textStrong)),
                      const SizedBox(width: 8),
                      Icon(m.change >= 0 ? AppIcons.trendUp : AppIcons.trendDown, size: 14, color: m.change >= 0 ? c.success : c.danger),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 512.5 → "512,50"; 9480 → "9.480".
String priceText(double v) {
  if (v >= 1000 || v == v.roundToDouble()) {
    return fmtInt(v);
  }
  return v.toStringAsFixed(2).replaceAll('.', ',');
}

// ───────────────────────────────────────────────────────────── Rakamlar
class _Stats extends StatelessWidget {
  const _Stats();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget stat(double v, String prefix, String suffix, String label, IconData icon) => Column(
          children: [
            Icon(icon, color: c.brandText, size: 26),
            const SizedBox(height: 10),
            CountUp(v, suffix: suffix, format: (x) => '$prefix${x.round()}', style: tt.displaySm.copyWith(color: c.textStrong, fontSize: context.isMobile ? 34 : 46)),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: tt.body.copyWith(color: c.textSecondary)),
          ],
        );
    return _Section(
      vertical: 64,
      child: ScrollReveal(
        child: ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          gap: 24,
          children: [
            stat(81, '', ' il', 'Türkiye geneli kapsam', AppIcons.map),
            stat(18, '', ' modül', 'Pazardan sürü takibine', AppIcons.all),
            stat(7, '', ' rol', 'Üreticiden nakliyeciye', AppIcons.users),
            stat(24, '7/', '', 'Acil veteriner erişimi', AppIcons.firstAid),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Modüller
class _Modules extends StatelessWidget {
  const _Modules();

  @override
  Widget build(BuildContext context) {
    final desktop = context.isDesktop;
    final cards = <_PhotoModule>[
      const _PhotoModule(title: 'Hayvan Alım-Satım', text: 'Büyükbaş, küçükbaş, damızlık, kurbanlık… Irk, yaş, ağırlık ve konuma göre filtrele, yan yana karşılaştır.', image: 'cattle/simental_05.jpg', icon: AppIcons.cow, path: '/ilanlar/hayvan', big: true),
      const _PhotoModule(title: 'Tarım Makineleri', text: 'Satılık ve operatörlü kiralık traktör, biçerdöver, römork.', image: 'machinery/tractor_field_01.jpg', icon: AppIcons.tractor, path: '/makine-pazari'),
      const _PhotoModule(title: 'Yem ve Ürünler', text: 'Fabrikadan ve üreticiden toptan, perakende.', image: 'feed/hay_bales_01.jpg', icon: AppIcons.feed, path: '/yem-ve-urunler'),
      const _PhotoModule(title: 'Çoban İlanları', text: 'Şeffaf maaş, doğrulanmış işveren, referanslı çoban.', image: 'farm/shepherd_03.jpg', icon: AppIcons.shepherd, path: '/coban-ilanlari'),
      const _PhotoModule(title: 'Veteriner Hizmetleri', text: 'En yakın hekime dakikalar içinde ulaş.', image: 'vet/cattle_exam_01.jpg', icon: AppIcons.vet, path: '/veteriner-hizmetleri'),
      const _PhotoModule(title: 'Nakliye Ağı', text: 'Belgeli araçlar, güzergâh arama, boş dönüş fırsatları.', image: 'transport/livestock_truck_01.jpg', icon: AppIcons.truck, path: '/nakliye-agi'),
      const _PhotoModule(title: 'Eğitim Akademisi', text: 'Sürü besleme, buzağı bakımı, dijital çiftçilik.', image: 'education/tablet_field_01.jpg', icon: AppIcons.education, path: '/egitim-danismanlik'),
    ];
    return _Section(
      vertical: 40,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScrollReveal(
            child: SectionHeader('Çiftliğin tüm işleri, tek platformda', overline: 'PAZARYERİ VE HİZMETLER', subtitle: 'İlan vermekten nakliyeye, veterinerden finansmana kadar her adım birbirine bağlı çalışır.', center: true),
          ),
          const SizedBox(height: 14),
          if (desktop) ...[
            SizedBox(
              height: 480,
              child: Row(
                children: [
                  Expanded(flex: 6, child: ScrollReveal(child: cards[0])),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        Expanded(child: ScrollReveal(delay: const Duration(milliseconds: 90), child: cards[1])),
                        const SizedBox(height: 18),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: ScrollReveal(delay: const Duration(milliseconds: 150), child: cards[2])),
                              const SizedBox(width: 18),
                              Expanded(child: ScrollReveal(delay: const Duration(milliseconds: 210), child: cards[3])),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 250,
              child: Row(
                children: [
                  for (var i = 4; i < 7; i++) ...[
                    if (i > 4) const SizedBox(width: 18),
                    Expanded(child: ScrollReveal(delay: Duration(milliseconds: 80 * (i - 4)), child: cards[i])),
                  ],
                ],
              ),
            ),
          ] else
            ResponsiveGrid(
              minItemWidth: 300,
              maxColumns: 2,
              children: [for (final card in cards) SizedBox(height: card.big ? 270 : 230, child: card)],
            ),
        ],
      ),
    );
  }
}

class _PhotoModule extends StatefulWidget {
  const _PhotoModule({required this.title, required this.text, required this.image, required this.icon, required this.path, this.big = false});

  final String title;
  final String text;
  final String image;
  final IconData icon;
  final String path;
  final bool big;

  @override
  State<_PhotoModule> createState() => _PhotoModuleState();
}

class _PhotoModuleState extends State<_PhotoModule> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => context.go(widget.path),
        child: AnimatedContainer(
          duration: ThMotion.base,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _heroDark,
            borderRadius: ThRadius.brXl,
            boxShadow: _hover ? c.shadowXl : c.shadowMd,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: ThRadius.brXl,
            border: Border.all(color: _hover ? const Color(0xFF5BE89B).withValues(alpha: 0.7) : Colors.white.withValues(alpha: context.isDark ? 0.10 : 0)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(duration: const Duration(milliseconds: 700), curve: Curves.easeOutCubic, scale: _hover ? 1.07 : 1.0, child: AppImage(widget.image)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x1A06100A), Color(0x5906100A), Color(0xF206100A)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(widget.big ? 30 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: widget.big ? 54 : 42,
                          height: widget.big ? 54 : 42,
                          decoration: BoxDecoration(color: const Color(0xE62BC47A), borderRadius: BorderRadius.circular(widget.big ? 16 : 12)),
                          child: Icon(widget.icon, color: _heroDark, size: widget.big ? 28 : 22),
                        ),
                        const Spacer(),
                        AnimatedOpacity(
                          duration: ThMotion.base,
                          opacity: _hover ? 1 : 0.55,
                          child: const Icon(AppIcons.arrowUpRight, color: Colors.white, size: 22),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: (widget.big ? tt.h1 : tt.h3).copyWith(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(
                      widget.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: (widget.big ? tt.bodyLg : tt.bodySm).copyWith(color: Colors.white.withValues(alpha: 0.82)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedSection extends StatelessWidget {
  const _FeaturedSection();

  @override
  Widget build(BuildContext context) {
    final items = featuredListings.take(4).toList();
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScrollReveal(
            child: SectionHeader('Öne çıkan ilanlar', overline: 'VİTRİN', subtitle: 'Hayvandan traktöre, bugün yayında olanlardan seçmeler.', actionLabel: 'Tümünü Gör', onAction: () => context.go('/ilanlar/hayvan')),
          ),
          ResponsiveGrid(
            minItemWidth: 260,
            maxColumns: 4,
            children: [for (var i = 0; i < items.length; i++) ScrollReveal(delay: Duration(milliseconds: 80 * i), child: ListingCard(items[i]))],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Sürü yönetimi tanıtımı
class _HerdShowcase extends StatelessWidget {
  const _HerdShowcase();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget bullet(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: ThRadius.brSm, border: Border.all(color: Colors.white.withValues(alpha: 0.10))),
                child: Icon(icon, size: 21, color: const Color(0xFF5BE89B)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tt.title.copyWith(color: c.onDeep)),
                    const SizedBox(height: 2),
                    Text(text, style: tt.bodySm.copyWith(color: c.onDeepSecondary)),
                  ],
                ),
              ),
            ],
          ),
        );

    final copy = ScrollReveal(
      dx: -24,
      dy: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AKILLI ÇİFTLİK', style: tt.overline.copyWith(color: const Color(0xFF5BE89B))),
          const SizedBox(height: 10),
          Text('Defteri kapat,\nsürünü ekrandan yönet', style: (context.isMobile ? tt.h2 : tt.displaySm.copyWith(fontSize: 40)).copyWith(color: c.onDeep)),
          const SizedBox(height: 14),
          Text('Her hayvanın küpe numarasıyla dijital kaydı: aşı, doğum, süt verimi, soy ve gider bilgisi tek yerde.', style: tt.bodyLg.copyWith(color: c.onDeepSecondary)),
          const SizedBox(height: 26),
          bullet(AppIcons.syringe, 'Aşı takvimi ve hatırlatmalar', 'Yaklaşan aşıları kaçırma, toplu kayıt gir.'),
          bullet(AppIcons.market, 'Süt verimi ve kârlılık grafikleri', 'Hayvan bazında verim eğrisi, aylık gelir-gider.'),
          bullet(AppIcons.tree, 'Soy ağacı', 'Damızlık değerini belgele, ilanına tek tıkla ekle.'),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: () => context.go('/suru-yonetimi'), icon: const Icon(AppIcons.herd, size: 18), label: const Text('Sürü Yönetimini İncele')),
        ],
      ),
    );

    final frame = ScrollReveal(
      dx: 24,
      dy: 0,
      child: Theme(data: ThTheme.dark(), child: const _HerdFrame()),
    );

    return DecoratedBox(
      decoration: BoxDecoration(color: c.bgDeep),
      child: Stack(
        children: [
          const Positioned.fill(child: GlowField()),
          _Section(
            child: context.isDesktop
                ? Row(children: [Expanded(flex: 5, child: copy), const SizedBox(width: 56), Expanded(flex: 7, child: frame)])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 36), frame]),
          ),
        ],
      ),
    );
  }
}

class _HerdFrame extends StatelessWidget {
  const _HerdFrame();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget dot(Color col) => Container(width: 10, height: 10, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: col, shape: BoxShape.circle));
    Widget kpi(String v, String l, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: ThRadius.brSm, border: Border.all(color: c.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: c.brandText),
                const SizedBox(height: 8),
                Text(v, maxLines: 1, style: tt.h3.copyWith(color: c.textStrong)),
                Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: ThRadius.brLg,
        border: Border.all(color: c.borderStrong),
        boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 60, offset: Offset(0, 30))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            color: c.bg,
            child: Row(
              children: [
                dot(const Color(0xFFEF6B5E)),
                dot(const Color(0xFFF1BD4F)),
                dot(const Color(0xFF5EC96A)),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brPill),
                    child: Text('tarimhayat / suru-yonetimi', maxLines: 1, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [kpi('42', 'Toplam hayvan', AppIcons.cow), const SizedBox(width: 10), kpi('712 lt', 'Bugünkü süt', AppIcons.dairy), const SizedBox(width: 10), kpi('3', 'Yaklaşan aşı', AppIcons.syringe)]),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: ThRadius.brSm, border: Border.all(color: c.border)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Süt verimi — son 30 gün', style: tt.label.copyWith(color: c.textStrong))),
                          const DeltaBadge(4.2),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const LineAreaChart(values: milkYield30, height: 190),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final a in herdAnimals.take(3))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Icon(AppIcons.tag, size: 15, color: c.textMuted),
                        const SizedBox(width: 8),
                        Expanded(flex: 3, child: Text(a.tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.numeric.copyWith(fontSize: 12.5, color: c.textSecondary))),
                        Expanded(flex: 2, child: Text(a.name, maxLines: 1, style: tt.label.copyWith(color: c.text))),
                        Expanded(flex: 2, child: Text(a.breed, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary))),
                        AppBadge(a.status, tone: a.status == 'Gebe' ? Tone.gold : Tone.success),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Emanet adımları
class _EscrowSteps extends StatelessWidget {
  const _EscrowSteps();

  static const _steps = <(IconData, String, String)>[
    (AppIcons.handshake, 'Anlaş', 'Mesajlaş, teklif ver, fiyatta anlaş.'),
    (AppIcons.wallet, 'Ödemeyi havuza yatır', 'Tutar emanet hesabında güvende bekler.'),
    (AppIcons.truck, 'Teslim al ve onayla', 'Hayvanı veya ürünü yerinde kontrol et.'),
    (AppIcons.checkCircle, 'Para satıcıya aktarılır', 'Onayın gelmeden ödeme yapılmaz.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScrollReveal(
            child: SectionHeader('Güvenli ticaret, güçlü tarım', overline: 'GÜVEN SİSTEMİ', subtitle: 'Yüksek tutarlı alım-satımda iki tarafı da koruyan emanet ödeme akışı.', center: true),
          ),
          const SizedBox(height: 22),
          ResponsiveGrid(
            minItemWidth: 230,
            maxColumns: 4,
            children: [
              for (var i = 0; i < _steps.length; i++)
                ScrollReveal(
                  delay: Duration(milliseconds: 90 * i),
                  child: Panel(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.brandSoftBorder)),
                              child: Icon(_steps[i].$1, color: c.brandText, size: 24),
                            ),
                            const Spacer(),
                            Text('${i + 1}', style: tt.displaySm.copyWith(color: c.border, height: 1)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(_steps[i].$2, style: tt.title.copyWith(color: c.textStrong)),
                        const SizedBox(height: 6),
                        SizedBox(height: 42, child: Text(_steps[i].$3, maxLines: 2, style: tt.bodySm.copyWith(color: c.textSecondary))),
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
}

// ───────────────────────────────────────────────────────────── Kimler için
class _Audiences extends StatelessWidget {
  const _Audiences();

  static const _roles = <(IconData, String, String)>[
    (AppIcons.barn, 'Üretici / Çiftçi', 'Kolay ilan yönetimi, aşı ve gider tabloları, ücretsiz eğitim.'),
    (AppIcons.buildings, 'Çiftlik ve Kooperatif', 'Toplu Excel/CSV aktarımı, çoklu sürü ve finansal raporlar.'),
    (AppIcons.handCoins, 'Alıcı / Tüccar / Kasap', 'Harita tabanlı filtreleme ve yan yana ilan karşılaştırma.'),
    (AppIcons.shepherd, 'Çoban ve Tarım İşçisi', 'Doğrulanmış işverenler, şeffaf maaş, tek tıkla başvuru.'),
    (AppIcons.vet, 'Veteriner ve Klinik', 'Bölgesel hizmet vitrini, dijital muayene ve aşı kaydı.'),
    (AppIcons.truck, 'Nakliyeci', 'Güzergâha göre yük eşleştirme, boş dönüşe son.'),
    (AppIcons.tractor, 'Makine ve Yem Bayisi', 'Kurumsal mağaza sayfası ve toplu teklif yönetimi.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return _Section(
      color: c.bgAlt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScrollReveal(child: SectionHeader('Tarımın her paydaşı için', overline: 'KİMLER İÇİN?', center: true)),
          const SizedBox(height: 14),
          ResponsiveGrid(
            minItemWidth: 270,
            maxColumns: 4,
            children: [
              for (var i = 0; i < _roles.length; i++)
                ScrollReveal(
                  delay: Duration(milliseconds: 60 * (i % 4)),
                  child: HoverCard(
                    onTap: () => context.go('/kayit'),
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      height: 142,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_roles[i].$1, color: c.brandText, size: 30),
                          const SizedBox(height: 14),
                          Text(_roles[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                          const SizedBox(height: 6),
                          Text(_roles[i].$3, maxLines: 3, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ScrollReveal(
                delay: const Duration(milliseconds: 180),
                child: HoverCard(
                  onTap: () => context.go('/kayit'),
                  color: c.brand,
                  borderColor: c.brand,
                  glow: true,
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    height: 142,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(AppIcons.plant, color: c.onBrand, size: 30),
                        const Spacer(),
                        Text('Sen de katıl', style: tt.h3.copyWith(color: c.onBrand)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text('Rolünü seç, başla', style: tt.body.copyWith(color: c.onBrand.withValues(alpha: 0.85))),
                            const SizedBox(width: 6),
                            Icon(AppIcons.arrowRight, color: c.onBrand, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Mobil uygulama
class _MobileApp extends StatelessWidget {
  const _MobileApp();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    Widget store(IconData icon, String top, String name) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brMd, border: Border.all(color: c.borderStrong)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 28, color: c.textStrong),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(top, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11)), Text(name, style: tt.title.copyWith(color: c.textStrong, fontSize: 16))],
              ),
            ],
          ),
        );
    final copy = ScrollReveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MOBİL UYGULAMA', style: tt.overline),
          const SizedBox(height: 10),
          Text('Tarlada, ahırda,\nyaylada cebinde', style: context.isMobile ? tt.h2 : tt.displaySm.copyWith(fontSize: 42)),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Text('Web ve mobil aynı hesapla, aynı tasarımla çalışır. Masaüstünde başladığın ilanı telefonundan tamamla, bildirimleri anında al.', style: tt.bodyLg.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(height: 26),
          Wrap(spacing: 12, runSpacing: 12, children: [store(AppIcons.apple, 'Yakında', 'App Store'), store(AppIcons.android, 'Yakında', 'Google Play')]),
        ],
      ),
    );
    final phones = SizedBox(
      height: 560,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 440,
            height: 440,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c.brandText.withValues(alpha: 0.24), c.brandText.withValues(alpha: 0)])),
          ),
          if (!context.isMobile)
            Transform.translate(
              offset: const Offset(118, 26),
              child: Transform.rotate(angle: 0.10, child: PhoneFrame(height: 470, child: Theme(data: ThTheme.light(), child: const _PhoneListing()))),
            ),
          Transform.translate(
            offset: Offset(context.isMobile ? 0 : -86, 0),
            child: Transform.rotate(angle: context.isMobile ? 0 : -0.06, child: PhoneFrame(height: 540, child: Theme(data: ThTheme.dark(), child: const _PhoneHome()))),
          ),
        ],
      ),
    );
    return _Section(
      child: context.isDesktop
          ? Row(children: [Expanded(child: copy), const SizedBox(width: 40), Expanded(child: ScrollReveal(delay: const Duration(milliseconds: 120), child: phones))])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 30), phones]),
    );
  }
}

/// Telefon çerçevesi; içerik 390×844 olarak çizilip ölçeklenir.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child, this.height = 560});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scale = height / 868;
    return SizedBox(
      width: 414 * scale,
      height: height,
      child: FittedBox(
        child: Container(
          width: 414,
          height: 868,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0D0B),
            borderRadius: BorderRadius.circular(58),
            border: Border.all(color: const Color(0xFF39443D), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 60, offset: Offset(0, 34))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(46),
            child: Stack(
              children: [
                Positioned.fill(child: MediaQuery(data: const MediaQueryData(size: Size(390, 844)), child: child)),
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(margin: const EdgeInsets.only(top: 11), width: 104, height: 29, decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhoneHome extends StatelessWidget {
  const _PhoneHome();

  static const _cats = <(IconData, String)>[
    (AppIcons.cow, 'Hayvan'),
    (AppIcons.shepherd, 'Çoban'),
    (AppIcons.vet, 'Veteriner'),
    (AppIcons.truck, 'Nakliye'),
    (AppIcons.tractor, 'Makine'),
    (AppIcons.feed, 'Yem'),
    (AppIcons.rental, 'Kiralama'),
    (AppIcons.all, 'Diğer'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return ColoredBox(
      color: c.bg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 58, 18, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [const TarimLogo(height: 34), const Spacer(), Icon(AppIcons.sun, color: c.textSecondary), const SizedBox(width: 14), Icon(AppIcons.bell, color: c.textSecondary)]),
            const SizedBox(height: 16),
            Row(children: [Icon(AppIcons.pinFill, size: 18, color: c.brandText), const SizedBox(width: 6), Text('Erzurum / Oltu', style: tt.label.copyWith(color: c.text)), const SizedBox(width: 4), Icon(AppIcons.down, size: 14, color: c.textMuted)]),
            const SizedBox(height: 12),
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brMd, border: Border.all(color: c.border)),
              child: Row(children: [Icon(AppIcons.search, size: 19, color: c.textMuted), const SizedBox(width: 10), Expanded(child: Text('İlan, ürün, hizmet ara...', style: tt.body.copyWith(color: c.textMuted)))]),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: ThRadius.brMd,
              child: SizedBox(
                height: 150,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const AppImage(Img.greenHerd),
                    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xE606100A), Color(0x1A06100A)]))),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Hayvan\nAlım-Satımı', style: tt.h3.copyWith(color: Colors.white)),
                          const SizedBox(height: 10),
                          Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7), decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill), child: Text('İlanları Gör', style: tt.labelSm.copyWith(color: c.onBrand))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (var r = 0; r < 2; r++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    for (var i = r * 4; i < r * 4 + 4; i++)
                      Expanded(
                        child: Column(
                          children: [
                            Container(width: 56, height: 56, decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.brandSoftBorder)), child: Icon(_cats[i].$1, color: c.brandText, size: 27)),
                            const SizedBox(height: 6),
                            Text(_cats[i].$2, style: tt.caption.copyWith(color: c.text)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Row(children: [Expanded(child: Text('Öne Çıkan İlanlar', style: tt.title)), Text('Tümünü Gör', style: tt.labelSm.copyWith(color: c.brandText))]),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final l in [listingById('holstein-sut-inegi-konya-eregli-10511')!, listingById('satilik-akkaraman-koc-erzurum-pasinler-10533')!]) ...[
                  Expanded(
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brMd, border: Border.all(color: c.border)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: 104, child: AppImage(l.image!)),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label), const SizedBox(height: 4), Text(l.priceLabel, maxLines: 1, style: tt.price.copyWith(fontSize: 15, color: c.brandText))],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (l.kind == ListingKind.animal && l.id.startsWith('holstein')) const SizedBox(width: 12),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneListing extends StatelessWidget {
  const _PhoneListing();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final l = listingById('satilik-simental-duve-erzurum-oltu-10482')!;
    Widget tile(IconData icon, String t) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm),
            child: Column(children: [Icon(icon, color: c.brandText, size: 24), const SizedBox(height: 6), Text(t, style: tt.caption.copyWith(color: c.text))]),
          ),
        );
    return ColoredBox(
      color: c.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 330, child: AppImage(l.image!)),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.priceLabel, style: tt.priceLg.copyWith(color: c.brandText)),
                const SizedBox(height: 4),
                Text(l.title, style: tt.h3),
                const SizedBox(height: 6),
                IconLabel(AppIcons.pin, l.location),
                const SizedBox(height: 16),
                Row(children: [tile(AppIcons.calendar, '2 yaşında'), tile(AppIcons.scales, '450 kg'), tile(AppIcons.breeding, 'Simental'), tile(AppIcons.female, 'Dişi')]),
                const SizedBox(height: 18),
                Text('Açıklama', style: tt.title),
                const SizedBox(height: 6),
                Text(l.description, maxLines: 4, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 18),
                Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brMd), child: Text('Mesaj Gönder', style: tt.label.copyWith(color: c.onBrand))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Çağrı ve alt bilgi
class _Cta extends StatelessWidget {
  const _Cta();

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return _Section(
      vertical: 48,
      child: ScrollReveal(
        child: ClipRRect(
          borderRadius: ThRadius.brXxl,
          child: Stack(
            children: [
              const Positioned.fill(child: AppImage(Img.wheatSunset)),
              const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xEB06100A), Color(0x8006100A)])))),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.isMobile ? 24 : 64, vertical: context.isMobile ? 44 : 76),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tarım, hayvancılık, gelecek...', style: tt.label.copyWith(color: const Color(0xFFF4C95D))),
                    const SizedBox(height: 10),
                    Text('İlk ilanını 2 dakikada ver', style: (context.isMobile ? tt.h1 : tt.displaySm).copyWith(color: Colors.white)),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text('Üç adımda bilgilerini gir, fotoğraflarını yükle, haritada konumunu işaretle.', style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.84))),
                    ),
                    const SizedBox(height: 26),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go('/ilan-ver'),
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2BC47A), foregroundColor: _heroDark, minimumSize: const Size(150, 54)),
                          icon: const Icon(AppIcons.add, size: 18),
                          label: const Text('Ücretsiz İlan Ver'),
                        ),
                        OutlinedButton(
                          onPressed: () => context.go('/ana-sayfa'),
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: 0.45)), minimumSize: const Size(150, 54)),
                          child: const Text('Panoyu İncele'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  static const _cols = <(String, List<(String, String)>)>[
    ('Pazaryeri', [('Hayvan Alım-Satım', '/ilanlar/hayvan'), ('Tarım Makineleri', '/makine-pazari'), ('Kiralama', '/kiralama'), ('Yem ve Ürünler', '/yem-ve-urunler')]),
    ('Hizmetler', [('Çoban İlanları', '/coban-ilanlari'), ('Veteriner', '/veteriner-hizmetleri'), ('Nakliye Ağı', '/nakliye-agi'), ('Finansman', '/finansman')]),
    ('Çiftlik', [('Sürü Yönetimi', '/suru-yonetimi'), ('Piyasa Endeksi', '/piyasa-raporlari'), ('Eğitim Akademisi', '/egitim-danismanlik'), ('Kurumsal Panel', '/kurumsal')]),
    ('Destek', [('Güven Sistemi', '/guven-sistemi'), ('Yardım Merkezi', '/yardim'), ('Mesajlar', '/mesajlar'), ('Yönetim Paneli', '/admin')]),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final brand = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TarimLogo(height: 42, color: Colors.white),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text('Hayvancılık ve Tarımın Dijital Buluşma Noktası', style: tt.body.copyWith(color: c.onDeepSecondary)),
        ),
      ],
    );
    final cols = [
      for (final (title, links) in _cols)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: tt.label.copyWith(color: c.onDeep)),
            const SizedBox(height: 10),
            for (final (label, path) in links)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(onTap: () => context.go(path), child: Text(label, style: tt.bodySm.copyWith(color: c.onDeepSecondary))),
                ),
              ),
          ],
        ),
    ];
    return ColoredBox(
      color: c.bgDeep,
      child: _Section(
        vertical: 56,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (context.isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Expanded(flex: 2, child: brand), for (final col in cols) Expanded(child: col)],
              )
            else ...[
              brand,
              const SizedBox(height: 28),
              ResponsiveGrid(minItemWidth: 150, maxColumns: 4, gap: 24, children: cols),
            ],
            const SizedBox(height: 36),
            Divider(color: Colors.white.withValues(alpha: 0.10)),
            const SizedBox(height: 14),
            Text('© 2026 TarımHayat  •  Tasarım sürümü: ilanlar, fiyatlar ve kişiler örnek içeriktir.', style: tt.caption.copyWith(color: c.onDeepSecondary)),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../app/links.dart';
import '../../app/photos.dart';
import '../../app/theme.dart';
import '../../kit/kit.dart';

/// Ana sayfa: fotoğraflı karşılama, hizmetler, kullanıcının günü, öne çıkan ve yakındaki ilanlar.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _services = <(IconData, String, String)>[
    (AppIcons.cow, 'Hayvan\nAlım-Satım', '/ilanlar'),
    (AppIcons.shepherd, 'Çoban İlanları', '/coban-ilanlari'),
    (AppIcons.vet, 'Veteriner Hizmeti', '/veteriner-hizmetleri'),
    (AppIcons.truck, 'Nakliye Ağı', '/nakliye-agi'),
    (AppIcons.tractor, 'Tarım Makineleri', '/makine-pazari'),
    (AppIcons.feed, 'Yem ve Ürünler', '/yem-ve-urunler'),
    (AppIcons.rental, 'Makine Kiralama', '/kiralama'),
    (AppIcons.herd, 'Sürü Yönetimi', '/suru-yonetimi'),
  ];

  static const _more = <(IconData, String, String)>[
    (AppIcons.market, 'Piyasa Endeksi', '/piyasa-raporlari'),
    (AppIcons.finance, 'Kredi ve Hibe', '/finansman'),
    (AppIcons.education, 'Eğitim', '/egitim-danismanlik'),
    (AppIcons.trust, 'Güven Sistemi', '/guven-sistemi'),
    (AppIcons.help, 'Yardım', '/yardim'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    final place = ref.watch(placeProvider);

    Future<void> refresh() async {
      ref
        ..invalidate(featuredListingsProvider)
        ..invalidate(marketOverviewProvider)
        ..invalidate(listingSearchProvider)
        ..invalidate(emergenciesProvider)
        ..invalidate(badgesProvider)
        ..invalidate(dashboardProvider);
      try {
        await Future.wait([
          ref.read(featuredListingsProvider.future),
          if (signedIn) ref.read(dashboardProvider.future),
        ]);
      } on Object {
        // Hata ilgili bölümde gösterilir.
      }
    }

    const gap = SizedBox(height: 26);
    Widget pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: kGutter),
      child: child,
    );
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: context.c.bg,
      body: RefreshIndicator(
        onRefresh: refresh,
        edgeOffset: top + 64,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPersistentHeader(pinned: true, delegate: _HeaderDelegate(top)),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  pad(
                    Panel(
                      padding: const EdgeInsets.fromLTRB(6, 18, 6, 10),
                      child: TileGrid(
                        columns: 4,
                        gap: 8,
                        children: [
                          for (final (icon, label, path) in _services)
                            CategoryTile(icon: icon, label: label, onTap: () => openAddress(context, path)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillRow(
                    children: [
                      for (final (icon, label, path) in _more)
                        ChoicePill(label: label, icon: icon, selected: false, onTap: () => context.push(path)),
                    ],
                  ),
                  gap,
                  pad(signedIn ? const _Today() : const _GuestCard()),
                  if (signedIn) const _IncomingEmergencies(),
                  gap,
                  const _Banners(),
                  gap,
                  const _Featured(),
                  const _MarketStrip(),
                  gap,
                  pad(_Nearby(place)),
                  gap,
                  pad(
                    Callout(
                      title: 'Acil veteriner çağrısı',
                      text: 'Güç doğumda ya da ani hastalıkta bölgendeki, diploması onaylı hekimlere çağrı gönder.',
                      icon: AppIcons.firstAid,
                      tone: Tone.danger,
                      action: FilledButton(
                        onPressed: () => context.push('/veteriner-hizmetleri'),
                        style: dangerStyle(context),
                        child: const Text('Hekim Bul'),
                      ),
                    ),
                  ),
                  SizedBox(height: 28 + MediaQuery.paddingOf(context).bottom),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Üst bölüm
class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  const _HeaderDelegate(this.top);

  final double top;

  @override
  double get minExtent => top + 66;
  @override
  double get maxExtent => top + 244;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      _Header(top: top, shrink: shrink, t: (shrink / (maxExtent - minExtent)).clamp(0.0, 1.0));

  @override
  bool shouldRebuild(_HeaderDelegate old) => old.top != top;
}

/// Saate göre değişen fotoğraf, selamlama ve arama kutusu. Kaydırınca arama kutusu üst çubuğa yerleşir.
class _Header extends ConsumerWidget {
  const _Header({required this.top, required this.shrink, required this.t});

  final double top;
  final double shrink;
  final double t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final name = ref.watch(accountProvider.select((a) => a.value?.firstName));
    final place = ref.watch(placeProvider);
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadNotifications ?? 0));
    final (:photo, :greeting) = Photos.forHour(DateTime.now().hour);
    final solid = Curves.easeIn.transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
    final fade = (1 - t * 1.9).clamp(0.0, 1.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: solid > 0.5 && !context.isDark ? systemBars(dark: false) : barsOverPhoto(context),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Stack(
          children: [
            // Fotoğraf arama kutusunun ortasında biter.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 27 * (1 - t),
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(left: 0, right: 0, top: -shrink * 0.35, height: top + 217, child: AssetPhoto(photo)),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x9906200F), Color(0x3306200F), Color(0xB306200F)],
                            stops: [0, 0.42, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: ColoredBox(color: c.surface.withValues(alpha: solid)),
                    ),
                  ],
                ),
              ),
            ),
            if (t > 0.98) Positioned(left: 0, right: 0, bottom: 0, child: Divider(height: 1, color: c.border)),
            Positioned(
              left: 18,
              right: 60,
              top: top,
              height: 60,
              child: IgnorePointer(
                ignoring: fade < 0.5,
                child: Opacity(
                  opacity: fade,
                  child: Row(
                    children: [
                      const TarimLogo(height: 31, color: Colors.white),
                      const Spacer(),
                      _GlassButton(
                        icon: context.isDark ? AppIcons.sun : AppIcons.moon,
                        tooltip: context.isDark ? 'Aydınlık ekran' : 'Karanlık ekran',
                        onTap: () => ref.read(themeModeProvider.notifier).toggle(),
                      ),
                      const SizedBox(width: 8),
                      _GlassButton(icon: AppIcons.herd, tooltip: 'Sürüm', onTap: () => context.push('/suru-yonetimi')),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: top + 9,
              child: _GlassButton(
                icon: AppIcons.bell,
                tooltip: 'Bildirimler',
                count: unread,
                solid: solid,
                onTap: () => context.push('/bildirimler'),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 70,
              child: IgnorePointer(
                ignoring: fade < 0.5,
                child: Opacity(
                  opacity: fade,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name == null ? greeting : '$greeting, $name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.h2.copyWith(color: Colors.white, fontSize: 27),
                      ),
                      const SizedBox(height: 7),
                      _PlaceChip(place?.label, onTap: () => chooseMyPlace(context, ref)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: lerpDouble(16, 64, t),
              bottom: lerpDouble(0, 8, t),
              height: lerpDouble(54, 48, t),
              child: _SearchBox(solid: solid),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dokununca arama sayfasını açan kutu.
class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.solid});

  final double solid;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      label: 'İlan, hizmet ya da ürün ara',
      onTap: () => context.push('/ara'),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Color.lerp(c.surface, c.fill, solid),
            borderRadius: ThRadius.brPill,
            border: Border.all(color: Color.lerp(c.border, c.borderSoft, solid)!),
            boxShadow: solid > 0.5 ? null : c.shadowMd,
          ),
          child: Row(
            children: [
              Icon(AppIcons.search, size: 21, color: c.brandText),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'İlan, hizmet ya da ürün ara',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.body.copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fotoğraf üstündeki yuvarlak düğme; [solid] büyüdükçe düz zemindeki hâline döner.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tooltip, required this.onTap, this.count = 0, this.solid = 0});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int count;
  final double solid;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: tooltip,
      child: CountBadge(
        count,
        offset: const Offset(3, -3),
        child: Material(
          color: Color.lerp(const Color(0x47000000), c.fill, solid),
          shape: CircleBorder(side: BorderSide(color: Color.lerp(const Color(0x33FFFFFF), c.borderSoft, solid)!)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: 42,
              child: Icon(icon, size: 21, color: Color.lerp(Colors.white, c.textStrong, solid)),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceChip extends StatelessWidget {
  const _PlaceChip(this.place, {required this.onTap});

  final String? place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: place == null ? 'Konumunu seç' : 'Konum: $place. Değiştirmek için dokun',
    onTap: onTap,
    child: ExcludeSemantics(
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: const Color(0x47000000),
          borderRadius: ThRadius.brPill,
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(AppIcons.pinFill, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                place ?? 'Konumunu seç',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.label.copyWith(color: Colors.white, fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(AppIcons.down, size: 12, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}

// ───────────────────────────────────────────────────────────── Kullanıcının günü
/// Giriş yapmamış ziyaretçiye hesabın ne işe yaradığını söyler.
class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TarimLogoMark(size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Çiftliğin burada görünsün', style: context.tt.title),
                  const SizedBox(height: 3),
                  Text(
                    'Ücretsiz üye ol: ilan ver, satıcıyla yazış, aşı günlerini unutma.',
                    style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: FilledButton(onPressed: () => context.push('/kayit'), child: const Text('Üye Ol')),
            ),
            Expanded(
              child: OutlinedButton(onPressed: () => context.push('/giris'), child: const Text('Giriş Yap')),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Üyenin bugünü: bekleyen teklif, yaklaşan iş, okunmamış mesaj ve süt.
class _Today extends ConsumerWidget {
  const _Today();

  /// `Çiftliğinde bugün 2 yeni teklif ve 1 yaklaşan aşı var.`
  static String summary(DashboardData d, {required bool farmer}) {
    final tasks = d.tasksSoon - d.vaccinesSoon;
    final parts = [
      if (d.offersToday > 0)
        '${d.offersToday} yeni teklif'
      else if (d.pendingOffers > 0)
        '${d.pendingOffers} bekleyen teklif',
      if (d.vaccinesSoon > 0) '${d.vaccinesSoon} yaklaşan aşı',
      if (tasks > 0) '$tasks yaklaşan iş',
    ];
    if (parts.isEmpty) return 'Bugün bekleyen işin yok.';
    final last = parts.removeLast();
    return '${farmer ? 'Çiftliğinde bugün' : 'Bugün'} ${parts.isEmpty ? '' : '${parts.join(', ')} ve '}$last var.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final role = ref.watch(accountProvider.select((a) => a.value?.role));
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadMessages ?? 0));
    return AsyncBody(
      ref.watch(dashboardProvider),
      compact: true,
      onRetry: () => ref.invalidate(dashboardProvider),
      loading: const SkeletonBox(height: 168),
      builder: (d) {
        final farmer = role?.managesHerd ?? true;
        final showHerd = farmer || !d.herd.isEmpty;
        return Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(summary(d, farmer: farmer), style: tt.title),
              const SizedBox(height: 14),
              Row(
                spacing: 10,
                children: [
                  _Figure(
                    d.pendingOffers,
                    'Teklif',
                    AppIcons.handCoins,
                    Tone.gold,
                    () => context.go('/mesajlar?sekme=teklif'),
                  ),
                  if (showHerd)
                    _Figure(
                      d.tasksSoon,
                      'Yaklaşan iş',
                      AppIcons.calendar,
                      Tone.brand,
                      () => context.push('/suru-yonetimi?sekme=takvim'),
                    ),
                  _Figure(unread, 'Mesaj', AppIcons.messages, Tone.sky, () => context.go('/mesajlar')),
                ],
              ),
              if (showHerd && d.herd.tasks.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final t in d.herd.tasks.take(3))
                  InkWell(
                    onTap: () => context.push('/suru-yonetimi?sekme=takvim'),
                    borderRadius: ThRadius.brSm,
                    child: TaskRow(t),
                  ),
              ],
              if (showHerd && d.herd.milkShown > 0) ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: c.borderSoft),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => context.push('/suru-yonetimi'),
                  borderRadius: ThRadius.brSm,
                  child: Row(
                    children: [
                      const IconBox(AppIcons.dairy, tone: Tone.sky, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.herd.milkLabel, style: tt.caption.copyWith(color: c.textSecondary)),
                            Text('${Fmt.number(d.herd.milkShown, decimals: 1)} litre', style: tt.title),
                          ],
                        ),
                      ),
                      if (d.herd.milkDays.length > 1)
                        Sparkline([for (final m in d.herd.milkDays) m.liters], width: 84, height: 34, color: c.sky),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Bugün kartındaki sayı kutusu.
class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label, this.icon, this.tone, this.onTap);

  final int value;
  final String label;
  final IconData icon;
  final Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = toneColors(context, tone);
    return Expanded(
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 11, 8, 10),
          decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FitText(value > 99 ? '99+' : '$value', style: context.tt.h3.copyWith(color: c.textStrong)),
                  ),
                  Icon(icon, size: 19, color: fg),
                  const SizedBox(width: 4),
                ],
              ),
              FitText(label, style: context.tt.caption.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aşı / görev satırı.
class TaskRow extends StatelessWidget {
  const TaskRow(this.task, {super.key, this.trailing});

  final HerdTask task;

  /// Satır sonundaki işlemler (sürü takviminde).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final badge = switch (task) {
      HerdTask(isDone: true) => ('Yapıldı', Tone.success),
      HerdTask(daysLeft: < 0) => ('Gecikti', Tone.danger),
      HerdTask(daysLeft: 0) => ('Bugün', Tone.danger),
      HerdTask(daysLeft: 1) => ('Yarın', Tone.danger),
      HerdTask(daysLeft: 2) => ('2 gün', Tone.danger),
      _ => null,
    };
    final (bg, fg) = toneColors(context, badge?.$2 ?? Tone.brand);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brSm),
            child: SizedBox(
              width: 48,
              height: 50,
              child: MediaQuery.withNoTextScaling(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(task.day, style: tt.title.copyWith(color: fg, height: 1.05)),
                    Text(task.month, style: tt.labelSm.copyWith(color: fg, fontSize: 11, height: 1.2)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: trailing == null ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: tt.label.copyWith(color: c.textStrong),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      // Satır sonunda düğme varken etiket ayrıca yer kaplamasın; iş adı kesilirdi.
                      if (badge != null && trailing != null)
                        TextSpan(
                          text: '${badge.$1} • ',
                          style: TextStyle(color: fg, fontWeight: FontWeight.w700),
                        ),
                      TextSpan(text: task.detail),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          if (badge != null && trailing == null) ...[const SizedBox(width: 8), AppBadge(badge.$1, tone: badge.$2)],
          ?trailing,
        ],
      ),
    );
  }
}

/// Veteriner hekime: bölgesindeki açık acil çağrılar.
class _IncomingEmergencies extends ConsumerWidget {
  const _IncomingEmergencies();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountProvider.select((a) => a.value?.role)) != UserRole.vet) return const SizedBox.shrink();
    final incoming = ref.watch(emergenciesProvider).value?.incoming ?? const [];
    if (incoming.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
      child: Callout(
        title: 'Bölgende ${incoming.length} acil çağrı var',
        text: 'Çağrıyı kabul edersen yetiştiricinin telefonu ve konumu sana açılır.',
        icon: AppIcons.firstAid,
        tone: Tone.danger,
        action: FilledButton(
          onPressed: () => context.push('/veteriner-hizmetleri'),
          style: dangerStyle(context),
          child: const Text('Çağrıları Gör'),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Tanıtım kartları
class _Banners extends StatefulWidget {
  const _Banners();

  @override
  State<_Banners> createState() => _BannersState();
}

class _BannersState extends State<_Banners> {
  static const _items = <(String, String, String, String)>[
    (Photos.animals, 'Hayvanını güvenle al, güvenle sat', 'Satıcıyı rozetinden tanı, doğrudan yazış.', '/ilanlar'),
    (Photos.herd, 'Sürünü cebinden yönet', 'Aşı takvimi, süt kaydı ve gelir gider bir arada.', '/suru-yonetimi'),
    (Photos.rental, 'Makinen boş durmasın', 'Traktörünü günlük ya da sezonluk kiraya ver.', '/ilan-ver?tur=rental'),
    (Photos.transport, 'Hayvanını güvenle taşıt', 'Güzergâhını yaz, uygun nakliyeciyi bul.', '/nakliye-agi'),
  ];

  final _pages = PageController(viewportFraction: 0.915);
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(152),
          child: PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              for (final (photo, title, text, path) in _items)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: PhotoCard(photo: photo, title: title, text: text, onTap: () => openAddress(context, path)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _items.length; i++)
                AnimatedContainer(
                  duration: ThMotion.base,
                  width: i == _page ? 20 : 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == _page ? c.brandText : c.borderStrong,
                    borderRadius: ThRadius.brPill,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── İlanlar
class _Featured extends ConsumerWidget {
  const _Featured();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, 6, 8),
        child: SectionHeader('Öne Çıkan İlanlar', actionLabel: 'Tümünü Gör', onAction: () => context.go('/ilanlar')),
      ),
      AsyncBody(
        ref.watch(featuredListingsProvider),
        onRetry: () => ref.invalidate(featuredListingsProvider),
        loading: const ListingCardSkeletons(),
        builder: (listings) => listings.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: kGutter),
                child: Panel(
                  child: EmptyState(
                    compact: true,
                    title: 'Henüz yayında ilan yok',
                    text: 'İlk ilanı sen ver, alıcılar seni burada görsün.',
                    icon: AppIcons.listings,
                    action: FilledButton(onPressed: () => context.push('/ilan-ver'), child: const Text('İlan Ver')),
                  ),
                ),
              )
            : Rail(children: [for (final l in listings.take(12)) ListingCard(l)]),
      ),
    ],
  );
}

/// Fiyatı girilmiş ürünler; hiçbiri yoksa bölüm görünmez.
class _MarketStrip extends ConsumerWidget {
  const _MarketStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(marketOverviewProvider).value?.priced ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    final c = context.c;
    final tt = context.tt;
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(kGutter, 0, 6, 8),
            child: SectionHeader(
              'Piyasa',
              actionLabel: 'Tümünü Gör',
              onAction: () => context.push('/piyasa-raporlari'),
            ),
          ),
          Rail(
            children: [
              for (final m in items.take(10))
                SizedBox(
                  width: 156,
                  child: Panel(
                    padding: const EdgeInsets.all(14),
                    onTap: () => context.push('/piyasa-raporlari'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.label.copyWith(color: c.textStrong),
                        ),
                        Text(
                          m.day == null ? m.unit : '${m.unit} • ${Fmt.dateShort(m.day!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.caption.copyWith(color: c.textMuted),
                        ),
                        const SizedBox(height: 10),
                        Sparkline(
                          [for (final s in m.series) s.price],
                          width: 126,
                          height: 30,
                          color: (m.changePct ?? 0) < 0 ? c.danger : c.brandText,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: FitText(m.priceText, style: tt.title)),
                            if (m.changePct case final pct?) DeltaBadge(pct),
                          ],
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
}

/// Seçili ildeki ilanlar, yakından uzağa.
class _Nearby extends ConsumerWidget {
  const _Nearby(this.place);

  final PlaceRef? place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = this.place;
    void choose() => unawaited(chooseMyPlace(context, ref));
    if (place == null) {
      return Callout(
        title: 'Yakınındaki ilanlar',
        text: 'Bulunduğun ili seç, sana yakın olanları burada sıralayalım.',
        icon: AppIcons.pin,
        action: FilledButton(onPressed: choose, child: const Text('Konum Seç')),
      );
    }
    final point = place.effectivePoint;
    final query = listingSearchProvider(
      ListingQuery(
        filters: {'province_id': place.provinceId, 'lat': ?point?.lat, 'lng': ?point?.lng},
        sort: ListingSort.nearest,
        pageSize: 6,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Yakınındaki İlanlar', subtitle: place.label, actionLabel: 'Değiştir', onAction: choose),
        const SizedBox(height: 8),
        AsyncBody(
          ref.watch(query),
          onRetry: () => ref.invalidate(query),
          loading: const ListingSkeletons(count: 2),
          builder: (page) => page.items.isEmpty
              ? Callout(
                  title: 'Bu konumda henüz ilan yok',
                  text: 'Başka bir konum seçebilir ya da ilk ilanı sen verebilirsin.',
                  icon: AppIcons.pin,
                  action: OutlinedButton(onPressed: () => context.push('/ilan-ver'), child: const Text('İlan Ver')),
                )
              : Column(
                  spacing: 12,
                  children: [
                    for (final l in page.items.take(math.min(6, page.items.length))) ListingTile(l),
                    if (page.hasMore)
                      OutlinedButton(
                        onPressed: () => context.push('/ilanlar/hayvan?il=${place.provinceId}'),
                        child: Text('${place.provinceName} ilanlarının tümü'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

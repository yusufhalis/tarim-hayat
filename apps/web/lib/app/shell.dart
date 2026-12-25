import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/data.dart';
import '../widgets/ui.dart';
import 'app_state.dart';
import 'icons.dart';

class _NavItem {
  const _NavItem(this.label, this.path, this.icon, this.activeIcon, {this.badge});
  final String label;
  final String path;
  final IconData icon;
  final IconData activeIcon;
  final int? badge;
}

const _groups = <(String, List<_NavItem>)>[
  (
    'PAZARYERİ',
    [
      _NavItem('Ana Sayfa', '/ana-sayfa', AppIcons.home, AppIcons.homeFill),
      _NavItem('Hayvan Pazarı', '/ilanlar/hayvan', AppIcons.cow, AppIcons.cowFill),
      _NavItem('Makine Pazarı', '/makine-pazari', AppIcons.tractor, AppIcons.tractorFill),
      _NavItem('Kiralama', '/kiralama', AppIcons.rental, AppIcons.rentalFill),
      _NavItem('Yem ve Ürünler', '/yem-ve-urunler', AppIcons.feed, AppIcons.feedFill),
    ],
  ),
  (
    'SAHA HİZMETLERİ',
    [
      _NavItem('Çoban İlanları', '/coban-ilanlari', AppIcons.shepherd, AppIcons.shepherdFill),
      _NavItem('Veteriner', '/veteriner-hizmetleri', AppIcons.vet, AppIcons.vetFill),
      _NavItem('Nakliye Ağı', '/nakliye-agi', AppIcons.truck, AppIcons.truckFill),
    ],
  ),
  (
    'ÇİFTLİĞİM',
    [
      _NavItem('Sürü Yönetimi', '/suru-yonetimi', AppIcons.herd, AppIcons.herdFill),
      _NavItem('Finansman', '/finansman', AppIcons.finance, AppIcons.financeFill),
      _NavItem('Piyasa Endeksi', '/piyasa-raporlari', AppIcons.market, AppIcons.marketFill),
    ],
  ),
  (
    'TOPLULUK',
    [
      _NavItem('Mesajlar', '/mesajlar', AppIcons.messages, AppIcons.messagesFill, badge: 3),
      _NavItem('Eğitim', '/egitim-danismanlik', AppIcons.education, AppIcons.educationFill),
      _NavItem('Güven Sistemi', '/guven-sistemi', AppIcons.trust, AppIcons.trustFill),
    ],
  ),
];

/// Uygulama kabuğu: masaüstünde sol menü + üst bar, mobilde alt gezinme çubuğu.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;
    return Scaffold(
      backgroundColor: context.c.bg,
      drawer: mobile
          ? Drawer(
              width: 290,
              backgroundColor: context.c.surface,
              child: SafeArea(child: _Sidebar(location: location, collapsed: false, inDrawer: true)),
            )
          : null,
      body: SafeArea(
        child: Row(
          children: [
            if (!mobile) _Sidebar(location: location, collapsed: !context.isDesktop),
            Expanded(
              child: Column(
                children: [
                  _TopBar(location: location),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: mobile ? _BottomNav(location: location) : null,
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.location, required this.collapsed, this.inDrawer = false});

  final String location;
  final bool collapsed;
  final bool inDrawer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: inDrawer ? null : (collapsed ? ThLayout.sidebarCollapsedWidth : ThLayout.sidebarWidth),
      decoration: BoxDecoration(
        color: c.surface,
        border: inDrawer ? null : Border(right: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: ThLayout.topBarHeight,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 20),
              child: Align(
                alignment: collapsed ? Alignment.center : Alignment.centerLeft,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/'),
                    child: collapsed ? const TarimLogoMark(size: 38) : const TarimLogo(height: 38),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(collapsed ? 14 : 16, 6, collapsed ? 14 : 16, 10),
            child: _CreateButton(collapsed: collapsed),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 12 : 12, vertical: 4),
              children: [
                for (final (title, items) in _groups) ...[
                  if (!collapsed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                      child: Text(title, style: context.tt.overline.copyWith(color: c.textMuted, fontSize: 10.5)),
                    )
                  else
                    Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(color: c.borderSoft, height: 1)),
                  for (final item in items) _NavTile(item: item, active: _isActive(item.path), collapsed: collapsed, inDrawer: inDrawer),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              children: [
                _NavTile(
                  item: const _NavItem('Yardım Merkezi', '/yardim', AppIcons.help, AppIcons.help),
                  active: _isActive('/yardim'),
                  collapsed: collapsed,
                  inDrawer: inDrawer,
                ),
                _NavTile(
                  item: const _NavItem('Profil', '/profil', AppIcons.profile, AppIcons.profileFill),
                  active: _isActive('/profil'),
                  collapsed: collapsed,
                  inDrawer: inDrawer,
                ),
                if (!collapsed) ...[
                  const SizedBox(height: 8),
                  const SampleNote(text: 'Tasarım sürümü • örnek içerik'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isActive(String path) => location == path || (path != '/' && location.startsWith('$path/'));
}

class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: collapsed ? 'İlan Ver' : '',
      child: HoverCard(
        onTap: () => context.go('/ilan-ver'),
        glow: true,
        lift: 1,
        color: c.brand,
        borderColor: c.brand,
        radius: ThRadius.sm + 2,
        padding: EdgeInsets.symmetric(vertical: 13, horizontal: collapsed ? 0 : 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(AppIcons.add, size: 18, color: c.onBrand),
            if (!collapsed) ...[
              const SizedBox(width: 8),
              Text('İlan Ver', style: context.tt.label.copyWith(color: c.onBrand)),
            ],
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatefulWidget {
  const _NavTile({required this.item, required this.active, required this.collapsed, required this.inDrawer});

  final _NavItem item;
  final bool active;
  final bool collapsed;
  final bool inDrawer;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final item = widget.item;
    final fg = widget.active ? c.brandText : (_hover ? c.text : c.textSecondary);
    return Tooltip(
      message: widget.collapsed ? item.label : '',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (widget.inDrawer) {
              Navigator.of(context).pop();
            }
            context.go(item.path);
          },
          child: AnimatedContainer(
            duration: ThMotion.fast,
            margin: const EdgeInsets.symmetric(vertical: 1.5),
            padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 12, vertical: 10),
            decoration: BoxDecoration(
              color: widget.active ? c.brandSoft : (_hover ? c.fill : Colors.transparent),
              borderRadius: ThRadius.brSm,
            ),
            child: Row(
              mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Icon(widget.active ? item.activeIcon : item.icon, size: 20, color: fg),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.label.copyWith(color: fg, fontWeight: widget.active ? FontWeight.w700 : FontWeight.w600),
                    ),
                  ),
                  if (item.badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill),
                      child: Text('${item.badge}', style: context.tt.caption.copyWith(color: c.onBrand, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final mobile = context.isMobile;
    return Container(
      height: ThLayout.topBarHeight,
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border))),
      child: Row(
        children: [
          if (mobile) ...[
            IconButton(tooltip: 'Menü', onPressed: () => Scaffold.of(context).openDrawer(), icon: const Icon(AppIcons.menu)),
            const SizedBox(width: 4),
            const Expanded(child: Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 30))),
          ] else ...[
            const Expanded(child: _GlobalSearch()),
            const SizedBox(width: 14),
            const _LocationPicker(),
            const SizedBox(width: 6),
          ],
          const ThemeToggle(),
          const _Notifications(),
          if (!mobile) ...[
            const SizedBox(width: 10),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => context.go('/profil'),
                child: InitialsAvatar(ref.watch(profileProvider).name, size: 38, verified: true),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GlobalSearch extends StatefulWidget {
  const _GlobalSearch();

  @override
  State<_GlobalSearch> createState() => _GlobalSearchState();
}

class _GlobalSearchState extends State<_GlobalSearch> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go() {
    final q = _controller.text.trim();
    context.go(q.isEmpty ? '/ilanlar/hayvan' : '/ilanlar/hayvan?q=${Uri.encodeQueryComponent(q)}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SizedBox(
          height: 44,
          child: TextField(
            controller: _controller,
            onSubmitted: (_) => _go(),
            style: context.tt.body,
            decoration: InputDecoration(
              hintText: 'İlan, ürün, hizmet veya kategori ara...',
              prefixIcon: Icon(AppIcons.search, size: 19, color: c.textMuted),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              border: const OutlineInputBorder(borderRadius: ThRadius.brPill),
              enabledBorder: OutlineInputBorder(borderRadius: ThRadius.brPill, borderSide: BorderSide(color: c.border)),
              focusedBorder: OutlineInputBorder(borderRadius: ThRadius.brPill, borderSide: BorderSide(color: c.brandText, width: 1.6)),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationPicker extends ConsumerWidget {
  const _LocationPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final loc = ref.watch(locationProvider);
    return PopupMenuButton<String>(
      tooltip: 'Konum seç',
      offset: const Offset(0, 48),
      onSelected: ref.read(locationProvider.notifier).select,
      itemBuilder: (context) => [
        for (final p in provinces)
          PopupMenuItem<String>(
            value: p,
            child: Row(
              children: [
                Icon(p == loc ? AppIcons.pinFill : AppIcons.pin, size: 18, color: p == loc ? c.brandText : c.textMuted),
                const SizedBox(width: 10),
                Text(p, style: context.tt.body),
              ],
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brPill, border: Border.all(color: c.border)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.pinFill, size: 17, color: c.brandText),
            const SizedBox(width: 7),
            Text(loc, style: context.tt.label.copyWith(color: c.text)),
            const SizedBox(width: 6),
            Icon(AppIcons.down, size: 14, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Gece / gündüz anahtarı.
class ThemeToggle extends ConsumerWidget {
  const ThemeToggle({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.isDark;
    return IconButton(
      tooltip: dark ? 'Gündüz moduna geç' : 'Gece moduna geç',
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
      icon: AnimatedSwitcher(
        duration: ThMotion.base,
        transitionBuilder: (child, anim) => RotationTransition(turns: Tween<double>(begin: 0.75, end: 1).animate(anim), child: FadeTransition(opacity: anim, child: child)),
        child: Icon(dark ? AppIcons.sun : AppIcons.moon, key: ValueKey<bool>(dark), color: color),
      ),
    );
  }
}

class _Notifications extends StatelessWidget {
  const _Notifications();

  static const _items = <(IconData, Tone, String, String, String)>[
    (AppIcons.handCoins, Tone.gold, 'Yeni teklif', 'Simental Düve ilanınıza 120.000 TL teklif geldi.', '/mesajlar'),
    (AppIcons.syringe, Tone.danger, 'Aşı zamanı', 'Sağmal grubun şap aşısı 2 gün sonra.', '/suru-yonetimi'),
    (AppIcons.checkCircle, Tone.success, 'İlanınız yayında', '2016 Model Traktör ilanınız onaylandı.', '/makine-pazari'),
    (AppIcons.trendUp, Tone.brand, 'Piyasa', 'Yonca balyası bu hafta %3,1 yükseldi.', '/piyasa-raporlari'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopupMenuButton<String>(
      tooltip: 'Bildirimler',
      offset: const Offset(0, 50),
      constraints: const BoxConstraints(minWidth: 340, maxWidth: 360),
      onSelected: (path) => context.go(path),
      itemBuilder: (context) => [
        PopupMenuItem<String>(enabled: false, height: 40, child: Text('Bildirimler', style: context.tt.title)),
        for (final (icon, tone, title, text, path) in _items)
          PopupMenuItem<String>(
            value: path,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: toneColors(context, tone).$1, borderRadius: ThRadius.brSm),
                  child: Icon(icon, size: 18, color: toneColors(context, tone).$2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.tt.label.copyWith(color: c.textStrong)),
                      Text(text, style: context.tt.caption.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(AppIcons.bell, size: 24, color: c.textSecondary),
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 2)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget item(String label, String path, IconData icon, IconData active) {
      final on = location == path || location.startsWith('$path/');
      final col = on ? c.brandText : c.textMuted;
      return Expanded(
        child: InkWell(
          onTap: () => context.go(path),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(on ? active : icon, color: col, size: 22),
              const SizedBox(height: 3),
              Text(label, style: context.tt.caption.copyWith(color: col, fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    return Container(
      height: ThLayout.bottomNavHeight + MediaQuery.paddingOf(context).bottom,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
      child: Row(
        children: [
          item('Ana Sayfa', '/ana-sayfa', AppIcons.home, AppIcons.homeFill),
          item('İlanlar', '/ilanlar/hayvan', AppIcons.listings, AppIcons.listingsFill),
          Expanded(
            child: Center(
              child: Tooltip(
                message: 'İlan Ver',
                child: GestureDetector(
                  onTap: () => context.go('/ilan-ver'),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: c.brandGradient),
                      shape: BoxShape.circle,
                      boxShadow: c.glow,
                    ),
                    child: Icon(AppIcons.add, color: c.onBrand, size: 22),
                  ),
                ),
              ),
            ),
          ),
          item('Mesajlar', '/mesajlar', AppIcons.messages, AppIcons.messagesFill),
          item('Profil', '/profil', AppIcons.profile, AppIcons.profileFill),
        ],
      ),
    );
  }
}

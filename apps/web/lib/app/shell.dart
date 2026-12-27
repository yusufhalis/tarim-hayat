import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../widgets/feedback.dart';
import '../widgets/place_picker.dart';
import '../widgets/ui.dart';
import 'app_state.dart';
import 'back_button.dart';
import 'icons.dart';

/// Menüden ya da bildirimden sayfa açar. Zaten o adresteyken sayfa ilk hâline döner; yoksa
/// sayfada başka sekmeye geçmiş kullanıcının dokunuşu hiçbir şey yapmıyor görünür.
void _goTo(BuildContext context, String address) {
  final router = GoRouter.of(context);
  if (address != '${router.state.uri}') return router.go(address);
  // Geri tuşu aynı sayfada iki kez durmasın diye geçmişe eklenmez.
  Router.neglect(context, () => router.go(address, extra: DateTime.now().millisecondsSinceEpoch));
}

class _NavItem {
  const _NavItem(this.label, this.path, this.icon, this.activeIcon);
  final String label;
  final String path;
  final IconData icon;
  final IconData activeIcon;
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
      _NavItem('Mesajlar', '/mesajlar', AppIcons.messages, AppIcons.messagesFill),
      _NavItem('Eğitim', '/egitim-danismanlik', AppIcons.education, AppIcons.educationFill),
      _NavItem('Güven Sistemi', '/guven-sistemi', AppIcons.trust, AppIcons.trustFill),
    ],
  ),
];

/// Yalnızca bir kurumun ekibinde olan üyenin gördüğü menü.
const _organizationGroup = (
  'KURUM',
  [_NavItem('Kurumsal Panel', '/kurumsal', AppIcons.buildings, AppIcons.buildings)],
);

/// Yalnızca TarımHayat ekibinin gördüğü menü.
const _staffGroup = (
  'YÖNETİM',
  [_NavItem('Yönetim Paneli', '/admin', AppIcons.gauge, AppIcons.gauge)],
);

/// Telefonda soldan açılan menü; geri tuşuyla sayfa değişince kendiliğinden kapanır.
class _MobileMenu extends StatefulWidget {
  const _MobileMenu(this.location);

  final String location;

  @override
  State<_MobileMenu> createState() => _MobileMenuState();
}

class _MobileMenuState extends State<_MobileMenu> {
  @override
  void initState() {
    super.initState();
    pageBackHandlers.add(_close);
  }

  @override
  void dispose() {
    pageBackHandlers.remove(_close);
    super.dispose();
  }

  /// Telefonun geri tuşu yalnızca açık menüyü kapatır.
  Future<bool> _close() async {
    Scaffold.of(context).closeDrawer();
    return true;
  }

  @override
  void didUpdateWidget(_MobileMenu old) {
    super.didUpdateWidget(old);
    if (old.location == widget.location) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scaffold.of(context).closeDrawer();
    });
  }

  @override
  Widget build(BuildContext context) => Drawer(
        width: 290,
        backgroundColor: context.c.surface,
        child: SafeArea(child: _Sidebar(location: widget.location, collapsed: false, inDrawer: true)),
      );
}

/// Uygulama kabuğu: masaüstünde sol menü + üst bar, mobilde alt gezinme çubuğu.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(presenceProvider);
    final mobile = context.isMobile;
    return Scaffold(
      backgroundColor: context.c.bg,
      drawer: mobile ? _MobileMenu(location) : null,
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

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location, required this.collapsed, this.inDrawer = false});

  final String location;
  final bool collapsed;
  final bool inDrawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final (staff, organization) = ref.watch(accountProvider.select((a) => (a.value?.isStaff ?? false, a.value?.organizationRole != null)));
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadMessages ?? 0));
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (title, items) in [..._groups, if (organization) _organizationGroup, if (staff) _staffGroup]) ...[
                    if (!collapsed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                        child: Text(title, style: context.tt.overline.copyWith(color: c.textMuted, fontSize: 10.5)),
                      )
                    else
                      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(color: c.borderSoft, height: 1)),
                    for (final item in items) _NavTile(item: item, badge: item.path == '/mesajlar' ? unread : 0, active: _isActive(item.path), collapsed: collapsed, inDrawer: inDrawer),
                  ],
                ],
              ),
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
  const _NavTile({required this.item, required this.active, required this.collapsed, required this.inDrawer, this.badge = 0});

  final _NavItem item;
  final int badge;
  final bool active;
  final bool collapsed;
  final bool inDrawer;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _reveal();
  }

  @override
  void didUpdateWidget(_NavTile old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _reveal();
  }

  /// Alçak ekranda menünün görünmeyen yerinde kalan seçili satırı ekrana getirir.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) async {
        for (final side in [ScrollPositionAlignmentPolicy.keepVisibleAtEnd, ScrollPositionAlignmentPolicy.keepVisibleAtStart]) {
          if (mounted) await Scrollable.ensureVisible(context, alignmentPolicy: side);
        }
      });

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
            _goTo(context, item.path);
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
                _CountBadge(widget.collapsed ? widget.badge : 0, child: Icon(widget.active ? item.activeIcon : item.icon, size: 20, color: fg)),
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
                  if (widget.badge > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill),
                      child: Text(widget.badge > 99 ? '99+' : '${widget.badge}', style: context.tt.caption.copyWith(color: c.onBrand, fontSize: 11, fontWeight: FontWeight.w700)),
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
    final signedIn = ref.watch(isSignedInProvider);
    final user = ref.watch(accountProvider).value;
    final bar = Container(
      height: ThLayout.topBarHeight,
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border))),
      child: Row(
        children: [
          if (mobile) ...[
            IconButton(tooltip: 'Menü', onPressed: () => Scaffold.of(context).openDrawer(), icon: const Icon(AppIcons.menu)),
            const SizedBox(width: 4),
            const Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TarimLogo(height: 30)))),
          ] else ...[
            const Expanded(child: _GlobalSearch()),
            const SizedBox(width: 14),
            const _LocationPicker(),
            const SizedBox(width: 6),
          ],
          const ThemeToggle(),
          if (signedIn) const _Notifications(),
          if (!signedIn) ...[
            const SizedBox(width: 6),
            FilledButton(onPressed: () => context.go(signInPath(context)), child: const Text('Giriş Yap')),
          ] else if (!mobile && user != null) ...[
            const SizedBox(width: 10),
            Tooltip(
              message: user.name,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => context.go('/profil'),
                  child: InitialsAvatar(user.name, size: 38, verified: user.badges.isVerified, photo: user.profile.summary.avatarPath),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    // Çubuğun yüksekliği sabittir: büyük yazı kullanan tarayıcıda düğmeler taşmasın.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.05, child: bar);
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
    final place = ref.watch(placeProvider);
    return Tooltip(
      message: 'Konum seç',
      child: InkWell(
        borderRadius: ThRadius.brPill,
        onTap: () async {
          final picked = await pickPlace(context);
          if (picked != null) ref.read(placeProvider.notifier).select(picked);
        },
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brPill, border: Border.all(color: c.border)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.pinFill, size: 17, color: c.brandText),
              const SizedBox(width: 7),
              Text(place?.label ?? 'Konum seç', style: context.tt.label.copyWith(color: c.text)),
              const SizedBox(width: 6),
              Icon(AppIcons.down, size: 14, color: c.textMuted),
            ],
          ),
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

class _Notifications extends ConsumerWidget {
  const _Notifications();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadNotifications ?? 0));

    Future<void> markRead(List<int> ids) async {
      try {
        await ref.read(engagementRepositoryProvider).markNotificationsRead(ids);
        if (context.mounted) ref.invalidate(badgesProvider);
      } on AppFailure {
        // Okundu bilgisi bir sonraki açılışta yazılır.
      }
    }

    return PopupMenuButton<String>(
      tooltip: 'Bildirimler',
      offset: const Offset(0, 50),
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(minWidth: 340, maxWidth: 360, maxHeight: 560),
      onSelected: (path) => _goTo(context, path),
      itemBuilder: (_) => [_NotificationMenu(onSeen: (ids) => unawaited(markRead(ids)))],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(AppIcons.bell, size: 24, color: c.textSecondary),
            if (unread > 0)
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

/// Zilin içeriği: son bildirimler, istenirse daha eskileri.
class _NotificationMenu extends PopupMenuEntry<String> {
  const _NotificationMenu({required this.onSeen});

  /// Ekranda ilk kez görünen okunmamış bildirimler.
  final ValueChanged<List<int>> onSeen;

  @override
  double get height => 0;
  @override
  bool represents(String? value) => false;
  @override
  State<_NotificationMenu> createState() => _NotificationMenuState();
}

class _NotificationMenuState extends State<_NotificationMenu> {
  /// Bu açılışta okundu yapılanlar; pencere kapanana kadar yeni olarak işaretli kalır.
  final _fresh = <int>{};

  /// "Daha eski" ile gelenler; ilk sayfa da içindedir ki yeni bildirimle aşağı kayan kaybolmasın.
  List<AppNotification> _older = const [];
  String? _cursor;
  String? _error;

  static (IconData, Tone) _look(AppNotification n) => switch (n.type) {
        'listing.rejected' || 'offer.rejected' || 'verification.rejected' || 'account.suspension' => (AppIcons.warning, Tone.danger),
        'listing.expiring' || 'listing.expired' || 'offer.expired' => (AppIcons.clock, Tone.warning),
        'emergency.new' || 'emergency.accepted' || 'emergency.expired' || 'emergency.closed' => (AppIcons.firstAid, Tone.danger),
        'herd.birth_near' => (AppIcons.birth, Tone.gold),
        'review.new' => (AppIcons.star, Tone.gold),
        'search.match' => (AppIcons.search, Tone.brand),
        'webinar.soon' => (AppIcons.video, Tone.sky),
        _ => switch (n.category) {
            'messages' => (AppIcons.messages, Tone.sky),
            'offers' => (AppIcons.handCoins, Tone.gold),
            'appointments' => (AppIcons.calendar, Tone.brand),
            'reminders' => (AppIcons.syringe, Tone.danger),
            'price_drops' => (AppIcons.trendDown, Tone.success),
            'listing_updates' => (AppIcons.checkCircle, Tone.success),
            'campaigns' => (AppIcons.megaphone, Tone.brand),
            _ => (AppIcons.bell, Tone.neutral),
          },
      };

  Future<void> _more(WidgetRef ref, CursorPage<AppNotification> first) async {
    setState(() => _error = null);
    try {
      final next = await ref.read(engagementRepositoryProvider).notifications(before: _older.isEmpty ? first.nextCursor : _cursor, limit: 50);
      if (!mounted) return;
      setState(() {
        _older = [..._older.isEmpty ? first.items : _older, ...next.items];
        _cursor = next.nextCursor;
      });
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _row(BuildContext context, AppNotification n) {
    final c = context.c;
    final (icon, tone) = _look(n);
    final (bg, fg) = toneColors(context, tone);
    return InkWell(
      onTap: () => Navigator.of(context).pop(n.route ?? '/profil'),
      child: Container(
        color: _fresh.contains(n.id) ? c.brandSoft : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brSm), child: Icon(icon, size: 18, color: fg)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(n.title, style: context.tt.label.copyWith(color: c.textStrong))),
                      const SizedBox(width: 8),
                      Text(Fmt.relativeTime(n.createdAt, DateTime.now()), style: context.tt.caption.copyWith(color: c.textMuted, fontSize: 11)),
                    ],
                  ),
                  if (n.body != null) Text(n.body!, style: context.tt.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, WidgetRef ref, CursorPage<AppNotification> first) {
    final all = {for (final n in [..._older, ...first.items]) n.id: n}.values.toList()..sort((a, b) => b.id.compareTo(a.id));
    final seen = [for (final n in all) if (n.isUnread && _fresh.add(n.id)) n.id];
    if (seen.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onSeen(seen));
    if (all.isEmpty) return Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: Text('Henüz bildirimin yok.', style: context.tt.bodySm.copyWith(color: context.c.textSecondary)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in all) _row(context, n),
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text(_error!, textAlign: TextAlign.center, style: context.tt.bodySm.copyWith(color: context.c.danger))),
        if ((_older.isEmpty ? first.nextCursor : _cursor) != null) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 6), child: ActionButton(label: 'Daha eski bildirimler', outlined: true, onPressed: () => _more(ref, first))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: Text('Bildirimler', style: context.tt.title)),
          Consumer(builder: (context, ref, _) => AsyncBody(ref.watch(notificationsProvider), compact: true, onRetry: () => ref.invalidate(notificationsProvider), builder: (first) => _list(context, ref, first))),
        ],
      );
}

/// Okunmamış sayısını simgenin köşesinde gösterir.
class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count, {required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: count > 0,
        offset: const Offset(9, -6),
        backgroundColor: context.c.brand,
        textColor: context.c.onBrand,
        label: Text(count > 99 ? '99+' : '$count'),
        child: child,
      );
}

class _BottomNav extends ConsumerWidget {
  const _BottomNav({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadMessages ?? 0));
    Widget item(String label, String path, IconData icon, IconData active, {int badge = 0}) {
      final on = location == path || location.startsWith('$path/');
      final col = on ? c.brandText : c.textMuted;
      return Expanded(
        child: InkWell(
          onTap: () => _goTo(context, path),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CountBadge(badge, child: Icon(on ? active : icon, color: col, size: 22)),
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
          item('Mesajlar', '/mesajlar', AppIcons.messages, AppIcons.messagesFill, badge: unread),
          item('Profil', '/profil', AppIcons.profile, AppIcons.profileFill),
        ],
      ),
    );
  }
}

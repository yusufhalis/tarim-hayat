import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/images.dart';
import '../widgets/feedback.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/place_picker.dart';
import '../widgets/ui.dart';

/// Ana sayfa — akıllı tarım panosu.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  static const _cats = <(IconData, String, String, String)>[
    (AppIcons.cow, 'Hayvan Alım-Satım', 'Büyükbaş, küçükbaş', '/ilanlar/hayvan'),
    (AppIcons.shepherd, 'Çoban İlanları', 'İş arayan, iş veren', '/coban-ilanlari'),
    (AppIcons.vet, 'Veteriner Hizmetleri', 'Hekim ve klinik', '/veteriner-hizmetleri'),
    (AppIcons.truck, 'Nakliye', 'Hayvan ve ürün nakli', '/nakliye-agi'),
    (AppIcons.tractor, 'Tarım Makineleri', 'Traktör, biçerdöver', '/makine-pazari'),
    (AppIcons.feed, 'Yem ve Ürünler', 'Yem, tohum, gübre', '/yem-ve-urunler'),
    (AppIcons.rental, 'Kiralama', 'Günlük, sezonluk', '/kiralama'),
    (AppIcons.herd, 'Sürü Yönetimi', 'Aşı, süt, gider', '/suru-yonetimi'),
  ];

  /// `Çiftliğinde bugün 2 yeni teklif ve 1 yaklaşan aşı var.`
  static String _summary(DashboardData d, {required bool farmer}) {
    final tasks = d.tasksSoon - d.vaccinesSoon;
    final parts = [
      if (d.offersToday > 0) '${d.offersToday} yeni teklif' else if (d.pendingOffers > 0) '${d.pendingOffers} bekleyen teklif',
      if (d.vaccinesSoon > 0) '${d.vaccinesSoon} yaklaşan aşı',
      if (tasks > 0) '$tasks yaklaşan iş',
    ];
    if (parts.isEmpty) return 'Bugün bekleyen işin yok.';
    final last = parts.removeLast();
    return '${farmer ? 'Çiftliğinde bugün' : 'Bugün'} ${parts.isEmpty ? '' : '${parts.join(', ')} ve '}$last var.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = context.tt;
    final signedIn = ref.watch(isSignedInProvider);
    final user = ref.watch(accountProvider).value;
    final dash = ref.watch(dashboardProvider);
    final data = dash.value;
    // Özet alınamadıysa hata tek yerde (ilk kutuda) gösterilir.
    final failed = dash.hasError && data == null;
    final farmer = user?.role.managesHerd ?? true;
    final showHerd = farmer || (data != null && !data.herd.isEmpty);
    void retry() => ref.invalidate(dashboardProvider);

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (!signedIn)
          const Panel(
            child: SignInPanel(compact: true, title: 'Çiftliğin burada görünür', text: 'Giriş yapınca yaklaşan işlerin, süt kaydın ve mesajların bu alana gelir.'),
          )
        else if (failed || showHerd)
          Panel(
            title: 'Yaklaşan işler',
            icon: AppIcons.calendar,
            trailing: TextButton(onPressed: () => context.go('/suru-yonetimi?sekme=takvim'), child: const Text('Takvim')),
            child: AsyncBody(
              dash,
              compact: true,
              onRetry: retry,
              builder: (d) => d.herd.tasks.isEmpty
                  ? const EmptyState(compact: true, title: 'Yaklaşan iş yok', text: 'Aşı ve bakım günlerini takvime ekle, zamanı gelince haber verelim.', icon: AppIcons.syringe)
                  : Column(children: [for (final t in d.herd.tasks.take(3)) TaskRow(t)]),
            ),
          ),
        const _MarketPanel(),
        if (signedIn && !failed) ...[
          if (showHerd) AsyncBody(dash, onRetry: retry, loading: const Panel(title: 'Bugünkü süt', icon: AppIcons.dairy, child: LoadingBox(height: 120)), builder: (d) => _MilkPanel(d.herd)),
          Panel(
            title: 'Son mesajlar',
            icon: AppIcons.messages,
            trailing: TextButton(onPressed: () => context.go('/mesajlar'), child: const Text('Tümü')),
            child: AsyncBody(
              dash,
              compact: true,
              onRetry: retry,
              builder: (d) => d.conversations.isEmpty
                  ? const EmptyState(compact: true, title: 'Henüz mesajın yok', text: 'Bir ilan sahibine yazdığında konuşman burada görünür.', icon: AppIcons.messages)
                  : Column(children: [for (final m in d.conversations) _ConversationRow(m)]),
            ),
          ),
        ],
        Callout(
          title: 'Acil veteriner çağrısı',
          text: 'Güç doğum veya ani hastalıkta bölgendeki, diploması onaylı hekimlere çağrı gönder.',
          icon: AppIcons.firstAid,
          tone: Tone.danger,
          action: FilledButton(onPressed: () => context.go('/veteriner-hizmetleri'), style: FilledButton.styleFrom(backgroundColor: context.c.danger, foregroundColor: Colors.white), child: const Text('Hekim Bul')),
        ),
      ],
    );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Reveal(child: _Banner()),
        const SizedBox(height: 26),
        Reveal(
          delay: 80,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 760 ? 4 : (constraints.maxWidth > 340 ? (context.isMobile ? 2 : 4) : 2);
              final w = (constraints.maxWidth - 14 * (cols - 1)) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final (icon, label, sub, path) in _cats) SizedBox(width: w.floorToDouble(), height: MediaQuery.textScalerOf(context).scale(158), child: CategoryTile(icon: icon, label: label, subtitle: sub, onTap: () => context.go(path))),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 34),
        SectionHeader('Öne Çıkan İlanlar', actionLabel: 'Tümünü Gör', onAction: () => context.go('/ilanlar/hayvan')),
        Reveal(
          delay: 140,
          child: AsyncBody(
            ref.watch(featuredListingsProvider),
            onRetry: () => ref.invalidate(featuredListingsProvider),
            builder: (featured) => featured.isEmpty
                ? EmptyState(
                    title: 'Henüz yayında ilan yok',
                    text: 'İlk ilanı sen ver, alıcılar seni burada görsün.',
                    icon: AppIcons.listings,
                    action: FilledButton(onPressed: () => context.go('/ilan-ver'), child: const Text('İlan Ver')),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      // Son satır yarım kalmasın: 4 sütunda 8, daha darında 6 ilan.
                      final cols = math.min(4, (constraints.maxWidth + 16) ~/ (238 + 16));
                      return ResponsiveGrid(minItemWidth: 238, maxColumns: 4, children: [for (final l in featured.take(cols == 4 ? 8 : 6)) ListingCard(l)]);
                    },
                  ),
          ),
        ),
        const SizedBox(height: 34),
        const _Nearby(),
      ],
    );

    return PageBody(
      children: [
        Text(user == null ? 'Merhaba' : 'Merhaba ${user.firstName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.isMobile ? tt.h2 : tt.h1),
        const SizedBox(height: 3),
        Text(
          // Özet gelene kadar satırın yeri korunur.
          signedIn ? (data == null ? ' ' : _summary(data, farmer: farmer)) : 'Hayvan alım satımı, sürü takibi ve tarım hizmetleri tek yerde.',
          style: tt.body.copyWith(color: context.c.textSecondary),
        ),
        const SizedBox(height: 20),
        if (context.isDesktop)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: main), const SizedBox(width: 24), SizedBox(width: 326, child: side)])
        else ...[
          main,
          const SizedBox(height: 28),
          side,
        ],
      ],
    );
  }
}

/// Seçili ildeki ilanlar, yakından uzağa. Üst bardaki konum düğmesi telefonda yoktur; konum burada
/// her zaman değiştirilebilir.
class _Nearby extends ConsumerWidget {
  const _Nearby();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(placeProvider);
    Future<void> choose() async {
      final picked = await pickPlace(context);
      if (picked != null && context.mounted) ref.read(placeProvider.notifier).select(picked);
    }

    final Widget body;
    if (place == null) {
      body = Callout(
        title: 'Konumunu seç',
        text: 'Bulunduğun ildeki ilanları burada görmek için ilini seç.',
        icon: AppIcons.pin,
        action: FilledButton(onPressed: choose, child: const Text('Konum Seç')),
      );
    } else {
      final point = place.effectivePoint;
      final query = listingSearchProvider(ListingQuery(filters: {'province_id': place.provinceId, 'lat': ?point?.lat, 'lng': ?point?.lng}, sort: ListingSort.nearest, pageSize: 6));
      body = AsyncBody(
        ref.watch(query),
        onRetry: () => ref.invalidate(query),
        builder: (page) => page.items.isEmpty
            ? Callout(
                title: 'Bu konumda henüz ilan yok',
                text: 'Başka bir konum seçebilir veya ilk ilanı sen verebilirsin.',
                action: FilledButton(onPressed: () => context.go('/ilan-ver'), child: const Text('İlan Ver')),
              )
            : ResponsiveGrid(minItemWidth: 340, maxColumns: 2, children: [for (final l in page.items) ListingRowCard(l)]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionHeader('Yakınındaki ilanlar', subtitle: place?.label, actionLabel: place == null ? null : 'Konumu Değiştir', onAction: choose), body],
    );
  }
}

/// Fiyatı girilmiş ilk beş ürün.
class _MarketPanel extends ConsumerWidget {
  const _MarketPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      title: 'Piyasa endeksi',
      icon: AppIcons.market,
      trailing: TextButton(onPressed: () => context.go('/piyasa-raporlari'), child: const Text('Tümü')),
      child: AsyncBody(
        ref.watch(marketOverviewProvider),
        compact: true,
        onRetry: () => ref.invalidate(marketOverviewProvider),
        builder: (market) => market.priced.isEmpty
            ? const EmptyState(compact: true, title: 'Fiyatlar henüz girilmedi', text: 'Güncel fiyatlar yayınlandığında burada görünür.', icon: AppIcons.market)
            : Column(
                children: [
                  for (final m in market.priced.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name, style: tt.label.copyWith(color: c.text)),
                                Text(m.day == null ? m.unit : '${m.unit} • ${Fmt.dateShort(m.day!)}', style: tt.caption.copyWith(color: c.textMuted)),
                              ],
                            ),
                          ),
                          Sparkline([for (final s in m.series) s.price], width: 64, height: 28, color: (m.changePct ?? 0) < 0 ? c.danger : c.brandText),
                          const SizedBox(width: 12),
                          SizedBox(width: 62, child: Text(m.priceText, textAlign: TextAlign.right, style: tt.label.copyWith(color: c.textStrong))),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _MilkPanel extends StatelessWidget {
  const _MilkPanel(this.herd);

  final HerdOverview herd;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hasMilk = herd.milkShown > 0;
    return Panel(
      title: herd.milkLabel,
      icon: AppIcons.dairy,
      trailing: hasMilk && herd.milkDeltaPct != null ? DeltaBadge(herd.milkDeltaPct!) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasMilk)
            Text('${Fmt.number(herd.milkShown, decimals: 1)} litre', style: context.tt.h2.copyWith(color: c.textStrong))
          else
            Text('Henüz süt kaydı yok. Günlük sütünü yaz, değişimini buradan izle.', style: context.tt.bodySm.copyWith(color: c.textSecondary)),
          if (herd.milkDays.length > 1) ...[
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, k) => Sparkline([for (final d in herd.milkDays) d.liters], width: k.maxWidth, height: 74, color: c.sky)),
          ],
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => context.go('/suru-yonetimi'), child: const Text('Sürüme Git')),
        ],
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow(this.conversation);

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final name = conversation.other?.displayName ?? 'Ayrılmış üye';
    final unread = conversation.unreadCount > 0;
    return InkWell(
      onTap: () => context.go('/mesajlar?sohbet=${conversation.id}'),
      borderRadius: ThRadius.brSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            InitialsAvatar(name, photo: conversation.other?.avatarPath),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                  Text(
                    '${conversation.lastMessageMine ? 'Sen: ' : ''}${conversation.lastMessage ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.caption.copyWith(color: unread ? c.text : c.textSecondary, fontWeight: unread ? FontWeight.w700 : null),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(conversation.timeLabel(DateTime.now()), style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return ClipRRect(
      borderRadius: ThRadius.brXl,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.isMobile ? 250 : 270),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            const Positioned.fill(child: AppImage(Img.greenHerd)),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF206100A), Color(0xA606100A), Color(0x1406100A)], stops: [0, 0.45, 1])),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(context.isMobile ? 22 : 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AppBadge('Türkiye geneli', tone: Tone.gold, icon: AppIcons.pinFill, solid: true),
                  const SizedBox(height: 12),
                  Text('Hayvan Alım-Satımı', style: (context.isMobile ? tt.h2 : tt.displaySm.copyWith(fontSize: 40)).copyWith(color: Colors.white)),
                  const SizedBox(height: 6),
                  Text('Güvenilir alıcı ve satıcılarla doğrudan buluş.', style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => context.go('/ilanlar/hayvan'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2BC47A), foregroundColor: const Color(0xFF06100A)),
                    icon: const Icon(AppIcons.cow, size: 19),
                    label: const Text('İlanları Gör'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aşı / görev satırı.
class TaskRow extends StatelessWidget {
  const TaskRow(this.task, {super.key, this.trailing});

  final HerdTask task;

  /// Satır sonundaki işlemler (sürü takviminde "yapıldı" ve "sil").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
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
          Container(
            width: 48,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brSm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(task.day, style: context.tt.title.copyWith(color: fg, height: 1.1)),
                Text(task.month, style: context.tt.caption.copyWith(color: fg, fontSize: 11, height: 1.1)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.textStrong)),
                Text(task.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          if (badge != null) ...[const SizedBox(width: 8), AppBadge(badge.$1, tone: badge.$2)],
          ?trailing,
        ],
      ),
    );
  }
}

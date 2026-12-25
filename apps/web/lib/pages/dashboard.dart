import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'landing.dart' show priceText;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final loc = ref.watch(locationProvider);
    final nearby = allListings.where((l) => l.city == loc.split(' / ').first).toList();

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          title: 'Yaklaşan işler',
          icon: AppIcons.calendar,
          trailing: TextButton(onPressed: () => context.go('/suru-yonetimi'), child: const Text('Takvim')),
          child: Column(children: [for (final t in vaccineTasks.take(3)) TaskRow(t)]),
        ),
        const SizedBox(height: 16),
        Panel(
          title: 'Piyasa endeksi',
          icon: AppIcons.market,
          trailing: const SampleNote(),
          child: Column(
            children: [
              for (final m in marketPrices.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [Text(m.name, style: tt.label.copyWith(color: c.text)), Text(m.unit, style: tt.caption.copyWith(color: c.textMuted))],
                        ),
                      ),
                      Sparkline(m.series, width: 64, height: 28, color: m.change < 0 ? c.danger : c.brandText),
                      const SizedBox(width: 12),
                      SizedBox(width: 62, child: Text(priceText(m.price), textAlign: TextAlign.right, style: tt.label.copyWith(color: c.textStrong))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          title: 'Bugünkü süt',
          icon: AppIcons.dairy,
          trailing: const DeltaBadge(4.2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('712 litre', style: tt.h2.copyWith(color: c.textStrong)),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (context, k) => Sparkline(milkYield30, width: k.maxWidth, height: 74, color: c.sky)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => context.go('/suru-yonetimi'), child: const Text('Sürüme Git')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          title: 'Son mesajlar',
          icon: AppIcons.messages,
          trailing: TextButton(onPressed: () => context.go('/mesajlar'), child: const Text('Tümü')),
          child: Column(
            children: [
              for (final p in chatPreviews.take(3))
                InkWell(
                  onTap: () => context.go('/mesajlar'),
                  borderRadius: ThRadius.brSm,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        InitialsAvatar(p.name),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                              Text(p.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(p.time, style: tt.caption.copyWith(color: c.textMuted, fontSize: 11.5)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Callout(
          title: '7/24 acil veteriner',
          text: 'Güç doğum veya ani hastalıkta en yakın hekime ulaş.',
          icon: AppIcons.firstAid,
          tone: Tone.danger,
          action: FilledButton(onPressed: () => context.go('/veteriner-hizmetleri'), style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white), child: const Text('Hekim Bul')),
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
                  for (final (icon, label, sub, path) in _cats) SizedBox(width: w.floorToDouble(), height: 158, child: CategoryTile(icon: icon, label: label, subtitle: sub, onTap: () => context.go(path))),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 34),
        SectionHeader('Öne Çıkan İlanlar', actionLabel: 'Tümünü Gör', onAction: () => context.go('/ilanlar/hayvan')),
        Reveal(
          delay: 140,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Son satır yarım kalmasın: 4 sütunda 8, daha darında 6 ilan.
              final cols = math.min(4, (constraints.maxWidth + 16) ~/ (238 + 16));
              return ResponsiveGrid(minItemWidth: 238, maxColumns: 4, children: [for (final l in featuredListings.take(cols == 4 ? 8 : 6)) ListingCard(l)]);
            },
          ),
        ),
        const SizedBox(height: 34),
        SectionHeader('Yakınındaki ilanlar', subtitle: loc),
        if (nearby.isEmpty)
          Callout(title: 'Bu konumda henüz ilan yok', text: 'Üst bardan başka bir konum seçebilir veya ilk ilanı sen verebilirsin.', action: FilledButton(onPressed: () => context.go('/ilan-ver'), child: const Text('İlan Ver')))
        else
          ResponsiveGrid(minItemWidth: 340, maxColumns: 2, children: [for (final l in nearby.take(6)) ListingRowCard(l)]),
      ],
    );

    return PageBody(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Merhaba ${ref.watch(profileProvider).firstName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.isMobile ? tt.h2 : tt.h1),
                  const SizedBox(height: 3),
                  Text('Çiftliğinde bugün 2 yeni teklif ve 1 yaklaşan aşı var.', style: tt.body.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ],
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

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return ClipRRect(
      borderRadius: ThRadius.brXl,
      child: SizedBox(
        height: context.isMobile ? 250 : 270,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const AppImage(Img.greenHerd),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF206100A), Color(0xA606100A), Color(0x1406100A)], stops: [0, 0.45, 1])),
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
  const TaskRow(this.task, {super.key});

  final VaccineTask task;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final due = task.tone == 'due';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: due ? c.dangerSoft : c.brandSoft, borderRadius: ThRadius.brSm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(task.day, style: context.tt.title.copyWith(color: due ? c.danger : c.brandText, height: 1.1)),
                Text(task.month, style: context.tt.caption.copyWith(color: due ? c.danger : c.brandText, fontSize: 11, height: 1.1)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.textStrong)),
                Text(task.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          if (due) const AppBadge('2 gün', tone: Tone.danger),
        ],
      ),
    );
  }
}

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'audit.dart';
import 'content.dart';
import 'disputes.dart';
import 'health.dart';
import 'listings.dart';
import 'members.dart';
import 'prices.dart';
import 'reports.dart';
import 'settings.dart';
import 'shared.dart';
import 'showcase.dart';
import 'tickets.dart';
import 'verifications.dart';

/// Karar ya da yanıt bekleyen işler.
enum _Queue {
  listings('İlan onayı', AppIcons.clipboard, ListingQueuePage()),
  verifications('Doğrulamalar', AppIcons.verified, VerificationQueuePage()),
  reports('Şikâyetler', AppIcons.flag, ReportQueuePage()),
  disputes('Uyuşmazlıklar', AppIcons.scales, DisputeListPage()),
  tickets('Destek', AppIcons.headset, TicketListPage());

  const _Queue(this.label, this.icon, this.page);

  final String label;
  final IconData icon;
  final Widget page;

  int waiting(AdminOverview o) => switch (this) {
    listings => o.pendingListings,
    verifications => o.pendingVerifications,
    reports => o.openReports,
    disputes => o.openDisputes,
    tickets => o.openTickets,
  };
}

/// Yönetim ve moderasyon paneli; yalnızca ekip görür. Bekleyen işler en üstte durur,
/// her bölüm kendi sayfasında açılır.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  Future<void> _refresh(WidgetRef ref) => pullToRefresh(() {
    refreshQueues(ref);
    ref.invalidate(adminHealthProvider);
  }, () => ref.read(adminOverviewProvider.future));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    if (account.value case AppUser(isStaff: true, :final isAdmin)) {
      return AppPage(
        title: 'Yönetim Paneli',
        spacing: 22,
        onRefresh: () => _refresh(ref),
        children: _panel(context, ref, isAdmin: isAdmin),
      );
    }
    return AppPage(
      title: 'Yönetim Paneli',
      children: [
        AsyncBody(
          account,
          onRetry: () => ref.invalidate(accountProvider),
          builder: (me) => me == null
              ? const SignInPanel(
                  title: 'Bu alan ekibe özel',
                  text: 'Yönetim panelini açmak için ekip hesabınla giriş yap.',
                )
              : EmptyState(
                  title: 'Bu alan ekibe özel',
                  text: 'Yönetim panelini yalnızca TarımHayat ekibi kullanabilir.',
                  icon: AppIcons.lock,
                  action: FilledButton(onPressed: () => context.go('/ana-sayfa'), child: const Text('Ana Sayfaya Dön')),
                ),
        ),
      ],
    );
  }

  List<Widget> _panel(BuildContext context, WidgetRef ref, {required bool isAdmin}) {
    final overview = ref.watch(adminOverviewProvider);
    MenuTile section(IconData icon, String title, String subtitle, Widget page) =>
        MenuTile(icon: icon, title: title, subtitle: subtitle, onTap: () => openSection<void>(context, page));
    return [
      MenuGroup(
        title: 'Bekleyen işler',
        children: [
          for (final q in _Queue.values)
            _QueueTile(
              q,
              waiting: switch (overview.value) {
                final o? => q.waiting(o),
                null => null,
              },
            ),
        ],
      ),
      AsyncBody(
        overview,
        onRetry: () => _refresh(ref),
        loading: const _TileSkeletons(),
        builder: (o) => TileGrid(
          columns: 2,
          children: [
            StatTile(
              label: 'Yeni ilan (bugün)',
              value: Fmt.count(o.listingsToday),
              icon: AppIcons.listings,
              delta: o.listingsDeltaPct,
            ),
            StatTile(
              label: 'Yeni üye (bugün)',
              value: Fmt.count(o.membersToday),
              icon: AppIcons.users,
              delta: o.membersDeltaPct,
              tone: Tone.sky,
            ),
            StatTile(
              label: 'Emanetteki tutar',
              value: Fmt.priceCompact(o.escrowTotal),
              icon: AppIcons.wallet,
              tone: Tone.gold,
            ),
            StatTile(
              label: 'Açık uyuşmazlık',
              value: Fmt.count(o.openDisputes),
              icon: AppIcons.warning,
              tone: Tone.danger,
            ),
          ],
        ),
      ),
      const HealthTile(),
      MenuGroup(
        title: 'Yönetim',
        children: [
          section(AppIcons.users, 'Üyeler', 'Ara, profiline bak', const MemberListPage()),
          section(AppIcons.market, 'Piyasa fiyatı', 'Ürün ve bölge fiyatlarını gir', const PriceFormPage()),
          section(AppIcons.article, 'İçerik', 'Sorular, dersler, seminerler, notlar', const ContentMenuPage()),
          section(AppIcons.crown, 'Vitrin', 'Ana sayfada öne çıkan ilanlar', const ShowcasePage()),
          if (isAdmin) ...[
            section(AppIcons.gear, 'Ayarlar', 'Sınırlar, süreler, iletişim bilgileri', const SettingsPage()),
            section(AppIcons.history, 'Son işlemler', 'Ekibin yaptığı değişiklikler', const AuditPage()),
          ],
        ],
      ),
      if (overview.value case final o?)
        Panel(
          title: 'Günlük ilan hacmi',
          icon: AppIcons.chartBar,
          child: o.dailyListings.every((d) => d.count == 0)
              ? const EmptyState(
                  title: 'Henüz ilan yok',
                  text: 'Son 14 günde verilen ilanlar burada grafik olarak görünür.',
                  icon: AppIcons.chartBar,
                  compact: true,
                )
              : LineAreaChart(
                  values: [for (final d in o.dailyListings) d.count.toDouble()],
                  labels: [for (final d in o.dailyListings) Fmt.dateShort(d.day)],
                  height: 190,
                ),
        ),
    ];
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile(this.queue, {required this.waiting});

  final _Queue queue;

  /// Bekleyen iş sayısı; henüz bilinmiyorsa null.
  final int? waiting;

  @override
  Widget build(BuildContext context) {
    final count = waiting ?? 0;
    return MenuTile(
      icon: queue.icon,
      title: queue.label,
      subtitle: waiting == 0 ? 'Bekleyen yok' : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (count > 0) AppBadge(Fmt.count(count), tone: Tone.warning),
          const OpenArrow(),
        ],
      ),
      onTap: () => openSection<void>(context, queue.page),
    );
  }
}

class _TileSkeletons extends StatelessWidget {
  const _TileSkeletons();

  @override
  Widget build(BuildContext context) => TileGrid(
    columns: 2,
    children: [
      for (var i = 0; i < 4; i++)
        const Panel(
          padding: EdgeInsets.all(14),
          child: Shimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 11,
              children: [
                SkeletonBox(width: 36, height: 36, radius: 11),
                SkeletonBox(width: 70, height: 20),
                SkeletonBox(width: 104, height: 12),
              ],
            ),
          ),
        ),
    ],
  );
}

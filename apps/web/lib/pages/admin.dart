import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/browser.dart';
import '../app/icons.dart';
import '../widgets/disputes.dart';
import '../widgets/documents.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_results.dart' show Pager;
import '../widgets/listing_widgets.dart';
import '../widgets/thread.dart';
import '../widgets/ui.dart';
import 'education.dart' show CourseCover;

/// Listenin altındaki sayfa düğmeleri; tek sayfada görünmez.
Widget _pager(Paged<Object?> paged, ValueChanged<int> onPage) =>
    paged.totalPages <= 1 ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 14), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Pager(page: paged.page, last: paged.totalPages, onPage: onPage))));

enum _Tab {
  listings('İlan onayı'),
  verifications('Doğrulamalar'),
  reports('Şikâyetler'),
  disputes('Uyuşmazlıklar'),
  tickets('Destek'),
  members('Üyeler'),
  prices('Piyasa fiyatı'),
  content('İçerik'),
  settings('Ayarlar');

  const _Tab(this.label);

  final String label;

  /// Sekmede bekleyen iş sayısı.
  int waiting(AdminOverview o) => switch (this) {
        listings => o.pendingListings,
        verifications => o.pendingVerifications,
        reports => o.openReports,
        disputes => o.openDisputes,
        tickets => o.openTickets,
        _ => 0,
      };
}

/// Bir iş sonuçlanınca kuyruklar ve üstteki sayılar yenilenir.
void _refreshQueues(WidgetRef ref) => ref
  ..invalidate(adminOverviewProvider)
  ..invalidate(adminListingQueueProvider)
  ..invalidate(adminVerificationsProvider)
  ..invalidate(adminReportsProvider)
  ..invalidate(adminDisputePageProvider)
  ..invalidate(adminTicketPageProvider);

/// Yönetim ve moderasyon paneli; yalnızca ekip görür.
class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({super.key});

  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  _Tab _tab = _Tab.listings;

  void _refresh() {
    _refreshQueues(ref);
    ref
      ..invalidate(adminHealthProvider)
      ..invalidate(adminUserPageProvider)
      ..invalidate(adminContentProvider)
      ..invalidate(adminSettingsProvider)
      ..invalidate(adminAuditProvider);
  }

  Widget _panel(bool isAdmin) {
    final overview = ref.watch(adminOverviewProvider);
    final tabs = [for (final t in _Tab.values) if (t != _Tab.settings || isAdmin) t];
    String label(_Tab t) {
      final waiting = overview.hasValue ? t.waiting(overview.requireValue) : 0;
      return waiting > 0 ? '${t.label} (${Fmt.count(waiting)})' : t.label;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AsyncBody(
          overview,
          onRetry: () => ref.invalidate(adminOverviewProvider),
          loading: const LoadingBox(height: 146),
          builder: (o) => ResponsiveGrid(
            minItemWidth: 150,
            maxColumns: 4,
            children: [
              StatTile(label: 'Yeni ilan (bugün)', value: Fmt.count(o.listingsToday), icon: AppIcons.listings, delta: o.listingsDeltaPct),
              StatTile(label: 'Yeni üye (bugün)', value: Fmt.count(o.membersToday), icon: AppIcons.users, delta: o.membersDeltaPct, tone: Tone.sky),
              StatTile(label: 'Emanetteki tutar', value: Fmt.priceCompact(o.escrowTotal), icon: AppIcons.wallet, tone: Tone.gold),
              StatTile(label: 'Açık uyuşmazlık', value: Fmt.count(o.openDisputes), icon: AppIcons.warning, tone: Tone.danger),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PillTabs(labels: [for (final t in tabs) label(t)], index: tabs.indexOf(_tab), onChanged: (i) => setState(() => _tab = tabs[i])),
        ),
        const SizedBox(height: 18),
        switch (_tab) {
          _Tab.listings => const _ListingsTab(),
          _Tab.verifications => const _VerificationsTab(),
          _Tab.reports => const _ReportsTab(),
          _Tab.disputes => const _DisputesTab(),
          _Tab.tickets => const _TicketsTab(),
          _Tab.members => _MembersTab(isAdmin: isAdmin),
          _Tab.prices => const _PricesTab(),
          _Tab.content => const _ContentTab(),
          _Tab.settings => const _SettingsTab(),
        },
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    return PageBody(
      children: [
        PageHeader(
          title: 'Yönetim Paneli',
          subtitle: 'Moderasyon, doğrulama ve sistem durumu',
          icon: AppIcons.gauge,
          actions: [
            if (account.value?.isStaff ?? false) OutlinedButton.icon(onPressed: _refresh, icon: const Icon(AppIcons.swap, size: 17), label: const Text('Yenile')),
          ],
        ),
        AsyncBody(
          account,
          onRetry: () => ref.invalidate(accountProvider),
          builder: (me) => switch (me) {
            null => const SignInPanel(title: 'Bu alan ekibe özel', text: 'Yönetim panelini açmak için ekip hesabınla giriş yap.'),
            AppUser(isStaff: false) => EmptyState(
                title: 'Bu alan ekibe özel',
                text: 'Yönetim panelini yalnızca TarımHayat ekibi kullanabilir.',
                icon: AppIcons.lock,
                action: FilledButton(onPressed: () => context.go('/ana-sayfa'), child: const Text('Panoma Dön')),
              ),
            _ => _panel(me.isAdmin),
          },
        ),
      ],
    );
  }
}

// ── Ortak parçalar ──────────────────────────────────────────────────────────

/// Gerekçeyi sorar ve [onSave] ile işler; sunucu kabul etmezse pencere ve yazılan yerinde kalır.
Future<void> _withReason(BuildContext context, {required String title, required String submit, required String subtitle, required Future<void> Function(String reason) onSave, required String success, String? hint, bool required = true}) async {
  final done = await saveDialog(
    context,
    title: title,
    subtitle: subtitle,
    icon: AppIcons.edit,
    submit: submit,
    fields: [FieldSpec('reason', 'Gerekçe', hint: hint, lines: 4, required: required, validator: (s) => s.length > 500 ? 'En fazla 500 karakter yazabilirsin' : null)],
    onSave: (v, _) => onSave(v['reason']!),
  );
  if (done && context.mounted) showToast(context, success);
}

/// Kuyruk satırı. Geniş ekranda düğmeler sağda, dar ekranda altta durur.
class _QueueTile extends StatelessWidget {
  const _QueueTile({required this.leading, required this.title, this.lines = const [], this.badges = const [], this.actions = const [], this.onTap});

  final Widget leading;
  final String title;
  final List<String> lines;
  final List<Widget> badges;
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final buttons = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [Text(title, style: tt.label.copyWith(color: c.textStrong)), ...badges],
                    ),
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(line, maxLines: 6, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
                      ),
                    if (!context.isDesktop && actions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: buttons),
                  ],
                ),
              ),
              if (context.isDesktop && actions.isNotEmpty) ...[const SizedBox(width: 14), buttons],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox(this.icon, {this.tone = Tone.brand});

  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(width: 42, height: 42, decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brSm), child: Icon(icon, size: 20, color: fg));
  }
}

/// Onay ve ret düğmeleri; karar işlenene kadar kilitli kalır.
class _DecisionButtons extends StatefulWidget {
  const _DecisionButtons(this.onDecide);

  final Future<void> Function(bool approve) onDecide;

  @override
  State<_DecisionButtons> createState() => _DecisionButtonsState();
}

class _DecisionButtonsState extends State<_DecisionButtons> {
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    setState(() => _busy = true);
    try {
      await widget.onDecide(approve);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(tooltip: 'Onayla', onPressed: _busy ? null : () => _decide(true), style: IconButton.styleFrom(backgroundColor: c.successSoft), icon: Icon(AppIcons.check, size: 17, color: c.success)),
        const SizedBox(width: 6),
        IconButton(tooltip: 'Reddet', onPressed: _busy ? null : () => _decide(false), style: IconButton.styleFrom(backgroundColor: c.dangerSoft), icon: Icon(AppIcons.close, size: 17, color: c.danger)),
      ],
    );
  }
}

class _BackToList extends StatelessWidget {
  const _BackToList(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextButton.icon(onPressed: onPressed, icon: const Icon(AppIcons.arrowLeft, size: 17), label: const Text('Listeye dön')),
        ),
      );
}

// ── İlan onayı ──────────────────────────────────────────────────────────────

Tone _riskTone(int risk) => risk > 60 ? Tone.danger : (risk > 30 ? Tone.warning : Tone.success);

class _ListingsTab extends ConsumerWidget {
  const _ListingsTab();

  Future<void> _decide(BuildContext context, WidgetRef ref, Listing listing, bool approve) async {
    final repo = ref.read(listingRepositoryProvider);
    if (approve) {
      await runAction(context, () => repo.setStatus(listing.id, ListingStatus.active), success: 'İlan yayına alındı.');
    } else {
      await _withReason(
        context,
        title: 'İlanı Reddet',
        submit: 'Reddet',
        subtitle: 'Gerekçe üyeye gönderilir; ilanı düzeltip yeniden yollayabilir',
        hint: 'Örn. Açıklamada telefon numarası var. Numarayı kaldırıp yeniden gönderebilirsin.',
        onSave: (reason) => repo.setStatus(listing.id, ListingStatus.rejected, reason: reason),
        success: 'İlan reddedildi, gerekçe üyeye gönderildi.',
      );
    }
    if (context.mounted) _refreshQueues(ref);
  }

  Future<void> _review(BuildContext context, WidgetRef ref, ListingDetail detail) async {
    final approve = await showDialog<bool>(context: context, builder: (_) => _ReviewDialog(detail));
    if (approve != null && context.mounted) await _decide(context, ref, detail.listing, approve);
  }

  Widget _row(BuildContext context, WidgetRef ref, ListingDetail detail) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    final risk = detail.riskScore;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
      child: InkWell(
        onTap: () => _review(context, ref, detail),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 68, height: 52, child: ListingVisual(l, iconSize: 24))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                    Text([?l.seller?.displayName, l.location].join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (risk != null && !context.isMobile) ...[AppBadge('Risk %$risk', tone: _riskTone(risk)), const SizedBox(width: 12)],
              _DecisionButtons((approve) => _decide(context, ref, l, approve)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(adminListingQueueProvider);
    final moderation = Panel(
      title: 'İlan onay kuyruğu',
      icon: AppIcons.clipboard,
      trailing: queue.hasValue ? AppBadge('${queue.requireValue.totalLabel} bekliyor', tone: queue.requireValue.isEmpty ? Tone.success : Tone.warning) : null,
      child: AsyncBody(
        queue,
        compact: true,
        onRetry: () => ref.invalidate(adminListingQueueProvider),
        builder: (q) => q.isEmpty
            ? const EmptyState(title: 'Kuyruk boş', text: 'Onay bekleyen ilan yok. Riskli bulunan ve çok şikâyet alan ilanlar buraya düşer.', icon: AppIcons.checkCircle, compact: true)
            : Column(
                children: [
                  for (final d in q.items) _row(context, ref, d),
                  if (q.hasMore)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text('Sırada ${Fmt.count(q.total - q.items.length)} ilan daha var; bunlar sonuçlandıkça listeye gelir.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
                    ),
                ],
              ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (context.isDesktop)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 5, child: moderation), const SizedBox(width: 18), const Expanded(flex: 3, child: _HealthPanel())])
        else ...[moderation, const SizedBox(height: 18), const _HealthPanel()],
        const SizedBox(height: 18),
        Panel(
          title: 'Günlük ilan hacmi',
          icon: AppIcons.chartBar,
          child: AsyncBody(
            ref.watch(adminOverviewProvider),
            compact: true,
            onRetry: () => ref.invalidate(adminOverviewProvider),
            builder: (o) => o.dailyListings.every((d) => d.count == 0)
                ? const EmptyState(title: 'Henüz ilan yok', text: 'Son 14 günde verilen ilanlar burada grafik olarak görünür.', icon: AppIcons.chartBar, compact: true)
                : LineAreaChart(
                    values: [for (final d in o.dailyListings) d.count.toDouble()],
                    labels: [for (final d in o.dailyListings) Fmt.dateShort(d.day)],
                    height: 230,
                  ),
          ),
        ),
      ],
    );
  }
}

/// İlanın onaydan önce gösterilen ayrıntısı; true onay, false ret döner.
class _ReviewDialog extends StatelessWidget {
  const _ReviewDialog(this.detail);

  final ListingDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    void open(String route) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.go(route);
    }

    return AppDialog(
      title: l.title,
      subtitle: 'İlan ${l.publicNo}  •  ${l.kind.label}  •  ${Fmt.dateTime(l.createdAt)}',
      icon: kindIcon(l.kind),
      width: 700,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat')),
        OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Reddet')),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Onayla')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (detail.riskReasons.isNotEmpty) ...[
            Callout(title: 'Risk %${detail.riskScore ?? 0}', text: detail.riskReasons.join('  •  '), icon: AppIcons.warning, tone: _riskTone(detail.riskScore ?? 0)),
            const SizedBox(height: 14),
          ],
          if (detail.photos.isEmpty)
            Text('Fotoğraf eklenmemiş.', style: tt.bodySm.copyWith(color: c.textMuted))
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in detail.photos)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 290, height: 218, child: StoredImage(p.path))),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(l.priceLabel, style: tt.price.copyWith(color: c.brandText))),
              IconLabel(AppIcons.pin, l.location),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(detail.description.isEmpty ? 'Açıklama yazılmamış.' : detail.description, style: tt.body.copyWith(color: c.text)),
          if (l.specs.attributes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final e in l.specs.attributes.entries) AppBadge('${e.key}: ${e.value}', tone: Tone.neutral)]),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (l.seller case final seller?) TextButton.icon(onPressed: () => open('/uye/${seller.id}'), icon: const Icon(AppIcons.profile, size: 17), label: Text(seller.displayName)),
              TextButton.icon(onPressed: () => open(l.routePath), icon: const Icon(AppIcons.arrowUpRight, size: 17), label: const Text('İlan sayfası')),
            ],
          ),
        ],
      ),
    );
  }
}

class _HealthPanel extends ConsumerWidget {
  const _HealthPanel();

  static const _jobNames = <String, String>{
    'aggregate_listing_views': 'Görüntülenme toplamları',
    'cleanup_platform': 'Eski kayıtların temizliği',
    'escrow_housekeeping': 'Emanet süreleri',
    'expire_listings': 'Süresi dolan ilanlar',
    'expire_offers': 'Süresi dolan teklifler',
    'maintain_partitions': 'Kayıt tablolarının bakımı',
    'notify_price_drops': 'Fiyat düştü bildirimleri',
    'notify_saved_searches': 'Kayıtlı arama bildirimleri',
    'record_listing_prices': 'İlanlardan ortalama fiyat',
    'refresh_listing_facets': 'Filtre sayıları',
    'refresh_response_stats': 'Yanıt süresi ölçümü',
    'send_herd_reminders': 'Sürü hatırlatmaları',
    'send_webinar_reminders': 'Seminer hatırlatmaları',
    'service_housekeeping': 'Randevu ve çağrı bakımı',
  };

  /// En seyrek görev günde bir çalışır; bundan uzun sessizlik durduğunu gösterir.
  static const _silence = Duration(hours: 26);

  /// Otomatik görevlerin durumu. Sunucu hiç çalışmamış görevi bildirmez; onu [_jobNames]
  /// ele verir. [since] oturum sahibinin üyelik günüdür: site en az o kadar eskidir, daha
  /// yeniyse çalışmamış görev arıza değil ilk saatini bekliyor sayılır.
  Widget _jobs(BuildContext context, List<({String job, DateTime? lastRunAt, String? error})> jobs, DateTime? since) {
    final c = context.c;
    final tt = context.tt;
    bool old(DateTime? t) => t != null && DateTime.now().difference(t) > _silence;
    final failed = [for (final j in jobs) if (j.error != null) j];
    final stopped = [for (final j in jobs) if (j.error == null && old(j.lastRunAt)) j];
    final ran = {for (final j in jobs) if (j.lastRunAt != null) j.job};
    final never = [for (final e in _jobNames.entries) if (!ran.contains(e.key)) e.value].join(', ');
    final neverIsBad = never.isNotEmpty && old(since);
    final problems = [
      if (failed.isNotEmpty) '${failed.length} hata verdi',
      if (stopped.isNotEmpty) '${stopped.length} durdu',
      if (neverIsBad) ran.isEmpty ? 'hiçbiri çalışmadı' : '${_jobNames.keys.where((k) => !ran.contains(k)).length} hiç çalışmadı',
    ];
    final (icon, color, title) = problems.isNotEmpty
        ? (AppIcons.warning, c.danger, 'Otomatik görevler: ${problems.join(', ')}')
        : ran.isEmpty
            ? (AppIcons.clock, c.textMuted, 'Otomatik görevler henüz çalışmadı')
            : (AppIcons.checkCircle, c.success, never.isEmpty ? '${ran.length} otomatik görevin hepsi sorunsuz çalıştı' : 'Şimdiye kadar çalışan ${ran.length} otomatik görev sorunsuz');
    Widget line(String text, Color color) => Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(text, style: tt.caption.copyWith(color: color)));
    String last(DateTime? t) => t == null ? 'hiç çalışmadı' : 'son çalışma ${Fmt.dateTime(t)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Icon(icon, size: 17, color: color), const SizedBox(width: 8), Expanded(child: Text(title, style: tt.bodySm.copyWith(color: c.textSecondary)))],
        ),
        for (final j in failed) line('${_jobNames[j.job] ?? j.job}: ${j.error} (${last(j.lastRunAt)})', c.danger),
        for (final j in stopped) line('${_jobNames[j.job] ?? j.job}: ${last(j.lastRunAt)}', c.danger),
        if (neverIsBad)
          line('Hiç çalışmayanlar: $never', c.danger)
        else if (ran.isEmpty)
          line('Site yeni kurulduysa ilk görevler birkaç dakika içinde, günlük olanlar gece çalışır. Yarın da bu yazıyı görürsen görevler kurulmamış demektir.', c.textMuted)
        else if (never.isNotEmpty)
          line('İlk çalışma saatini bekleyenler (günde bir çalışır): $never', c.textMuted),
        if (stopped.isNotEmpty || neverIsBad) line('Görevler durunca süresi dolan ilanlar yayında kalır, hatırlatmalar gitmez. Supabase panelinden projenin duraklatılmadığına ve veritabanının dolmadığına bak.', c.textSecondary),
      ],
    );
  }

  Widget _bar(BuildContext context, String name, String value, double part) {
    final c = context.c;
    final tt = context.tt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [Expanded(child: Text(name, style: tt.body.copyWith(color: c.textSecondary))), Text(value, style: tt.label)]),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: ThRadius.brPill, child: LinearProgressIndicator(value: part.clamp(0, 1).toDouble(), minHeight: 7, backgroundColor: c.fill, color: c.brandText)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hesap bilgisi panel açılmadan önce yüklenmiştir.
    final since = ref.watch(accountProvider).value?.profile.summary.memberSince;
    return Panel(
      title: 'Sistem sağlığı',
      icon: AppIcons.gauge,
      child: AsyncBody(
        ref.watch(adminHealthProvider),
        compact: true,
        onRetry: () => ref.invalidate(adminHealthProvider),
        builder: (h) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (h.avgApiMs case final ms?) _bar(context, 'Ortalama yanıt süresi', '${Fmt.number(ms, decimals: 1)} ms', ms / 200),
            _bar(context, 'Veritabanı boyutu', '${Fmt.number(h.databaseMb)} / ${Fmt.number(h.databaseLimitMb)} MB', h.databaseMb / h.databaseLimitMb),
            if (h.cacheHitPct case final pct?) _bar(context, 'Bellekten okuma', Fmt.percent(pct), pct / 100),
            if (h.maxConnections > 0) _bar(context, 'Anlık bağlantı', '${Fmt.count(h.connections)} / ${Fmt.count(h.maxConnections)}', h.connections / h.maxConnections),
            const SizedBox(height: 8),
            _jobs(context, h.jobs, since),
          ],
        ),
      ),
    );
  }
}

// ── Doğrulamalar ────────────────────────────────────────────────────────────

class _VerificationsTab extends ConsumerWidget {
  const _VerificationsTab();

  /// Rozetin sitede yanında duracağı ad: işletme belgesinde kurumun adı, ötekilerde
  /// yasal addan farklıysa üyenin görünen adı.
  static String? _shownAs(VerificationRequest v) {
    if (v.type == VerificationType.company) return 'Sitedeki kurum: ${v.user?.organizationName ?? 'yok, üye henüz kurum açmamış'}';
    final shown = v.user?.displayName;
    return shown == null || shown == v.fullName ? null : 'Sitede görünen ad: $shown';
  }

  Future<void> _decide(BuildContext context, WidgetRef ref, VerificationRequest v, bool approve) async {
    final repo = ref.read(adminRepositoryProvider);
    if (!approve) {
      await _withReason(
        context,
        title: 'Belgeyi Reddet',
        submit: 'Reddet',
        subtitle: 'Gerekçe üyeye gönderilir; yeni belge yükleyebilir',
        hint: 'Örn. Belge okunmuyor. Daha net bir fotoğraf yükleyebilir misin?',
        onSave: (reason) => repo.reviewVerification(v.id, approve: false, reason: reason),
        success: 'Reddedildi, gerekçe üyeye gönderildi.',
      );
    } else {
      final name = v.fullName ?? v.user?.displayName ?? 'Üye';
      final ok = await confirmDialog(
        context,
        title: 'Belge onaylansın mı?',
        text: ['$name adlı üyeye "${v.type.badgeLabel}" rozeti verilecek. Belgedeki adın aynı olduğunu kontrol et.', ?_shownAs(v)].join('\n\n'),
        action: 'Onayla',
        icon: AppIcons.verified,
      );
      if (!ok || !context.mounted) return;
      await runAction(context, () => repo.reviewVerification(v.id, approve: true), success: 'Onaylandı; rozet üyenin profiline işlendi.');
    }
    if (context.mounted) _refreshQueues(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Panel(
      title: 'Doğrulama başvuruları',
      icon: AppIcons.verified,
      child: AsyncBody(
        ref.watch(adminVerificationsProvider),
        compact: true,
        onRetry: () => ref.invalidate(adminVerificationsProvider),
        builder: (page) => page.isEmpty
            ? const EmptyState(title: 'Bekleyen başvuru yok', text: 'Üyelerin yüklediği kimlik, ÇKS, diploma ve şirket belgeleri burada incelenir.', icon: AppIcons.idCard, compact: true)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Belgeyi aç, adla eşleştiğini kontrol et, sonra karar ver.', style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
                  for (final v in page.items)
                    _QueueTile(
                      leading: _IconBox(v.documentPath.toLowerCase().endsWith('.pdf') ? AppIcons.pdf : AppIcons.idCard),
                      title: v.fullName ?? v.user?.displayName ?? 'Üye',
                      badges: [AppBadge(v.type.label, tone: Tone.sky)],
                      lines: [?_shownAs(v), 'Başvuru: ${Fmt.dateTime(v.createdAt)}', if (v.note case final note?) 'Not: $note'],
                      actions: [
                        if (v.user case final user?) TextButton(onPressed: () => context.go('/uye/${user.id}'), child: const Text('Profil')),
                        OutlinedButton.icon(
                          onPressed: () => showStoredDoc(context, bucket: FileBucket.verificationDocs, path: v.documentPath, title: v.type.label),
                          icon: const Icon(AppIcons.eye, size: 17),
                          label: const Text('Belgeyi Aç'),
                        ),
                        _DecisionButtons((approve) => _decide(context, ref, v, approve)),
                      ],
                    ),
                  if (page.hasMore) _More(page.total - page.items.length),
                ],
              ),
      ),
    );
  }
}

/// Kuyruğun görünmeyen kısmı; üsttekiler sonuçlandıkça listeye gelir.
class _More extends StatelessWidget {
  const _More(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text('Sırada ${Fmt.count(count)} kayıt daha var; bunlar sonuçlandıkça listeye gelir.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
      );
}

// ── Şikâyetler ──────────────────────────────────────────────────────────────

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  Future<void> _resolve(BuildContext context, WidgetRef ref, ReportEntry r, String action) async {
    final repo = ref.read(adminRepositoryProvider);
    if (action == 'remove') {
      final listing = r.targetType == 'listing';
      await _withReason(
        context,
        title: '${r.targetLabel} Kaldırılsın mı?',
        submit: 'Kaldır',
        subtitle: listing ? 'İlan yayından kalkar; yazdığın gerekçe sahibine gönderilir' : 'İçerik sitede görünmez olur; gerekçe yalnızca ekipte kalır',
        required: false,
        onSave: (note) => repo.resolveReport(r.id, action, note: note),
        success: 'Şikâyet sonuçlandı.',
      );
    } else {
      await runAction(context, () => repo.resolveReport(r.id, action), success: action == 'dismiss' ? 'Şikâyet yersiz olarak kapatıldı.' : 'Şikâyet sonuçlandı.');
    }
    if (context.mounted) _refreshQueues(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Panel(
      title: 'Açık şikâyetler',
      icon: AppIcons.flag,
      child: AsyncBody(
        ref.watch(adminReportsProvider),
        compact: true,
        onRetry: () => ref.invalidate(adminReportsProvider),
        builder: (page) => page.isEmpty
            ? const EmptyState(title: 'Açık şikâyet yok', text: 'Üyelerin bildirdiği ilan, yorum, soru ve mesajlar burada toplanır.', icon: AppIcons.checkCircle, compact: true)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final r in page.items)
                    _QueueTile(
                      leading: const _IconBox(AppIcons.flag, tone: Tone.warning),
                      title: '${r.targetLabel}: ${r.reason.label}',
                      badges: [if (r.openCount > 1) AppBadge('${r.openCount} şikâyet', tone: Tone.danger)],
                      lines: [
                        if (r.targetTitle case final text?) '“$text”',
                        if (r.detail case final detail?) 'Açıklama: $detail',
                        'Bildiren: ${r.reporter?.displayName ?? 'Üye'}  •  ${Fmt.dateTime(r.createdAt)}',
                      ],
                      actions: [
                        if (r.targetRoute case final route?) TextButton(onPressed: () => context.go(route), child: const Text('Gör')),
                        ActionButton(label: 'Yersiz', outlined: true, onPressed: () => _resolve(context, ref, r, 'dismiss')),
                        ActionButton(label: 'Gereği Yapıldı', outlined: true, onPressed: () => _resolve(context, ref, r, 'resolve')),
                        if (r.targetType != 'user') ActionButton(label: 'Kaldır', onPressed: () => _resolve(context, ref, r, 'remove')),
                      ],
                    ),
                  if (page.hasMore) _More(page.total - page.items.length),
                ],
              ),
      ),
    );
  }
}

// ── Uyuşmazlıklar ───────────────────────────────────────────────────────────

class _DisputesTab extends ConsumerStatefulWidget {
  const _DisputesTab();

  @override
  ConsumerState<_DisputesTab> createState() => _DisputesTabState();
}

class _DisputesTabState extends ConsumerState<_DisputesTab> {
  bool _open = true;
  int _page = 1;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    if (_selected case final id?) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_BackToList(() => setState(() => _selected = null)), DisputeThread(id)]);
    }
    final key = (open: _open, page: _page);
    return Panel(
      title: 'Uyuşmazlık kayıtları',
      icon: AppIcons.scales,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, open) in const [('Açık', true), ('Sonuçlanan', false)])
                ChoicePill(
                  label: label,
                  selected: _open == open,
                  onTap: () => setState(() {
                    _open = open;
                    _page = 1;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          AsyncBody(
            ref.watch(adminDisputePageProvider(key)),
            compact: true,
            onRetry: () => ref.invalidate(adminDisputePageProvider(key)),
            builder: (page) => page.isEmpty
                ? EmptyState(
                    title: _open ? 'Açık uyuşmazlık yok' : 'Sonuçlanan kayıt yok',
                    text: 'Alıcı ve satıcıların açtığı kayıtlar burada görünür; iki tarafla da buradan yazışırsın.',
                    icon: AppIcons.scales,
                    compact: true,
                  )
                : Column(
                    children: [
                      for (final d in page.items) DisputeRow(d, onTap: () => setState(() => _selected = d.id)),
                      _pager(page, (p) => setState(() => _page = p)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Destek ──────────────────────────────────────────────────────────────────

Tone _ticketTone(TicketStatus status) => switch (status) {
      TicketStatus.open => Tone.warning,
      TicketStatus.answered => Tone.success,
      TicketStatus.closed => Tone.neutral,
    };

class _TicketsTab extends ConsumerStatefulWidget {
  const _TicketsTab();

  @override
  ConsumerState<_TicketsTab> createState() => _TicketsTabState();
}

class _TicketsTabState extends ConsumerState<_TicketsTab> {
  TicketStatus _status = TicketStatus.open;
  int _page = 1;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    if (_selected case final id?) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_BackToList(() => setState(() => _selected = null)), _TicketThread(id)]);
    }
    final key = (status: _status, page: _page);
    return Panel(
      title: 'Destek talepleri',
      icon: AppIcons.headset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in TicketStatus.values)
                ChoicePill(
                  label: s.label,
                  selected: _status == s,
                  onTap: () => setState(() {
                    _status = s;
                    _page = 1;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          AsyncBody(
            ref.watch(adminTicketPageProvider(key)),
            compact: true,
            onRetry: () => ref.invalidate(adminTicketPageProvider(key)),
            builder: (page) => page.isEmpty
                ? const EmptyState(title: 'Burada talep yok', text: 'Yardım sayfasından yazılanlar burada toplanır; öncelikli olanlar üstte durur.', icon: AppIcons.headset, compact: true)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final t in page.items)
                        _QueueTile(
                          leading: _IconBox(t.isLive ? AppIcons.bolt : AppIcons.headset, tone: t.isLive ? Tone.danger : Tone.brand),
                          title: '#${t.publicNo}  •  ${t.topic.label}',
                          badges: [if (t.isLive) const AppBadge('Öncelikli', tone: Tone.danger), if (t.user == null) const AppBadge('Üye değil', tone: Tone.neutral)],
                          lines: [?t.preview, '${t.user?.displayName ?? t.contactName ?? 'Ziyaretçi'}  •  ${Fmt.dateTime(t.createdAt)}'],
                          actions: [OutlinedButton(onPressed: () => setState(() => _selected = t.id), child: Text(t.status == TicketStatus.open ? 'Yanıtla' : 'Aç'))],
                          onTap: () => setState(() => _selected = t.id),
                        ),
                      _pager(page, (p) => setState(() => _page = p)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TicketThread extends ConsumerWidget {
  const _TicketThread(this.id);

  final String id;

  void _refresh(WidgetRef ref) {
    ref.invalidate(ticketProvider(id));
    _refreshQueues(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return AsyncBody(
      ref.watch(ticketProvider(id)),
      onRetry: () => ref.invalidate(ticketProvider(id)),
      builder: (t) {
        final contact = t.contact;
        final byMail = contact != null && contact.contains('@');
        return Panel(
          title: 'Talep #${t.publicNo}  •  ${t.topic.label}',
          icon: AppIcons.headset,
          trailing: AppBadge(t.status.label, tone: _ticketTone(t.status)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${t.user?.displayName ?? t.contactName ?? 'Ziyaretçi'}  •  ${Fmt.dateTime(t.createdAt)}', style: tt.bodySm.copyWith(color: c.textSecondary)),
              if (t.user == null) ...[
                const SizedBox(height: 12),
                Callout(
                  title: 'Bu kişi üye değil',
                  text: contact == null ? 'İletişim bilgisi bırakmamış; buraya yazdığın yanıtı göremez.' : 'Buraya yazdığın yanıt ona ulaşmaz. Yanıtını $contact üzerinden de ilet.',
                  icon: AppIcons.info,
                  tone: Tone.warning,
                  action: contact == null
                      ? null
                      : OutlinedButton.icon(
                          onPressed: () => launchUrl(byMail ? Uri(scheme: 'mailto', path: contact) : Uri.parse(Fmt.phoneUri(contact))),
                          icon: Icon(byMail ? AppIcons.envelope : AppIcons.phone, size: 17),
                          label: Text(byMail ? 'E-posta Yaz' : 'Ara'),
                        ),
                ),
              ],
              const SizedBox(height: 14),
              ThreadMessages(t.messages),
              const SizedBox(height: 14),
              ReplyBox(
                maxLength: 4000,
                hint: t.status == TicketStatus.closed ? 'Talep kapalı; yanıt yazarsan yeniden açılır' : 'Yanıtını yaz',
                onSend: (text) async {
                  final sent = await runAction(context, () => ref.read(supportRepositoryProvider).reply(t.id, text), success: t.user == null ? 'Yanıt kaydedildi.' : 'Yanıt gönderildi.');
                  if (sent && context.mounted) _refresh(ref);
                  return sent;
                },
              ),
              if (t.status != TicketStatus.closed) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionButton(
                    label: 'Talebi Kapat',
                    icon: AppIcons.checkCircle,
                    outlined: true,
                    onPressed: () async {
                      final closed = await runAction(context, () => ref.read(supportRepositoryProvider).close(t.id), success: 'Talep kapatıldı.');
                      if (closed && context.mounted) _refresh(ref);
                    },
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

// ── Üyeler ──────────────────────────────────────────────────────────────────

class _MembersTab extends ConsumerStatefulWidget {
  const _MembersTab({required this.isAdmin});

  final bool isAdmin;

  @override
  ConsumerState<_MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends ConsumerState<_MembersTab> {
  static const _roles = <String, String?>{'Yetki yok': null, 'Moderatör': 'moderator', 'Yönetici': 'admin'};

  final _search = TextEditingController();
  String _query = '';
  int _page = 1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _find() => setState(() {
        _query = _search.text.trim();
        _page = 1;
      });

  Future<void> _suspend(AdminUser u) async {
    final repo = ref.read(adminRepositoryProvider);
    if (!u.isSuspended) {
      await _withReason(
        context,
        title: 'Üyeyi Askıya Al',
        submit: 'Askıya Al',
        subtitle: 'İlanları yayından kalkar; gerekçe ${u.user.displayName} adlı üyeye gönderilir',
        onSave: (reason) => repo.setSuspended(u.user.id, suspended: true, reason: reason),
        success: 'Üye askıya alındı.',
      );
    } else {
      if (!await confirmDialog(context, title: 'Askı kaldırılsın mı?', text: '${u.user.displayName} hesabını yeniden kullanabilir. İlanlarını profilinden kendisi yayınlar.', action: 'Askıyı Kaldır', icon: AppIcons.checkCircle) || !mounted) return;
      await runAction(context, () => repo.setSuspended(u.user.id, suspended: false), success: 'Üyenin hesabı yeniden açıldı.');
    }
    if (!mounted) return;
    ref.invalidate(adminUserPageProvider);
    // Askıya alınanın bekleyen ilanları da kuyruktan düşer.
    _refreshQueues(ref);
  }

  Future<void> _revoke(AdminUser u) async {
    final types = u.revocable;
    final done = await saveDialog(
      context,
      title: 'Rozeti Geri Al',
      subtitle: u.user.displayName,
      icon: AppIcons.verified,
      submit: 'Rozeti Geri Al',
      note: 'Rozet üyenin profilinden ve ilanlarından kalkar. Yazdığın gerekçe üyeye gönderilir; isterse yeni belge yükleyebilir.',
      fields: [
        FieldSpec('type', 'Rozet', options: [for (final t in types) t.badgeLabel]),
        FieldSpec('reason', 'Gerekçe', hint: 'Örn. Belgedeki ad ile hesabındaki ad aynı değil.', lines: 4, validator: (s) => s.length > 500 ? 'En fazla 500 karakter yazabilirsin' : null),
      ],
      onSave: (v, _) => ref.read(adminRepositoryProvider).revokeVerification(u.user.id, types.firstWhere((t) => t.badgeLabel == v['type']), v['reason']!),
    );
    if (!done || !mounted) return;
    showToast(context, 'Rozet geri alındı, gerekçe üyeye gönderildi.');
    ref.invalidate(adminUserPageProvider);
  }

  Future<void> _setRole(AdminUser u) async {
    final done = await saveDialog(
      context,
      title: 'Ekip Yetkisi',
      subtitle: 'Moderatör kuyrukları yönetir; yönetici ayrıca üyeleri, yetkileri ve ayarları değiştirir',
      icon: AppIcons.shield,
      submit: 'Kaydet',
      fields: [FieldSpec('role', u.user.displayName, options: _roles.keys.toList(), initial: _roles.entries.firstWhere((e) => e.value == u.staffRole, orElse: () => _roles.entries.first).key)],
      onSave: (v, _) async {
        final role = _roles[v['role']];
        if (role != u.staffRole) await ref.read(adminRepositoryProvider).setStaff(u.user.id, role);
      },
    );
    if (!done || !mounted) return;
    showToast(context, 'Yetki güncellendi.');
    ref.invalidate(adminUserPageProvider);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(accountProvider).value;
    final key = (query: _query, page: _page);
    return Panel(
      title: 'Üyeler',
      icon: AppIcons.users,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _find(),
                  decoration: const InputDecoration(hintText: 'Ad, e-posta ya da telefon', prefixIcon: Icon(AppIcons.search, size: 19)),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(onPressed: _find, child: const Text('Ara')),
            ],
          ),
          if (!widget.isAdmin) ...[
            const SizedBox(height: 10),
            Text('Üyeyi askıya alma, rozet geri alma ve ekip yetkisi verme yalnızca yöneticilere açıktır.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
          ],
          const SizedBox(height: 10),
          AsyncBody(
            ref.watch(adminUserPageProvider(key)),
            compact: true,
            onRetry: () => ref.invalidate(adminUserPageProvider(key)),
            builder: (page) => page.isEmpty
                ? const EmptyState(title: 'Üye bulunamadı', text: 'Aramayı kısaltmayı ya da telefonun son hanelerini yazmayı dene.', icon: AppIcons.search, compact: true)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${page.totalLabel} üye', style: context.tt.caption.copyWith(color: context.c.textMuted)),
                      for (final u in page.items)
                        _QueueTile(
                          leading: InitialsAvatar(u.user.displayName, size: 42, photo: u.user.avatarPath),
                          title: u.user.displayName,
                          badges: [
                            if (u.isSuspended) const AppBadge('Askıda', tone: Tone.danger),
                            if (u.staffRole case final role?) AppBadge(role == 'admin' ? 'Yönetici' : 'Moderatör', tone: Tone.sky),
                          ],
                          lines: [
                            [u.user.role.label, if (u.fullName != u.user.displayName) ?u.fullName, 'Üyelik: ${Fmt.date(u.user.memberSince)}'].join('  •  '),
                            if (u.phone != null || u.email != null) [if (u.phone case final phone?) Fmt.phonePretty(phone), ?u.email].join('  •  '),
                          ],
                          onTap: () => context.go('/uye/${u.user.id}'),
                          actions: [
                            if (widget.isAdmin && u.user.id != me?.id) ...[
                              if (u.staffRole == null) ActionButton(label: u.isSuspended ? 'Askıyı Kaldır' : 'Askıya Al', outlined: true, onPressed: () => _suspend(u)),
                              if (!u.isSuspended) ActionButton(label: 'Ekip Yetkisi', outlined: true, onPressed: () => _setRole(u)),
                              if (u.revocable.isNotEmpty) ActionButton(label: 'Rozeti Geri Al', outlined: true, onPressed: () => _revoke(u)),
                            ],
                          ],
                        ),
                      _pager(page, (p) => setState(() => _page = p)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Piyasa fiyatı ───────────────────────────────────────────────────────────

class _PricesTab extends ConsumerStatefulWidget {
  const _PricesTab();

  @override
  ConsumerState<_PricesTab> createState() => _PricesTabState();
}

class _PricesTabState extends ConsumerState<_PricesTab> {
  final _source = TextEditingController();

  /// Ürünün kısa adı ya da `bölge:beef` / `bölge:lamb` → fiyat kutusu.
  final _cells = <String, TextEditingController>{};
  DateTime _day = DateTime.now();
  String? _error;

  @override
  void dispose() {
    _source.dispose();
    for (final t in _cells.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save(MarketOverview market) async {
    final bad = <String>[];
    double? read(String key, String label, double max) {
      final raw = _cells[key]?.text.trim() ?? '';
      if (raw.isEmpty) return null;
      final value = Fmt.parse(raw)?.toDouble();
      if (value != null && value > 0 && value <= max) return value;
      bad.add(label);
      return null;
    }

    final products = <String, double>{for (final p in market.products) p.slug: ?read(p.slug, p.name, 99999999)};
    final regions = <RegionalPrice>[];
    for (final r in Region.values) {
      final beef = read('${r.dbValue}:beef', '${r.label} dana', 99999);
      final lamb = read('${r.dbValue}:lamb', '${r.label} kuzu', 99999);
      if (beef != null || lamb != null) regions.add(RegionalPrice(region: r, beef: beef, lamb: lamb));
    }
    final source = _source.text.trim();
    final problem = bad.isNotEmpty
        ? 'Şu fiyatlar okunamadı: ${bad.join(', ')}. Örnek yazım: 1.250,50'
        : source.length < 2 || source.length > 120
            ? 'Fiyatları nereden aldığını yaz (en fazla 120 karakter).'
            : products.isEmpty && regions.isEmpty
                ? 'En az bir fiyat yaz.'
                : null;
    setState(() => _error = problem);
    if (problem != null) return;
    final saved = await runAction(context, () => ref.read(marketRepositoryProvider).savePrices(source: source, day: _day, products: products, regions: regions), success: 'Fiyatlar kaydedildi.');
    if (!saved || !mounted) return;
    for (final t in _cells.values) {
      t.clear();
    }
    ref.invalidate(marketOverviewProvider);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final day = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year - 5), lastDate: now);
    if (day != null && mounted) setState(() => _day = day);
  }

  Widget _cell(String key, {String? hint}) => TextField(
        controller: _cells.putIfAbsent(key, TextEditingController.new),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9., ]'))],
        decoration: InputDecoration(hintText: hint, isDense: true),
      );

  Widget _product(MarketProduct p) {
    final last = p.hasPrice ? ['Son: ${p.priceText}', if (p.day case final day?) Fmt.date(day), if (p.fromListings) 'ilanlardan otomatik' else ?p.source].join('  •  ') : 'Henüz fiyat girilmedi';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField('${p.name} (${p.unit})', child: _cell(p.slug)),
        const SizedBox(height: 5),
        Text(last, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: context.c.textMuted)),
      ],
    );
  }

  Widget _region(Region region, RegionalPrice? last) {
    String? hint(double? v) => v == null ? null : Fmt.number(v, decimals: 2);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(region.label, style: context.tt.label)),
          Expanded(flex: 3, child: Semantics(label: '${region.label} dana', child: _cell('${region.dbValue}:beef', hint: hint(last?.beef)))),
          const SizedBox(width: 10),
          Expanded(flex: 3, child: Semantics(label: '${region.label} kuzu', child: _cell('${region.dbValue}:lamb', hint: hint(last?.lamb)))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return AsyncBody(
      ref.watch(marketOverviewProvider),
      onRetry: () => ref.invalidate(marketOverviewProvider),
      builder: (market) => Panel(
        title: 'Piyasa fiyatı gir',
        icon: AppIcons.market,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Callout(
              title: 'Yalnızca kaynağı belli fiyatları gir',
              text: 'Kaynak ve tarih sitede fiyatın yanında görünür. Boş bıraktıkların değişmez; aynı güne yeniden yazarsan önceki değerin yerine geçer.',
              icon: AppIcons.info,
              tone: Tone.sky,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: LabeledField('Kaynak', child: TextField(controller: _source, decoration: const InputDecoration(hintText: 'Örn. Ulusal Süt Konseyi')))),
                const SizedBox(width: 12),
                OutlinedButton.icon(onPressed: _pickDay, icon: const Icon(AppIcons.calendar, size: 17), label: Text(Fmt.date(_day))),
              ],
            ),
            const SizedBox(height: 22),
            Text('Ürünler', style: tt.title),
            const SizedBox(height: 12),
            if (market.products.isEmpty)
              const EmptyState(title: 'Ürün tanımlı değil', text: 'İzlenecek ürünleri İçerik sekmesindeki Piyasa ürünleri bölümünden ekle.', icon: AppIcons.package, compact: true)
            else
              ResponsiveGrid(minItemWidth: 230, maxColumns: 3, children: [for (final p in market.products) _product(p)]),
            const SizedBox(height: 26),
            Text('Bölgelere göre karkas et (TL/kg)', style: tt.title),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(flex: 4, child: SizedBox()),
                Expanded(flex: 3, child: Text('Dana', style: tt.label)),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: Text('Kuzu', style: tt.label)),
              ],
            ),
            for (final r in Region.values) _region(r, market.regions.where((x) => x.region == r).firstOrNull),
            const SizedBox(height: 18),
            if (_error case final error?) ...[Callout(title: 'Kaydedilmedi', text: error, icon: AppIcons.warning, tone: Tone.danger), const SizedBox(height: 14)],
            Align(alignment: Alignment.centerLeft, child: ActionButton(label: 'Fiyatları Kaydet', icon: AppIcons.check, onPressed: () => _save(market))),
          ],
        ),
      ),
    );
  }
}

// ── İçerik ──────────────────────────────────────────────────────────────────

enum _Kind { text, number, lines, choice, toggle, date, dateTime, cover }

/// İçerik formundaki tek alan. [min] ve [max] metinde harf sayısı, sayıda değer sınırıdır.
class _Field {
  const _Field(this.key, this.label, {this.kind = _Kind.text, this.min = 0, this.max = 200, this.rows = 1, this.choices = const {}, this.initial, this.hint, this.https = false});

  final String key;
  final String label;
  final _Kind kind;
  final int min;
  final int max;
  final int rows;

  /// Saklanan değer → görünen ad.
  final Map<String, String> choices;
  final Object? initial;
  final String? hint;
  final bool https;

  String? check(String s) {
    if (kind == _Kind.number) {
      final n = int.tryParse(s);
      return n == null || n < min || n > max ? '$min ile $max arasında bir sayı yaz' : null;
    }
    if (s.isEmpty) return min > 0 ? 'Bu alanı doldur' : null;
    if (s.length < min) return 'En az $min karakter yaz';
    if (s.length > max) return 'En fazla $max karakter yazabilirsin';
    if (https && (!s.startsWith('https://') || (Uri.tryParse(s)?.host ?? '').isEmpty)) return 'https:// ile başlayan bir bağlantı yaz';
    return null;
  }
}

/// Ekibin düzenlediği bir içerik tablosu.
class _ContentType {
  const _ContentType({
    required this.table,
    required this.label,
    required this.noun,
    required this.icon,
    required this.fields,
    required this.describe,
    this.titleKey = 'title',
    this.orderBy = 'sort_order',
    this.ascending = true,
    this.deleteNote = '',
  });

  final String table;
  final String label;

  /// Cümle içindeki ad: `Bilgi kartı`.
  final String noun;
  final IconData icon;
  final List<_Field> fields;
  final String Function(JsonMap row) describe;
  final String titleKey;
  final String orderBy;
  final bool ascending;

  /// Silinince birlikte kaybolanlar.
  final String deleteNote;

  /// Düğme ve pencere başlığındaki ad: `Bilgi Kartı`.
  String get heading => [for (final w in noun.split(' ')) '${w[0].toUpperCase()}${w.substring(1)}'].join(' ');

  bool get canHide => fields.any((f) => f.key == 'is_published');

  /// Sıra numarasıyla dizilen tablolarda yeni kayıt sona eklenir.
  int nextOrder(List<JsonMap> rows) => rows.fold(0, (m, r) => math.max(m, switch (r[orderBy]) { final int n => n, _ => 0 })) + 1;
}

const _orderField = _Field('sort_order', 'Sıra', kind: _Kind.number, max: 9999, hint: 'Küçük olan önce görünür');
const _publishedField = _Field('is_published', 'Sitede yayında', kind: _Kind.toggle, initial: true);

final _contentTypes = <_ContentType>[
  _ContentType(
    table: 'faqs',
    label: 'Sık sorulanlar',
    noun: 'Soru',
    icon: AppIcons.help,
    titleKey: 'question',
    describe: (r) => '${r['answer']}',
    fields: const [_Field('question', 'Soru', min: 5), _Field('answer', 'Yanıt', min: 5, max: 3000, rows: 8), _orderField, _publishedField],
  ),
  _ContentType(
    table: 'info_cards',
    label: 'Hibe ve sigorta',
    noun: 'Bilgi kartı',
    icon: AppIcons.finance,
    describe: (r) => [r['section'] == 'grant' ? 'Hibe ve destek' : 'Sigorta', ?r['tag'], ?r['body']].join('  •  '),
    fields: const [
      _Field('section', 'Bölüm', kind: _Kind.choice, choices: {'grant': 'Hibe ve destek', 'insurance': 'Sigorta'}, initial: 'grant'),
      _Field('title', 'Başlık', min: 2, max: 120),
      _Field('body', 'Açıklama', max: 1000, rows: 4),
      _Field('items', 'Maddeler', kind: _Kind.lines, max: 3000, rows: 5, hint: 'Her satıra bir madde'),
      _Field('tag', 'Etiket', max: 40, hint: 'Örn. IPARD'),
      _Field(
        'icon',
        'Simge',
        kind: _Kind.choice,
        choices: {'finance': 'Para', 'cow': 'Büyükbaş', 'smallRuminant': 'Küçükbaş', 'dairy': 'Süt', 'plant': 'Bitki', 'tractor': 'Traktör', 'users': 'Üreticiler', 'insurance': 'Sigorta'},
        initial: 'finance',
      ),
      _Field('url', 'Resmî sayfa', max: 500, hint: 'https://', https: true),
      _orderField,
      _publishedField,
    ],
  ),
  _ContentType(
    table: 'market_bulletins',
    label: 'Piyasa notları',
    noun: 'Piyasa notu',
    icon: AppIcons.market,
    orderBy: 'published_on',
    ascending: false,
    describe: (r) => '${Fmt.date(DateTime.parse('${r['published_on']}'))}  •  ${r['body']}',
    fields: const [
      _Field('title', 'Başlık', min: 3, max: 120),
      _Field('body', 'Metin', min: 10, max: 1000, rows: 6),
      _Field('tone', 'Renk', kind: _Kind.choice, choices: {'brand': 'Yeşil', 'gold': 'Altın', 'sky': 'Mavi', 'success': 'Olumlu', 'warning': 'Uyarı', 'danger': 'Önemli'}, initial: 'brand'),
      _Field('published_on', 'Yayın günü', kind: _Kind.date),
      _publishedField,
    ],
  ),
  _ContentType(
    table: 'webinars',
    label: 'Canlı seminerler',
    noun: 'Seminer',
    icon: AppIcons.video,
    orderBy: 'starts_at',
    ascending: false,
    deleteNote: 'Kayıt olan üyelerin kaydı da silinir.',
    describe: (r) => [Fmt.dateTime(DateTime.parse('${r['starts_at']}').toLocal()), '${r['minutes']} dk', ?r['host']].join('  •  '),
    fields: const [
      _Field('title', 'Başlık', min: 3, max: 160),
      _Field('description', 'Açıklama', max: 2000, rows: 5),
      _Field('host', 'Konuşmacı', max: 120),
      _Field('starts_at', 'Başlangıç', kind: _Kind.dateTime),
      _Field('minutes', 'Süre (dakika)', kind: _Kind.number, min: 10, max: 600, initial: 60),
      _Field('join_url', 'Katılım bağlantısı', max: 500, hint: 'https://', https: true),
      _publishedField,
    ],
  ),
  _ContentType(
    table: 'courses',
    label: 'Dersler',
    noun: 'Ders',
    icon: AppIcons.education,
    deleteNote: 'Bölümleri ve üyelerin ilerlemesi de silinir.',
    describe: (r) => '${r['category']}  •  ${r['level']}',
    fields: const [
      _Field('title', 'Başlık', min: 3, max: 120),
      _Field('category', 'Konu', min: 2, max: 40, hint: 'Örn. Hayvan sağlığı'),
      _Field('level', 'Seviye', kind: _Kind.choice, choices: {'Başlangıç': 'Başlangıç', 'Orta': 'Orta', 'İleri': 'İleri'}, initial: 'Başlangıç'),
      _Field('summary', 'Özet', max: 600, rows: 4),
      _Field('cover', 'Kapak görseli', kind: _Kind.cover),
      _orderField,
      _Field('is_published', 'Sitede yayında', kind: _Kind.toggle, initial: false, hint: 'Bölümleri ekledikten sonra aç'),
    ],
  ),
  _ContentType(
    table: 'market_products',
    label: 'Piyasa ürünleri',
    noun: 'Ürün',
    icon: AppIcons.package,
    titleKey: 'name',
    deleteNote: 'Ürünün bütün fiyat geçmişi de silinir.',
    describe: (r) => '${r['unit']}',
    fields: const [_Field('name', 'Ad', min: 2, max: 60, hint: 'Örn. Çiğ süt'), _Field('unit', 'Birim', min: 1, max: 20, hint: 'Örn. TL/litre'), _orderField, _publishedField],
  ),
];

final _lessonType = _ContentType(
  table: 'course_lessons',
  label: 'Bölümler',
  noun: 'Bölüm',
  icon: AppIcons.book,
  orderBy: 'position',
  deleteNote: 'Üyelerin bu bölümdeki ilerlemesi de silinir.',
  describe: (r) => ['${r['minutes']} dk', if (r['video_url'] != null) 'videolu', ?r['body']].join('  •  '),
  fields: const [
    _Field('title', 'Başlık', min: 3, max: 160),
    _Field('body', 'Metin', max: 20000, rows: 12, hint: 'Paragrafların arasında boş satır bırak'),
    _Field('video_url', 'Video bağlantısı', max: 500, hint: 'https://', https: true),
    _Field('minutes', 'Süre (dakika)', kind: _Kind.number, min: 1, max: 600, initial: 3),
    _Field('position', 'Sıra', kind: _Kind.number, max: 9999, hint: 'Küçük olan önce görünür'),
  ],
);

/// İçerik değişince panel listeleri ve sitedeki sayfalar yenilenir.
void _refreshContent(WidgetRef ref) => ref
  ..invalidate(adminContentProvider)
  ..invalidate(adminLessonsProvider)
  ..invalidate(faqsProvider)
  ..invalidate(financeContentProvider)
  ..invalidate(marketOverviewProvider)
  ..invalidate(coursesProvider)
  ..invalidate(courseProvider)
  ..invalidate(webinarsProvider);

class _ContentTab extends StatefulWidget {
  const _ContentTab();

  @override
  State<_ContentTab> createState() => _ContentTabState();
}

class _ContentTabState extends State<_ContentTab> {
  /// Seçili tablo; null ise ana sayfa vitrini.
  _ContentType? _type = _contentTypes.first;

  /// Bölümleri düzenlenen ders.
  JsonMap? _course;

  @override
  Widget build(BuildContext context) {
    if (_course case final course?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_BackToList(() => setState(() => _course = null)), _ContentList(_lessonType, course: course)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _contentTypes) ChoicePill(label: t.label, icon: t.icon, selected: _type == t, onTap: () => setState(() => _type = t)),
            ChoicePill(label: 'Vitrin', icon: AppIcons.crown, selected: _type == null, onTap: () => setState(() => _type = null)),
          ],
        ),
        const SizedBox(height: 16),
        if (_type case final type?) _ContentList(type, onLessons: (course) => setState(() => _course = course)) else const _Showcase(),
      ],
    );
  }
}

class _ContentList extends ConsumerWidget {
  const _ContentList(this.type, {this.course, this.onLessons});

  final _ContentType type;

  /// Bölümler listelenirken ait oldukları ders.
  final JsonMap? course;
  final ValueChanged<JsonMap>? onLessons;

  /// Yeni kayıtta formda sorulmayan alanlar.
  JsonMap _hidden(List<JsonMap> rows, JsonMap values) {
    String slug(String text) {
      final taken = {for (final r in rows) r['slug']};
      final plain = TrText.slugify(text, maxLength: 80);
      final base = plain.isEmpty ? 'icerik' : plain;
      var free = base;
      for (var i = 2; taken.contains(free); i++) {
        free = '$base-$i';
      }
      return free;
    }

    return switch (type.table) {
      'courses' => {'slug': slug('${values['title']}')},
      'market_products' => {'id': rows.fold(0, (m, r) => math.max(m, r['id'] as int)) + 1, 'slug': slug('${values['name']}')},
      'course_lessons' => {'course_id': course!['id']},
      _ => const {},
    };
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, List<JsonMap> rows, [JsonMap? row]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ContentDialog(type: type, row: row, nextOrder: type.nextOrder(rows), hidden: (values) => _hidden(rows, values)),
    );
    if (saved != true || !context.mounted) return;
    showToast(context, 'Kaydedildi.');
    _refreshContent(ref);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, JsonMap row) async {
    final ok = await confirmDialog(
      context,
      title: '${type.noun} silinsin mi?',
      text: '“${row[type.titleKey]}” kalıcı olarak silinir. ${type.deleteNote}${type.canHide ? '\n\nYalnızca gizlemek istersen düzenleyip yayından kaldırman yeterli.' : ''}',
      action: 'Sil',
      icon: AppIcons.trash,
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () => ref.read(adminRepositoryProvider).deleteContent(type.table, '${row['id']}'), success: '${type.noun} silindi.');
    if (context.mounted) _refreshContent(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = this.course;
    final rows = course == null
        ? ref.watch(adminContentProvider((table: type.table, orderBy: type.orderBy, ascending: type.ascending)))
        : ref.watch(adminLessonsProvider('${course['id']}'));
    return Panel(
      title: course == null ? type.label : '${course['title']}: bölümler',
      icon: type.icon,
      trailing: rows.hasValue
          ? FilledButton.icon(onPressed: () => _edit(context, ref, rows.requireValue), icon: const Icon(AppIcons.add, size: 17), label: Text('Yeni ${type.heading}'))
          : null,
      child: AsyncBody(
        rows,
        compact: true,
        onRetry: () => _refreshContent(ref),
        builder: (list) => list.isEmpty
            ? EmptyState(title: 'Henüz kayıt yok', text: 'Eklediğin içerik sitede kendiliğinden görünür.', icon: type.icon, compact: true)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in list)
                    _QueueTile(
                      leading: type.table == 'courses' ? ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 68, height: 52, child: CourseCover(row['cover'] as String?))) : _IconBox(type.icon),
                      title: '${row[type.titleKey]}',
                      badges: [if (row['is_published'] == false) const AppBadge('Yayında değil', tone: Tone.neutral)],
                      lines: [type.describe(row).split('\n').first],
                      actions: [
                        if (type.table == 'courses') OutlinedButton(onPressed: () => onLessons?.call(row), child: const Text('Bölümler')),
                        IconButton(tooltip: 'Düzenle', onPressed: () => _edit(context, ref, list, row), icon: const Icon(AppIcons.edit, size: 18)),
                        IconButton(tooltip: 'Sil', onPressed: () => _delete(context, ref, row), icon: Icon(AppIcons.trash, size: 18, color: context.c.danger)),
                      ],
                    ),
                ],
              ),
      ),
    );
  }
}

/// İçerik formu. Kaydetme pencere açıkken yapılır; hata olursa yazılanlar kaybolmaz.
class _ContentDialog extends ConsumerStatefulWidget {
  const _ContentDialog({required this.type, required this.nextOrder, required this.hidden, this.row});

  final _ContentType type;

  /// Düzenlenen satır; yeni kayıtta null.
  final JsonMap? row;
  final int nextOrder;
  final JsonMap Function(JsonMap values) hidden;

  @override
  ConsumerState<_ContentDialog> createState() => _ContentDialogState();
}

class _ContentDialogState extends ConsumerState<_ContentDialog> {
  final _form = GlobalKey<FormState>();
  final _text = <String, TextEditingController>{};
  final _value = <String, Object?>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.row;
    for (final f in widget.type.fields) {
      final isOrder = f.kind == _Kind.number && f.key == widget.type.orderBy;
      final v = row == null ? (isOrder ? widget.nextOrder : f.initial) : row[f.key];
      switch (f.kind) {
        case _Kind.text || _Kind.number:
          _text[f.key] = TextEditingController(text: v == null ? '' : '$v');
        case _Kind.lines:
          _text[f.key] = TextEditingController(text: v is List ? v.join('\n') : '');
        case _Kind.date:
          _value[f.key] = v == null ? DateTime.now() : DateTime.parse('$v');
        case _Kind.dateTime:
          _value[f.key] = v == null ? null : DateTime.parse('$v').toLocal();
        case _Kind.choice || _Kind.toggle || _Kind.cover:
          _value[f.key] = v;
      }
    }
  }

  @override
  void dispose() {
    for (final t in _text.values) {
      t.dispose();
    }
    super.dispose();
  }

  Object? _read(_Field f) {
    final text = _text[f.key]?.text.trim() ?? '';
    return switch (f.kind) {
      _Kind.text => text.isEmpty ? null : text,
      _Kind.number => int.parse(text),
      _Kind.lines => [for (final l in text.split('\n')) if (l.trim().isNotEmpty) l.trim()],
      _Kind.date => dateOnly(_value[f.key] as DateTime?),
      _Kind.dateTime => (_value[f.key] as DateTime?)?.toUtc().toIso8601String(),
      _ => _value[f.key],
    };
  }

  Future<void> _save() async {
    if (!checkForm(_form)) return;
    final type = widget.type;
    final values = <String, dynamic>{for (final f in type.fields) f.key: _read(f)};
    final problem = type.table == 'webinars' && values['starts_at'] == null
        ? 'Seminerin gününü ve saatini seç.'
        : type.table == 'course_lessons' && values['body'] == null && values['video_url'] == null
            ? 'Bölüme metin ya da video bağlantısı ekle.'
            : null;
    setState(() => _error = problem);
    if (problem != null) return;
    final row = widget.row;
    try {
      await ref.read(adminRepositoryProvider).saveContent(type.table, row == null ? {...widget.hidden(values), ...values} : {'id': row['id'], ...values}, isNew: row == null);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) setState(() => _error = AppFailure.from(e).message);
    }
  }

  Future<void> _pickDate(_Field f) async {
    final now = DateTime.now();
    final current = _value[f.key] as DateTime?;
    final day = await showDatePicker(context: context, initialDate: current ?? now, firstDate: DateTime(2020), lastDate: DateTime(now.year + 5));
    if (day == null || !mounted) return;
    var picked = day;
    if (f.kind == _Kind.dateTime) {
      final time = await showTimePicker(context: context, initialTime: current == null ? const TimeOfDay(hour: 20, minute: 0) : TimeOfDay.fromDateTime(current));
      if (time == null || !mounted) return;
      picked = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    }
    setState(() => _value[f.key] = picked);
  }

  Future<void> _pickCover(_Field f) async {
    final file = await openFile(
      acceptedTypeGroups: const [XTypeGroup(label: 'Görsel', extensions: ['jpg', 'jpeg', 'png', 'webp'], mimeTypes: ['image/jpeg', 'image/png', 'image/webp'])],
    );
    if (file == null || !mounted) return;
    try {
      final photo = await preparePhoto(await file.readAsBytes());
      final path = await ref.read(fileStoreProvider).upload(FileBucket.contentMedia, photo.full, extension: 'jpg', contentType: 'image/jpeg');
      if (!mounted) return;
      setState(() {
        _value[f.key] = path;
        _error = null;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = AppFailure.from(e).message);
    }
  }

  Widget _input(_Field f) {
    final c = context.c;
    final tt = context.tt;
    if (f.kind == _Kind.toggle) {
      return Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(f.label, style: tt.label), if (f.hint case final hint?) Text(hint, style: tt.caption.copyWith(color: c.textMuted))],
            ),
          ),
          Switch(value: _value[f.key] == true, onChanged: (v) => setState(() => _value[f.key] = v)),
        ],
      );
    }
    final date = _value[f.key];
    final cover = _value[f.key];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(switch (f.kind) {
          _Kind.text when f.min == 0 => '${f.label} (isteğe bağlı)',
          _Kind.lines || _Kind.cover => '${f.label} (isteğe bağlı)',
          _ => f.label,
        }),
        switch (f.kind) {
          _Kind.choice => DropdownButtonFormField<String>(
              initialValue: f.choices.containsKey(_value[f.key]) ? _value[f.key] as String : null,
              isExpanded: true,
              items: [for (final e in f.choices.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => _value[f.key] = v ?? _value[f.key],
            ),
          _Kind.date || _Kind.dateTime => Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _pickDate(f),
                icon: const Icon(AppIcons.calendar, size: 17),
                label: Text(date is! DateTime ? 'Gün ve saat seç' : (f.kind == _Kind.date ? Fmt.date(date) : Fmt.dateTime(date))),
              ),
            ),
          _Kind.cover => Row(
              children: [
                ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 128, height: 76, child: CourseCover(cover as String?))),
                const SizedBox(width: 14),
                Flexible(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionButton(label: cover == null ? 'Görsel Seç' : 'Değiştir', icon: AppIcons.upload, outlined: true, onPressed: () => _pickCover(f)),
                      if (cover != null) TextButton(onPressed: () => setState(() => _value[f.key] = null), child: const Text('Kaldır')),
                    ],
                  ),
                ),
              ],
            ),
          _ => TextFormField(
              controller: _text[f.key],
              minLines: f.rows == 1 ? null : math.min(f.rows, 4),
              maxLines: f.rows,
              keyboardType: f.kind == _Kind.number ? TextInputType.number : (f.rows > 1 ? TextInputType.multiline : TextInputType.text),
              inputFormatters: f.kind == _Kind.number ? [FilteringTextInputFormatter.digitsOnly] : null,
              decoration: InputDecoration(hintText: f.hint),
              validator: (v) => f.check((v ?? '').trim()),
            ),
        },
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    return AppDialog(
      title: widget.row == null ? 'Yeni ${type.heading}' : '${type.heading} Düzenle',
      icon: type.icon,
      width: 620,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Kaydet', onPressed: _save),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in type.fields) Padding(padding: const EdgeInsets.only(bottom: 16), child: _input(f)),
            if (_error case final error?) DialogError(error, title: 'Kaydedilmedi'),
          ],
        ),
      ),
    );
  }
}

/// Ana sayfa ve tanıtım sayfasındaki öne çıkan ilanlar.
class _Showcase extends ConsumerStatefulWidget {
  const _Showcase();

  @override
  ConsumerState<_Showcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends ConsumerState<_Showcase> {
  final _listing = TextEditingController();
  int _days = 7;

  @override
  void dispose() {
    _listing.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    // Numara yerine ilan sayfasının bağlantısı da yapıştırılabilir.
    final key = _listing.text.trim().split('?').first.split('/').last.replaceFirst('#', '').trim();
    if (key.isEmpty) {
      showToast(context, 'Önce ilan numarasını yaz.', icon: AppIcons.info);
      return;
    }
    final done = await runAction(context, () async {
      final detail = await ref.read(listingRepositoryProvider).detail(key);
      await ref.read(adminRepositoryProvider).setFeatured(detail.listing.id, featured: true, until: DateTime.now().add(Duration(days: _days)));
    }, success: 'İlan $_days gün boyunca vitrinde kalacak.');
    if (!done || !mounted) return;
    _listing.clear();
    ref.invalidate(featuredListingsProvider);
  }

  Future<void> _remove(Listing l) async {
    final done = await runAction(context, () => ref.read(adminRepositoryProvider).setFeatured(l.id, featured: false), success: 'İlan vitrinden çıkarıldı.');
    if (done && mounted) ref.invalidate(featuredListingsProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Öne çıkan ilanlar',
      icon: AppIcons.crown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Vitrindeki ilanlar ana sayfada en önde görünür; süre dolunca kendiliğinden çıkar.', style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(width: 300, child: TextField(controller: _listing, decoration: const InputDecoration(hintText: 'İlan numarası ya da bağlantısı'))),
              for (final days in const [7, 14, 30]) ChoicePill(label: '$days gün', selected: _days == days, onTap: () => setState(() => _days = days)),
              ActionButton(label: 'Öne Çıkar', icon: AppIcons.crown, onPressed: _add),
            ],
          ),
          const SizedBox(height: 10),
          AsyncBody(
            ref.watch(featuredListingsProvider),
            compact: true,
            onRetry: () => ref.invalidate(featuredListingsProvider),
            builder: (list) {
              final featured = [for (final l in list) if (l.isFeatured) l];
              if (featured.isEmpty) return const EmptyState(title: 'Vitrin boş', text: 'Vitrine ilan almazsan ana sayfada en yeni ilanlar görünür.', icon: AppIcons.crown, compact: true);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final l in featured)
                    _QueueTile(
                      leading: ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 68, height: 52, child: ListingVisual(l, iconSize: 24))),
                      title: l.title,
                      lines: ['İlan ${l.publicNo}  •  ${l.location}  •  ${l.priceLabel}'],
                      onTap: () => context.go(l.routePath),
                      actions: [ActionButton(label: 'Vitrinden Çıkar', outlined: true, onPressed: () => _remove(l))],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── Ayarlar ─────────────────────────────────────────────────────────────────

/// Bir ayarın ekrandaki adı. [min] ve [max] sayılarda kabul edilen aralıktır.
class _Setting {
  const _Setting(this.key, this.label, {this.show = '#', this.note, this.min = 1, this.max = 1000});

  final String key;
  final String label;

  /// Değerin yazılışı; `#` yerine sayı gelir.
  final String show;

  /// Açıklama; verilmezse sunucudaki açıklama gösterilir.
  final String? note;
  final int min;
  final int max;
}

const _settingGroups = <(String, IconData, List<_Setting>)>[
  ('Ödeme ve iletişim', AppIcons.gear, [
    _Setting('escrow_enabled', 'Emanet ödeme', note: 'Bu sürümde kapalı kalmalı: emanet başlatma ekranı ve ödeme kuruluşu bağlantısı yok.'),
    _Setting('support_email', 'Destek e-postası', note: 'Yardım Merkezi’nde görünür. Boşsa gösterilmez.'),
    _Setting('support_phone', 'Destek telefonu', note: 'Yardım Merkezi’nde görünür. Boşsa gösterilmez.'),
    _Setting('support_hours', 'Öncelikli destek saatleri', note: 'Hangi saatlerde hemen yanıt verebiliyorsan onu yaz (örn. Hafta içi 09:00 – 18:00). Boşsa “Öncelikli destek” kutusu görünmez.'),
  ]),
  ('İlanlar', AppIcons.listings, [
    _Setting('auto_approve_max_risk', 'Kendiliğinden onaylanan en yüksek risk puanı', min: -1, max: 100),
    _Setting('auto_publish_daily_limit', 'Kendiliğinden yayına giren ilan', show: 'günde #', min: 0),
    _Setting('listing_daily_limit', 'Bir üyenin verebileceği ilan', show: 'günde #'),
    _Setting('listing_daily_limit_enterprise', 'Kurumsal üyenin verebileceği ilan', show: 'günde #'),
    _Setting('listing_publish_daily_limit', 'Yayına gönderilebilecek taslak', show: 'günde #', max: 10000),
    _Setting('import_daily_rows', 'Excel dosyasından yüklenebilecek satır', show: 'günde #', max: 100000),
    _Setting('listing_lifetime_days', 'İlanın yayında kalma süresi', show: '# gün', max: 365),
    _Setting('listing_max_photos', 'Bir ilandaki en fazla fotoğraf', note: 'Sitedeki ilan formu en fazla 6 fotoğraf alır; bunun altına inilemez.', min: 6, max: 30),
    _Setting('report_auto_hold_count', 'İlanı incelemeye aldıran şikâyet sayısı'),
    _Setting('view_events_keep_months', 'Görüntülenme kayıtlarının saklanması', show: '# ay', note: 'Kimin hangi ilana baktığı bu süreden sonra silinir. KVKK metni en çok 3 ay dediği için 2 aydan uzun seçilemez.', max: 2),
  ]),
  ('Mesaj, teklif ve telefon', AppIcons.messages, [
    _Setting('message_minute_limit', 'Gönderilebilecek mesaj', show: 'dakikada #'),
    _Setting('conversation_daily_limit', 'Başlatılabilecek yeni sohbet', show: 'günde #'),
    _Setting('offer_hourly_limit', 'Verilebilecek teklif', show: 'saatte #'),
    _Setting('offer_lifetime_hours', 'Yanıtlanmayan teklifin geçerliliği', show: '# saat', max: 720),
    _Setting('offer_min_ratio_pct', 'En düşük teklif (ilan fiyatının yüzdesi)', show: '%#', max: 100),
    _Setting('phone_reveal_hourly_limit', 'Görülebilecek telefon numarası (saatlik)', show: 'saatte #'),
    _Setting('phone_reveal_daily_limit', 'Görülebilecek telefon numarası (günlük)', show: 'günde #'),
  ]),
  ('Hizmetler ve piyasa', AppIcons.vet, [
    _Setting('vet_default_slots', 'Hazır randevu saatleri', note: 'Kendi saatlerini ayarlamamış hekimler için geçerlidir (pazar hariç).'),
    _Setting('emergency_daily_limit', 'Açılabilecek acil hekim çağrısı', show: 'günde #', max: 100),
    _Setting('emergency_max_vets', 'Bir acil çağrının gittiği en fazla hekim', max: 100),
    _Setting('road_factor_pct', 'Yol uzunluğu payı', show: '%#', note: 'Kuş uçuşu uzaklık bu yüzdeyle çarpılıp yaklaşık yol bulunur.', min: 100, max: 300),
    _Setting('transport_min_samples', 'Nakliye ücreti göstermek için en az ilan', max: 100),
    _Setting('market_min_samples', 'Ortalama fiyat göstermek için en az ilan', max: 100),
  ]),
  ('Sürü defteri', AppIcons.herd, [
    _Setting('herd_max_animals', 'Bir üyenin en fazla hayvanı', max: 50000),
    _Setting('herd_reminder_days', 'Hatırlatma kaç gün önce gitsin', show: '# gün', note: 'İşin yapılacağı gün ayrıca hatırlatılır.', min: 0, max: 30),
    _Setting('herd_write_hourly_limit', 'Yapılabilecek sürü kaydı', show: 'saatte #', max: 100000),
    _Setting('herd_events_daily_limit', 'Sürü geçmişine yazılabilecek satır', show: 'günde #', max: 1000000),
  ]),
  ('Güven, dosya ve sistem', AppIcons.shield, [
    _Setting('dispute_daily_limit', 'Açılabilecek uyuşmazlık kaydı', show: 'günde #', max: 100),
    _Setting('escrow_inspection_hours', 'Emanette teslimattan sonraki itiraz süresi', show: '# saat', max: 720),
    _Setting('org_invite_daily_limit', 'Gönderilebilecek ekip daveti', show: 'günde #'),
    _Setting('upload_daily_limit', 'Yüklenebilecek dosya', show: 'günde #', max: 10000),
    _Setting('upload_daily_mb', 'Yüklenebilecek toplam boyut', show: 'günde # MB', max: 10000),
    _Setting('database_limit_mb', 'Veritabanı boyutu sınırı', show: '# MB', note: 'Supabase planının verdiği alan (ücretsiz planda 500 MB). Yalnızca sağlık kutusundaki göstergeyi değiştirir.', min: 100, max: 1000000),
  ]),
];

/// `9.00, 10:30` gibi yazımları sunucunun beklediği `09:00,10:30` biçimine çevirir; okunamazsa null.
String? _slotList(String text) {
  final slots = <String>{};
  for (final part in text.split(RegExp(r'[,;\s]+'))) {
    if (part.isEmpty) continue;
    final m = RegExp(r'^([01]?\d|2[0-3])[:.]([0-5]\d)$').firstMatch(part);
    if (m == null) return null;
    slots.add('${m[1]!.padLeft(2, '0')}:${m[2]}');
  }
  return slots.isEmpty ? null : (slots.toList()..sort()).join(',');
}

class _SettingsTab extends ConsumerWidget {
  const _SettingsTab();

  void _refresh(WidgetRef ref) => ref
    ..invalidate(adminSettingsProvider)
    ..invalidate(adminAuditProvider)
    ..invalidate(adminHealthProvider)
    ..invalidate(appConfigProvider);

  Future<void> _toggle(BuildContext context, WidgetRef ref, AppSetting s, bool value) async {
    if (s.key == 'escrow_enabled' && value) {
      await showDialog<void>(
        context: context,
        builder: (context) => AppDialog(
          title: 'Emanet ödeme bu sürümde açılamaz',
          icon: AppIcons.lock,
          width: 460,
          actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tamam'))],
          child: Text(
            'Sitede emanet başlatma ekranı henüz yok ve lisanslı bir ödeme kuruluşu bağlı değil. Şimdi açılsa üyelere kullanamayacakları bir hizmet vaat edilir. İkisi de hazır olunca site güncellenir ve buradan açılır.',
            style: context.tt.body.copyWith(color: context.c.textSecondary),
          ),
        ),
      );
      return;
    }
    await runAction(context, () => ref.read(adminRepositoryProvider).setSetting(s.key, value), success: 'Ayar kaydedildi.');
    if (context.mounted) _refresh(ref);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, AppSetting s, _Setting info) async {
    final isNumber = s.value is num;
    final range = '${info.min} ile ${info.max} arasında';
    final field = switch (s.key) {
      _ when isNumber => FieldSpec(
          'value',
          'Yeni değer',
          initial: '${s.value}',
          keyboard: const TextInputType.numberWithOptions(signed: true),
          validator: (t) => switch (int.tryParse(t)) { null => 'Tam sayı yaz', final n when n < info.min || n > info.max => '$range olmalı', _ => null },
        ),
      'vet_default_slots' => FieldSpec(
          'value',
          'Yeni değer',
          initial: '${s.value}'.replaceAll(',', ', '),
          hint: '09:00, 10:30, 14:00',
          validator: (t) => _slotList(t) == null ? 'Saatleri 09:00, 10:30 gibi yaz; araya virgül koy' : null,
        ),
      'support_email' => FieldSpec('value', 'Yeni değer', initial: '${s.value}', required: false, keyboard: TextInputType.emailAddress, validator: Validators.email),
      'support_phone' => FieldSpec(
          'value',
          'Yeni değer',
          initial: '${s.value}',
          required: false,
          keyboard: TextInputType.phone,
          validator: (t) => RegExp(r'^\+?[\d ()-]+$').hasMatch(t) && const [7, 10, 11, 12].contains(t.replaceAll(RegExp(r'\D'), '').length) ? null : 'Geçerli bir telefon yaz',
        ),
      _ => FieldSpec('value', 'Yeni değer', initial: '${s.value ?? ''}', required: false, formatters: [LengthLimitingTextInputFormatter(200)]),
    };
    final saved = await saveDialog(
      context,
      title: info.label,
      subtitle: info.note ?? s.description,
      icon: AppIcons.gear,
      submit: 'Kaydet',
      note: isNumber ? '$range bir sayı yaz.' : null,
      fields: [field],
      onSave: (v, _) {
        final text = v['value']!;
        return ref.read(adminRepositoryProvider).setSetting(s.key, isNumber ? int.parse(text) : (s.key == 'vet_default_slots' ? _slotList(text)! : text));
      },
    );
    if (!saved || !context.mounted) return;
    showToast(context, 'Ayar kaydedildi.');
    _refresh(ref);
  }

  Widget _row(BuildContext context, WidgetRef ref, AppSetting s, _Setting info) {
    final c = context.c;
    final tt = context.tt;
    final value = s.value;
    final text = switch (value) {
      final int n => Fmt.count(n),
      final String s when info.key == 'vet_default_slots' => s.replaceAll(',', ', '),
      _ => '${value ?? ''}',
    };
    final note = info.note ?? s.description;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.label, style: tt.label.copyWith(color: c.textStrong)),
                if (note != null && note != info.label) Text(note, style: tt.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          if (value is bool)
            Switch(value: value, onChanged: (v) => _toggle(context, ref, s, v))
          else ...[
            Expanded(
              child: Text(
                text.isEmpty ? 'Boş' : info.show.replaceFirst('#', text),
                textAlign: TextAlign.end,
                style: tt.label.copyWith(color: text.isEmpty ? c.textMuted : c.textStrong),
              ),
            ),
            IconButton(tooltip: 'Değiştir', onPressed: () => _edit(context, ref, s, info), icon: const Icon(AppIcons.edit, size: 18)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody(
      ref.watch(adminSettingsProvider),
      onRetry: () => ref.invalidate(adminSettingsProvider),
      builder: (settings) {
        final byKey = {for (final s in settings) s.key: s};
        final groups = [
          for (final (title, icon, items) in _settingGroups) (title, icon, [for (final info in items) if (byKey.remove(info.key) case final s?) (s, info)]),
        ];
        // Bu listede adı olmayan yeni bir ayar da görünür kalır.
        groups.add(('Diğer', AppIcons.gear, [for (final s in byKey.values) (s, _Setting(s.key, s.description ?? s.key, min: -1000000, max: 1000000))]));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (title, icon, rows) in groups)
              if (rows.isNotEmpty) ...[
                Panel(title: title, icon: icon, child: Column(children: [for (final (s, info) in rows) _row(context, ref, s, info)])),
                const SizedBox(height: 18),
              ],
            const _AuditPanel(),
          ],
        );
      },
    );
  }
}

/// Ekibin yaptığı işlemlerin kaydı.
class _AuditPanel extends ConsumerStatefulWidget {
  const _AuditPanel();

  @override
  ConsumerState<_AuditPanel> createState() => _AuditPanelState();
}

class _AuditPanelState extends ConsumerState<_AuditPanel> {
  static const _actions = <String, String>{
    'listing_status': 'İlanın durumunu değiştirdi',
    'listing_featured': 'Vitrini değiştirdi',
    'verification_approve': 'Belgeyi onayladı',
    'verification_reject': 'Belgeyi reddetti',
    'verification_revoke': 'Rozeti geri aldı',
    'report_dismiss': 'Şikâyeti yersiz buldu',
    'report_resolve': 'Şikâyeti sonuçlandırdı',
    'report_remove': 'Şikâyet edilen içeriği kaldırdı',
    'dispute_resolved': 'Uyuşmazlığı sonuçlandırdı',
    'escrow_settle': 'Emaneti sonuçlandırdı',
    'market_prices_saved': 'Piyasa fiyatı girdi',
    'user_suspended': 'Üyeyi askıya aldı',
    'user_restored': 'Üyenin askısını kaldırdı',
    'staff_changed': 'Ekip yetkisini değiştirdi',
    'setting_changed': 'Ayarı değiştirdi',
    'insert': 'Ekledi',
    'update': 'Düzenledi',
    'delete': 'Sildi',
  };

  /// İlk sayfadan sonra yüklenen eski kayıtlar; hiç yüklenmediyse null.
  CursorPage<AuditEntry>? _older;

  Future<void> _loadMore(String before) => runAction(context, () async {
        final page = await ref.read(adminRepositoryProvider).audit(before: before);
        if (mounted) setState(() => _older = _older?.append(page) ?? page);
      });

  /// Kaydın neyle ilgili olduğu: içerik tablosu, ayar adı ya da fiyat günü.
  String? _target(AuditEntry e) => switch (e.action) {
        'setting_changed' => _settingGroups.expand((g) => g.$3).where((x) => x.key == e.entityId).firstOrNull?.label ?? e.entityId,
        'market_prices_saved' => e.entityId,
        'insert' || 'update' || 'delete' => [..._contentTypes, _lessonType].where((t) => t.table == e.entity).firstOrNull?.noun ?? e.entity,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    // Liste yenilenince eski parçalar bırakılır; araya boşluk girmez.
    ref.listen(adminAuditProvider, (_, next) {
      if (!next.isLoading && _older != null) setState(() => _older = null);
    });
    return Panel(
      title: 'Son işlemler',
      icon: AppIcons.clock,
      child: AsyncBody(
        ref.watch(adminAuditProvider),
        compact: true,
        onRetry: () => ref.invalidate(adminAuditProvider),
        builder: (first) {
          final entries = [...first.items, ...?_older?.items];
          final next = (_older ?? first).nextCursor;
          if (entries.isEmpty) return const EmptyState(title: 'Henüz işlem yok', text: 'Ekibin onay, ret, düzenleme ve ayar değişiklikleri burada kayıt altında tutulur.', icon: AppIcons.clock, compact: true);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${e.actor ?? 'Sistem'}  ', style: tt.label.copyWith(color: c.textStrong)),
                              TextSpan(text: [_actions[e.action] ?? e.action, ?_target(e)].join(': ')),
                            ],
                          ),
                          style: tt.bodySm.copyWith(color: c.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(Fmt.dateTime(e.createdAt), style: tt.caption.copyWith(color: c.textMuted)),
                    ],
                  ),
                ),
              if (next != null) Align(child: ActionButton(label: 'Daha Eski', outlined: true, onPressed: () => _loadMore(next))),
            ],
          );
        },
      ),
    );
  }
}

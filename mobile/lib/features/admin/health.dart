import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'shared.dart';

const _jobNames = <String, String>{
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
const _silence = Duration(hours: 26);

typedef _Job = ({String job, DateTime? lastRunAt, String? error});

/// Otomatik görevlerin durumu. Sunucu hiç çalışmamış görevi bildirmez; onu [_jobNames] ele verir.
class _JobReport {
  /// [since] oturum sahibinin üyelik günüdür: sunucu en az o kadar eskidir, daha yeniyse
  /// çalışmamış görev arıza değil ilk saatini bekliyor sayılır.
  factory _JobReport(List<_Job> jobs, DateTime? since) {
    bool old(DateTime? t) => t != null && DateTime.now().difference(t) > _silence;
    final ran = {
      for (final j in jobs)
        if (j.lastRunAt != null) j.job,
    };
    return _JobReport._(
      failed: [
        for (final j in jobs)
          if (j.error != null) j,
      ],
      stopped: [
        for (final j in jobs)
          if (j.error == null && old(j.lastRunAt)) j,
      ],
      ran: ran.length,
      never: [
        for (final MapEntry(:key, :value) in _jobNames.entries)
          if (!ran.contains(key)) value,
      ],
      isOld: old(since),
    );
  }

  const _JobReport._({
    required this.failed,
    required this.stopped,
    required this.ran,
    required this.never,
    required this.isOld,
  });

  final List<_Job> failed;
  final List<_Job> stopped;

  /// En az bir kez çalışmış görev sayısı.
  final int ran;

  /// Hiç çalışmamış görevlerin adları.
  final List<String> never;

  /// Sunucu, bütün görevlerin en az bir kez çalışmış olması gerekecek kadar eski mi?
  final bool isOld;

  bool get neverIsBad => never.isNotEmpty && isOld;
  bool get hasProblem => failed.isNotEmpty || stopped.isNotEmpty || neverIsBad;

  Tone get tone => hasProblem ? Tone.danger : (ran == 0 ? Tone.neutral : Tone.success);
  IconData get icon => hasProblem ? AppIcons.warning : (ran == 0 ? AppIcons.clock : AppIcons.checkCircle);

  String get title {
    if (hasProblem) {
      final problems = [
        if (failed.isNotEmpty) '${failed.length} hata verdi',
        if (stopped.isNotEmpty) '${stopped.length} durdu',
        if (neverIsBad) ran == 0 ? 'hiçbiri çalışmadı' : '${never.length} hiç çalışmadı',
      ];
      return 'Otomatik görevler: ${problems.join(', ')}';
    }
    if (ran == 0) return 'Otomatik görevler henüz çalışmadı';
    return never.isEmpty
        ? '$ran otomatik görevin hepsi sorunsuz çalıştı'
        : 'Şimdiye kadar çalışan $ran otomatik görev sorunsuz';
  }
}

/// Oturum sahibinin üyelik günü; hesap bilgisi panel açılmadan önce yüklenmiştir.
DateTime? _since(WidgetRef ref) => ref.watch(accountProvider).value?.profile.summary.memberSince;

/// Panelin başındaki sağlık satırı; dokununca ayrıntısı açılır.
class HealthTile extends ConsumerWidget {
  const HealthTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(adminHealthProvider);
    final report = switch (health.value) {
      final h? => _JobReport(h.jobs, _since(ref)),
      null => null,
    };
    return MenuGroup(
      children: [
        MenuTile(
          icon: report?.icon ?? AppIcons.gauge,
          title: 'Sistem sağlığı',
          subtitle: report?.title ?? (health.isLoading ? 'Ölçülüyor…' : 'Ölçülemedi'),
          tone: report?.tone ?? Tone.neutral,
          onTap: () => openSection<void>(context, const HealthPage()),
        ),
      ],
    );
  }
}

/// Sunucunun ölçümleri ve otomatik görevlerin durumu.
class HealthPage extends ConsumerWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: 'Sistem sağlığı',
    onRefresh: () =>
        pullToRefresh(() => ref.invalidate(adminHealthProvider), () => ref.read(adminHealthProvider.future)),
    children: [
      AsyncBody(
        ref.watch(adminHealthProvider),
        onRetry: () => ref.invalidate(adminHealthProvider),
        loading: const CardSkeletons(count: 2),
        builder: (h) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Panel(
              title: 'Sunucu',
              icon: AppIcons.gauge,
              child: Column(
                spacing: 18,
                children: [
                  if (h.avgApiMs case final ms?)
                    _Meter('Ortalama yanıt süresi', '${Fmt.number(ms, decimals: 1)} ms', ms / 200),
                  _Meter(
                    'Veritabanı boyutu',
                    '${Fmt.number(h.databaseMb)} / ${Fmt.number(h.databaseLimitMb)} MB',
                    h.databaseMb / h.databaseLimitMb,
                  ),
                  if (h.cacheHitPct case final pct?) _Meter('Bellekten okuma', Fmt.percent(pct), pct / 100),
                  if (h.maxConnections > 0)
                    _Meter(
                      'Anlık bağlantı',
                      '${Fmt.count(h.connections)} / ${Fmt.count(h.maxConnections)}',
                      h.connections / h.maxConnections,
                    ),
                ],
              ),
            ),
            _Jobs(_JobReport(h.jobs, _since(ref))),
          ],
        ),
      ),
    ],
  );
}

class _Meter extends StatelessWidget {
  const _Meter(this.name, this.value, this.part);

  final String name;
  final String value;
  final double part;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name, style: context.tt.body.copyWith(color: c.textSecondary)),
            ),
            const SizedBox(width: 10),
            Text(value, style: context.tt.label.copyWith(color: c.textStrong)),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: ThRadius.brPill,
          child: LinearProgressIndicator(
            value: part.clamp(0, 1).toDouble(),
            minHeight: 7,
            backgroundColor: c.fill,
            color: c.brandText,
          ),
        ),
      ],
    );
  }
}

class _Jobs extends StatelessWidget {
  const _Jobs(this.report);

  final _JobReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final r = report;
    final (_, color) = toneColors(context, r.tone);

    Widget note(String text, {Color? color}) =>
        SelectableText(text, style: tt.bodySm.copyWith(color: color ?? c.textSecondary));
    Widget job(_Job j) {
      final last = j.lastRunAt == null ? 'hiç çalışmadı' : 'son çalışma ${Fmt.dateTime(j.lastRunAt!)}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_jobNames[j.job] ?? j.job, style: tt.label.copyWith(color: c.textStrong)),
          note([?j.error, last].join('  •  '), color: c.danger),
        ],
      );
    }

    return Panel(
      title: 'Otomatik görevler',
      icon: AppIcons.clock,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(r.icon, size: 20, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(r.title, style: tt.body.copyWith(color: c.text)),
              ),
            ],
          ),
          for (final j in r.failed) job(j),
          for (final j in r.stopped) job(j),
          if (r.neverIsBad)
            note('Hiç çalışmayanlar: ${r.never.join(', ')}', color: c.danger)
          else if (r.ran == 0)
            note(
              'Sunucu yeni kurulduysa ilk görevler birkaç dakika içinde, günlük olanlar gece çalışır. '
              'Yarın da bu yazıyı görürsen görevler kurulmamış demektir.',
            )
          else if (r.never.isNotEmpty)
            note('İlk çalışma saatini bekleyenler (günde bir çalışır): ${r.never.join(', ')}'),
          if (r.stopped.isNotEmpty || r.neverIsBad)
            note(
              'Görevler durunca süresi dolan ilanlar yayında kalır, hatırlatmalar gitmez. Supabase panelinden '
              'projenin duraklatılmadığına ve veritabanının dolmadığına bak.',
            ),
        ],
      ),
    );
  }
}

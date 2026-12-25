import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import '../data/data.dart';
import '../widgets/ui.dart';

/// Yönetim ve moderasyon paneli.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final Map<String, bool> _decided = <String, bool>{};

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final queue = [sampleListings[3], sampleListings[7], sampleListings[10], sampleListings[18], sampleListings[33]];
    const risk = <int>[12, 34, 8, 71, 22];
    final pending = queue.where((l) => !_decided.containsKey(l.id)).length;

    final moderation = Panel(
      title: 'İlan onay kuyruğu',
      icon: AppIcons.clipboard,
      trailing: AppBadge('$pending bekliyor', tone: Tone.warning),
      child: Column(
        children: [
          for (final (i, l) in queue.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
              child: Row(
                children: [
                  ClipRRect(borderRadius: ThRadius.brSm, child: SizedBox(width: 68, height: 52, child: l.image == null ? ColoredBox(color: c.fill) : AppImage(l.image!))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)), Text('${l.seller} • ${l.location}', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary))],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (!context.isMobile) ...[AppBadge('Risk %${risk[i]}', tone: risk[i] > 60 ? Tone.danger : (risk[i] > 30 ? Tone.warning : Tone.success)), const SizedBox(width: 12)],
                  if (_decided.containsKey(l.id))
                    AppBadge(_decided[l.id]! ? 'Onaylandı' : 'Reddedildi', tone: _decided[l.id]! ? Tone.success : Tone.danger)
                  else ...[
                    IconButton(tooltip: 'Onayla', onPressed: () => setState(() => _decided[l.id] = true), style: IconButton.styleFrom(backgroundColor: c.successSoft), icon: Icon(AppIcons.check, size: 17, color: c.success)),
                    const SizedBox(width: 6),
                    IconButton(tooltip: 'Reddet', onPressed: () => setState(() => _decided[l.id] = false), style: IconButton.styleFrom(backgroundColor: c.dangerSoft), icon: Icon(AppIcons.close, size: 17, color: c.danger)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
    final health = Panel(
      title: 'Sistem sağlığı',
      icon: AppIcons.gauge,
      child: Column(
        children: [
          for (final (n, v, p) in const [('API yanıtı (P95)', '118 ms', 0.42), ('Veritabanı yükü', '%31', 0.31), ('Önbellek isabeti', '%86', 0.86), ('Anlık bağlantı', '2.140', 0.24)])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [Expanded(child: Text(n, style: tt.body.copyWith(color: c.textSecondary))), Text(v, style: tt.label)]),
                  const SizedBox(height: 7),
                  ClipRRect(borderRadius: ThRadius.brPill, child: LinearProgressIndicator(value: p, minHeight: 7, backgroundColor: c.fill, color: c.brandText)),
                ],
              ),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        const PageHeader(title: 'Yönetim Paneli', subtitle: 'Moderasyon, doğrulama ve sistem durumu', icon: AppIcons.gauge, actions: [SampleNote()]),
        const ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            StatTile(label: 'Yeni ilan (bugün)', value: '312', icon: AppIcons.listings, delta: 6.1),
            StatTile(label: 'Yeni üye (bugün)', value: '87', icon: AppIcons.users, delta: 3.4, tone: Tone.sky),
            StatTile(label: 'Emanetteki tutar', value: '1,9 Mn TL', icon: AppIcons.wallet, tone: Tone.gold),
            StatTile(label: 'Açık uyuşmazlık', value: '4', icon: AppIcons.warning, tone: Tone.danger),
          ],
        ),
        const SizedBox(height: 18),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 5, child: moderation), const SizedBox(width: 18), Expanded(flex: 3, child: health)]) else ...[moderation, const SizedBox(height: 18), health],
        const SizedBox(height: 18),
        Panel(
          title: 'Günlük ilan hacmi',
          icon: AppIcons.chartBar,
          child: LineAreaChart(values: const [210, 228, 219, 246, 262, 251, 274, 280, 269, 291, 305, 298, 320, 312], labels: [for (var i = 11; i <= 24; i++) '$i Ara'], height: 230),
        ),
      ],
    );
  }
}

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'content_types.dart';
import 'settings_catalog.dart';
import 'shared.dart';

const _actions = <String, String>{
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

/// Kaydın neyle ilgili olduğu: içerik tablosu, ayar adı ya da fiyat günü.
String? _target(AuditEntry e) => switch (e.action) {
  'setting_changed' => settingLabel(e.entityId) ?? e.entityId,
  'market_prices_saved' => e.entityId,
  'insert' ||
  'update' ||
  'delete' => [...contentTypes, lessonType].where((t) => t.table == e.entity).firstOrNull?.noun ?? e.entity,
  _ => null,
};

/// Ekibin yaptığı işlemlerin kaydı; yalnızca yöneticiye açıktır. Eskiler kaydırdıkça gelir.
class AuditPage extends ConsumerStatefulWidget {
  const AuditPage({super.key});

  @override
  ConsumerState<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<AuditPage> {
  /// İlk sayfadan sonra yüklenen eski kayıtlar; hiç yüklenmediyse null.
  CursorPage<AuditEntry>? _older;
  bool _failed = false;

  Future<void> _loadMore(String before) async {
    setState(() => _failed = false);
    final loaded = await runAction(context, () async {
      final page = await ref.read(adminRepositoryProvider).audit(before: before);
      if (mounted) setState(() => _older = _older?.append(page) ?? page);
    });
    if (!loaded && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    // Liste yenilenince eski parçalar bırakılır; araya boşluk girmez.
    ref.listen(adminAuditProvider, (_, next) {
      if (!next.isLoading && _older != null) setState(() => _older = null);
    });
    final first = ref.watch(adminAuditProvider);
    final entries = [...?first.value?.items, ...?_older?.items];
    final next = (_older ?? first.value)?.nextCursor;
    return AppPage(
      title: 'Son işlemler',
      onRefresh: () =>
          pullToRefresh(() => ref.invalidate(adminAuditProvider), () => ref.read(adminAuditProvider.future)),
      slivers: [
        if (entries.isNotEmpty) ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: context.c.surface,
                borderRadius: ThRadius.brLg,
                border: Border.all(color: context.c.border),
              ),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => Divider(height: 1, indent: 14, color: context.c.borderSoft),
                itemBuilder: (context, i) => _EntryRow(entries[i]),
              ),
            ),
          ),
          if (next != null)
            SliverList.builder(
              itemCount: 1,
              itemBuilder: (context, _) => _failed
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: OutlinedButton(onPressed: () => _loadMore(next), child: const Text('Daha Eski')),
                      ),
                    )
                  : ListTail(key: ValueKey(next), onReached: () => _loadMore(next)),
            ),
        ],
      ],
      children: [
        if (entries.isEmpty)
          AsyncBody(
            first,
            onRetry: () => ref.invalidate(adminAuditProvider),
            loading: const SkeletonRows(),
            builder: (_) => const EmptyState(
              title: 'Henüz işlem yok',
              text: 'Ekibin onay, ret, düzenleme ve ayar değişiklikleri burada kayıt altında tutulur.',
              icon: AppIcons.clock,
            ),
          ),
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow(this.entry);

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final e = entry;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Text([_actions[e.action] ?? e.action, ?_target(e)].join(': '), style: tt.label.copyWith(color: c.textStrong)),
          Text(
            '${e.actor ?? 'Sistem'}  •  ${Fmt.dateTime(e.createdAt)}',
            style: tt.caption.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

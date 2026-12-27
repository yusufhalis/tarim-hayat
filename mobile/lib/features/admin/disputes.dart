import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../trust/disputes.dart';
import 'shared.dart';

/// Üyelerin açtığı uyuşmazlık kayıtları.
class DisputeListPage extends ConsumerStatefulWidget {
  const DisputeListPage({super.key});

  @override
  ConsumerState<DisputeListPage> createState() => _DisputeListPageState();
}

class _DisputeListPageState extends ConsumerState<DisputeListPage> {
  bool _open = true;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Uyuşmazlıklar',
    onRefresh: () => pullToRefresh(
      () => ref.invalidate(adminDisputePageProvider),
      () => ref.read(adminDisputePageProvider((open: _open, page: 1)).future),
    ),
    header: Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
      child: PillTabs(
        labels: const ['Açık', 'Sonuçlanan'],
        index: _open ? 0 : 1,
        onChanged: (i) => setState(() => _open = i == 0),
      ),
    ),
    slivers: [
      PagedSliver<Dispute>(
        key: ValueKey(_open),
        page: (page) => adminDisputePageProvider((open: _open, page: page)),
        idOf: (d) => d.id,
        card: (d) => Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: DisputeRow(d, onTap: () => openSection<void>(context, _DisputePage(d))),
        ),
        empty: EmptyState(
          title: _open ? 'Açık uyuşmazlık yok' : 'Sonuçlanan kayıt yok',
          text: 'Alıcı ve satıcıların açtığı kayıtlar burada görünür; iki tarafla da buradan yazışırsın.',
          icon: AppIcons.scales,
        ),
      ),
    ],
  );
}

class _DisputePage extends ConsumerWidget {
  const _DisputePage(this.dispute);

  final Dispute dispute;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: 'Kayıt #${dispute.publicNo}',
    onRefresh: () => pullToRefresh(
      () => ref.invalidate(disputeProvider(dispute.id)),
      () => ref.read(disputeProvider(dispute.id).future),
    ),
    children: [DisputeThread(dispute.id)],
  );
}

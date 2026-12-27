import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'bulk_import.dart';
import 'common.dart';
import 'invite.dart';
import 'overview.dart';
import 'sheet_import.dart';
import 'team.dart';

/// Kurumu olan üyenin paneli: genel bakış, ekip ve toplu yükleme.
class OrganizationHome extends ConsumerStatefulWidget {
  const OrganizationHome(this.org, {super.key, this.inviteToken});

  final OrganizationPanel org;

  /// Üyenin açtığı başka bir kurumun daveti; panelin üstünde gösterilir.
  final String? inviteToken;

  @override
  ConsumerState<OrganizationHome> createState() => _OrganizationHomeState();
}

class _OrganizationHomeState extends ConsumerState<OrganizationHome> {
  final _scroll = ScrollController();
  int _tab = 0;

  /// Dosya seçilirken ya da önizleme açıkken düğme ikinci kez çalışmaz; aynı dosya iki kez yüklenirdi.
  bool _picking = false;

  /// Süren yüklemede gönderilen ve toplam satır.
  (int, int)? _progress;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(int tab) {
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(organizationProvider)
      ..invalidate(verificationsProvider);
    try {
      await ref.read(organizationProvider.future);
    } on AppFailure catch (e) {
      if (mounted) showToast(context, e.message, icon: AppIcons.warning);
    }
  }

  Future<void> _edit() async {
    if (!await organizationForm(context, ref, widget.org) || !mounted) return;
    ref
      ..invalidate(organizationProvider)
      ..invalidate(verificationsProvider); // Ad değişince işletme belgesi yeniden incelemeye döner.
    showToast(context, 'Kurum bilgileri güncellendi.');
  }

  Future<void> _import() async {
    if (_picking || _progress != null) return;
    _picking = true;
    try {
      await _importSheet();
    } finally {
      _picking = false;
    }
  }

  Future<void> _importSheet() async {
    final SheetData? sheet;
    try {
      sheet = await pickSheet();
    } on Object {
      if (mounted) {
        showToast(
          context,
          'Dosya okunamadı. Excel (.xlsx) ya da "CSV UTF-8" olarak kaydedip yeniden dene.',
          icon: AppIcons.warning,
        );
      }
      return;
    }
    if (sheet == null || !mounted) return;
    final data = sheet;
    final picked = await showAppSheet<(ListingKind, List<JsonMap>)>(context, (_) => ImportPreview(data));
    if (picked == null || !mounted) return;
    final (kind, rows) = picked;
    setState(() => _progress = (0, rows.length));
    ImportJob? job;
    await runAction(context, () async {
      job = await ref
          .read(organizationRepositoryProvider)
          .import(
            fileName: data.name,
            rows: rows,
            kind: kind,
            onProgress: (sent) {
              if (mounted) setState(() => _progress = (sent, rows.length));
            },
          );
    });
    if (!mounted) return;
    setState(() => _progress = null);
    // Yarıda kesilse de bir kısmı eklenmiş olabilir.
    ref.invalidate(organizationProvider);
    if (job != null) await showImportResult(context, job!, mine: true);
  }

  @override
  Widget build(BuildContext context) {
    final org = widget.org;
    final role = org.myRole;
    final importing = _progress != null;
    return PopScope(
      canPop: !importing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) {
          showToast(context, 'Yükleme sürüyor; bitene kadar bu sayfada kal.', icon: AppIcons.info);
        }
      },
      child: AppPage(
        title: 'Kurumsal Panel',
        controller: _scroll,
        onRefresh: _refresh,
        actions: [
          if (role.canEditOrganization)
            IconButton(tooltip: 'Bilgileri Düzenle', onPressed: _edit, icon: const Icon(AppIcons.edit)),
        ],
        header: Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
          child: PillTabs(labels: const ['Genel', 'Ekip', 'Toplu İlan'], index: _tab, onChanged: _select),
        ),
        bottom: switch (_tab) {
          1 when role.canManageMembers => BottomActions(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => unawaited(inviteMember(context, ref, org)),
                  child: const Text('Üye Davet Et'),
                ),
              ),
            ],
          ),
          2 when role.canEdit => BottomActions(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: importing ? null : () => unawaited(_import()),
                  child: Text(importing ? 'Yükleniyor…' : 'Dosya Seç'),
                ),
              ),
            ],
          ),
          _ => null,
        },
        children: [
          if (widget.inviteToken case final token? when _tab == 0) InviteCard(token),

          switch (_tab) {
            0 => OverviewTab(org, onTeam: () => _select(1)),
            1 => TeamTab(org),
            _ => BulkImportTab(org, progress: _progress, onPick: () => unawaited(_import())),
          },
        ],
      ),
    );
  }
}

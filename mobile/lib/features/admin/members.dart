import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'shared.dart';

const _roles = <String, String?>{'Yetki yok': null, 'Moderatör': 'moderator', 'Yönetici': 'admin'};

/// Üye arama; yönetici üyeyi askıya alır, rozetini geri alır ve ekip yetkisi verir.
class MemberListPage extends ConsumerStatefulWidget {
  const MemberListPage({super.key});

  @override
  ConsumerState<MemberListPage> createState() => _MemberListPageState();
}

class _MemberListPageState extends ConsumerState<MemberListPage> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _find() => setState(() => _query = _search.text.trim());

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(accountProvider).value;
    final isAdmin = me?.isAdmin ?? false;
    return AppPage(
      title: 'Üyeler',
      onRefresh: () => pullToRefresh(
        () => ref.invalidate(adminUserPageProvider),
        () => ref.read(adminUserPageProvider((query: _query, page: 1)).future),
      ),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
        child: SearchField(
          controller: _search,
          hint: 'Ad, e-posta ya da telefon',
          onChanged: (text) {
            if (text.isEmpty) _find();
          },
          onSubmitted: (_) => _find(),
        ),
      ),
      slivers: [
        PagedSliver<AdminUser>(
          key: ValueKey(_query),
          noun: 'üye',
          page: (page) => adminUserPageProvider((query: _query, page: page)),
          idOf: (u) => u.user.id,
          card: (u) => _MemberCard(u, canManage: isAdmin && u.user.id != me?.id),
          empty: const EmptyState(
            title: 'Üye bulunamadı',
            text: 'Aramayı kısaltmayı ya da telefonun son hanelerini yazmayı dene.',
            icon: AppIcons.search,
          ),
        ),
      ],
      children: [
        if (!isAdmin)
          Text(
            'Üyeyi askıya alma, rozet geri alma ve ekip yetkisi verme yalnızca yöneticilere açıktır.',
            style: context.tt.caption.copyWith(color: context.c.textMuted),
          ),
      ],
    );
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard(this.member, {required this.canManage});

  final AdminUser member;

  /// Yönetici, kendisi dışındaki üyelerin hesabını yönetir.
  final bool canManage;

  Future<void> _suspend(BuildContext context, WidgetRef ref) async {
    final u = member;
    final repo = ref.read(adminRepositoryProvider);
    if (!u.isSuspended) {
      await reasonSheet(
        context,
        title: 'Üyeyi Askıya Al',
        submit: 'Askıya Al',
        subtitle: 'İlanları yayından kalkar; gerekçe ${u.user.displayName} adlı üyeye gönderilir',
        onSave: (reason) => repo.setSuspended(u.user.id, suspended: true, reason: reason),
        success: 'Üye askıya alındı.',
      );
    } else {
      final sure = await confirmSheet(
        context,
        title: 'Askı kaldırılsın mı?',
        text: '${u.user.displayName} hesabını yeniden kullanabilir. İlanlarını profilinden kendisi yayınlar.',
        action: 'Askıyı Kaldır',
      );
      if (!sure || !context.mounted) return;
      await runAction(
        context,
        () => repo.setSuspended(u.user.id, suspended: false),
        success: 'Üyenin hesabı yeniden açıldı.',
      );
    }
    if (!context.mounted) return;
    ref.invalidate(adminUserPageProvider);
    // Askıya alınanın bekleyen ilanları da kuyruktan düşer.
    refreshQueues(ref);
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final u = member;
    final types = u.revocable;
    final done = await saveSheet(
      context,
      title: 'Rozeti Geri Al',
      subtitle: u.user.displayName,
      submit: 'Rozeti Geri Al',
      note:
          'Rozet üyenin profilinden ve ilanlarından kalkar. Yazdığın gerekçe üyeye gönderilir; '
          'isterse yeni belge yükleyebilir.',
      fields: [
        FieldSpec('type', 'Rozet', options: [for (final t in types) t.badgeLabel]),
        const FieldSpec(
          'reason',
          'Gerekçe',
          hint: 'Örn. Belgedeki ad ile hesabındaki ad aynı değil.',
          lines: 4,
          validator: reasonError,
        ),
      ],
      onSave: (v, _) => ref
          .read(adminRepositoryProvider)
          .revokeVerification(u.user.id, types.firstWhere((t) => t.badgeLabel == v['type']), v['reason']!),
    );
    if (!done || !context.mounted) return;
    showToast(context, 'Rozet geri alındı, gerekçe üyeye gönderildi.');
    ref.invalidate(adminUserPageProvider);
  }

  Future<void> _setRole(BuildContext context, WidgetRef ref) async {
    final u = member;
    final done = await saveSheet(
      context,
      title: 'Ekip Yetkisi',
      subtitle: 'Moderatör kuyrukları yönetir; yönetici ayrıca üyeleri, yetkileri ve ayarları değiştirir',
      submit: 'Kaydet',
      fields: [
        FieldSpec(
          'role',
          u.user.displayName,
          options: _roles.keys.toList(),
          initial: _roles.entries.firstWhere((e) => e.value == u.staffRole, orElse: () => _roles.entries.first).key,
        ),
      ],
      onSave: (v, _) async {
        final role = _roles[v['role']];
        if (role != u.staffRole) await ref.read(adminRepositoryProvider).setStaff(u.user.id, role);
      },
    );
    if (!done || !context.mounted) return;
    showToast(context, 'Yetki güncellendi.');
    ref.invalidate(adminUserPageProvider);
  }

  Future<void> _more(BuildContext context, WidgetRef ref) async {
    final u = member;
    Future<void> Function()? run;
    await showActions(
      context,
      title: u.user.displayName,
      actions: [
        if (u.phone case final phone?)
          SheetAction(
            'Ara',
            AppIcons.phone,
            () => run = () => runAction(context, () => callPhone(phone)),
            detail: Fmt.phonePretty(phone),
          ),
        if (u.email case final email?)
          SheetAction(
            'E-posta Yaz',
            AppIcons.envelope,
            () => run = () => runAction(context, () => openLink('${Uri(scheme: 'mailto', path: email)}')),
            detail: email,
          ),
        if (canManage) ...[
          if (!u.isSuspended) SheetAction('Ekip Yetkisi', AppIcons.shield, () => run = () => _setRole(context, ref)),
          if (u.revocable.isNotEmpty)
            SheetAction('Rozeti Geri Al', AppIcons.verified, () => run = () => _revoke(context, ref)),
          // Ekip üyesi askıya alınamaz; önce ekip yetkisi kaldırılır.
          if (u.staffRole == null)
            SheetAction(
              u.isSuspended ? 'Askıyı Kaldır' : 'Askıya Al',
              u.isSuspended ? AppIcons.checkCircle : AppIcons.lock,
              () => run = () => _suspend(context, ref),
              danger: !u.isSuspended,
            ),
        ],
      ],
    );
    await run?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = member;
    final hasActions =
        u.phone != null ||
        u.email != null ||
        canManage && (!u.isSuspended || u.revocable.isNotEmpty || u.staffRole == null);
    return RecordCard(
      onTap: () => context.push('/uye/${u.user.id}'),
      leading: InitialsAvatar(u.user.displayName, photo: u.user.avatarPath),
      title: u.user.displayName,
      badges: [
        if (u.isSuspended) const AppBadge('Askıda', tone: Tone.danger),
        if (u.staffRole case final role?) AppBadge(role == 'admin' ? 'Yönetici' : 'Moderatör', tone: Tone.sky),
      ],
      lines: [
        [
          u.user.role.label,
          if (u.fullName != u.user.displayName) ?u.fullName,
          'Üyelik: ${Fmt.date(u.user.memberSince)}',
        ].join('  •  '),
        if (u.phone case final phone?) Fmt.phonePretty(phone),
        ?u.email,
      ],
      trailing: hasActions
          ? MoreButton(tooltip: 'Üye işlemleri', onPressed: () => _more(context, ref))
          : const OpenArrow(),
    );
  }
}

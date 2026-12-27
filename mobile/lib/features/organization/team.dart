import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../profile/parts.dart';
import 'common.dart';
import 'invite.dart';

/// Ekip üyeleri, yetkileri ve bekleyen davetler.
class TeamTab extends ConsumerWidget {
  const TeamTab(this.org, {super.key});

  final OrganizationPanel org;

  Future<void> _remove(BuildContext context, WidgetRef ref, OrgMember m) async {
    final name = m.user.displayName;
    final sure = await confirmSheet(
      context,
      title: '$name ekipten çıkarılsın mı?',
      text: 'Kurum paneline erişimi kapanır, ilanları kendisinde kalır. İstersen yeniden davet edebilirsin.',
      action: 'Çıkar',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runOnOrganization(context, ref, (repo) => repo.removeMember(m.user.id), success: '$name ekipten çıkarıldı.');
  }

  Future<void> _transfer(BuildContext context, WidgetRef ref, OrgMember m) async {
    final name = m.user.displayName;
    final sure = await confirmSheet(
      context,
      title: 'Kurum $name adlı üyeye devredilsin mi?',
      text:
          'Kurumun yeni sahibi $name olur; sen yönetici olarak kalırsın. '
          'Geri almak için yeni sahibin kurumu sana devretmesi gerekir.',
      action: 'Devret',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runOnOrganization(
      context,
      ref,
      (repo) => repo.transfer(m.user.id),
      success: '${org.name} artık $name adlı üyenin.',
    );
  }

  Future<void> _renew(BuildContext context, WidgetRef ref, OrgInvite old) async {
    OrgInvite? fresh;
    final done = await runOnOrganization(
      context,
      ref,
      (repo) async => fresh = await repo.invite(email: old.email, name: old.name, role: old.role),
      success: 'Davet yenilendi; yeniden gönder.',
    );
    if (done && context.mounted) await shareInvite(context, org, fresh!);
  }

  VoidCallback? _memberMenu(BuildContext context, WidgetRef ref, OrgMember m) {
    if (m.isMe || !org.myRole.canManage(m.role)) return null;
    final name = m.user.displayName;
    return () => showActions(
      context,
      title: name,
      subtitle: 'Yetkisi: ${m.role.label}',
      actions: [
        for (final r in const [OrgRole.admin, OrgRole.editor, OrgRole.viewer])
          if (r != m.role && org.myRole.canManage(r))
            SheetAction(
              '${r.label} yap',
              roleIcon(r),
              () => runOnOrganization(
                context,
                ref,
                (repo) => repo.setRole(m.user.id, r),
                success: '$name artık ${r.label.trLower}.',
              ),
              detail: r.description,
            ),
        if (org.myRole == OrgRole.owner)
          SheetAction('Kurumu devret', roleIcon(OrgRole.owner), () => _transfer(context, ref, m)),
        SheetAction('Ekipten çıkar', AppIcons.trash, () => _remove(context, ref, m), danger: true),
      ],
    );
  }

  VoidCallback _inviteMenu(BuildContext context, WidgetRef ref, OrgInvite i) =>
      () => showActions(
        context,
        title: i.name ?? i.email,
        subtitle: i.name == null ? null : i.email,
        actions: [
          if (i.expired)
            SheetAction('Yeniden davet et', AppIcons.history, () => _renew(context, ref, i))
          else
            SheetAction('Daveti gönder', AppIcons.share, () => shareInvite(context, org, i)),
          SheetAction(
            'Daveti iptal et',
            AppIcons.trash,
            () => runOnOrganization(context, ref, (repo) => repo.cancelInvite(i.id), success: 'Davet iptal edildi.'),
            danger: true,
          ),
        ],
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      MenuGroup(
        title: 'Ekip ve yetkiler',
        children: [
          for (final m in org.members)
            BadgeRow(
              key: ValueKey(m.user.id),
              lead: InitialsAvatar(m.user.displayName, size: 44, verified: m.user.isVerified, photo: m.user.avatarPath),
              title: m.isMe ? '${m.user.displayName} (sen)' : m.user.displayName,
              badges: [AppBadge(m.role.label, tone: roleTone(m.role), icon: roleIcon(m.role))],
              onTap: _memberMenu(context, ref, m),
              trailing: AppIcons.more,
            ),
        ],
      ),
      if (org.myRole.canManageMembers && org.invites.isNotEmpty)
        MenuGroup(
          title: 'Davet edilenler',
          children: [
            for (final i in org.invites)
              BadgeRow(
                key: ValueKey(i.id),
                lead: InitialsAvatar(i.name ?? i.email, size: 44),
                title: i.name ?? i.email,
                text: i.name == null ? null : i.email,
                badges: [
                  if (i.expired)
                    const AppBadge('Süresi doldu', tone: Tone.neutral, icon: AppIcons.clock)
                  else
                    const AppBadge('Davet bekliyor', tone: Tone.warning, icon: AppIcons.clock),
                  AppBadge(i.role.label, tone: roleTone(i.role), icon: roleIcon(i.role)),
                ],
                onTap: _inviteMenu(context, ref, i),
                trailing: AppIcons.more,
              ),
          ],
        ),
      if (org.myRole.canManageMembers && org.members.length == 1 && org.invites.isEmpty)
        const Callout(
          title: 'Ekibinde yalnızca sen varsın',
          text: 'Birlikte çalıştığın kişileri davet et; herkes kendi hesabıyla, verdiğin yetki kadar iş yapar.',
          icon: AppIcons.users,
        ),
    ],
  );
}

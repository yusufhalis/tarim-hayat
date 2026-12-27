import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../profile/photo.dart';
import 'common.dart';

/// Kurumun kimliği, sayıları ve kurumdan ayrılma.
class OverviewTab extends ConsumerWidget {
  const OverviewTab(this.org, {super.key, required this.onTeam});

  final OrganizationPanel org;

  /// Ekip sekmesini açar.
  final VoidCallback onTeam;

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: 'Kurumdan ayrılmak istiyor musun?',
      text: '${org.name} paneline erişimin kapanır, ilanların sende kalır. Yeniden katılmak için davet gerekir.',
      action: 'Ayrıl',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final me = ref.read(currentUserIdProvider)!;
    final done = await runOnOrganization(context, ref, (repo) => repo.removeMember(me), success: 'Kurumdan ayrıldın.');
    if (done && context.mounted) ref.invalidate(accountProvider);
  }

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: '${org.name} kapatılsın mı?',
      text:
          'Bütün üyelerin panele erişimi biter ve bekleyen davetler iptal olur. '
          'İlanlar yayında ve ekleyen üyelerde kalır. Bu işlem geri alınamaz.',
      action: 'Kurumu Kapat',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final done = await runOnOrganization(context, ref, (repo) => repo.close(), success: 'Kurum kapatıldı.');
    if (done && context.mounted) ref.invalidate(accountProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = org.stats;
    final owner = org.myRole == OrgRole.owner;
    // Kurumu sahibinin belgesi onaylatır; yöneticinin yüklediği belge kuruma işlemez.
    final pending =
        owner &&
        !org.verified &&
        (ref
                .watch(verificationsProvider)
                .value
                ?.any((v) => v.type == VerificationType.company && v.status == VerificationStatus.pending) ??
            false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _Identity(org),
        TileGrid(
          columns: 2,
          children: [
            StatTile(
              label: 'Aktif ilan',
              value: fmtInt(s.liveListings),
              icon: AppIcons.listings,
              delta: s.liveDeltaPct,
            ),
            StatTile(
              label: 'Aylık satış',
              value: Fmt.priceCompact(s.monthlySales),
              icon: AppIcons.wallet,
              delta: s.salesDeltaPct,
              tone: Tone.success,
            ),
            StatTile(
              label: 'Bekleyen teklif',
              value: fmtInt(s.pendingOffers),
              icon: AppIcons.handCoins,
              tone: Tone.gold,
            ),
            StatTile(
              label: 'Ekip üyesi',
              value: fmtInt(s.memberCount),
              icon: AppIcons.users,
              tone: Tone.sky,
              onTap: onTeam,
            ),
          ],
        ),
        MenuGroup(
          children: [
            if (owner && !org.verified)
              MenuTile(
                icon: AppIcons.trust,
                title: pending ? 'Belgen inceleniyor' : 'İşletmeni doğrula',
                subtitle: pending
                    ? 'Onaylanınca "Kurumsal onaylı" işareti çıkar'
                    : 'Belgeni gönder, "Kurumsal onaylı" işaretini al',
                onTap: () => context.push('/guven-sistemi'),
              ),
            MenuTile(
              icon: AppIcons.signOut,
              title: owner ? 'Kurumu kapat' : 'Kurumdan ayrıl',
              subtitle: owner ? 'İlanlar ekleyen üyelerde kalır' : 'İlanların sende kalır',
              tone: Tone.danger,
              onTap: () => owner ? _close(context, ref) : _leave(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

/// Logo, ad, tür, konum, yetki ve tanıtım yazısı.
class _Identity extends ConsumerStatefulWidget {
  const _Identity(this.org);

  final OrganizationPanel org;

  @override
  ConsumerState<_Identity> createState() => _IdentityState();
}

class _IdentityState extends ConsumerState<_Identity> {
  bool _uploading = false;
  bool _open = false;

  Future<void> _changeLogo() => runAction(context, () async {
    final org = widget.org;
    final photo = await pickThumb(context, title: 'Kurum logosu');
    if (photo == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final path = await ref
          .read(fileStoreProvider)
          .upload(FileBucket.orgMedia, photo, extension: 'jpg', contentType: 'image/jpeg');
      await ref.read(organizationRepositoryProvider).save(name: org.name, type: org.type, logoPath: path);
      if (!mounted) return;
      // Başka bir yöneticinin yüklediği eski logo yalnızca onun tarafından silinebilir.
      if (org.logoPath?.startsWith('${ref.read(currentUserIdProvider)}/') ?? false) {
        dropOldFile(ref, FileBucket.orgMedia, org.logoPath);
      }
      ref.invalidate(organizationProvider);
      showToast(context, 'Logon güncellendi.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final org = widget.org;
    final about = (org.description ?? '').trim();
    final logo = ClipRRect(
      borderRadius: ThRadius.brMd,
      child: Container(
        width: 68,
        height: 68,
        color: c.brandSoft,
        child: switch (org.logoPath) {
          _ when _uploading => const Center(
            child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 3)),
          ),
          null => Icon(AppIcons.buildings, size: 30, color: c.brandText),
          final path => StoredImage(path, bucket: FileBucket.orgMedia),
        },
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (org.myRole.canEditOrganization)
                Tooltip(
                  message: 'Logoyu değiştir',
                  child: Pressable(
                    onTap: _uploading ? null : _changeLogo,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        logo,
                        const Positioned(right: -7, bottom: -7, child: CameraDot()),
                      ],
                    ),
                  ),
                )
              else
                logo,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(org.name, style: tt.title.copyWith(color: c.textStrong, fontSize: 17.5)),
                    const SizedBox(height: 3),
                    Text(
                      [org.type.label, ?org.place?.label].join('  •  '),
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (org.verified) const AppBadge('Kurumsal onaylı', tone: Tone.success, icon: AppIcons.checkCircle),
              AppBadge('Yetkin: ${org.myRole.label}', tone: roleTone(org.myRole), icon: roleIcon(org.myRole)),
            ],
          ),
          if (about.isNotEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => setState(() => _open = !_open),
              child: AnimatedSize(
                duration: ThMotion.base,
                alignment: Alignment.topCenter,
                child: Text(
                  about,
                  maxLines: _open ? null : 3,
                  overflow: _open ? null : TextOverflow.ellipsis,
                  style: tt.bodySm.copyWith(color: c.textSecondary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'parts.dart';
import 'photo.dart';

/// Profil sekmesi: kimlik kartı, üç sayı, karanlık ekran ve üyenin sayfalarına giden menüler.
/// Ziyaretçi, giriş çağrısını ve herkese açık sayfaları görür.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(accountProvider)
      ..invalidate(profileStatsProvider);
    try {
      await Future.wait([ref.read(accountProvider.future), ref.read(profileStatsProvider.future)]);
    } on Object {
      // Hata kendi bölümünde gösterilir.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    final account = ref.watch(accountProvider);
    final me = account.value;
    final favorites = ref.watch(favoritesProvider).length;
    final escrow = ref.watch(appConfigProvider).value?.escrowEnabled ?? false;
    final dark = context.isDark;

    MenuTile link(IconData icon, String title, String text, String path, {int count = 0}) =>
        MenuTile(icon: icon, title: title, subtitle: text, count: count, onTap: () => context.push(path));

    final darkMode = Panel(
      padding: EdgeInsets.zero,
      child: SwitchTile(
        icon: dark ? AppIcons.moon : AppIcons.sun,
        title: 'Karanlık Ekran Modu',
        subtitle: 'Göz yormayan şık koyu temaya geç',
        value: dark,
        onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
      ),
    );
    final trust = link(
      AppIcons.trust,
      'Güven Sistemi ve Doğrulama',
      escrow ? 'Onaylı kullanıcı rozeti ve emanet güvencesi' : 'Onaylı kullanıcı rozeti ve güvenli alışveriş',
      '/guven-sistemi',
    );
    final help = link(AppIcons.help, 'Yardım Merkezi', 'Sık sorulan sorular ve destek', '/yardim');
    final privacy = link(
      AppIcons.shield,
      'KVKK Aydınlatma Metni',
      'Hangi bilgini, neden ve ne kadar süre sakladığımız',
      '/kvkk',
    );

    if (!signedIn) {
      return AppPage(
        title: 'Profil',
        spacing: 16,
        children: [
          const _GuestCard(),
          darkMode,
          MenuGroup(
            title: 'Bu telefonda',
            children: [
              link(AppIcons.heart, 'Favorilerim', 'Giriş yapınca hesabına eklenir', '/favorilerim', count: favorites),
            ],
          ),
          MenuGroup(
            title: 'Üye olmadan da kullanabilirsin',
            children: [
              link(AppIcons.market, 'Piyasa Endeksi', 'Hayvan, yem ve ürün fiyatları', '/piyasa-raporlari'),
              link(AppIcons.finance, 'Kredi ve Hibe', 'Taksit hesabı ve destek programları', '/finansman'),
              link(AppIcons.education, 'Eğitim', 'Ders videoları ve uzmanlara soru', '/egitim-danismanlik'),
              trust,
              help,
              privacy,
            ],
          ),
        ],
      );
    }

    return AppPage(
      title: 'Profil',
      spacing: 16,
      onRefresh: () => _refresh(ref),
      actions: [
        if (me != null)
          IconButton(
            tooltip: 'Profili Düzenle',
            onPressed: () => context.push('/profil/duzenle'),
            icon: const Icon(AppIcons.edit),
          ),
      ],
      children: [
        AsyncBody(
          account,
          compact: true,
          onRetry: () => ref.invalidate(accountProvider),
          loading: const _IdentitySkeleton(),
          builder: (me) => me == null ? const _IdentitySkeleton() : _Identity(me),
        ),
        const _Stats(),
        darkMode,
        MenuGroup(
          title: 'İlan ve Çiftlik Yönetimi',
          children: [
            link(AppIcons.listings, 'İlanlarım', 'Yayındaki ve onay bekleyen ilanlarını yönet', '/ilanlarim'),
            link(
              AppIcons.heart,
              'Favorilerim',
              'Beğendiğin hayvan, makine ve ürün ilanları',
              '/favorilerim',
              count: favorites,
            ),
            link(
              AppIcons.bookmark,
              'Kayıtlı Aramalar',
              'Aradığın gibi ilan çıkınca haber verelim',
              '/kayitli-aramalar',
            ),
            link(AppIcons.herd, 'Sürü Yönetimi', 'Küpe no, aşı takvimi, süt verimi ve giderler', '/suru-yonetimi'),
          ],
        ),
        MenuGroup(
          title: 'Hesap ve Güvenlik',
          children: [
            trust,
            link(AppIcons.gear, 'Ayarlar', 'Bildirimler, gizlilik, telefon ve şifre', '/ayarlar'),
            link(
              AppIcons.buildings,
              me?.organizationRole == null ? 'Kurum Aç' : 'Kurumsal Panel',
              'Ekibini davet et, dosyadan toplu ilan yükle',
              '/kurumsal',
            ),
            help,
            privacy,
            if (me?.isStaff ?? false)
              link(AppIcons.gauge, 'Yönetim Paneli', 'Onay bekleyenler, şikâyetler ve destek', '/admin'),
            MenuTile(
              icon: AppIcons.signOut,
              title: 'Çıkış Yap',
              tone: Tone.danger,
              trailing: const SizedBox.shrink(),
              onTap: () => signOut(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

/// Ziyaretçiye hesabın ne işe yaradığını söyler.
class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const TarimLogoMark(size: 52),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profilin burada', style: context.tt.h3),
                  const SizedBox(height: 3),
                  Text(
                    'İlanlarını, favorilerini ve ayarlarını görmek için giriş yap.',
                    style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton(onPressed: () => context.push('/giris'), child: const Text('Giriş Yap')),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => context.push('/kayit'), child: const Text('Hesap Oluştur')),
      ],
    ),
  );
}

/// Fotoğraf, ad, rol, puan, konum, telefon, tanıtım ve rozetler.
class _Identity extends StatelessWidget {
  const _Identity(this.me);

  final AppUser me;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final s = me.profile.summary;
    final bio = (me.profile.bio ?? '').trim();
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarPicker(me),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: Text(
                            s.displayName,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: tt.title.copyWith(color: c.textStrong, fontSize: 18.5),
                          ),
                        ),
                        if (s.isVerified)
                          Icon(AppIcons.verified, size: 19, color: c.brandText, semanticLabel: 'Onaylı'),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        AppBadge(s.roleLabel),
                        if (s.hasRating)
                          AppBadge('${Fmt.rating(s.ratingAvg)} puan', tone: Tone.gold, icon: AppIcons.star)
                        else
                          AppBadge(s.ratingLabel, tone: Tone.neutral, icon: AppIcons.starLine),
                      ],
                    ),
                    const SizedBox(height: 9),
                    if (me.place case final place?) IconLabel(AppIcons.pin, place.label, maxLines: 2),
                    if (me.account.phonePretty case final phone?)
                      Padding(padding: const EdgeInsets.only(top: 3), child: IconLabel(AppIcons.phone, phone)),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              bio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tt.bodySm.copyWith(color: c.textSecondary),
            ),
          ],
          if (!s.badges.isEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in s.badges.labels)
                  AppBadge(
                    label,
                    tone: label.startsWith('ÇKS') ? Tone.brand : Tone.success,
                    icon: label.startsWith('ÇKS') ? AppIcons.verified : AppIcons.checkCircle,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: c.borderSoft),
          Row(
            children: [
              for (final (label, path) in [
                ('Herkese açık profilim', s.routePath),
                if (!s.isVerified) ('Hesabını Doğrula', '/guven-sistemi'),
              ])
                Expanded(
                  child: TextButton(
                    onPressed: () => context.push(path),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IdentitySkeleton extends StatelessWidget {
  const _IdentitySkeleton();

  @override
  Widget build(BuildContext context) => const Panel(
    child: Shimmer(
      child: Row(
        children: [
          SkeletonBox(width: 72, height: 72, radius: 36),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 11,
              children: [
                SkeletonBox(width: 170, height: 17),
                SkeletonBox(width: 120, height: 20, radius: 10),
                SkeletonBox(width: 190, height: 11),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Yayındaki ilan, aylık görüntülenme ve gelen teklif.
class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(profileStatsProvider).value;
    return TileGrid(
      columns: 3,
      gap: 10,
      children: [
        _Stat(s?.liveListings, 'Yayındaki\nilan', onTap: () => context.push('/ilanlarim')),
        _Stat(s?.views30d, 'Aylık\ngörüntülenme', delta: s?.viewsDeltaPct),
        _Stat(s?.pendingOffers, 'Gelen\nteklif', onTap: () => context.go('/mesajlar?sekme=teklif')),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.delta, this.onTap});

  final int? value;
  final String label;
  final double? delta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
      child: Column(
        spacing: 3,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value == null ? Fmt.dash : fmtInt(value!),
              softWrap: false,
              style: tt.h3.copyWith(color: c.brandText),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              softWrap: false,
              textAlign: TextAlign.center,
              style: tt.caption.copyWith(color: c.textSecondary, height: 1.25),
            ),
          ),

          if (delta != null) FittedBox(fit: BoxFit.scaleDown, child: DeltaBadge(delta!)),
        ],
      ),
    );
  }
}

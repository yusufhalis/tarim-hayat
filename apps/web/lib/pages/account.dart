import 'dart:async';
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
import 'package:uuid/uuid.dart';

import '../app/app_state.dart';
import '../app/browser.dart';
import '../app/icons.dart';
import '../app/images.dart';
import '../app/sheet_import.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import '../widgets/verify_phone.dart';

// ───────────────────────────────────────────────────────────── Ortak parçalar
/// Fotoğraf seçtirir ve küçültür; vazgeçilirse null döner.
Future<Uint8List?> _pickPhoto() async {
  final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Fotoğraf', webWildCards: ['image/*'])]);
  return file == null ? null : (await preparePhoto(await file.readAsBytes())).thumb;
}

/// Yerine yenisi konan dosyayı siler; silinemese de yeni dosya geçerlidir.
void _dropOldFile(WidgetRef ref, FileBucket bucket, String? path) {
  if (path != null) unawaited(ref.read(fileStoreProvider).remove(bucket, [path]).onError<AppFailure>((_, _) {}));
}

String? _checkEmail(String s) => Validators.email(s) == null ? null : 'Geçerli bir e-posta yaz';

// ───────────────────────────────────────────────────────────── Profil
/// Rollerin kayıt formundaki adları.
const _roleNames = {
  UserRole.producer: 'Bireysel Üretici',
  UserRole.enterprise: 'Büyük Çiftlik',
  UserRole.buyer: 'Alıcı',
  UserRole.shepherd: 'Çoban',
  UserRole.vet: 'Veteriner',
  UserRole.carrier: 'Nakliyeci',
  UserRole.dealer: 'Bayi',
};

/// Profil: ilanlarım, favoriler, ayarlar.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key, this.tab});

  /// Açılacak sekme: `ilanlarim`, `favoriler` ya da `ayarlar`.
  final String? tab;

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  static const _tabs = ['ilanlarim', 'favoriler', 'ayarlar'];

  late int _tab = math.max(0, _tabs.indexOf(widget.tab ?? ''));
  bool _uploading = false;

  void _select(int i) {
    setState(() => _tab = i);
    // Adres de değişir ki yenileyince aynı sekme açılsın; sayfa baştan kurulmaz.
    unawaited(SystemNavigator.routeInformationUpdated(uri: Uri(path: '/profil', queryParameters: {'sekme': _tabs[i]}), replace: true));
  }

  Future<void> _edit(AppUser me) async {
    // Ekip belgedeki adı onayladı; ad sonradan değişirse rozet başka birini doğrulamış olur.
    final nameLocked = me.badges.identity && me.account.fullName.isNotEmpty;
    final ok = await saveDialog(
      context,
      title: 'Profili Düzenle',
      subtitle: 'Ad soyadın ve telefonun dışındakileri diğer üyeler görür',
      icon: AppIcons.edit,
      submit: 'Kaydet',
      place: me.place,
      note: nameLocked ? 'Kimliğin onaylı olduğu için ad soyadın (${me.account.fullName}) buradan değişmez; görünen adında da adın ya da soyadın geçmeli. Değişiklik için Yardım Merkezi’nden yaz.' : null,
      fields: [
        if (!nameLocked) FieldSpec('name', 'Ad soyad', initial: me.account.fullName, half: true, formatters: [LengthLimitingTextInputFormatter(120)], validator: (s) => s.length < 3 ? 'En az 3 harf yaz' : null),
        FieldSpec('display', 'Görünen ad', initial: me.displayName, half: true, formatters: [LengthLimitingTextInputFormatter(60)], validator: (s) => s.length < 2 ? 'En az 2 harf yaz' : null),
        FieldSpec('role', 'Rol', initial: _roleNames[me.role]!, options: _roleNames.values.toList(), half: true),
        const FieldSpec('place', 'Konum', required: false, half: true),
        // SMS ile doğrulanan numara yalnızca yeniden doğrulamayla değişir.
        if (!me.badges.phone) FieldSpec('phone', 'Cep telefonu', initial: me.account.phonePretty ?? '', hint: '0532 111 22 33', keyboard: TextInputType.phone, required: false, validator: (s) => Validators.isValidPhone(s) ? null : 'Geçerli bir cep telefonu yaz'),
        FieldSpec('bio', 'Hakkında', initial: me.profile.bio ?? '', hint: 'İşletmeni birkaç cümleyle anlat', lines: 3, required: false, formatters: [LengthLimitingTextInputFormatter(1000)]),
      ],
      onSave: (v, place) => ref.read(accountProvider.notifier).apply((r) => r.update(
            fullName: v['name'],
            displayName: v['display'],
            role: _roleNames.keys.firstWhere((k) => _roleNames[k] == v['role']),
            place: place == me.place ? null : place,
            phone: v['phone'],
            bio: v['bio'],
          )),
    );
    if (ok && mounted) showToast(context, 'Profilin güncellendi.');
  }

  Future<void> _changePhoto(String? old) => runAction(context, () async {
        final photo = await _pickPhoto();
        if (photo == null || !mounted) return;
        setState(() => _uploading = true);
        try {
          await ref.read(accountProvider.notifier).apply((r) => r.setAvatar(photo));
          if (!mounted) return;
          _dropOldFile(ref, FileBucket.avatars, old);
          showToast(context, 'Profil fotoğrafın güncellendi.');
        } finally {
          if (mounted) setState(() => _uploading = false);
        }
      });

  Future<void> _removePhoto(String old) => runAction(context, () async {
        await ref.read(accountProvider.notifier).apply((r) => r.update(avatarPath: ''));
        if (mounted) _dropOldFile(ref, FileBucket.avatars, old);
      }, success: 'Profil fotoğrafın kaldırıldı.');

  Future<void> _changePassword(String email) async {
    final auth = ref.read(authRepositoryProvider);
    final ok = await saveDialog(
      context,
      title: 'Şifreni Değiştir',
      icon: AppIcons.lock,
      submit: 'Değiştir',
      fields: [
        const FieldSpec('old', 'Şu anki şifren', keyboard: TextInputType.visiblePassword),
        FieldSpec('new', 'Yeni şifren', hint: 'En az 8 karakter', keyboard: TextInputType.visiblePassword, half: true, validator: (s) => s.length < 8 ? 'En az 8 karakter olmalı' : null),
        const FieldSpec('again', 'Yeni şifren (tekrar)', keyboard: TextInputType.visiblePassword, half: true),
      ],
      onSave: (v, _) async {
        if (v['new'] != v['again']) throw const ValidationFailure(message: 'Yeni şifreler birbirini tutmuyor.');
        try {
          await auth.signInWithPassword(email, v['old']!);
        } on ValidationFailure {
          throw const ValidationFailure(message: 'Şu anki şifren yanlış.');
        }
        await auth.changePassword(v['new']!);
      },
    );
    if (ok && mounted) showToast(context, 'Şifren değiştirildi.');
  }

  Future<void> _signOut() async {
    if (await runAction(context, ref.read(authRepositoryProvider).signOut) && mounted) context.go('/');
  }

  Future<void> _deleteAccount() async {
    final ok = await saveDialog(
      context,
      title: 'Hesabını Sil',
      subtitle: 'Bu işlem geri alınamaz',
      icon: AppIcons.trash,
      submit: 'Hesabımı Sil',
      note: 'İlanların yayından kalkar; adın, telefonun, e-postan, fotoğrafların, sürü kayıtların ve favorilerin silinir. Gönderdiğin mesajlar ve tamamlanan işlemler karşı tarafta "Ayrılmış üye" adıyla kalır.',
      fields: [FieldSpec('confirm', 'Onaylamak için "Hesabımı sil" yaz', hint: 'Hesabımı sil', validator: (s) => s.trNormalized == 'Hesabımı sil'.trNormalized ? null : '"Hesabımı sil" yazmalısın')],
      onSave: (_, _) => ref.read(profileRepositoryProvider).deleteAccount(),
    );
    if (!ok || !mounted) return;
    context.go('/');
    showToast(context, 'Hesabın kapatıldı.');
  }

  Widget _header(BuildContext context, AppUser me) {
    final c = context.c;
    final tt = context.tt;
    final s = me.profile.summary;
    final photo = s.avatarPath;
    final bio = (me.profile.bio ?? '').trim();
    return ClipRRect(
      borderRadius: ThRadius.brXl,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.border), borderRadius: ThRadius.brXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 150, child: AppImage(Img.steppe)),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Wrap(
                spacing: 18,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PopupMenuButton<void>(
                    tooltip: 'Profil fotoğrafı',
                    enabled: !_uploading,
                    itemBuilder: (_) => [
                      PopupMenuItem<void>(onTap: () => _changePhoto(photo), child: Text(photo == null ? 'Fotoğraf yükle' : 'Fotoğrafı değiştir')),
                      if (photo != null) PopupMenuItem<void>(onTap: () => _removePhoto(photo), child: const Text('Fotoğrafı kaldır')),
                    ],
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        InitialsAvatar(s.displayName, size: 84, verified: s.isVerified, photo: photo),
                        if (_uploading) const Positioned.fill(child: CircularProgressIndicator(strokeWidth: 3)),
                        Positioned(
                          left: -3,
                          bottom: -3,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(color: c.surfaceRaised, shape: BoxShape.circle, border: Border.all(color: c.border)),
                            child: Icon(AppIcons.camera, size: 15, color: c.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.displayName, style: tt.h2),
                      const SizedBox(height: 4),
                      Text([s.roleLabel, ?me.place?.label].join('  •  '), style: tt.body.copyWith(color: c.textSecondary)),
                      if (bio.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Text(bio, style: tt.bodySm.copyWith(color: c.textSecondary))),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final label in s.badges.labels) AppBadge(label, tone: label.startsWith('ÇKS') ? Tone.brand : Tone.success, icon: label.startsWith('ÇKS') ? AppIcons.verified : AppIcons.checkCircle),
                          if (s.hasRating) AppBadge('${Fmt.rating(s.ratingAvg)} puan', tone: Tone.gold, icon: AppIcons.star) else AppBadge(s.ratingLabel, tone: Tone.neutral, icon: AppIcons.starLine),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(onPressed: () => _edit(me), icon: const Icon(AppIcons.edit, size: 17), label: const Text('Profili Düzenle')),
                      if (!s.isVerified) OutlinedButton.icon(onPressed: () => context.go('/guven-sistemi'), icon: const Icon(AppIcons.trust, size: 17), label: const Text('Hesabını Doğrula')),
                      TextButton(onPressed: () => context.go(s.routePath), child: const Text('Herkese açık profilim')),
                      TextButton(onPressed: () => context.go('/kurumsal'), child: Text(me.organizationRole == null ? 'Kurum aç' : 'Kurumsal panel')),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stats() {
    final s = ref.watch(profileStatsProvider).value;
    String count(int? v) => v == null ? Fmt.dash : fmtInt(v);
    return ResponsiveGrid(
      minItemWidth: 150,
      maxColumns: 4,
      children: [
        StatTile(label: 'Yayındaki ilan', value: count(s?.liveListings), icon: AppIcons.listings),
        StatTile(label: 'Aylık görüntülenme', value: count(s?.views30d), icon: AppIcons.eye, tone: Tone.sky, delta: s?.viewsDeltaPct),
        StatTile(label: 'Gelen teklif', value: count(s?.pendingOffers), icon: AppIcons.handCoins, tone: Tone.gold),
        StatTile(label: 'Favori ilan', value: count(ref.watch(favoritesProvider).length), icon: AppIcons.heart, tone: Tone.danger),
      ],
    );
  }

  Widget _settings(BuildContext context, AppUser me) {
    final c = context.c;
    final tt = context.tt;
    final a = me.account;
    final sms = ref.watch(authOptionsProvider).value?.phone ?? false;
    final blocked = ref.watch(blockedUsersProvider).value ?? const <SellerSummary>[];
    Widget row(IconData icon, String title, String text, [Widget? trailing]) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, size: 21, color: c.textMuted),
          title: Text(title, style: tt.label),
          subtitle: Text(text, style: tt.caption.copyWith(color: c.textMuted)),
          trailing: trailing,
        );
    return ResponsiveGrid(
      minItemWidth: 420,
      maxColumns: 2,
      children: [
        Panel(
          title: 'Ayarlar',
          icon: AppIcons.gear,
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: context.isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
                title: Text('Gece modu', style: tt.label),
                subtitle: Text('Koyu temayı kullan', style: tt.caption.copyWith(color: c.textMuted)),
              ),
              for (final t in NotificationTopic.values)
                // Duyuru gönderen bir iş henüz yok; işe yaramayan anahtar gösterilmez.
                if (t != NotificationTopic.campaigns) _ServerSwitch(title: t.label, text: t.description, value: a.notifies(t), save: (r, {required on}) => r.setNotification(t, on: on)),
              _ServerSwitch(
                title: 'Telefonumu göster',
                text: a.phone == null ? 'Önce profiline telefon numaranı ekle' : 'Giriş yapmış üyeler numaranı görebilir',
                value: a.showPhoneOnListings,
                enabled: a.phone != null || a.showPhoneOnListings,
                save: (r, {required on}) => r.setShowPhone(on: on),
              ),
              _ServerSwitch(title: 'Tanıtım iletileri', text: 'E-posta ve SMS ile kampanya haberi almayı kabul ediyorum', value: a.marketingConsent, save: (r, {required on}) => r.setMarketing(on: on)),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _signOut, icon: const Icon(AppIcons.signOut, size: 18), label: const Text('Çıkış Yap'))),
            ],
          ),
        ),
        Panel(
          title: 'Hesap ve güvenlik',
          icon: AppIcons.lock,
          child: Column(
            children: [
              row(
                AppIcons.phone,
                'Telefon',
                [a.phonePretty ?? 'Eklenmedi', if (sms && me.badges.phone) 'Doğrulandı'].join(' • '),
                me.badges.phone && !sms
                    ? const AppBadge('Doğrulandı', tone: Tone.success, icon: AppIcons.checkCircle)
                    : TextButton(
                        onPressed: () => sms ? verifyPhone(context, ref) : _edit(me),
                        child: Text(switch ((sms, me.badges.phone, a.phone)) { (true, false, _) => 'Doğrula', (false, _, null) => 'Ekle', _ => 'Değiştir' }),
                      ),
              ),
              if (a.email != null) ...[
                row(AppIcons.envelope, 'E-posta', a.email!),
                row(AppIcons.lock, 'Şifre', 'Yalnızca sen bilirsin', TextButton(onPressed: () => _changePassword(a.email!), child: const Text('Değiştir'))),
              ],
              row(AppIcons.users, 'Engellenen üyeler', blocked.isEmpty ? 'Kimseyi engellemedin' : '${blocked.length} üye sana yazamıyor'),
              for (final u in blocked)
                Padding(
                  padding: const EdgeInsets.only(left: 38, bottom: 8),
                  child: Row(
                    children: [
                      InitialsAvatar(u.displayName, size: 34, photo: u.avatarPath),
                      const SizedBox(width: 10),
                      Expanded(child: Text(u.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label)),
                      TextButton(
                        onPressed: () => runAction(context, () async {
                          await ref.read(profileRepositoryProvider).block(u.id, blocked: false);
                          if (mounted) ref.invalidate(blockedUsersProvider);
                        }, success: 'Engel kaldırıldı.'),
                        child: const Text('Engeli kaldır'),
                      ),
                    ],
                  ),
                ),
              row(AppIcons.shield, 'Kişisel verilerin', 'Neyi, neden ve ne kadar süre sakladığımız', TextButton(onPressed: () => context.go('/kvkk'), child: const Text('Oku'))),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _deleteAccount,
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  icon: const Icon(AppIcons.trash, size: 18),
                  label: const Text('Hesabımı Sil'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isSignedInProvider)) {
      return PageBody(
        children: [
          const SignInPanel(title: 'Profilin burada', text: 'İlanlarını, favorilerini ve ayarlarını görmek için giriş yap.'),
          if (ref.watch(favoritesProvider).isNotEmpty) ...[
            const SizedBox(height: 28),
            const SectionHeader('Favorilerin', subtitle: 'Bu tarayıcıda saklanıyor; giriş yapınca hesabına eklenir.'),
            const _Favorites(),
          ],
        ],
      );
    }
    return PageBody(
      children: [
        AsyncBody(
          ref.watch(accountProvider),
          onRetry: () => ref.invalidate(accountProvider),
          builder: (me) => me == null
              ? const LoadingBox()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context, me),
                    const SizedBox(height: 18),
                    _stats(),
                    const SizedBox(height: 24),
                    Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: PillTabs(labels: const ['İlanlarım', 'Favoriler', 'Ayarlar'], index: _tab, onChanged: _select))),
                    const SizedBox(height: 18),
                    switch (_tab) { 0 => const _MyListings(), 1 => const _Favorites(), _ => _settings(context, me) },
                  ],
                ),
        ),
      ],
    );
  }
}

/// Değeri sunucuda duran anahtar: dokununca hemen değişir, kaydedilemezse geri döner.
class _ServerSwitch extends ConsumerStatefulWidget {
  const _ServerSwitch({required this.title, required this.text, required this.value, required this.save, this.enabled = true});

  final String title;
  final String text;
  final bool value;
  final bool enabled;
  final Future<AppUser> Function(ProfileRepository repo, {required bool on}) save;

  @override
  ConsumerState<_ServerSwitch> createState() => _ServerSwitchState();
}

class _ServerSwitchState extends ConsumerState<_ServerSwitch> {
  bool? _pending;

  Future<void> _set(bool on) async {
    if (_pending != null) return;
    setState(() => _pending = on);
    await runAction(context, () => ref.read(accountProvider.notifier).apply((r) => widget.save(r, on: on)));
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _pending ?? widget.value,
        onChanged: widget.enabled ? _set : null,
        title: Text(widget.title, style: context.tt.label),
        subtitle: Text(widget.text, style: context.tt.caption.copyWith(color: context.c.textMuted)),
      );
}

/// İlanlarımın bir sayfası; kutu: `all`, `live`, `waiting` ya da `closed`.
final _minePage = FutureProvider.autoDispose.family<Paged<MyListing>, ({String box, int page})>((ref, q) {
  ref.watch(currentUserIdProvider);
  return ref.watch(listingRepositoryProvider).mine(box: q.box, page: q.page, pageSize: 20);
});

/// İlanlarım: duruma göre süzme, düzenleme ve durum değiştirme.
class _MyListings extends ConsumerStatefulWidget {
  const _MyListings();

  @override
  ConsumerState<_MyListings> createState() => _MyListingsState();
}

class _MyListingsState extends ConsumerState<_MyListings> {
  static const _boxes = [('all', 'Tümü'), ('live', 'Yayında'), ('waiting', 'Bekleyen'), ('closed', 'Kapanan')];

  int _box = 0;
  int _page = 1;

  void _changed() => ref
    ..invalidate(_minePage)
    ..invalidate(myListingsProvider)
    ..invalidate(profileStatsProvider);

  Future<void> _set(Listing l, ListingStatus status, String done) => runAction(context, () async {
        final result = await ref.read(listingRepositoryProvider).setStatus(l.id, status);
        if (!mounted) return;
        _changed();
        showToast(context, status == ListingStatus.pending && result.listing.status == ListingStatus.active ? 'İlanın yayında.' : done);
      });

  Future<void> _sold(Listing l) async {
    final ok = await confirmDialog(context, title: 'Satıldı olarak işaretlensin mi?', text: '"${l.title}" yayından kalkar ve satışlarının arasına eklenir.', action: 'Evet, Satıldı', icon: AppIcons.handshake);
    if (ok && mounted) await _set(l, ListingStatus.sold, 'Hayırlı olsun! İlanın satıldı olarak işaretlendi.');
  }

  Future<void> _delete(Listing l) async {
    final ok = await confirmDialog(context, title: 'İlan silinsin mi?', text: '"${l.title}" ilanlarından kaldırılır; geri alınamaz.', action: 'Sil', icon: AppIcons.trash);
    if (!ok || !mounted) return;
    await runAction(context, () async {
      await ref.read(listingRepositoryProvider).delete(l.id);
      if (mounted) _changed();
    }, success: 'İlan silindi.');
  }

  Widget _item(BuildContext context, MyListing m) {
    final c = context.c;
    final tt = context.tt;
    final l = m.listing;
    final s = l.status;
    // Hizmet ve iş ilanları "satılmaz"; yalnızca yayından kalkar.
    final goods = const {ListingKind.animal, ListingKind.machinery, ListingKind.feed, ListingKind.other}.contains(l.kind);
    final publish = switch (s) {
      ListingStatus.draft => 'Yayınla',
      ListingStatus.rejected => 'Yeniden Gönder',
      ListingStatus.expired || ListingStatus.archived => 'Yeniden Yayınla',
      _ => null,
    };
    final note = switch (s) {
      ListingStatus.pending => 'Onaylanınca haber vereceğiz',
      ListingStatus.active || ListingStatus.reserved => ['${fmtInt(l.viewCount)} görüntülenme', if (m.expiresAt != null) 'Bitiş ${Fmt.date(m.expiresAt!)}'].join(' • '),
      _ => '',
    };
    final tone = switch (s) {
      ListingStatus.active => Tone.success,
      ListingStatus.reserved => Tone.gold,
      ListingStatus.pending => Tone.warning,
      ListingStatus.rejected => Tone.danger,
      ListingStatus.sold => Tone.brand,
      _ => Tone.neutral,
    };
    void edit() => context.go('/ilan-ver?duzenle=${l.slug}');
    final editable = s != ListingStatus.sold && s != ListingStatus.archived;
    final actions = <(String, VoidCallback)>[
      if (s == ListingStatus.active && goods) ('Ayrıldı olarak işaretle', () => _set(l, ListingStatus.reserved, 'İlanın ayrıldı olarak görünüyor.')),
      if (s == ListingStatus.reserved) ('Yeniden satışa aç', () => _set(l, ListingStatus.active, 'İlanın yeniden satışta.')),
      if (s.isLive && goods) ('Satıldı olarak işaretle', () => _sold(l)),
      // Satılan ilan da kaldırılabilir; yanlışlıkla "satıldı" denen ilan oradan yeniden yayınlanır.
      if (s.isLive || s == ListingStatus.sold) ('Yayından kaldır', () => _set(l, ListingStatus.archived, 'İlanın yayından kaldırıldı.')),
      if (s == ListingStatus.pending) ('Taslağa al', () => _set(l, ListingStatus.draft, 'İlanın taslağa alındı.')),
      ('Sil', () => _delete(l)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingRowCard(l),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 4),
            AppBadge(s.label, tone: tone),
            const SizedBox(width: 10),
            Expanded(
              child: publish == null
                  ? Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted))
                  : Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _set(l, ListingStatus.pending, 'İlanın onaya gönderildi.'), child: Text(publish, maxLines: 1, overflow: TextOverflow.ellipsis))),
            ),
            if (editable) IconButton(tooltip: 'Düzenle', onPressed: edit, icon: const Icon(AppIcons.edit, size: 19)),
            PopupMenuButton<void>(
              tooltip: 'Seçenekler',
              icon: const Icon(AppIcons.more, size: 21),
              itemBuilder: (_) => [for (final (label, onTap) in actions) PopupMenuItem<void>(onTap: onTap, child: Text(label))],
            ),
          ],
        ),
        if (s == ListingStatus.rejected && m.rejectReason != null)
          Padding(padding: const EdgeInsets.only(left: 4, bottom: 4), child: Text('Neden: ${m.rejectReason}', style: tt.bodySm.copyWith(color: c.danger))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = (box: _boxes[_box].$1, page: _page);
    final value = ref.watch(_minePage(query));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hiç ilanı olmayana süzgeç gösterilmez.
        if (_box != 0 || (value.value?.total ?? 1) > 0) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, (_, label)) in _boxes.indexed)
                ChoicePill(
                  label: label,
                  selected: i == _box,
                  onTap: () => setState(() {
                    _box = i;
                    _page = 1;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        AsyncBody(
          value,
          onRetry: () => ref.invalidate(_minePage(query)),
          builder: (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.isNotEmpty)
                ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final m in page.items) _item(context, m)])
              else if (_box == 0 && page.total == 0)
                EmptyState(title: 'Henüz ilanın yok', text: 'İlk ilanını birkaç dakikada verebilirsin.', icon: AppIcons.listings, action: FilledButton(onPressed: () => context.go('/ilan-ver'), child: const Text('İlan Ver')))
              else
                const EmptyState(title: 'Burada ilan yok', text: 'Bu durumda bir ilanın bulunmuyor.', icon: AppIcons.listings),
              if (page.totalPages > 1 || _page > 1) ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(tooltip: 'Önceki sayfa', onPressed: _page > 1 ? () => setState(() => _page--) : null, icon: const Icon(AppIcons.left)),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('$_page / ${math.max(_page, page.totalPages)}', style: context.tt.label)),
                    IconButton(tooltip: 'Sonraki sayfa', onPressed: page.hasMore ? () => setState(() => _page++) : null, icon: const Icon(AppIcons.right)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Favori ilanlar ve kayıtlı aramalar.
class _Favorites extends ConsumerStatefulWidget {
  const _Favorites();

  @override
  ConsumerState<_Favorites> createState() => _FavoritesState();
}

class _FavoritesState extends ConsumerState<_Favorites> {
  /// İlk sayfayı [favoriteListingsProvider] getirir; sonrakiler de aynı boydadır.
  static const _pageSize = 50;

  /// "Daha Fazla Göster" ile gelenler.
  final _more = <Listing>[];
  bool _hasMore = true;

  /// Sayfa açıkken kalbi kaldırılanlar; kaldırılamazsa ilan geri görünür.
  final _removed = <String>{};

  Future<void> _loadMore(int shown) => runAction(context, () async {
        // Kaldırılan favori sırayı kaydırır; atlama olmasın diye sayfa, ekrandakilerin sayısından bulunur.
        final page = await ref.read(engagementRepositoryProvider).favorites(page: shown ~/ _pageSize + 1, pageSize: _pageSize);
        if (!mounted) return;
        setState(() {
          _more.addAll(page.items);
          _hasMore = page.hasMore;
        });
      });

  Widget _grid(BuildContext context, List<Listing> first) {
    // Sıra kayınca aynı ilan iki sayfada da gelebilir.
    final items = {
      for (final l in [...first, ..._more.where((l) => !_removed.contains(l.id))]) l.id: l,
    }.values.toList();
    if (items.isEmpty) {
      return EmptyState(title: 'Henüz favorin yok', text: 'Beğendiğin ilanlardaki kalbe dokun, burada görünsün.', icon: AppIcons.heart, action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Göz At')));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          minItemWidth: 238,
          maxColumns: 4,
          children: [
            for (final l in items)
              l.status.isLive
                  ? ListingCard(l)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [ListingCard(l), const SizedBox(height: 8), AppBadge(l.status.label, tone: Tone.neutral, icon: AppIcons.info)],
                    ),
          ],
        ),
        if (_hasMore && first.length >= _pageSize && ref.watch(isSignedInProvider)) ...[
          const SizedBox(height: 18),
          Center(child: ActionButton(label: 'Daha Fazla Göster', outlined: true, onPressed: () => _loadMore(items.length))),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final searches = ref.watch(savedSearchesProvider).value ?? const <SavedSearch>[];
    ref.listen(favoritesProvider, (before, now) {
      setState(() => _removed
        ..addAll({...?before}.difference(now))
        ..removeAll(now));
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AsyncBody(
          ref.watch(favoriteListingsProvider),
          onRetry: () => ref.invalidate(favoriteListingsProvider),
          builder: (first) => _grid(context, first),
        ),
        if (searches.isNotEmpty) ...[
          const SizedBox(height: 18),
          Panel(
            title: 'Kayıtlı aramaların',
            icon: AppIcons.search,
            child: Column(
              children: [
                for (final s in searches)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => context.go(s.route),
                    title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                    subtitle: s.notify ? Text('Yeni ilan çıkınca haber veriyoruz', style: tt.caption.copyWith(color: c.textMuted)) : null,
                    trailing: IconButton(
                      tooltip: 'Aramayı sil',
                      onPressed: () => runAction(context, () async {
                        await ref.read(engagementRepositoryProvider).deleteSavedSearch(s.id);
                        if (context.mounted) ref.invalidate(savedSearchesProvider);
                      }, success: 'Kayıtlı arama silindi.'),
                      icon: const Icon(AppIcons.trash, size: 19),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Kurumsal
Tone _roleTone(OrgRole role) => switch (role) { OrgRole.owner => Tone.gold, OrgRole.admin => Tone.brand, OrgRole.editor => Tone.sky, OrgRole.viewer => Tone.neutral };

IconData _fileIcon(String name) => name.toLowerCase().endsWith('.csv') ? AppIcons.csv : AppIcons.xls;

/// Kurum bilgilerini sorar ve kaydeder; [org] yoksa yeni kurum açar.
Future<bool> _organizationForm(BuildContext context, WidgetRef ref, [OrganizationPanel? org]) => saveDialog(
      context,
      title: org == null ? 'Kurum Aç' : 'Kurum Bilgileri',
      subtitle: 'Kurum adın ilanlarında görünür',
      icon: AppIcons.buildings,
      submit: org == null ? 'Kurumu Aç' : 'Kaydet',
      place: org?.place,
      note: org?.verified ?? false ? 'Kurum adını değiştirirsen "Kurumsal onaylı" işareti, belgen yeni adla incelenene kadar kalkar. Belgeni sildiysen yeniden göndermen gerekir.' : null,
      fields: [
        FieldSpec('name', 'Kurum adı', initial: org?.name ?? '', hint: 'Çiftlik, kooperatif ya da firma adı', formatters: [LengthLimitingTextInputFormatter(120)], validator: (s) => s.length < 2 ? 'En az 2 harf yaz' : null),
        FieldSpec('type', 'Kurum türü', initial: org?.type.label ?? '', options: [for (final t in OrganizationType.values) t.label], half: true),
        const FieldSpec('place', 'Konum', required: false, half: true),
        FieldSpec('about', 'Tanıtım', initial: org?.description ?? '', hint: 'Ne üretiyor, ne satıyorsunuz?', lines: 3, required: false, formatters: [LengthLimitingTextInputFormatter(2000)]),
      ],
      onSave: (v, place) => ref.read(organizationRepositoryProvider).save(
            name: v['name']!,
            type: OrganizationType.values.firstWhere((t) => t.label == v['type']),
            place: place == org?.place ? null : place,
            description: v['about'],
          ),
    );

/// Kurumsal işletme paneli ve toplu ilan yükleme. Davet bağlantısı da burada açılır.
class OrganizationPage extends ConsumerWidget {
  const OrganizationPage({super.key, this.inviteToken});

  /// Davet bağlantısındaki anahtar.
  final String? inviteToken;

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    if (!await _organizationForm(context, ref) || !context.mounted) return;
    ref
      ..invalidate(accountProvider)
      ..invalidate(verificationsProvider);
    showToast(context, 'Kurumun açıldı.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    return PageBody(
      children: [
        const PageHeader(title: 'Kurumsal Panel', subtitle: 'Çiftlik, kooperatif ve bayi hesapları', icon: AppIcons.buildings),
        if (inviteToken != null) ...[_InviteCard(inviteToken!), const SizedBox(height: 18)],
        if (signedIn)
          AsyncBody(
            ref.watch(organizationProvider),
            onRetry: () => ref.invalidate(organizationProvider),
            builder: (org) {
              if (org != null) return _OrganizationBody(org);
              if (inviteToken != null) return const SizedBox.shrink();
              return EmptyState(
                title: 'Kurumsal hesabını aç',
                text: 'Ekibini davet et, yetki ver, Excel dosyandan toplu ilan yükle.',
                icon: AppIcons.buildings,
                action: FilledButton(onPressed: () => _create(context, ref), child: const Text('Kurum Aç')),
              );
            },
          )
        else if (inviteToken == null)
          const SignInPanel(title: 'Kurumsal hesabın burada', text: 'Ekibini yönetmek ve toplu ilan yüklemek için giriş yap.'),
      ],
    );
  }
}

/// Davet bağlantısıyla gelen kişiye gösterilen kart.
class _InviteCard extends ConsumerWidget {
  const _InviteCard(this.token);

  final String token;

  Future<void> _respond(BuildContext context, WidgetRef ref, {required bool accept}) async {
    final ok = await runAction(
      context,
      () => ref.read(organizationRepositoryProvider).respondInvite(token, accept: accept),
      success: accept ? 'Ekibe katıldın.' : 'Daveti reddettin.',
    );
    if (!ok || !context.mounted) return;
    ref.invalidate(accountProvider);
    context.go(accept ? '/kurumsal' : '/ana-sayfa');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(invitePreviewProvider(token));
    if (value.hasError && !value.isLoading && AppFailure.from(value.error!) is! NetworkFailure) {
      return const EmptyState(title: 'Davet geçerli değil', text: 'Bu davet kullanılmış, iptal edilmiş ya da süresi dolmuş. Seni davet eden kişiden yeni bağlantı iste.', icon: AppIcons.warning);
    }
    final next = Uri.encodeQueryComponent('/kurumsal?davet=$token');
    return AsyncBody(
      value,
      onRetry: () => ref.invalidate(invitePreviewProvider(token)),
      builder: (p) => EmptyState(
        title: '${p.organizationName} seni ekibine davet ediyor',
        text: '${p.inviter == null ? '' : 'Davet eden: ${p.inviter}  •  '}Yetkin: ${p.role.label}\n${p.role.description}',
        icon: AppIcons.handshake,
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: ref.watch(isSignedInProvider)
              ? [
                  ActionButton(label: 'Daveti Kabul Et', onPressed: () => _respond(context, ref, accept: true)),
                  ActionButton(label: 'Reddet', outlined: true, onPressed: () => _respond(context, ref, accept: false)),
                ]
              : [
                  FilledButton(onPressed: () => context.go('/giris?donus=$next'), child: const Text('Giriş Yap ve Katıl')),
                  OutlinedButton(onPressed: () => context.go('/kayit?donus=$next'), child: const Text('Hesap Oluştur')),
                ],
        ),
      ),
    );
  }
}

/// Kurumu olan üyenin paneli.
class _OrganizationBody extends ConsumerStatefulWidget {
  const _OrganizationBody(this.org);

  final OrganizationPanel org;

  @override
  ConsumerState<_OrganizationBody> createState() => _OrganizationBodyState();
}

class _OrganizationBodyState extends ConsumerState<_OrganizationBody> {
  /// Süren yüklemede gönderilen ve toplam satır.
  (int, int)? _progress;
  bool _logoUploading = false;
  ListingKind _columnsOf = ListingKind.animal;

  OrganizationPanel get _org => widget.org;
  OrganizationRepository get _repo => ref.read(organizationRepositoryProvider);

  /// İşlemi yapar ve paneli tazeler.
  Future<bool> _run(Future<void> Function() action, String success) => runAction(context, () async {
        await action();
        if (mounted) ref.invalidate(organizationProvider);
      }, success: success);

  Future<void> _edit() async {
    if (!await _organizationForm(context, ref, _org) || !mounted) return;
    ref
      ..invalidate(organizationProvider)
      ..invalidate(verificationsProvider); // Ad değişince işletme belgesi yeniden incelemeye döner.
    showToast(context, 'Kurum bilgileri güncellendi.');
  }

  Future<void> _changeLogo() => runAction(context, () async {
        final photo = await _pickPhoto();
        if (photo == null || !mounted) return;
        setState(() => _logoUploading = true);
        try {
          final path = await ref.read(fileStoreProvider).upload(FileBucket.orgMedia, photo, extension: 'jpg', contentType: 'image/jpeg');
          await _repo.save(name: _org.name, type: _org.type, logoPath: path);
          if (!mounted) return;
          // Başka bir yöneticinin yüklediği eski logo yalnızca onun tarafından silinebilir.
          if (_org.logoPath?.startsWith('${ref.read(currentUserIdProvider)}/') ?? false) _dropOldFile(ref, FileBucket.orgMedia, _org.logoPath);
          ref.invalidate(organizationProvider);
          showToast(context, 'Logon güncellendi.');
        } finally {
          if (mounted) setState(() => _logoUploading = false);
        }
      });

  Future<void> _invite() async {
    final roles = [OrgRole.viewer, OrgRole.editor, OrgRole.admin].where(_org.myRole.canManage).toList();
    OrgInvite? invite;
    final ok = await saveDialog(
      context,
      title: 'Üye Davet Et',
      subtitle: 'Ekibine katılacak kişinin bilgileri',
      icon: AppIcons.users,
      submit: 'Davet Oluştur',
      fields: [
        const FieldSpec('name', 'Ad soyad', required: false),
        const FieldSpec('mail', 'E-posta', hint: 'ornek@eposta.com', keyboard: TextInputType.emailAddress, half: true, validator: _checkEmail),
        FieldSpec('role', 'Yetki', options: [for (final r in roles) r.label], half: true),
      ],
      onSave: (v, _) async => invite = await _repo.invite(email: v['mail']!, name: v['name']!.isEmpty ? null : v['name'], role: roles.firstWhere((r) => r.label == v['role'])),
    );
    if (!ok || !mounted) return;
    ref.invalidate(organizationProvider);
    await _share(invite!);
  }

  String _link(OrgInvite i) => Uri.base.resolve(i.routePath).toString();

  void _copyLink(OrgInvite i) {
    unawaited(Clipboard.setData(ClipboardData(text: _link(i))));
    showToast(context, 'Davet bağlantısı kopyalandı.');
  }

  void _mailLink(OrgInvite i) {
    final subject = Uri.encodeComponent('${_org.name} ekibine davet');
    final body = Uri.encodeComponent('Merhaba,\n\nSeni TarımHayat’ta ${_org.name} ekibine davet ediyorum. Katılmak için bağlantıyı aç:\n${_link(i)}');
    unawaited(launchUrl(Uri.parse('mailto:${i.email}?subject=$subject&body=$body'), webOnlyWindowName: '_self'));
  }

  Future<void> _share(OrgInvite i) => showDialog<void>(
        context: context,
        builder: (context) => AppDialog(
          title: 'Davet Hazır',
          subtitle: i.name ?? i.email,
          icon: AppIcons.users,
          actions: [
            TextButton(onPressed: () => _mailLink(i), child: const Text('E-posta ile Gönder')),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                _copyLink(i);
              },
              child: const Text('Bağlantıyı Kopyala'),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Bu bağlantıyı davet ettiğin kişiye sen gönder. ${Fmt.dateLong(i.expiresAt)} gününe kadar bir kez kullanılabilir.', style: context.tt.body.copyWith(color: context.c.textSecondary)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.c.fill, borderRadius: ThRadius.brSm, border: Border.all(color: context.c.border)),
                child: SelectableText(_link(i), style: context.tt.bodySm),
              ),
            ],
          ),
        ),
      );

  Future<void> _removeMember(OrgMember m) async {
    final name = m.user.displayName;
    final ok = await confirmDialog(
      context,
      title: m.isMe ? 'Kurumdan ayrılmak istiyor musun?' : '$name ekipten çıkarılsın mı?',
      text: m.isMe
          ? '${_org.name} paneline erişimin kapanır, ilanların sende kalır. Yeniden katılmak için davet gerekir.'
          : 'Kurum paneline erişimi kapanır, ilanları kendisinde kalır. İstersen yeniden davet edebilirsin.',
      action: m.isMe ? 'Ayrıl' : 'Çıkar',
    );
    if (!ok || !mounted) return;
    final done = await _run(() => _repo.removeMember(m.user.id), m.isMe ? 'Kurumdan ayrıldın.' : '$name ekipten çıkarıldı.');
    if (done && m.isMe && mounted) ref.invalidate(accountProvider);
  }

  Future<void> _transfer(OrgMember m) async {
    final name = m.user.displayName;
    final ok = await confirmDialog(
      context,
      title: 'Kurum $name adlı üyeye devredilsin mi?',
      text: 'Kurumun yeni sahibi $name olur; sen yönetici olarak kalırsın. Geri almak için yeni sahibin kurumu sana devretmesi gerekir.',
      action: 'Devret',
      icon: AppIcons.buildings,
    );
    if (ok && mounted) await _run(() => _repo.transfer(m.user.id), '${_org.name} artık $name adlı üyenin.');
  }

  Future<void> _close() async {
    final ok = await confirmDialog(
      context,
      title: '${_org.name} kapatılsın mı?',
      text: 'Bütün üyelerin panele erişimi biter ve bekleyen davetler iptal olur. İlanlar yayında ve ekleyen üyelerde kalır. Bu işlem geri alınamaz.',
      action: 'Kurumu Kapat',
    );
    if (!ok || !mounted) return;
    if (await _run(_repo.close, 'Kurum kapatıldı.') && mounted) ref.invalidate(accountProvider);
  }

  Future<void> _import() async {
    final SheetData? sheet;
    try {
      sheet = await pickSheet();
    } on Object {
      if (mounted) showToast(context, 'Dosya okunamadı. Excel (.xlsx) ya da "CSV UTF-8" olarak kaydedip yeniden dene.', icon: AppIcons.warning);
      return;
    }
    if (sheet == null || !mounted) return;
    final data = sheet;
    final picked = await showDialog<(ListingKind, List<JsonMap>)>(context: context, builder: (context) => _ImportPreview(data));
    if (picked == null || !mounted) return;
    final (kind, rows) = picked;
    setState(() => _progress = (0, rows.length));
    ImportJob? job;
    await runAction(context, () async {
      job = await _repo.import(
        fileName: data.name,
        rows: rows,
        kind: kind,
        onProgress: (done) {
          if (mounted) setState(() => _progress = (done, rows.length));
        },
      );
    });
    if (!mounted) return;
    setState(() => _progress = null);
    // Yarıda kesilse de bir kısmı eklenmiş olabilir.
    ref.invalidate(organizationProvider);
    if (job != null) await _showImport(job!, mine: true);
  }

  Future<void> _showImport(ImportJob job, {bool mine = false}) => showDialog<void>(
        context: context,
        builder: (context) => AppDialog(
          title: 'Yükleme Sonucu',
          subtitle: job.fileName,
          icon: _fileIcon(job.fileName),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat')),
            if (mine && job.importedCount > 0)
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  this.context.go('/profil?sekme=ilanlarim');
                },
                child: const Text('Taslakları Gör'),
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppBadge('${fmtInt(job.importedCount)} ilan taslaklara eklendi', tone: Tone.success, icon: AppIcons.checkCircle),
                  if (job.failedCount > 0) AppBadge('${fmtInt(job.failedCount)} satır alınamadı', tone: Tone.warning, icon: AppIcons.warning),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                job.done ? 'Taslaklara fotoğraf ekleyip İlanlarım bölümünden yayınlayabilirsin.' : 'Yükleme yarım kaldı. Eklenmeyen satırları ayrı bir dosyayla yeniden yükleyebilirsin.',
                style: context.tt.body.copyWith(color: context.c.textSecondary),
              ),
              for (final e in job.errors)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text([if (e.row != null) 'Satır ${e.row}', ?e.title, e.message].join(' • '), style: context.tt.bodySm.copyWith(color: context.c.text)),
                ),
              if (job.failedCount > job.errors.length) Padding(padding: const EdgeInsets.only(top: 10), child: Text('+${job.failedCount - job.errors.length} satır daha', style: context.tt.caption.copyWith(color: context.c.textMuted))),
            ],
          ),
        ),
      );

  Widget _identity(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final canEdit = _org.myRole.canEditOrganization;
    final about = (_org.description ?? '').trim();
    final logo = ClipRRect(
      borderRadius: ThRadius.brMd,
      child: Container(
        width: 64,
        height: 64,
        color: c.brandSoft,
        child: _logoUploading
            ? const Center(child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 3)))
            : _org.logoPath == null
                ? Icon(AppIcons.buildings, size: 28, color: c.brandText)
                : StoredImage(_org.logoPath!, bucket: FileBucket.orgMedia),
      ),
    );
    return Panel(
      child: Wrap(
        spacing: 18,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (canEdit) Tooltip(message: 'Logoyu değiştir', child: InkWell(borderRadius: ThRadius.brMd, onTap: _logoUploading ? null : _changeLogo, child: logo)) else logo,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_org.name, style: tt.h3),
              const SizedBox(height: 3),
              Text([_org.type.label, ?_org.place?.label].join('  •  '), style: tt.bodySm.copyWith(color: c.textSecondary)),
              if (about.isNotEmpty) ...[const SizedBox(height: 4), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Text(about, style: tt.bodySm.copyWith(color: c.textSecondary)))],
              if (_org.verified) ...[const SizedBox(height: 8), const AppBadge('Kurumsal onaylı', tone: Tone.success, icon: AppIcons.checkCircle)],
            ],
          ),
          if (canEdit)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(onPressed: _edit, icon: const Icon(AppIcons.edit, size: 17), label: const Text('Bilgileri Düzenle')),
                // Kurumu sahibinin belgesi onaylatır; yöneticinin yüklediği belge kuruma işlemez.
                if (!_org.verified && _org.myRole == OrgRole.owner)
                  TextButton(
                    onPressed: () => context.go('/guven-sistemi'),
                    child: Text(ref.watch(verificationsProvider).value?.any((v) => v.type == VerificationType.company && v.status == VerificationStatus.pending) ?? false ? 'Belgen inceleniyor' : 'İşletmeni doğrula'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _team(BuildContext context) {
    final c = context.c;
    final manages = _org.myRole.canManageMembers;
    Widget row({required Widget avatar, required String name, String? text, required List<Widget> badges, List<(String, VoidCallback)> actions = const []}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.textStrong)),
                    if (text != null) Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.end, direction: context.isMobile ? Axis.vertical : Axis.horizontal, children: badges),
              if (actions.isNotEmpty)
                PopupMenuButton<void>(
                  tooltip: 'Seçenekler',
                  icon: const Icon(AppIcons.more, size: 20),
                  itemBuilder: (_) => [for (final (label, onTap) in actions) PopupMenuItem<void>(onTap: onTap, child: Text(label))],
                ),
            ],
          ),
        );
    return Panel(
      title: 'Ekip ve yetkiler',
      icon: AppIcons.users,
      trailing: manages ? OutlinedButton(onPressed: _invite, child: const Text('Üye Davet Et')) : null,
      child: Column(
        children: [
          for (final m in _org.members)
            row(
              avatar: InitialsAvatar(m.user.displayName, verified: m.user.isVerified, photo: m.user.avatarPath),
              name: m.isMe ? '${m.user.displayName} (sen)' : m.user.displayName,
              badges: [AppBadge(m.role.label, tone: _roleTone(m.role))],
              actions: [
                if (!m.isMe && _org.myRole.canManage(m.role)) ...[
                  for (final r in [OrgRole.admin, OrgRole.editor, OrgRole.viewer])
                    if (r != m.role && _org.myRole.canManage(r)) ('${r.label} yap', () => _run(() => _repo.setRole(m.user.id, r), '${m.user.displayName} artık ${r.label.trLower}.')),
                  if (_org.myRole == OrgRole.owner) ('Kurumu devret', () => _transfer(m)),
                  ('Ekipten çıkar', () => _removeMember(m)),
                ],
                if (m.isMe && m.role == OrgRole.owner) ('Kurumu kapat', _close),
                if (m.isMe && m.role != OrgRole.owner) ('Kurumdan ayrıl', () => _removeMember(m)),
              ],
            ),
          for (final i in _org.invites)
            row(
              avatar: InitialsAvatar(i.name ?? i.email),
              name: i.name ?? i.email,
              text: i.name == null ? null : i.email,
              badges: [if (i.expired) const AppBadge('Süresi doldu', tone: Tone.neutral) else const AppBadge('Davet bekliyor', tone: Tone.warning), AppBadge(i.role.label, tone: _roleTone(i.role))],
              actions: [
                if (i.expired)
                  ('Yeniden davet et', () => _run(() => _repo.invite(email: i.email, role: i.role), 'Davet yenilendi; bağlantısını yeniden gönder.'))
                else ...[
                  ('Bağlantıyı kopyala', () => _copyLink(i)),
                  ('E-posta ile gönder', () => _mailLink(i)),
                ],
                ('Daveti iptal et', () => _run(() => _repo.cancelInvite(i.id), 'Davet iptal edildi.')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _columns(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final names = {for (final x in sheetColumns(_columnsOf)) x.key: x.label}.values;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 10),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text('Hangi sütunlar tanınır?', style: tt.label),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final k in sheetKinds) ChoicePill(label: k.label, selected: k == _columnsOf, onTap: () => setState(() => _columnsOf = k))]),
          const SizedBox(height: 12),
          Text('${names.join(', ')}. Başlık ve İl zorunludur; sırası önemli değildir. Bir dosyada en çok ${fmtInt(maxSheetRows)} satır olabilir.', style: tt.bodySm.copyWith(color: c.textSecondary)),
          const SizedBox(height: 6),
          TextButton.icon(onPressed: () => runAction(context, () => saveTemplate(_columnsOf)), icon: const Icon(AppIcons.download, size: 17), label: const Text('Boş şablonu indir')),
        ],
      ),
    );
  }

  Widget _bulk(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final progress = _progress;
    return Panel(
      title: 'Toplu ilan yükleme',
      icon: AppIcons.xls,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_org.myRole.canEdit) ...[
            HoverCard(
              onTap: progress == null ? _import : null,
              lift: 0,
              color: c.brandSoft,
              borderColor: c.brandSoftBorder,
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              child: Column(
                children: [
                  if (progress == null)
                    Icon(AppIcons.upload, size: 42, color: c.brandText)
                  else
                    SizedBox(width: 42, height: 42, child: CircularProgressIndicator(value: progress.$1 == 0 ? null : progress.$1 / progress.$2, strokeWidth: 4, color: c.brandText)),
                  const SizedBox(height: 10),
                  Text(progress == null ? 'Excel veya CSV dosyanı seç' : 'Yükleniyor: ${fmtInt(progress.$1)} / ${fmtInt(progress.$2)} satır', textAlign: TextAlign.center, style: tt.title.copyWith(color: c.textStrong)),
                  const SizedBox(height: 4),
                  Text(progress == null ? 'İlk satır sütun başlığı olmalı: Başlık, Fiyat, İl, İlçe' : 'Bitene kadar bu sayfayı kapatma', textAlign: TextAlign.center, style: tt.bodySm.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            _columns(context),
          ] else
            const EmptyState(title: 'Yükleme yetkin yok', text: 'Toplu ilan yüklemek için en az Editör yetkisi gerekir.', icon: AppIcons.lock, compact: true),
          for (final job in _org.imports)
            InkWell(
              onTap: () => _showImport(job),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Icon(_fileIcon(job.fileName), color: c.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(job.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label),
                          Text(
                            ['${fmtInt(job.importedCount)} ilan aktarıldı', if (job.failedCount > 0) '${fmtInt(job.failedCount)} satır alınamadı', Fmt.date(job.createdAt)].join(' • '),
                            style: tt.caption.copyWith(color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!job.done) const AppBadge('Yarım kaldı', tone: Tone.warning) else if (job.failedCount > 0) const AppBadge('Kontrol et', tone: Tone.warning) else const AppBadge('Tamamlandı', tone: Tone.success),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _org.stats;
    final bulk = _bulk(context);
    final team = _team(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _identity(context),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            StatTile(label: 'Aktif ilan', value: fmtInt(s.liveListings), icon: AppIcons.listings, delta: s.liveDeltaPct),
            StatTile(label: 'Aylık satış', value: Fmt.priceCompact(s.monthlySales), icon: AppIcons.wallet, delta: s.salesDeltaPct, tone: Tone.success),
            StatTile(label: 'Bekleyen teklif', value: fmtInt(s.pendingOffers), icon: AppIcons.handCoins, tone: Tone.gold),
            StatTile(label: 'Ekip üyesi', value: fmtInt(s.memberCount), icon: AppIcons.users, tone: Tone.sky),
          ],
        ),
        const SizedBox(height: 18),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: bulk), const SizedBox(width: 18), Expanded(child: team)]) else ...[bulk, const SizedBox(height: 18), team],
      ],
    );
  }
}

/// Seçilen tablo dosyasının önizlemesi; onaylanınca ilan türünü ve gönderilecek satırları döndürür.
class _ImportPreview extends StatefulWidget {
  const _ImportPreview(this.sheet);

  final SheetData sheet;

  @override
  State<_ImportPreview> createState() => _ImportPreviewState();
}

class _ImportPreviewState extends State<_ImportPreview> {
  late ListingKind _kind = guessKind(widget.sheet);
  late SheetImport _data = SheetImport.of(widget.sheet, _kind);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final sheet = widget.sheet;
    final tooMany = sheet.rows.length > maxSheetRows;
    final broken = {for (final p in _data.problems) p.row}.length;
    final small = tt.bodySm.copyWith(color: c.textSecondary);
    return AppDialog(
      title: 'Dosya Önizleme',
      subtitle: sheet.name,
      icon: _fileIcon(sheet.name),
      width: 640,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        FilledButton(onPressed: sheet.rows.isEmpty || tooMany || _data.lacking.isNotEmpty ? null : () => Navigator.of(context).pop((_kind, _data.rows)), child: Text('${fmtInt(sheet.rows.length)} Satırı Al')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Bu dosyadaki ilanların türü'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in sheetKinds)
                ChoicePill(
                  label: k.label,
                  selected: k == _kind,
                  onTap: () => setState(() {
                    _kind = k;
                    _data = SheetImport.of(sheet, k);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppBadge('${fmtInt(sheet.rows.length)} satır', icon: AppIcons.rows),
              AppBadge('${sheet.header.length} sütun', tone: Tone.sky),
              if (broken > 0) AppBadge('${fmtInt(broken)} satırda sorun var', tone: Tone.warning, icon: AppIcons.warning),
            ],
          ),
          const SizedBox(height: 14),
          if (tooMany) ...[Callout(title: 'Dosya çok büyük', text: 'Bir dosyada en çok ${fmtInt(maxSheetRows)} satır olabilir. Dosyanı bölüp ayrı ayrı yükle.', icon: AppIcons.warning, tone: Tone.danger), const SizedBox(height: 14)],
          if (_data.lacking.isNotEmpty) ...[
            Callout(title: 'Zorunlu sütun eksik', text: 'İlk satırda ${_data.lacking.map((x) => '"$x"').join(' ve ')} başlığı bulunamadı. Dosyana ekleyip yeniden seç.', icon: AppIcons.warning, tone: Tone.danger),
            const SizedBox(height: 14),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 22,
              horizontalMargin: 4,
              columns: [for (final h in sheet.header) DataColumn(label: Text(h))],
              rows: [
                for (final r in sheet.rows.take(6))
                  DataRow(cells: [for (final v in r) DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: Text(v.isEmpty ? '—' : v, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: v.isEmpty ? c.danger : c.text))))]),
              ],
            ),
          ),
          if (sheet.rows.length > 6) Padding(padding: const EdgeInsets.only(top: 10), child: Text('+${fmtInt(sheet.rows.length - 6)} satır daha', style: tt.caption.copyWith(color: c.textMuted))),
          if (_data.unknown.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Tanınmadığı için alınmayacak sütunlar: ${_data.unknown.join(', ')}', style: small)),
          for (final p in _data.problems.take(5)) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Satır ${p.row}: ${p.text}', style: tt.bodySm.copyWith(color: c.warning))),
          if (_data.problems.length > 5) Padding(padding: const EdgeInsets.only(top: 8), child: Text('+${fmtInt(_data.problems.length - 5)} uyarı daha', style: tt.caption.copyWith(color: c.textMuted))),
          const SizedBox(height: 12),
          Text('Satırlar taslak ilan olarak eklenir; sen yayınlayana kadar kimse görmez.', style: small),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Yardım
Tone _ticketTone(TicketStatus s) => switch (s) { TicketStatus.open => Tone.warning, TicketStatus.answered => Tone.success, TicketStatus.closed => Tone.neutral };

/// Yardım merkezi: sık sorulanlar, destek talebi ve taleplerim.
class HelpPage extends ConsumerWidget {
  const HelpPage({super.key, this.ticketId});

  /// Doluysa o destek talebinin yazışması açılır.
  final String? ticketId;

  Future<void> _support(BuildContext context, WidgetRef ref, {String? liveHours}) async {
    final live = liveHours != null;
    final member = ref.read(isSignedInProvider);
    late SupportTicket ticket;
    var contact = '';
    // Yanıtı yolda kaybolan istek yeniden gönderilirse ikinci talep açılmaz.
    final requestId = const Uuid().v4();
    final ok = await saveDialog(
      context,
      title: live ? 'Öncelikli Destek' : 'Bize Yaz',
      subtitle: live ? 'Yanıt saatleri: $liveHours' : 'Sorununu ayrıntılı anlat',
      icon: live ? AppIcons.headset : AppIcons.envelope,
      submit: 'Talep Oluştur',
      note: member ? null : 'Adını ve iletişim bilgini yalnızca bu talebi yanıtlamak için kullanırız.',
      fields: [
        FieldSpec('topic', 'Konu', options: [for (final t in TicketTopic.values) t.label]),
        if (!member) ...[
          const FieldSpec('name', 'Ad soyad', half: true),
          FieldSpec('contact', 'E-posta veya telefon', half: true, validator: (s) => Validators.email(s) == null || Validators.isValidPhone(s) ? null : 'Geçerli bir e-posta ya da telefon yaz'),
        ],
        FieldSpec('text', 'Mesajın', hint: 'Nasıl yardımcı olabiliriz?', lines: 4, formatters: [LengthLimitingTextInputFormatter(4000)], validator: (s) => s.length < 5 ? 'Biraz daha ayrıntı yaz' : null),
      ],
      onSave: (v, _) async {
        contact = v['contact'] ?? '';
        ticket = await ref.read(supportRepositoryProvider).create(topic: TicketTopic.values.firstWhere((t) => t.label == v['topic']), body: v['text']!, isLive: live, contactName: v['name'], contact: v['contact'], clientId: requestId);
      },
    );
    if (!ok || !context.mounted) return;
    if (member) {
      context.go('/yardim?talep=${ticket.id}');
      showToast(context, 'Talebin bize ulaştı. Yanıtlayınca haber vereceğiz.');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AppDialog(
        title: 'Talebin Bize Ulaştı',
        subtitle: 'Talep no #${ticket.publicNo}',
        icon: AppIcons.checkCircle,
        width: 440,
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tamam'))],
        child: Text('Yanıtımızı $contact üzerinden ileteceğiz.', style: context.tt.body.copyWith(color: context.c.textSecondary)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    if (ticketId != null) return _TicketPage(ticketId!);
    final config = ref.watch(appConfigProvider).value ?? const AppConfig();
    final tickets = ref.watch(ticketsProvider).value ?? const <SupportTicket>[];
    final tiles = [
      if (config.supportHours != null) CategoryTile(icon: AppIcons.headset, label: 'Öncelikli destek', subtitle: config.supportHours, onTap: () => _support(context, ref, liveHours: config.supportHours)),
      CategoryTile(icon: AppIcons.messages, label: 'Bize yaz', subtitle: 'Destek talebi oluştur', onTap: () => _support(context, ref)),
      if (config.supportEmail != null) CategoryTile(icon: AppIcons.envelope, label: 'E-posta', subtitle: config.supportEmail, onTap: () => launchUrl(Uri(scheme: 'mailto', path: config.supportEmail), webOnlyWindowName: '_self')),
      if (config.supportPhone != null) CategoryTile(icon: AppIcons.phone, label: 'Telefon', subtitle: Fmt.phonePretty(config.supportPhone!), onTap: () => launchUrl(Uri.parse(Fmt.phoneUri(config.supportPhone!)), webOnlyWindowName: '_self')),
      CategoryTile(icon: AppIcons.trust, label: 'Güven Sistemi', subtitle: config.escrowEnabled ? 'Emanet ve doğrulama' : 'Doğrulama ve güvenli alışveriş', onTap: () => context.go('/guven-sistemi')),
    ];
    return PageBody(
      maxWidth: 1000,
      children: [
        const PageHeader(title: 'Yardım Merkezi', subtitle: 'Sık sorulan sorular ve destek', icon: AppIcons.help),
        if (tickets.isNotEmpty) ...[
          Panel(
            title: 'Destek taleplerin',
            icon: AppIcons.headset,
            child: Column(
              children: [
                for (final t in tickets)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => context.go('/yardim?talep=${t.id}'),
                    title: Text('#${t.publicNo} • ${t.topic.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                    subtitle: Text(t.preview ?? Fmt.date(t.createdAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                    trailing: AppBadge(t.status.label, tone: _ticketTone(t.status)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        AsyncBody(
          ref.watch(faqsProvider),
          onRetry: () => ref.invalidate(faqsProvider),
          builder: (faqs) => faqs.isEmpty
              ? const EmptyState(title: 'Henüz soru eklenmedi', text: 'Aklına takılanı aşağıdan bize yazabilirsin.', icon: AppIcons.help)
              : Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: Column(
                      children: [
                        for (final (i, f) in faqs.indexed)
                          ExpansionTile(
                            initiallyExpanded: i == 0,
                            title: Text(f.question, style: tt.title.copyWith(color: c.textStrong)),
                            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            expandedAlignment: Alignment.centerLeft,
                            expandedCrossAxisAlignment: CrossAxisAlignment.start,
                            children: [Text(f.answer, style: tt.body.copyWith(color: c.textSecondary))],
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(minItemWidth: 260, maxColumns: math.min(3, tiles.length), children: tiles),
        const SizedBox(height: 14),
        Center(child: TextButton(onPressed: () => context.go('/kvkk'), child: const Text('KVKK Aydınlatma Metni'))),
      ],
    );
  }
}

/// Destek talebinin yazışması.
class _TicketPage extends ConsumerStatefulWidget {
  const _TicketPage(this.id);

  final String id;

  @override
  ConsumerState<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends ConsumerState<_TicketPage> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(SupportRepository repo) action, String success) => runAction(context, () async {
        await action(ref.read(supportRepositoryProvider));
        if (!mounted) return;
        ref
          ..invalidate(ticketProvider(widget.id))
          ..invalidate(ticketsProvider);
      }, success: success);

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    await _run((r) async {
      await r.reply(widget.id, text);
      if (mounted) _reply.clear();
    }, 'Mesajın bize ulaştı.');
  }

  Widget _message(BuildContext context, ThreadMessage m) {
    final c = context.c;
    final mine = !m.isStaff;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(color: mine ? c.brandSoft : c.surfaceRaised, borderRadius: ThRadius.brMd, border: Border.all(color: mine ? c.brandSoftBorder : c.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(m.body, style: context.tt.body.copyWith(color: c.text)),
            const SizedBox(height: 4),
            Text('${mine ? 'Sen' : 'Destek ekibi'} • ${Fmt.dateTime(m.createdAt)}', style: context.tt.caption.copyWith(fontSize: 11, color: c.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _thread(BuildContext context, SupportTicket t) {
    final closed = t.status == TicketStatus.closed;
    return Panel(
      title: t.topic.label,
      icon: AppIcons.headset,
      trailing: AppBadge(t.status.label, tone: _ticketTone(t.status)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final m in t.messages) _message(context, m),
          const SizedBox(height: 14),
          TextField(
            controller: _reply,
            minLines: 2,
            maxLines: 6,
            inputFormatters: [LengthLimitingTextInputFormatter(4000)],
            decoration: InputDecoration(hintText: closed ? 'Yazarsan talebin yeniden açılır' : 'Eklemek istediğini yaz'),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              if (!closed) ActionButton(label: 'Sorunum Çözüldü', outlined: true, onPressed: () => _run((r) => r.close(t.id), 'Talebin kapatıldı.')),
              ActionButton(label: 'Gönder', icon: AppIcons.send, onPressed: _send),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(isSignedInProvider);
    final value = signedIn ? ref.watch(ticketProvider(widget.id)) : null;
    final t = value?.value;
    return PageBody(
      maxWidth: 1000,
      children: [
        PageHeader(
          title: t == null ? 'Destek Talebi' : 'Destek Talebi #${t.publicNo}',
          subtitle: t == null ? null : '${Fmt.dateLong(t.createdAt)} tarihinde açıldı',
          icon: AppIcons.help,
          actions: [OutlinedButton.icon(onPressed: () => context.go('/yardim'), icon: const Icon(AppIcons.arrowLeft, size: 17), label: const Text('Yardım Merkezi'))],
        ),
        if (value == null)
          const SignInPanel(title: 'Talebin burada', text: 'Yazışmanı görmek için giriş yap.')
        else
          AsyncBody(value, onRetry: () => ref.invalidate(ticketProvider(widget.id)), builder: (t) => _thread(context, t)),
      ],
    );
  }
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TarimLogoMark(size: 72),
              const SizedBox(height: 20),
              Text('Bu tarla boş', style: context.tt.h1),
              const SizedBox(height: 8),
              Text('Aradığın sayfayı bulamadık.', style: context.tt.body.copyWith(color: context.c.textSecondary)),
              const SizedBox(height: 22),
              FilledButton(onPressed: () => context.go('/'), child: const Text('Ana Sayfaya Dön')),
            ],
          ),
        ),
      ),
    );
  }
}

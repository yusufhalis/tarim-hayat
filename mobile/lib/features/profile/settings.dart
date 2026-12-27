import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../create/unfinished.dart';
import 'edit_profile.dart' show checkPhone;
import 'parts.dart';

IconData _topicIcon(NotificationTopic topic) => switch (topic) {
  NotificationTopic.messages => AppIcons.messages,
  NotificationTopic.offers => AppIcons.handCoins,
  NotificationTopic.listingUpdates => AppIcons.listings,
  NotificationTopic.priceDrops => AppIcons.trendDown,
  NotificationTopic.reminders => AppIcons.syringe,
  NotificationTopic.appointments => AppIcons.calendar,
  NotificationTopic.campaigns => AppIcons.megaphone,
};

/// Bildirim, gizlilik, telefon, şifre ve hesap ayarları.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    return AppPage(
      title: 'Ayarlar',
      spacing: 20,
      children: [
        if (!ref.watch(isSignedInProvider))
          const SignInPanel(title: 'Ayarların burada', text: 'Bildirimlerini ve hesabını yönetmek için giriş yap.')
        else
          AsyncBody(
            account,
            onRetry: () => ref.invalidate(accountProvider),
            loading: const SkeletonRows(count: 8),
            builder: (me) =>
                me == null ? const SkeletonRows(count: 8) : _Settings(me, onDelete: () => _deleteAccount(context, ref)),
          ),
      ],
    );
  }

  /// Hesap silinince oturum kapanır ve [_Settings] ekrandan kalkar; sonucu bu yüzden sayfanın kendisi gösterir.
  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final done = await saveSheet(
      context,
      title: 'Hesabını Sil',
      subtitle: 'Bu işlem geri alınamaz',
      submit: 'Hesabımı Sil',
      note:
          'İlanların yayından kalkar; adın, telefonun, e-postan, fotoğrafların, sürü kayıtların ve favorilerin '
          'silinir. Gönderdiğin mesajlar ve tamamlanan işlemler karşı tarafta "Ayrılmış üye" adıyla kalır.',
      fields: [
        FieldSpec(
          'confirm',
          'Onaylamak için "Hesabımı sil" yaz',
          hint: 'Hesabımı sil',
          validator: (s) => s.trNormalized == 'Hesabımı sil'.trNormalized ? null : '"Hesabımı sil" yazmalısın',
        ),
      ],
      onSave: (_, _) => ref.read(profileRepositoryProvider).deleteAccount(),
    );
    if (!done || !context.mounted) return;
    ref.read(unfinishedListingProvider.notifier).clear();
    showToast(context, 'Hesabın kapatıldı.');
    startOver(ref);
  }
}

class _Settings extends ConsumerWidget {
  const _Settings(this.me, {required this.onDelete});

  final AppUser me;
  final VoidCallback onDelete;

  /// SMS kapalıyken numara doğrulanmadan yazılır.
  Future<void> _writePhone(BuildContext context, WidgetRef ref) async {
    final old = me.account.phonePretty;
    final saved = await saveSheet(
      context,
      title: old == null ? 'Telefonunu Ekle' : 'Telefonunu Değiştir',
      subtitle: 'Sen açmadıkça diğer üyeler görmez',
      submit: 'Kaydet',
      fields: [
        FieldSpec(
          'phone',
          'Cep telefonu',
          initial: old ?? '',
          hint: '0532 111 22 33',
          keyboard: TextInputType.phone,
          // Kayıtlı numara silinebilir.
          required: old == null,
          validator: checkPhone,
        ),
      ],
      onSave: (v, _) => ref.read(accountProvider.notifier).apply((r) => r.update(phone: v['phone'])),
    );
    if (saved && context.mounted) showToast(context, 'Telefonun kaydedildi.');
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref, String email) async {
    final auth = ref.read(authRepositoryProvider);
    final done = await saveSheet(
      context,
      title: 'Şifreni Değiştir',
      submit: 'Değiştir',
      fields: [
        const FieldSpec('old', 'Şu anki şifren', keyboard: TextInputType.visiblePassword),
        FieldSpec(
          'new',
          'Yeni şifren',
          hint: 'En az 8 karakter',
          keyboard: TextInputType.visiblePassword,
          validator: (s) => s.length < 8 ? 'En az 8 karakter olmalı' : null,
        ),
        const FieldSpec('again', 'Yeni şifren (tekrar)', keyboard: TextInputType.visiblePassword),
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
    if (done && context.mounted) showToast(context, 'Şifren değiştirildi.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = me.account;
    final sms = ref.watch(authOptionsProvider).value?.phone ?? false;
    final blocked = ref.watch(blockedUsersProvider).value;
    Widget action(String label) =>
        Text(label, style: context.tt.label.copyWith(fontSize: 13.5, color: context.c.brandText));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        MenuGroup(
          title: 'Bildirimler',
          children: [
            for (final t in NotificationTopic.values)
              // Duyuru gönderen bir iş henüz yok; işe yaramayan anahtar gösterilmez.
              if (t != NotificationTopic.campaigns)
                _ServerSwitch(
                  key: ValueKey(t),
                  icon: _topicIcon(t),
                  title: t.label,
                  text: t.description,
                  value: a.notifies(t),
                  save: (r, {required on}) => r.setNotification(t, on: on),
                ),
          ],
        ),
        MenuGroup(
          title: 'Gizlilik ve görünüm',
          children: [
            _ServerSwitch(
              icon: AppIcons.phone,
              title: 'Telefonumu göster',
              text: a.phone == null ? 'Önce telefon numaranı ekle' : 'Giriş yapmış üyeler numaranı görebilir',
              value: a.showPhoneOnListings,
              enabled: a.phone != null || a.showPhoneOnListings,
              save: (r, {required on}) => r.setShowPhone(on: on),
            ),
            _ServerSwitch(
              icon: AppIcons.megaphone,
              title: 'Tanıtım iletileri',
              text: 'E-posta ve SMS ile kampanya haberi almayı kabul ediyorum',
              value: a.marketingConsent,
              save: (r, {required on}) => r.setMarketing(on: on),
            ),
            SwitchTile(
              icon: context.isDark ? AppIcons.moon : AppIcons.sun,
              title: 'Karanlık Ekran Modu',
              subtitle: 'Koyu temayı kullan',
              value: context.isDark,
              onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
            ),
          ],
        ),
        MenuGroup(
          title: 'Hesap ve güvenlik',
          children: [
            MenuTile(
              icon: AppIcons.phone,
              title: 'Telefon',
              subtitle: [a.phonePretty ?? 'Eklenmedi', if (sms && me.badges.phone) 'Doğrulandı'].join(' • '),
              trailing: me.badges.phone && !sms
                  ? const AppBadge('Doğrulandı', tone: Tone.success, icon: AppIcons.checkCircle)
                  : action(switch ((sms, me.badges.phone, a.phone)) {
                      (true, false, _) => 'Doğrula',
                      (false, _, null) => 'Ekle',
                      _ => 'Değiştir',
                    }),
              onTap: me.badges.phone && !sms ? null : () => sms ? verifyPhone(context, ref) : _writePhone(context, ref),
            ),
            if (a.email case final email?) ...[
              MenuTile(icon: AppIcons.envelope, title: 'E-posta', subtitle: email, onTap: null),
              MenuTile(
                icon: AppIcons.lock,
                title: 'Şifre',
                subtitle: 'Yalnızca sen bilirsin',
                trailing: action('Değiştir'),
                onTap: () => _changePassword(context, ref, email),
              ),
            ],
            MenuTile(
              icon: AppIcons.users,
              title: 'Engellenen üyeler',
              subtitle: switch (blocked) {
                null => 'Sana yazamayan üyeler',
                [] => 'Kimseyi engellemedin',
                _ => '${blocked.length} üye sana yazamıyor',
              },
              onTap: () => showAppSheet<void>(context, (_) => const _BlockedSheet()),
            ),
            MenuTile(
              icon: AppIcons.shield,
              title: 'Kişisel verilerin',
              subtitle: 'Neyi, neden ve ne kadar süre sakladığımız',
              onTap: () => context.push('/kvkk'),
            ),
          ],
        ),
        MenuGroup(
          children: [
            MenuTile(
              icon: AppIcons.trash,
              title: 'Hesabımı Sil',
              subtitle: 'İlanların kalkar, bilgilerin silinir',
              tone: Tone.danger,
              onTap: onDelete,
            ),
          ],
        ),
      ],
    );
  }
}

/// Değeri sunucuda duran anahtar: dokununca hemen değişir, kaydedilemezse geri döner.
class _ServerSwitch extends ConsumerStatefulWidget {
  const _ServerSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.value,
    required this.save,
    this.enabled = true,
  });

  final IconData icon;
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
  Widget build(BuildContext context) => SwitchTile(
    icon: widget.icon,
    title: widget.title,
    subtitle: widget.text,
    value: _pending ?? widget.value,
    onChanged: widget.enabled ? _set : null,
  );
}

/// Engellenen üyeler ve engeli kaldırma.
class _BlockedSheet extends ConsumerWidget {
  const _BlockedSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppSheet(
    title: 'Engellenen üyeler',
    subtitle: 'Bu üyeler sana mesaj yazamaz',
    child: AsyncBody(
      ref.watch(blockedUsersProvider),
      compact: true,
      onRetry: () => ref.invalidate(blockedUsersProvider),
      loading: const SkeletonRows(count: 2),
      builder: (users) => users.isEmpty
          ? const EmptyState(
              title: 'Kimseyi engellemedin',
              text: 'Rahatsız eden bir üyeyi sohbetinden ya da sayfasından engelleyebilirsin.',
              icon: AppIcons.users,
              compact: true,
            )
          : Column(
              children: [
                for (final u in users)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        InitialsAvatar(u.displayName, size: 42, photo: u.avatarPath),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            u.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.label,
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => unawaited(
                            runAction(context, () async {
                              await ref.read(profileRepositoryProvider).block(u.id, blocked: false);
                              if (context.mounted) ref.invalidate(blockedUsersProvider);
                            }, success: 'Engel kaldırıldı.'),
                          ),
                          child: const Text('Engeli kaldır'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    ),
  );
}

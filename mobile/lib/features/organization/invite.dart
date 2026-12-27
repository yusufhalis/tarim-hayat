import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'common.dart';

/// Daveti açan kişiye gösterilen kart: kim çağırıyor, hangi yetkiyle, kabul mü ret mi?
class InviteCard extends ConsumerWidget {
  const InviteCard(this.token, {super.key});

  final String token;

  Future<void> _respond(BuildContext context, WidgetRef ref, {required bool accept}) async {
    final done = await runAction(
      context,
      () => ref.read(organizationRepositoryProvider).respondInvite(token, accept: accept),
      success: accept ? 'Ekibe katıldın.' : 'Daveti reddettin.',
    );
    if (!done || !context.mounted) return;
    ref.invalidate(accountProvider);
    if (accept) {
      context.pushReplacement('/kurumsal');
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/ana-sayfa');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    final value = ref.watch(invitePreviewProvider(token));
    if (value.hasError && !value.isLoading) {
      if (AppFailure.from(value.error!) case NotFoundFailure() || ValidationFailure()) {
        return EmptyState(
          title: 'Davet geçerli değil',
          text:
              'Bu davet kullanılmış, iptal edilmiş ya da süresi dolmuş. '
              'Seni davet eden kişiden yeni davet iste.',
          icon: AppIcons.warning,
          action: signedIn && ref.watch(organizationProvider).value == null
              ? OutlinedButton(
                  onPressed: () => context.pushReplacement('/kurumsal'),
                  child: const Text('Kurumsal Panele Git'),
                )
              : null,
        );
      }
    }
    final c = context.c;
    final tt = context.tt;
    final next = Uri.encodeQueryComponent('/kurumsal?davet=$token');
    return AsyncBody(
      value,
      onRetry: () => ref.invalidate(invitePreviewProvider(token)),
      builder: (p) => Panel(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: IconBox(AppIcons.handshake, size: 72, round: true)),
            const SizedBox(height: 18),
            Text('${p.organizationName} seni ekibine davet ediyor', textAlign: TextAlign.center, style: tt.h3),
            if (p.inviter != null) ...[
              const SizedBox(height: 6),
              Text(
                'Davet eden: ${p.inviter}',
                textAlign: TextAlign.center,
                style: tt.body.copyWith(color: c.textSecondary),
              ),
            ],
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 7,
                children: [
                  AppBadge('Yetkin: ${p.role.label}', tone: roleTone(p.role), icon: roleIcon(p.role)),
                  Text(p.role.description, style: tt.bodySm.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (signedIn) ...[
              ActionButton(label: 'Daveti Kabul Et', onPressed: () => _respond(context, ref, accept: true)),
              const SizedBox(height: 10),
              ActionButton(label: 'Reddet', outlined: true, onPressed: () => _respond(context, ref, accept: false)),
            ] else ...[
              FilledButton(
                onPressed: () => context.push('/giris?donus=$next'),
                child: const Text('Giriş Yap ve Katıl'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => context.push('/kayit?donus=$next'), child: const Text('Hesap Oluştur')),
            ],
          ],
        ),
      ),
    );
  }
}

final _uuid = RegExp('[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}', caseSensitive: false);

/// Yapıştırılan yazının içindeki davet anahtarı: bağlantı, kod ya da davet iletisinin tamamı olabilir.
String? _tokenIn(String text) => RegExp(r'davet=([\w-]+)').firstMatch(text)?[1] ?? _uuid.firstMatch(text)?[0];

/// Elindeki kodu ya da bağlantıyı yapıştıran kişiye daveti açar.
Future<void> enterInvite(BuildContext context, WidgetRef ref) async {
  String? token;
  final found = await saveSheet(
    context,
    title: 'Davet Kodun',
    subtitle: 'Sana gönderilen kodu ya da iletiyi yapıştır',
    submit: 'Daveti Aç',
    fields: [
      FieldSpec(
        'code',
        'Davet kodu',
        keyboard: TextInputType.multiline,
        lines: 3,
        validator: (s) => _tokenIn(s) == null ? 'Burada davet kodu bulunamadı' : null,
      ),
    ],
    onSave: (v, _) async {
      final code = _tokenIn(v['code']!)!;
      await ref.read(organizationRepositoryProvider).invitePreview(code);
      token = code;
    },
  );
  if (found && context.mounted) context.pushReplacement('/kurumsal?davet=$token');
}

/// Üye davet formu; davet oluşunca paylaşma sayfası açılır.
Future<void> inviteMember(BuildContext context, WidgetRef ref, OrganizationPanel org) async {
  final roles = {
    'İzleyici (yalnızca görür)': OrgRole.viewer,
    'Editör (ilan yükler ve düzenler)': OrgRole.editor,
    if (org.myRole.canManage(OrgRole.admin)) 'Yönetici (ekibi de yönetir)': OrgRole.admin,
  };
  OrgInvite? invite;
  final done = await saveSheet(
    context,
    title: 'Üye Davet Et',
    subtitle: 'Ekibine katılacak kişinin bilgileri',
    submit: 'Davet Oluştur',
    fields: [
      const FieldSpec('name', 'Ad soyad', required: false, keyboard: TextInputType.name),
      FieldSpec(
        'mail',
        'E-posta',
        hint: 'ornek@eposta.com',
        keyboard: TextInputType.emailAddress,
        validator: (s) => Validators.email(s) == null ? null : 'Geçerli bir e-posta yaz',
      ),
      FieldSpec('role', 'Yetki', options: roles.keys.toList()),
    ],
    onSave: (v, _) async => invite = await ref
        .read(organizationRepositoryProvider)
        .invite(email: v['mail']!, name: v['name']!.isEmpty ? null : v['name'], role: roles[v['role']]!),
  );
  if (!done || !context.mounted) return;
  ref.invalidate(organizationProvider);
  await shareInvite(context, org, invite!);
}

/// Daveti gönderme yolları. Site yayında değilken bağlantı açılamaz; onun yerine uygulamaya
/// yapıştırılan kod gönderilir.
Future<void> shareInvite(BuildContext context, OrganizationPanel org, OrgInvite invite) {
  final link = publicLink(invite.routePath);
  final address = link == null ? invite.token : '$link';
  final message =
      'Merhaba,\n\nSeni TarımHayat’ta ${org.name} ekibine davet ediyorum. '
      '${link == null ? 'Uygulamada hesap aç ya da giriş yap; sonra Profil > Kurum Aç > Davet kodum var adımıyla bu kodu yapıştır:' : 'Katılmak için bağlantıyı aç:'}'
      '\n$address';
  final mail = Uri(
    scheme: 'mailto',
    path: invite.email,
    // `queryParameters` boşlukları + yapar; e-posta uygulamaları onu olduğu gibi gösterir.
    query:
        'subject=${Uri.encodeComponent('${org.name} ekibine davet')}'
        '&body=${Uri.encodeComponent(message)}',
  );
  return showAppSheet<void>(context, (sheet) {
    final c = sheet.c;
    final tt = sheet.tt;
    // Sonuç yazısı alt sayfanın arkasında kalmasın diye önce sayfa kapanır.
    void then(Future<void> Function() send, [String? success]) {
      Navigator.of(sheet).pop();
      unawaited(runAction(context, send, success: success));
    }

    return AppSheet(
      title: 'Davet Hazır',
      subtitle: invite.name ?? invite.email,
      actions: [
        OutlinedButton(onPressed: () => then(() => openLink('$mail')), child: const Text('E-posta')),
        FilledButton(onPressed: () => then(() => shareText(message)), child: const Text('Paylaş')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Bu ${link == null ? 'kodu' : 'bağlantıyı'} davet ettiğin kişiye sen gönder. '
            '${Fmt.dateLong(invite.expiresAt)} gününe kadar bir kez kullanılabilir.',
            style: tt.body.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: ThRadius.brMd,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(address, style: tt.bodySm.copyWith(color: c.text)),
                ),
                IconButton(
                  tooltip: 'Kopyala',
                  onPressed: () => then(
                    () => Clipboard.setData(ClipboardData(text: address)),
                    link == null ? 'Davet kodu kopyalandı.' : 'Davet bağlantısı kopyalandı.',
                  ),

                  icon: Icon(AppIcons.clipboard, size: 21, color: c.brandText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  });
}

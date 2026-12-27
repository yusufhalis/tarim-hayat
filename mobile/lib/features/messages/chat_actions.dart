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
import '../listing/requests.dart' show noteLimit;
import 'talks.dart';

/// Açık sohbette yapılan işler. Ekranın kendi bağlamıyla çalışır: onay sayfası açıkken yeni
/// mesaj gelip teklif kartı listeden kaysa da iş yarıda kalmaz.
class ChatActions {
  const ChatActions(this.context, this.ref, this.id);

  final BuildContext context;
  final WidgetRef ref;

  /// Sohbetin kimliği.
  final String id;

  ChatNotifier get chat => ref.read(chatProvider(id).notifier);

  // ─────────────────────────────────────────────── Teklif
  /// Teklif işlemi yapar, sohbeti tazeler ve sonucu söyler.
  Future<bool> act(Future<Object?> Function(MessagingRepository repo) action, String success) =>
      runAction(context, () => chat.act(action), success: success);

  /// Gönderildiyse true döner.
  Future<bool> makeOffer(Conversation talk, {String? title}) async {
    final l = talk.listing!;
    final sent = await saveSheet(
      context,
      title: title ?? talk.offerLabel,
      subtitle: '${l.title} • ${l.priceLabel}',
      submit: 'Teklifi Gönder',
      fields: [
        FieldSpec(
          'amount',
          'Teklif tutarı',
          keyboard: TextInputType.number,
          suffix: 'TL',
          validator: (v) => (Fmt.parse(v) ?? 0) <= 0 ? 'Geçerli bir tutar yaz' : null,
        ),
        FieldSpec(
          'note',
          'Not',
          hint: 'Ödeme ve teslim tercihini yazabilirsin',
          lines: 3,
          required: false,
          formatters: noteLimit,
        ),
      ],
      onSave: (v, _) => chat.act(
        (r) => r.offer(
          amount: Fmt.parse(v['amount'])!.toDouble(),
          conversationId: id,
          note: v['note']!.isEmpty ? null : v['note'],
        ),
      ),
    );
    if (sent && context.mounted) showToast(context, 'Teklifin gönderildi.');
    return sent;
  }

  Future<void> cancelOffer(Offer o, {required bool blocked}) async {
    final done = await saveSheet(
      context,
      title: '${o.kind.label} iptal edilsin mi?',
      subtitle: 'Karşı tarafa haber verilir; geri alınamaz.',
      submit: 'İptal Et',
      fields: [
        // Engelli üyeye not iletilmez.
        if (!blocked)
          FieldSpec(
            'note',
            'Neden',
            hint: 'Kısaca açıklarsan karşı taraf ona göre davranır',
            lines: 3,
            required: false,
            formatters: noteLimit,
          ),
      ],
      onSave: (v, _) =>
          chat.act((r) => r.close(o.id, completed: false, note: v['note']?.isEmpty ?? true ? null : v['note'])),
    );
    if (done && context.mounted) showToast(context, 'İptal edildi.');
  }

  Future<void> completeOffer(Offer o) async {
    final sure = await confirmSheet(
      context,
      title: 'İş tamamlandı mı?',
      text: 'Onaylarsan kayıt "Tamamlandı" olarak kapanır; geri alınamaz.',
      action: 'Evet, Tamamlandı',
    );
    if (sure && context.mounted) await act((r) => r.close(o.id, completed: true), 'Tamamlandı olarak işaretlendi.');
  }

  // ─────────────────────────────────────────────── Mesaj
  /// Mesaja uzun basınca açılan işler.
  void showMessageMenu(ChatMessage m) {
    if (m.deleted || m.isSending) return;
    final body = (m.body ?? '').trim();
    // Sunucu kendi mesajını yalnızca ilk bir saat sildirir.
    final fresh = DateTime.now().difference(m.createdAt).inMinutes < 60;
    final actions = [
      if (body.isNotEmpty) SheetAction('Kopyala', AppIcons.copy, () => _copy(body, 'Mesaj kopyalandı.')),
      if (!m.isMine)
        SheetAction(
          'Mesajı şikâyet et',
          AppIcons.flag,
          () => reportSheet(context, ref, target: 'message', id: '${m.id}'),
        )
      else if (fresh)
        SheetAction('Mesajı sil', AppIcons.trash, () => _delete(m), danger: true),
    ];
    if (actions.isEmpty) return;
    unawaited(HapticFeedback.mediumImpact());
    unawaited(showActions(context, title: 'Mesaj seçenekleri', actions: actions));
  }

  void _copy(String text, String done) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    showToast(context, done);
  }

  Future<void> _delete(ChatMessage m) async {
    final sure = await confirmSheet(
      context,
      title: 'Mesaj silinsin mi?',
      text: 'Mesaj iki taraf için de silinir.',
      action: 'Sil',
      danger: true,
    );
    if (sure && context.mounted) await act((r) => r.deleteMessage(m.id), 'Mesaj silindi.');
  }

  // ─────────────────────────────────────────────── Üye
  Future<void> showPhone(Conversation talk) => runAction(context, () async {
    final phone = await ref.read(messagingRepositoryProvider).revealPhone(id);
    if (!context.mounted) return;
    unawaited(
      showAppSheet<void>(
        context,
        (sheet) => AppSheet(
          title: talk.name,
          subtitle: 'Telefon numarası',
          actions: [
            OutlinedButton(
              onPressed: () {
                Navigator.of(sheet).pop();
                _copy(Fmt.phonePretty(phone), 'Numara kopyalandı.');
              },
              child: const Text('Kopyala'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(sheet).pop();
                unawaited(runAction(context, () => callPhone(phone)));
              },
              icon: const Icon(AppIcons.phoneFill, size: 19),
              label: const Text('Ara'),
            ),
          ],
          child: FitText(Fmt.phonePretty(phone), style: sheet.tt.h2, maxWidth: 400),
        ),
      ),
    );
  });

  /// Üç nokta menüsü. [onOffered], teklif gönderilince çalışır.
  void showMenu(
    Conversation talk, {
    required bool blockedByMe,
    required bool phoneShown,
    required VoidCallback onOffered,
  }) {
    final other = talk.other;
    final archive = SheetAction(talk.archived ? 'Arşivden çıkar' : 'Arşivle', AppIcons.package, () => _archive(talk));
    unawaited(
      showActions(
        context,
        title: talk.name,
        actions: [
          if (talk.isGone || other == null)
            archive
          else ...[
            SheetAction('Profili gör', AppIcons.profile, () => context.push(other.routePath)),
            if (talk.canOffer)
              SheetAction(talk.offerLabel, AppIcons.handCoins, () async {
                if (await makeOffer(talk)) onOffered();
              }),
            archive,
            SheetAction(
              'Üyeyi şikâyet et',
              AppIcons.flag,
              () => reportSheet(context, ref, target: 'user', id: other.id),
            ),
            SheetAction(
              blockedByMe ? 'Engeli kaldır' : 'Engelle',
              AppIcons.block,
              () => setBlocked(other, blocked: !blockedByMe),
              danger: !blockedByMe,
            ),
            SheetAction(
              phoneShown ? 'Numaran açık' : 'Numaran gizli',
              phoneShown ? AppIcons.phone : AppIcons.lock,
              () => context.push('/ayarlar'),
              detail: phoneShown
                  ? 'Telefonunu giriş yapmış üyeler görebilir. Ayarlardan kapatabilirsin.'
                  : 'Telefonun, sen paylaşmadıkça karşı tarafa gösterilmez.',
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _archive(Conversation talk) async {
    if (!await toggleArchive(context, ref, talk) || !context.mounted) return;
    reloadTalks(ref);
    if (talk.archived) {
      await chat.refresh();
    } else {
      context.canPop() ? context.pop() : context.go('/mesajlar');
    }
  }

  Future<void> setBlocked(SellerSummary other, {required bool blocked}) async {
    if (blocked) {
      final sure = await confirmSheet(
        context,
        title: '${other.displayName} engellensin mi?',
        text: 'Bu üye sana mesaj yazamaz ve teklif veremez. Engeli istediğin zaman kaldırabilirsin.',
        action: 'Engelle',
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    await runAction(context, () async {
      await ref.read(profileRepositoryProvider).block(other.id, blocked: blocked);
      if (!context.mounted) return;
      ref.invalidate(blockedUsersProvider);
      await chat.refresh();
    }, success: blocked ? 'Üye engellendi.' : 'Engel kaldırıldı.');
  }
}

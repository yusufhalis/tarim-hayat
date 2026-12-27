// Güven sistemi ve yardım: doğrulama belgesi, uyuşmazlık kaydı, emanet, kontrol listesi, destek talebi.
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme.dart';
import 'package:mobile/features/trust/open_dispute.dart';
import 'package:mobile/kit/kit.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

const _refused = ValidationFailure(message: 'Bugün en çok 5 kayıt açabilirsin.');
const _story = 'Teslim edilen hayvanın küpesi ilandakiyle aynı değil.';

Finder _inSheet(String label) => find.descendant(of: find.byType(AppSheet), matching: find.text(label));

String _written(WidgetTester t, String label) => t.widget<EditableText>(field(label)).controller.text;

Finder _check(String text) => find.widgetWithText(CheckboxListTile, text);

/// Telefonun kamerası ve galerisi hep aynı fotoğrafı verir.
void _fakeCamera(WidgetTester t, [String path = 'assets/images/guven.jpg']) => t.binding.defaultBinaryMessenger
    .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/image_picker'), (_) async => path);

/// Fotoğraf gerçek dosyadan okunup ayrı iş parçacığında küçültülür; [done] olana kadar bekler.
Future<void> _waitPhoto(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  await settle(t);
}

/// Kanıt yüklemesi ortak sahte sunucuda olmadığı için kayıt sayfası burada tek başına denenir.
class _Trust extends Fake implements TrustRepository {
  final uploads = <String>[];
  final opened = <Map<String, Object?>>[];

  @override
  Future<String> uploadEvidence(Uint8List bytes, {required String extension, required String contentType}) async {
    uploads.add(contentType);
    return 'me/${uploads.length}.$extension';
  }

  @override
  Future<Dispute> openDispute({
    String? listingRef,
    String? escrowId,
    required DisputeReason reason,
    required String description,
    List<String> attachmentPaths = const [],
    String? clientId,
  }) async {
    opened.add({'ref': listingRef, 'escrow': escrowId, 'files': attachmentPaths, 'id': clientId});
    if (opened.length == 1) throw const NetworkFailure();
    return veri.dispute('d1');
  }
}

void main() {
  testWidgets('belge kameradan çekilip doğrulamaya gider', (t) async {
    _fakeCamera(t);
    final app = await openApp(t, '/guven-sistemi');
    expect(find.text('1/4 tamam'), findsOne);
    await press(t, 'Yeniden Yükle');
    await press(t, 'Fotoğrafını çek');
    await _waitPhoto(t, () => app.server.called('submitVerification').isNotEmpty);
    expect(app.server.called('submitVerification').single, startsWith('submitVerification(cks'));
    expect(app.server.bodies['submitVerification'], {'extension': 'jpg', 'contentType': 'image/jpeg'});
    expect(toast('Belgen alındı.'), findsOne);
    expect(app.server.called('verifications'), hasLength(2), reason: 'adımlar tazelenir');

    // İncelemesi biten belge sorularak silinir.
    await press(t, 'Belgemi sil');
    expect(app.server.called('deleteVerificationDocument'), isEmpty);
    await tap(t, _inSheet('Belgeyi Sil'));
    expect(app.server.called('deleteVerificationDocument').single, contains('me/kimlik.jpg'));
  });

  testWidgets('galeriden seçilen fotoğrafın adı .heic kalsa da belge olarak gider', (t) async {
    final folder = Directory.systemTemp.createTempSync('th_belge');
    addTearDown(() => folder.deleteSync(recursive: true));
    final photo = File('assets/images/guven.jpg').copySync('${folder.path}/belge.heic');
    _fakeCamera(t, photo.path);
    final app = await openApp(t, '/guven-sistemi');
    await press(t, 'Yeniden Yükle');
    await press(t, 'Galeriden seç');
    await _waitPhoto(t, () => app.server.called('submitVerification').isNotEmpty);
    expect(app.server.bodies['submitVerification'], {'extension': 'jpg', 'contentType': 'image/jpeg'});
  });

  testWidgets('destek talebinde üyenin yazdığı "Sen", ekibinki "TarımHayat Destek" diye görünür', (t) async {
    // Sunucu talep iletilerinde yazarı ve "benim" bilgisini yollamaz.
    final talk = veri.ticket('s1', TicketStatus.open);
    final server = FakeServer()
      ..answers['ticket'] = SupportTicket(
        id: talk.id,
        publicNo: talk.publicNo,
        topic: talk.topic,
        status: talk.status,
        createdAt: talk.createdAt,
        messages: [
          ThreadMessage(body: 'Rozetim görünmüyor.', createdAt: talk.createdAt),
          ThreadMessage(body: 'Hemen bakıyoruz.', createdAt: talk.createdAt, isStaff: true),
        ],
      );
    await openApp(t, '/talep/s1', server: server);
    expect(find.textContaining('Sen  •'), findsOne);
    expect(find.textContaining('TarımHayat Destek  •'), findsOne);
    expect(find.textContaining('Üye  •'), findsNothing);
    expect(
      t.getCenter(find.text('Rozetim görünmüyor.')).dx,
      greaterThan(t.getCenter(find.text('Hemen bakıyoruz.')).dx),
    );
  });

  testWidgets('uyuşmazlık kaydı: eksik gitmez, ret yazılanı silmez, açılan kayda geçilir', (t) async {
    final app = await openApp(t, '/guven-sistemi');
    await press(t, 'Kayıt Aç');
    await t.enterText(field('Açıklama'), 'Kısa');
    await press(t, 'Kaydı Oluştur');
    expect(find.text('Bu alanı doldur'), findsOne);
    expect(find.text('Biraz daha ayrıntı yaz'), findsOne);
    expect(app.server.called('openDispute'), isEmpty);

    await t.enterText(field('İlan No'), '10482');
    await t.enterText(field('Açıklama'), _story);
    await press(t, 'Tarif edildiği gibi değil');
    await tap(t, find.text('Belge eksik ya da sahte').last);
    app.server.refusals['openDispute'] = _refused;
    await press(t, 'Kaydı Oluştur');
    expect(find.text(_refused.message), findsOne);
    expect((_written(t, 'İlan No'), _written(t, 'Açıklama')), ('10482', _story));

    app.server.refusals.clear();
    await press(t, 'Kaydı Oluştur');
    expect(app.server.called('openDispute').last, 'openDispute(10482, missingDocument)');
    expect(app.server.bodies['openDispute'], {'description': _story, 'files': <String>[]});
    expect(app.location, '/uyusmazlik/d1');
    await app.back();
    expect(app.location, '/guven-sistemi');
  });

  testWidgets('kanıt fotoğrafı yeniden denemede ikinci kez yüklenmez', (t) async {
    _fakeCamera(t);
    final repo = _Trust();
    await t.pumpWidget(
      ProviderScope(
        overrides: [trustRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: phoneTheme(ThTheme.light()),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openDisputeSheet(context, escrow: veri.escrows.first),
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    );
    await press(t, 'Aç');
    expect(field('İlan No'), findsNothing, reason: 'emanet işleminin ilanı bellidir');
    await t.enterText(field('Açıklama'), _story);
    await press(t, 'Dosya Ekle');
    await press(t, 'Fotoğrafını çek');
    await _waitPhoto(t, () => find.byTooltip('Kaldır').evaluate().isNotEmpty);

    await press(t, 'Kaydı Oluştur');
    expect(find.byType(SheetError), findsOne);
    await press(t, 'Kaydı Oluştur');
    expect(find.byType(AppSheet), findsNothing);
    expect(repo.uploads, ['image/jpeg']);
    expect(repo.opened, hasLength(2));
    expect(repo.opened.last, {
      'ref': null,
      'escrow': 'e0',
      'files': ['me/1.jpg'],
      'id': repo.opened.first['id'],
    }, reason: 'aynı kimlikle gider, ikinci kayıt açılmaz');
  });

  testWidgets('emanet onayı sorulur, kontrol listesi hesaba yazılır', (t) async {
    final app = await openApp(t, '/guven-sistemi');
    await press(t, 'Teslim Aldım, Onayla');
    expect(app.server.called('updateEscrow'), isEmpty);
    await tap(t, _inSheet('Onayla'));
    expect(app.server.called('updateEscrow'), ['updateEscrow(e2, approve)']);

    await tap(t, _check('Veteriner sağlık raporunu gör'));
    await tap(t, _check('Hayvanın küpe numarasını ve pasaportunu iste'));
    expect(app.server.called('setPref'), [
      'setPref(guven_listesi, [rozet, kupe, rapor])',
      'setPref(guven_listesi, [rozet, rapor])',
    ]);
  });

  testWidgets('hesaptaki liste okunamadıysa işaretleme eskisini ezmez', (t) async {
    final server = FakeServer()..refusals['prefs'] = const UnknownFailure();
    final app = await openApp(t, '/guven-sistemi', server: server);
    final report = _check('Veteriner sağlık raporunu gör');
    await tap(t, report);
    expect(app.server.called('setPref'), isEmpty);
    expect(t.widget<CheckboxListTile>(report).value, isFalse);

    server.refusals.clear();
    await tap(t, report);
    expect(app.server.called('setPref'), ['setPref(guven_listesi, [rozet, kupe, rapor])']);
  });

  testWidgets('ziyaretçi adımları görür, işlem için girişe yönlenir', (t) async {
    final app = await openApp(t, '/guven-sistemi', server: FakeServer.visitor());
    await tap(t, _check('Veteriner sağlık raporunu gör'));
    expect(find.text('1/6'), findsOne);
    expect(app.server.called('setPref'), isEmpty);
    for (final label in ['Yükle', 'Kayıt Aç']) {
      await press(t, label);
      expect(app.location, '/giris', reason: label);
      await app.back();
    }
    for (final (path, call) in [('/uyusmazlik/d1', 'dispute'), ('/talep/t1', 'ticket')]) {
      final page = await openApp(t, path, server: FakeServer.visitor());
      expect(find.text('Giriş Yap'), findsOne, reason: path);
      expect(page.server.called(call), isEmpty);
    }
  });

  testWidgets('sorularda aranır, ziyaretçi üye olmadan yazar', (t) async {
    final app = await openApp(t, '/yardim', server: FakeServer.visitor());
    final search = find.descendant(of: find.byType(SearchField), matching: find.byType(EditableText));
    await t.enterText(search, 'TELEFON numaram');
    await settle(t);
    expect(find.text('Telefon numaram görünür mü?'), findsOne);
    expect(find.textContaining('Nasıl ilan verebilirim'), findsNothing);
    await t.enterText(search, 'olmayan kelime');
    await settle(t);
    expect(find.text('Bu konuda soru yok'), findsOne);

    await press(t, 'Bize Yaz');
    await t.enterText(field('Ad soyad'), 'Ali Veli');
    await t.enterText(field('E-posta veya telefon'), 'ali');
    await t.enterText(field('Mesajın'), 'Giriş yapamıyorum');
    await press(t, 'Talep Oluştur');
    expect(find.text('Geçerli bir e-posta ya da telefon yaz'), findsOne);
    await t.enterText(field('E-posta veya telefon'), '0532 111 22 33');
    await press(t, 'Talep Oluştur');
    expect(app.server.called('createTicket'), [
      'createTicket(listing, Giriş yapamıyorum, false, Ali Veli, 0532 111 22 33)',
    ]);
    expect(find.text('Talep no #512'), findsOne);
    expect(find.text('Yanıtımızı 0532 111 22 33 üzerinden ileteceğiz.'), findsOne);
  });

  testWidgets('üyenin talebi açılınca yazışmasına geçilir; gönderilemeyen yanıt silinmez', (t) async {
    final app = await openApp(t, '/yardim');
    await press(t, 'Öncelikli destek');
    await t.enterText(field('Mesajın'), 'ÇKS rozetim görünmüyor');
    await press(t, 'Talep Oluştur');
    expect(app.server.called('createTicket'), ['createTicket(listing, ÇKS rozetim görünmüyor, true, null, null)']);
    expect(app.location, '/talep/t1');
    expect(app.server.called('tickets'), hasLength(2), reason: 'alttaki liste yeni talebi gösterir');

    final reply = find.descendant(of: find.byType(ReplyBox), matching: find.byType(EditableText));
    await t.enterText(reply, 'Belgeyi yeniden yükledim.');
    app.server.refusals['reply'] = _refused;
    await press(t, 'Gönder');
    expect(toast(_refused.message), findsOne);
    expect(t.widget<EditableText>(reply).controller.text, 'Belgeyi yeniden yükledim.');

    app.server.refusals.clear();
    await press(t, 'Gönder');
    expect(app.server.called('reply').last, 'reply(t1, Belgeyi yeniden yükledim.)');
    expect(t.widget<EditableText>(reply).controller.text, isEmpty);

    // Bilgi balonu düğmenin üstünden çekilsin.
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    app.server.empty = true;
    await press(t, 'Sorunum Çözüldü');
    expect(app.server.called('close'), ['close(t1)']);
    expect(find.text('Sorunum Çözüldü'), findsNothing);
    expect(find.text('Yazarsan talebin yeniden açılır'), findsOne);
  });
}

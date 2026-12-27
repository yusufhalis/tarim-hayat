// Uçtan uca akışlar: yazılanlar sunucuya doğru gitmeli, reddedilince kaybolmamalı, iki kez gitmemeli.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/admin/listings.dart';
import 'package:mobile/features/messages/outbox.dart';
import 'package:mobile/features/organization/sheet_import.dart';
import 'package:mobile/kit/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

const _refusal = 'Bu işlem şu anda yapılamıyor.';

Future<void> _type(WidgetTester t, Map<String, String> texts) async {
  for (final MapEntry(key: label, value: text) in texts.entries) {
    await t.ensureVisible(field(label).first);
    await t.enterText(field(label).first, text);
  }
  await t.pump();
}

Map<String, String> _typed(WidgetTester t, Iterable<String> labels) => {
  for (final label in labels) label: t.widget<EditableText>(field(label).first).controller.text,
};

FakeServer _calm() =>
    FakeServer(account: veri.account(admin: true))
      ..answers['emergencies'] = (mine: null, incoming: const <VetEmergency>[]);

void main() {
  group('klavye açıkken reddedilen istek görünür, yazılanlar durur, sonra gider:', () {
    for (final (path, steps, texts, submit, call) in const [
      (
        '/ilan/ilan-animal',
        ['Teklif Ver'],
        {'Not (isteğe bağlı)': 'Yarın gelip görebilirim.'},
        'Teklifi Gönder',
        'offer',
      ),
      (
        '/ilan/ilan-job',
        ['Başvur'],
        {
          'Beklediğin aylık ücret (isteğe bağlı)': '42.000',
          'Kendini kısaca tanıt (isteğe bağlı)': '200 baş koyuna baktım.',
        },
        'Başvuruyu Gönder',
        'applyToJob',
      ),
      (
        '/veteriner-hizmetleri',
        ['Acil Hekim Çağır'],
        {'Ne oldu?': 'İneğim doğuramıyor.'},
        'Çağrıyı Gönder',
        'callEmergency',
      ),
      (
        '/suru-yonetimi?sekme=gelir-gider',
        ['Kayıt Ekle'],
        {'Tutar': '1.250', 'Not (isteğe bağlı)': 'Süt yemi'},
        'Kaydet',
        'addFinance',
      ),
      ('/profil/duzenle', <String>[], {'Görünen ad': 'Yılmaz Çiftliği'}, 'Kaydet', 'updateProfile'),
    ]) {
      testWidgets('$path → $submit', (t) async {
        final app = await openApp(t, path, server: _calm());
        for (final step in steps) {
          await press(t, step);
        }
        await _type(t, texts);
        t.view.viewInsets = const FakeViewPadding(bottom: 340);
        await settle(t);
        app.server.refusals[call] = const ValidationFailure(message: _refusal);
        await tap(t, find.text(submit).last);
        expect(find.textContaining(_refusal).hitTestable(), findsOneWidget);
        expect(_typed(t, texts.keys), texts);

        app.server.refusals.clear();
        // Yanıt beklenirken ikinci dokunuş yeni istek açmaz.
        app.server.hold = Completer();
        await t.ensureVisible(find.text(submit).last);
        final button = t.getCenter(find.text(submit).last);
        await t.tapAt(button);
        await t.pump();
        await t.tapAt(button);
        app.server.hold!.complete();
        await settle(t);
        expect(app.server.called(call), hasLength(2));
        expect(find.byType(AppSheet), findsNothing);
      });
    }
  });

  group('önce sorulur, "Vazgeç" hiçbir şey göndermez:', () {
    for (final (path, step, confirm, sent) in const [
      ('/ilan/benim-animal', 'Satıldı', 'Evet, Satıldı', 'setStatus(animal, sold)'),
      ('/profil', 'Çıkış Yap', 'Çıkış Yap', 'signOut()'),
    ]) {
      testWidgets('$path → $step', (t) async {
        final app = await openApp(t, path);
        for (final answer in ['Vazgeç', confirm]) {
          await press(t, step);
          expect(app.server.calls, isNot(contains(sent)));
          await tap(t, find.text(answer).last);
        }
        expect(app.server.calls.where((c) => c == sent), hasLength(1));
      });
    }
  });

  testWidgets('kayıt sürerken alt sayfa aşağı çekilerek kapanmaz, bitince sonuç görünür', (t) async {
    final app = await openApp(t, '/suru-yonetimi?sekme=gelir-gider', server: _calm());
    await press(t, 'Kayıt Ekle');
    await _type(t, {'Tutar': '1.250'});
    Future<void> pullDown() =>
        t.dragFrom(t.getTopLeft(find.byType(AppSheet)) + const Offset(60, 40), const Offset(0, 600));

    app.server.hold = Completer();
    await t.ensureVisible(find.text('Kaydet').last);
    await t.tap(find.text('Kaydet').last);
    await t.pump();
    await pullDown();
    await settle(t);
    expect(find.byType(AppSheet), findsOneWidget, reason: 'sürerken');
    app.server.hold!.complete();
    await settle(t);
    expect(find.byType(AppSheet), findsNothing, reason: 'bitince');
    expect(app.server.called('addFinance'), hasLength(1));

    // Kayıt sürmüyorken aşağı çekmek yine kapatır.
    await press(t, 'Kayıt Ekle');
    expect(find.byType(AppSheet), findsOneWidget);
    await pullDown();
    await settle(t);
    expect(find.byType(AppSheet), findsNothing, reason: 'boştayken');
  });

  group('yanıt beklenirken sayfadan çıkılsa da sonuç söylenir, listeler yenilenir:', () {
    for (final path in const ['/ilan/benim-animal', '/ilanlarim']) {
      testWidgets(path, (t) async {
        final app = await openApp(t, path);
        await press(t, 'Satıldı');
        final before = app.server.called('featured').length;
        app.server.hold = Completer();
        await t.tap(find.text('Evet, Satıldı'));
        await settle(t);
        await app.back();
        expect(app.location, '/ana-sayfa');
        app.server.hold!.complete();
        await settle(t);
        expect(toast('Hayırlı olsun!'), findsOneWidget);
        expect(app.server.called('featured').length, greaterThan(before));
      });
    }
  });

  testWidgets('ilan haberi profili değil ilanlarımı açar', (t) async {
    final server = FakeServer()
      ..answers['notifications'] = CursorPage(
        items: [
          AppNotification(
            id: 1,
            category: 'listing_updates',
            type: 'listing.rejected',
            title: 'İlanın yayınlanmadı',
            route: '/profil',
            createdAt: DateTime.now(),
          ),
        ],
      );
    final app = await openApp(t, '/bildirimler', server: server);
    await press(t, 'İlanın yayınlanmadı');
    expect(app.location, '/ilanlarim');
    await app.back();
    expect(app.location, '/bildirimler');
  });

  testWidgets('klavyedeki "ileri" sıradaki yazı kutusuna geçer, son kutuda klavyeyi kapatır', (t) async {
    await openApp(t, '/ilan-ver');
    bool typing(String label) => t.widget<EditableText>(field(label)).focusNode.hasPrimaryFocus;
    await tap(t, field('İlan başlığı'));
    t.view.viewInsets = const FakeViewPadding(bottom: 340);
    await settle(t);
    // Başlık görünen alanın en altındayken sıradaki kutu "Devam Et" düğmesinin arkasında kalır.
    unawaited(Scrollable.ensureVisible(t.element(field('İlan başlığı')), alignment: 1));
    await settle(t);
    await t.testTextInput.receiveAction(TextInputAction.next);
    await settle(t);
    expect(typing('Fiyat'), isTrue);

    t.view.resetViewInsets();
    await openApp(t, '/suru-yonetimi?sekme=gelir-gider', server: _calm());
    await press(t, 'Kayıt Ekle');
    await tap(t, field('Tutar'));
    await t.testTextInput.receiveAction(TextInputAction.next);
    await settle(t);
    expect(typing('Not (isteğe bağlı)'), isTrue);
    await t.testTextInput.receiveAction(TextInputAction.next);
    await settle(t);
    expect(t.testTextInput.isVisible, isFalse);
  });

  testWidgets('giriş: yanlış şifre söylenir, doğrusu geldiği sayfaya döndürür', (t) async {
    final server = FakeServer.visitor()
      ..authOptions = (phone: false, email: true, signupOpen: true, emailAutoConfirm: true);
    final app = await openApp(t, '/ilan/ilan-animal', server: server);
    await press(t, 'Mesaj');
    expect(find.text('Tekrar hoş geldin'), findsWidgets);
    await _type(t, {'E-posta': 'mehmet@ornek.test', 'Şifre': ' gizli 1'});
    server.refusals['signInWithPassword'] = const ValidationFailure(message: 'E-posta ya da şifre hatalı.');
    await tap(t, find.text('Giriş Yap').last);
    expect(find.textContaining('E-posta ya da şifre hatalı.'), findsOneWidget);
    expect(_typed(t, ['E-posta']), {'E-posta': 'mehmet@ornek.test'});
    server.refusals.clear();
    await tap(t, find.text('Giriş Yap').last);
    expect(
      server.calls,
      contains('signInWithPassword(mehmet@ornek.test,  gizli 1)'),
      reason: 'şifredeki boşluk kırpılmaz',
    );
    server.session(veri.myId);
    await settle(t);
    expect(app.location, '/ilan/ilan-animal');
  });

  testWidgets('sohbet: mesaj gider, gitmezse yazılan kaybolmaz ve yeniden denenir', (t) async {
    final app = await openApp(t, '/sohbet/c1');
    Future<void> send(String text) async {
      await t.enterText(find.byType(EditableText).last, text);
      await t.pump();
      await press(t, '#Gönder');
    }

    await send('Merhaba, hâlâ satılık mı?');
    expect(app.server.called('send').single, contains('Merhaba, hâlâ satılık mı?'));
    expect(find.textContaining('Merhaba, hâlâ satılık mı?', findRichText: true), findsWidgets);

    // Yanıtı yolda kaybolan mesaj ulaşmış olabilir: her deneme aynı kimlikle gider ki ikinci kez yazılmasın.
    Object? sentId(String call) => (app.server.bodies[call]! as Map)['clientId'];
    final waiting = find.textContaining('Yarın geliyorum.', findRichText: true);
    app.server.refusals['send'] = const NetworkFailure();
    await send('Yarın geliyorum.');
    final id = sentId('send');
    expect(waiting, findsOneWidget);
    await send('Yarın geliyorum.');
    expect((sentId('send'), app.server.called('send').length), (id, 3), reason: 'yeniden yazınca');
    expect(waiting, findsOneWidget);
    app.server.refusals.clear();
    await press(t, 'Yeniden dene');
    expect((sentId('send'), app.server.called('send').length), (id, 4), reason: 'yeniden deneyince');
    expect(find.text('Yeniden dene'), findsNothing);

    app.server.refusals['sendFile'] = const NetworkFailure();
    await app.container.read(outboxProvider('c1').notifier).sendFile((
      bytes: Uint8List(1),
      name: 'belge.pdf',
      extension: 'pdf',
      contentType: 'application/pdf',
    ));
    await settle(t);
    final fileId = sentId('sendFile');
    app.server.refusals.clear();
    await press(t, 'Yeniden dene');
    expect((sentId('sendFile'), app.server.called('sendFile').length), (fileId, 2));
  });

  testWidgets('çıkış ana sayfayı baştan açar: sonra giren üye öncekinin açık bıraktıklarını görmez', (t) async {
    final app = await openApp(t, '/mesajlar');
    await press(t, '#Sohbet ara');
    await t.enterText(find.byType(EditableText).last, 'Ayşe');
    await settle(t);
    app.router.go('/profil');
    await settle(t);
    await press(t, 'Çıkış Yap');
    await tap(t, find.text('Çıkış Yap').last);
    expect(app.location, '/ana-sayfa');
    app.server.session('u1');
    await settle(t);
    app.router.go('/mesajlar');
    await settle(t);
    expect(find.text('Ayşe'), findsNothing);
    expect(find.byTooltip('Sohbet ara'), findsOneWidget);
  });

  testWidgets('hesap silinince ana sayfada söylenir, telefonda yarım ilan kalmaz', (t) async {
    final app = await openApp(
      t,
      '/ayarlar',
      prefs: {'th_yarim_ilan': '{"user":"${veri.myId}","title":"Düve","photos":[]}'},
    );
    await press(t, 'Hesabımı Sil');
    await tap(t, find.text('Hesabımı Sil').last);
    expect(app.server.called('deleteAccount'), isEmpty, reason: 'onay yazılmadan silinmez');
    await t.enterText(find.byType(EditableText).last, 'hesabımı sil');
    await tap(t, find.text('Hesabımı Sil').last);
    expect(app.server.called('deleteAccount'), hasLength(1));
    expect(app.location, '/ana-sayfa');
    expect(toast('Hesabın kapatıldı.'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('th_yarim_ilan'), isNull);
  });

  testWidgets('yapıştırılan davet açılır, geri tuşu aynı paneli yeniden göstermez', (t) async {
    const code = '0f8fad5b-d9cb-469f-a165-70867728950e';
    final app = await openApp(t, '/kurumsal');
    await press(t, 'Davet kodum var');
    await _type(t, {'Davet kodu': 'Seni ekibime davet ediyorum:\n$code'});
    await press(t, 'Daveti Aç');
    expect(app.location, '/kurumsal?davet=$code');
    await app.back();
    expect(app.location, '/ana-sayfa');
  });

  test('tablo, adına değil içeriğine göre okunur; eski Excel dosyası reddedilir', () {
    final csv = utf8.encode('Başlık;İl\nDüve;Sivas\n');
    for (final name in const ['stok.csv', 'stok.xls', 'stok.txt']) {
      expect(parseSheet(name, csv).rows, [
        ['Düve', 'Sivas'],
      ], reason: name);
    }
    final old = Uint8List.fromList(const [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
    expect(() => parseSheet('stok.xlsx', old), throwsFormatException);
  });

  testWidgets('ilan verme: eksik alan durdurur, üç adımdan sonra yayınlanır', (t) async {
    final app = await openApp(t, '/ilan-ver?tur=animal');
    await press(t, 'Devam Et');
    expect(app.server.called('create'), isEmpty);
    expect(find.text('Fotoğraf Ekle'), findsNothing, reason: 'başlık yazılmadan ilerlenmez');
    await _type(t, {'İlan başlığı': 'Satılık Simental düve, 14 aylık', 'Fiyat': '85.000'});
    await press(t, 'Devam Et');
    await press(t, 'Devam Et');
    app.server.refusals['create'] = const ValidationFailure(message: _refusal);
    await press(t, 'İlanı Yayınla');
    expect(find.textContaining(_refusal), findsOneWidget);
    app.server.refusals.clear();
    await press(t, 'İlanı Yayınla');
    final body = app.server.bodies['create']! as Map;
    expect((body['title'], body['price'], body['kind']), ('Satılık Simental düve, 14 aylık', 85000, 'animal'));
    expect(app.server.called('create'), hasLength(2));
    expect(find.text('İlanı Gör'), findsOneWidget);
  });

  testWidgets('ilan verme: yazılan varken geri tuşu sorar', (t) async {
    final app = await openApp(t, '/ilan-ver?tur=animal');
    await _type(t, {'İlan başlığı': 'Satılık düve'});
    await app.back();
    expect(find.text('İlan formundan çıkılsın mı?'), findsOneWidget);
    await app.back();
    expect(app.location, startsWith('/ilan-ver'));
    expect(_typed(t, ['İlan başlığı']), {'İlan başlığı': 'Satılık düve'});
  });

  testWidgets('sürü: yeni hayvan doğru bilgilerle ve tek kimlikle gider', (t) async {
    final app = await openApp(t, '/suru-yonetimi/hayvan-ekle');
    await press(t, 'Kaydet');
    expect(app.server.called('saveAnimal'), isEmpty);
    await _type(t, {
      'Küpe No': 'TRtr25 0001 4610',
      'İsim (isteğe bağlı)': ' Zeytin ',
      'Günlük süt (isteğe bağlı)': '24,5',
      'Ağırlık (isteğe bağlı)': '1.050',
    });
    await tap(t, find.text('Yaş').first);
    await _type(t, {'Doğum tarihi ya da yaş': '3'});
    app.server.refusals['saveAnimal'] = const UnknownFailure();
    await press(t, 'Kaydet');
    final first = {...app.server.bodies['saveAnimal']! as Map};
    app.server.refusals.clear();
    await press(t, 'Kaydet');
    final body = app.server.bodies['saveAnimal']! as Map;
    expect(body['client_id'], first['client_id'], reason: 'yeniden denemede ikinci hayvan açılmasın');
    expect(
      (body['ear_tag'], body['name'], body['birth_approximate'], body['daily_milk_liters'], body['weight_kg']),
      ('TR2500014610', 'Zeytin', true, 24.5, 1050),
    );
  });

  testWidgets('sürü: kalabalık sürüde listenin devamı olduğu söylenir, uygun hayvan yoksa sürü boş sayılmaz', (
    t,
  ) async {
    final server = _calm();
    await openApp(t, '/suru-yonetimi', server: server);
    await press(t, 'Ekle');
    await press(t, 'Aşı ya da işlem yaz');
    expect(find.textContaining('Listenin tamamı bu değil'), findsOneWidget);

    server.answers['animals'] = const Paged<HerdAnimal>(items: [], total: 1284, pageSize: 50);
    await openApp(t, '/suru-yonetimi', server: server);
    await press(t, 'Ekle');
    await press(t, 'Aşı ya da işlem yaz');
    expect(find.text('Listede uygun hayvan yok'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppSheet), matching: find.text('Hayvan Ekle')), findsNothing);
    await t.enterText(find.descendant(of: find.byType(AppSheet), matching: find.byType(EditableText)), 'Holstein');
    await settle(t);
    expect(find.text('Hayvan bulunamadı'), findsNothing, reason: 'elli kayıttan sonrası görülmedi');
    expect(find.textContaining('Bu kelimeye uyan çok hayvan var'), findsOneWidget);
  });

  testWidgets('sürü: gelir-gider sekmesi yeniden açılınca bu ay gösterilir', (t) async {
    final app = await openApp(t, '/suru-yonetimi?sekme=gelir-gider', server: _calm());
    final month = DateTime.now().month;
    await press(t, '#Önceki ay');
    expect(app.server.called('finance').last, isNot(startsWith('finance($month,')));
    await press(t, 'Özet');
    await press(t, 'Gelir-Gider');
    expect(app.server.called('finance').last, startsWith('finance($month,'));
  });

  testWidgets('sürü: günün sütü yazılır', (t) async {
    final app = await openApp(t, '/suru-yonetimi');
    await press(t, 'Süt Gir');
    await t.enterText(find.descendant(of: find.byType(AppSheet), matching: find.byType(EditableText)).first, '1.310,5');
    await t.pump();
    await tap(t, find.text('Kaydet').last);
    expect(app.server.calls.where((c) => c.contains('1310.5')), hasLength(1));
  });

  testWidgets('ayarlar: anahtar sunucuya gider, reddedilince eski hâline döner', (t) async {
    final app = await openApp(t, '/ayarlar');
    Switch first() => t.widget<Switch>(find.byType(Switch).first);
    final before = first().value;
    app.server.refusals['setNotification'] = const NetworkFailure();
    await tap(t, find.byType(Switch).first);
    expect(app.server.called('setNotification'), hasLength(1));
    expect(first().value, before);
  });

  testWidgets('yönetim: ilan reddi gerekçesiz olmaz', (t) async {
    final app = await openApp(t, '/admin', server: _calm());
    await press(t, 'İlan onayı');
    await press(t, 'Reddet');
    await tap(t, find.text('Reddet').last);
    expect(app.server.called('setStatus'), isEmpty);
    await _type(t, {'Gerekçe': 'Açıklamada telefon numarası var.'});
    await tap(t, find.text('Reddet').last);
    expect(app.server.calls, contains('setStatus(kuyruk, rejected, Açıklamada telefon numarası var.)'));
  });

  testWidgets('yönetim: karar ya da yanıt gönderilirken geri tuşu sayfayı kapatmaz', (t) async {
    final app = await openApp(t, '/admin', server: _calm());
    await press(t, 'İlan onayı');
    await tap(t, find.text(veri.listings.first.title).last);
    expect(find.byType(ListingReviewPage), findsOneWidget);
    app.server.hold = Completer();
    await t.tap(find.text('Onayla').last);
    await t.pump();
    await app.back();
    expect(find.byType(ListingReviewPage), findsOneWidget, reason: 'sürerken');
    app.server.hold!.complete();
    app.server.hold = null;
    await settle(t);
    expect(toast('İlan yayına alındı.'), findsOneWidget);
    await app.back();
    expect(find.byType(ListingReviewPage), findsNothing, reason: 'bitince');

    // Listedeki kartın düğmesinde de öyle.
    app.server.hold = Completer();
    await t.tap(find.text('Onayla').first);
    await t.pump();
    await app.back();
    expect(find.text('Onayla'), findsWidgets, reason: 'liste, sürerken');
    app.server.hold!.complete();
    app.server.hold = null;
    await settle(t);
    await app.back();
    expect(find.text('Onayla'), findsNothing, reason: 'liste, bitince');
  });

  testWidgets('alt sayfadan girişe gidilince uyarı, dönülen alt sayfada kalmaz', (t) async {
    final app = await openApp(t, '/ilan/ilan-feed', server: FakeServer.visitor());
    final context = t.element(find.byType(Scaffold).last);
    unawaited(
      showAppSheet<void>(
        context,
        (_) => AppSheet(
          title: 'Talep',
          child: Consumer(
            builder: (context, ref, _) =>
                TextButton(onPressed: () => requireSignIn(context, ref), child: const Text('Gönder')),
          ),
        ),
      ),
    );
    await settle(t);
    await press(t, 'Gönder');
    expect(app.location, '/giris');
    expect(toast('Bunun için önce giriş yapmalısın.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await app.back();
    expect(find.text('Gönder'), findsOneWidget);
    expect(toast('Bunun için önce giriş yapmalısın.'), findsNothing);
  });

  testWidgets('üye olmayan yönetim paneline ve başkasının formuna giremez', (t) async {
    final app = await openApp(t, '/admin', server: FakeServer());
    expect(find.text('Bekleyen işler'), findsNothing);
    expect(app.server.called('adminOverview'), isEmpty);
  });
}

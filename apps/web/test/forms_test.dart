// Formlar: yazılanlar sunucuya doğru gitmeli, hata olunca kaybolmamalı.
import 'dart:async';
import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:excel/excel.dart' as xls;
// Dosya seçme penceresinin yerine hazır dosya verilebilsin diye.
// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tarimhayat_web/app/herd_report.dart';
import 'package:tarimhayat_web/widgets/month_grid.dart';
import 'package:tarimhayat_web/widgets/ui.dart';

import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

/// Dosya seçme penceresinin yerine [name] adlı dosyayı verir.
class _Picker extends FileSelectorPlatform {
  _Picker(this.name, this.text);

  final String name;
  final String text;

  @override
  Future<XFile?> openFile({List<XTypeGroup>? acceptedTypeGroups, String? initialDirectory, String? confirmButtonText}) async => XFile.fromData(utf8.encode(text), name: name, path: name);
}

Future<void> _type(WidgetTester t, Map<String, String> texts) async {
  for (final MapEntry(key: label, value: text) in texts.entries) {
    await t.enterText(field(label), text);
  }
  await t.pump();
}

Finder _day(int day) => find.descendant(of: find.byType(MonthGrid), matching: find.text('$day'));

/// Yanıtı yolda kaybolan kaydın iki kez yazılmasını önleyen kimlik.
final _uuid = matches(RegExp(r'^[0-9a-f-]{36}$'));

void main() {
  group('kaydeden pencere', () {
    testWidgets('sunucu reddedince açık kalır, nedenini söyler, yazılanlar durur', (t) async {
      final app = await openApp(t, '/profil');
      await press(t, 'Profili Düzenle');
      await _type(t, {'Görünen ad': 'Yılmaz Çiftliği'});
      app.server.failure = const ValidationFailure(message: 'Bu ad kullanılamaz.');
      await press(t, 'Kaydet');
      expect(find.text('Bu ad kullanılamaz.'), findsOneWidget);
      expect(t.widget<EditableText>(field('Görünen ad')).controller.text, 'Yılmaz Çiftliği');

      app.server.failure = null;
      await press(t, 'Kaydet');
      expect(find.text('Profili Düzenle'), findsOneWidget, reason: 'pencere kapandı, yalnızca sayfadaki düğme kaldı');
      expect(toast('Profilin güncellendi.'), findsOneWidget);
      expect(app.server.bodies['updateProfile'], {'fullName': null, 'displayName': 'Yılmaz Çiftliği', 'role': UserRole.producer, 'bio': veri.account().profile.bio, 'phone': null, 'place': null, 'avatarPath': null}, reason: 'kimliği onaylı üyenin yasal adı değişmez');
    });

    testWidgets('yanıt beklenirken ikinci kez gönderilmez', (t) async {
      final app = await openApp(t, '/profil');
      await press(t, 'Profili Düzenle');
      app.server.hold = Completer();
      await t.tap(find.text('Kaydet'));
      await t.pump();
      expect(find.text('Bekle…'), findsOneWidget);
      await t.tap(find.text('Bekle…'), warnIfMissed: false);
      app.server.hold!.complete();
      await settle(t);
      expect(app.server.called('updateProfile'), hasLength(1));
    });

    testWidgets('geçersiz alan sunucuya gitmeden uyarır', (t) async {
      final app = await openApp(t, '/profil?sekme=ayarlar');
      // İlk "Değiştir" telefonunki, ikincisi şifreninki.
      await tap(t, find.text('Değiştir').last);
      await _type(t, {'Şu anki şifren': 'eski sifre ', 'Yeni şifren': 'kısa', 'Yeni şifren (tekrar)': 'kısa'});
      await tap(t, find.widgetWithText(FilledButton, 'Değiştir'));
      expect(find.text('En az 8 karakter olmalı'), findsOneWidget);
      await _type(t, {'Yeni şifren': ' yeni sifre 1 ', 'Yeni şifren (tekrar)': 'başka sifre 1'});
      await tap(t, find.widgetWithText(FilledButton, 'Değiştir'));
      expect(find.text('Yeni şifreler birbirini tutmuyor.'), findsOneWidget);
      expect(app.server.called('changePassword'), isEmpty);
      await _type(t, {'Yeni şifren (tekrar)': ' yeni sifre 1 '});
      await tap(t, find.widgetWithText(FilledButton, 'Değiştir'));
      expect(app.server.calls, containsAllInOrder(['signInWithPassword(${veri.account().account.email}, eski sifre )', 'changePassword( yeni sifre 1 )']), reason: 'şifredeki boşluk kırpılmaz');
    });
  });

  group('telefonda klavye açıkken reddedilen istek görünür, yazılanlar durur:', () {
    for (final (path, steps, texts, submit, call) in const [
      ('/ilan/ilan-animal', ['Teklif Ver'], {'Not (isteğe bağlı)': 'Yarın gelip görebilirim.'}, 'Teklifi Gönder', 'offer'),
      ('/ilan/ilan-job', ['Başvur'], {'Beklediğin aylık ücret (isteğe bağlı)': '42.000', 'Kendini kısaca tanıt (isteğe bağlı)': '200 baş koyuna baktım.'}, 'Başvuruyu Gönder', 'applyToJob'),
      ('/ilan/ilan-transport', ['Taşıma Talebi', 'Tarih seç', 'Tamam'], {'Yükün (isteğe bağlı)': '12 baş düve'}, 'Talebi Gönder', 'requestTransport'),
      ('/mesajlar?sohbet=c1', ['#Seçenekler', 'Teklif Ver'], {'Teklif tutarı': '119.000', 'Not (isteğe bağlı)': 'Nakliye benden.'}, 'Teklifi Gönder', 'offer'),
      ('/uye/u2', ['Değerlendir', '#İyi'], {'Yorumun (isteğe bağlı)': 'Hayvan anlattığı gibiydi.'}, 'Kaydet', 'review'),
      ('/uye/me', ['Yanıtı düzenle'], {'Yanıtın': 'Teşekkürler, yine bekleriz.'}, 'Kaydet', 'replyReview'),
      ('/egitim-danismanlik', ['Soru Sor'], {'Soru': 'Gebe düveye hangi aşılar yapılır?'}, 'Soruyu Yayınla', 'ask'),
      ('/guven-sistemi', ['Kayıt Aç'], {'İlan No': '10482', 'Açıklama': 'Küpesi ilandakiyle aynı değil.'}, 'Kaydı Oluştur', 'openDispute'),
      ('/veteriner-hizmetleri', ['Acil Hekim Çağır'], {'Ne oldu?': 'İneğim doğuramıyor.'}, 'Çağrıyı Gönder', 'callEmergency'),
      ('/suru-yonetimi?sekme=gelir-gider', ['Kayıt Ekle'], {'Tutar': '1.250', 'Not (isteğe bağlı)': 'Süt yemi'}, 'Kaydet', 'addFinance'),
    ]) {
      testWidgets('$path → ${steps.first}', (t) async {
        final app = await openApp(t, path, server: FakeServer()..answers['emergencies'] = (mine: null, incoming: const <VetEmergency>[]), size: phone);
        for (final step in steps) {
          await press(t, step);
        }
        await _type(t, texts);
        t.view.viewInsets = const FakeViewPadding(bottom: 340);
        app.server.refusals[call] = const ValidationFailure(message: 'Bu üyeye şu anda istek gönderemezsin.');
        await press(t, submit);
        expect(find.text('Bu üyeye şu anda istek gönderemezsin.').hitTestable(), findsOneWidget);
        expect({for (final label in texts.keys) label: t.widget<EditableText>(field(label)).controller.text}, texts);

        app.server.refusals.clear();
        await press(t, submit);
        expect(find.byType(Dialog), findsNothing);
        expect(app.server.called(call), hasLength(2));
      });
    }
  });

  group('telefonda klavye açıkken eksik alanın uyarısı görünür:', () {
    for (final (path, steps, texts, submit, warning) in const [
      ('/veteriner-hizmetleri', ['Acil Hekim Çağır'], {'Ne oldu?': 'İneğim doğuramıyor.'}, 'Çağrıyı Gönder', 'Telefon zorunludur.'),
      ('/guven-sistemi', ['Kayıt Aç'], {'Açıklama': 'Küpesi ilandakiyle aynı değil.'}, 'Kaydı Oluştur', 'Bu alanı doldur'),
      ('/suru-yonetimi?sekme=hayvanlar', ['İş Planla'], {'Yapılacak iş': 'Şap aşısı'}, 'Kaydet', 'Bir tarih seç'),
      ('/admin', ['Üyeler', 'Rozeti Geri Al'], <String, String>{}, 'Rozeti Geri Al', 'Bu alanı doldur'),
    ]) {
      testWidgets('$path → ${steps.last}', (t) async {
        // Telefonu kayıtlı olmayan üye (e-postayla açılmış hesap).
        final server = FakeServer(account: veri.account(admin: true, phone: null, phoneVerified: false))..answers['emergencies'] = (mine: null, incoming: const <VetEmergency>[]);
        await openApp(t, path, server: server, size: phone);
        for (final step in steps) {
          await press(t, step);
        }
        t.view.viewInsets = const FakeViewPadding(bottom: 340);
        await settle(t);
        await _type(t, texts);
        await tap(t, find.widgetWithText(FilledButton, submit).last);
        expect(find.text(warning).hitTestable(), findsOneWidget);
      });
    }
  });

  group('önce sorulur, "Vazgeç" hiçbir şey göndermez:', () {
    for (final (path, steps, confirm, sent) in const [
      ('/ilan/benim-animal', ['Satıldı'], 'Evet, Satıldı', 'setStatus(animal, sold)'),
      ('/profil', ['#Seçenekler', 'Satıldı olarak işaretle'], 'Evet, Satıldı', 'setStatus(m1, sold)'),
      ('/suru-yonetimi?sekme=takvim', ['#Yapıldı'], 'Evet, Yapıldı', 'completeTask(t1)'),
      ('/egitim-danismanlik', ['Katılıyorsun'], 'Kaydımı Sil', 'registerWebinar(w1, on: false)'),
      ('/finansman', ['#Sil'], 'Sil', 'delete(k1)'),
    ]) {
      testWidgets('$path → ${steps.last}', (t) async {
        final app = await openApp(t, path);
        for (final answer in ['Vazgeç', confirm]) {
          for (final step in steps) {
            await press(t, step);
          }
          expect(app.server.calls, isNot(contains(sent)));
          await tap(t, find.descendant(of: find.byType(Dialog), matching: find.text(answer)));
        }
        expect(app.server.calls.where((c) => c == sent), hasLength(1));
      });
    }
  });

  group('bildirimler', () {
    testWidgets('yalnızca görülenler okundu olur, eskileri istenince gelir', (t) async {
      final app = await openApp(t, '/ana-sayfa', size: phone);
      await press(t, '#Bildirimler');
      expect(app.server.called('markNotificationsRead'), ['markNotificationsRead([9, 8, 7])']);

      app.server.refusals['notifications'] = const UnknownFailure();
      await press(t, 'Daha eski bildirimler');
      expect(find.text(const UnknownFailure().message).hitTestable(), findsOneWidget);
      app.server.refusals.clear();
      await press(t, 'Daha eski bildirimler');
      expect(app.server.calls, contains('notifications(5)'));
      expect(find.text(veri.oldNotification.title), findsOneWidget);
      expect(app.server.called('markNotificationsRead'), ['markNotificationsRead([9, 8, 7])', 'markNotificationsRead([2])']);
      expect(find.text('Daha eski bildirimler'), findsNothing, reason: 'daha eskisi yok');
    });

    testWidgets('gelmezse söylenir ve yeniden denenir', (t) async {
      final app = await openApp(t, '/ana-sayfa', server: FakeServer()..refusals['notifications'] = const UnknownFailure());
      await press(t, '#Bildirimler');
      expect(find.text('Yüklenemedi'), findsOneWidget);
      expect(app.server.called('markNotificationsRead'), isEmpty);
      app.server.refusals.clear();
      await press(t, 'Yeniden Dene');
      expect(find.text(veri.notifications.first.title), findsWidgets);
      expect(app.server.called('markNotificationsRead'), hasLength(1));
    });

    testWidgets('telefonda alt çubuk okunmamış mesaj sayısını gösterir', (t) async {
      for (final (unread, label) in const [(122, '99+'), (7, '7')]) {
        await openApp(t, '/ana-sayfa', server: FakeServer()..answers['badges'] = Badges(unreadMessages: unread), size: phone);
        expect(find.descendant(of: find.byType(Badge), matching: find.text(label)), findsOneWidget);
      }
    });
  });

  group('sürü', () {
    testWidgets('yeni hayvan: eksik alan uyarır, küpe ve tarih düzeltilip gider', (t) async {
      final app = await openApp(t, '/suru-yonetimi');
      await press(t, 'Hayvan Ekle');
      await press(t, 'Kaydet');
      expect(find.text('Bu alanı doldur'), findsWidgets);
      expect(app.server.called('saveAnimal'), isEmpty);

      await _type(t, {'Küpe No': 'TRtr25 0001 4610', 'İsim (isteğe bağlı)': ' Zeytin ', 'Doğum tarihi ya da yaş': '12.03.2023', 'Günlük süt (isteğe bağlı)': '24,5', 'Ağırlık (isteğe bağlı)': '1.050'});
      await choose(t, 'Irk', 'Holstein');
      await press(t, 'Kaydet');
      final body = {...app.server.bodies['saveAnimal']! as Map<String, dynamic>};
      expect(body.remove('client_id'), _uuid, reason: 'yeniden denemede ikinci hayvan açılmasın');
      expect(body, {
        'ear_tag': 'TR2500014610', 'name': 'Zeytin', 'species': 'cattle', 'breed': 'Holstein', 'gender': 'female', 'birth_date': '2023-03-12', 'birth_approximate': false, //
        'group': 'milking', 'status': 'healthy', 'daily_milk_liters': 24.5, 'expected_birth': null, 'weight_kg': 1050, 'mother_id': null, 'mother_name': '', 'father_id': null, 'father_name': '', 'notes': '',
      });
      expect(toast('sürü defterine eklendi'), findsOneWidget);
      expect(find.text('Soy ağacı'), findsOneWidget, reason: 'eklenen hayvanın sayfası açılır');
    });

    testWidgets('düzenleme dokunulmayan bilgiyi değiştirmez', (t) async {
      final app = await openApp(t, '/suru-yonetimi?sekme=hayvanlar');
      await press(t, 'Düzenle');
      await press(t, 'Kaydet');
      expect(app.server.bodies['saveAnimal'], {
        'id': 'a1', 'ear_tag': 'TR2500014482', 'name': 'Sarıkız', 'species': 'cattle', 'breed': 'Simental', 'gender': 'female', 'group': 'milking', 'status': 'healthy', //
        'daily_milk_liters': 24.5, 'expected_birth': null, 'weight_kg': 512.5, 'mother_id': 'a2', 'mother_name': null, 'father_id': null, 'father_name': 'Kara Boğa', 'notes': 'Sakin, elle sağıma alışkın.',
      }, reason: 'doğum tarihi değişmediyse hiç gönderilmez');
    });

    testWidgets('tek hayvanın doğumu sonucu yazılarak tamamlanır, yeniden denemede iki kez yazılmaz', (t) async {
      final app = await openApp(t, '/suru-yonetimi?sekme=takvim');
      await tap(t, find.byTooltip('Yapıldı').last);
      expect(find.text('İşi Tamamla'), findsOneWidget);
      app.server.refusals['addEvent'] = const UnknownFailure();
      await press(t, 'Kaydet');
      expect(find.text('Kaydedilemedi'), findsOneWidget);
      final first = app.server.bodies['addEvent']! as Map;
      expect(first['clientId'], _uuid);
      app.server.refusals.clear();
      await press(t, 'Kaydet');
      final second = app.server.bodies['addEvent']! as Map;
      expect(app.server.called('addEvent'), hasLength(2));
      expect((second['taskId'], second['clientId']), (veri.birthTask.id, first['clientId']));
      expect(app.server.called('completeTask'), isEmpty, reason: 'iş, işlemle birlikte sunucuda tamamlanır');
      expect(toast('Doğum kaydedildi'), findsOneWidget);
    });

    testWidgets('hayvana iş planlanır', (t) async {
      final app = await openApp(t, '/suru-yonetimi?sekme=hayvanlar');
      await press(t, 'İş Planla');
      await _type(t, {'Yapılacak iş': 'Gebelik kontrolü'});
      await choose(t, 'Tür', 'Gebelik kontrolü');
      await press(t, 'Kaydet');
      expect(find.text('Bir tarih seç'), findsOneWidget);
      await tap(t, inField('Tarih', find.byType(InkWell)));
      await press(t, 'Tamam');
      await press(t, 'Kaydet');
      final sent = app.server.bodies['addTask']! as Map;
      expect((sent['title'], sent['animalId'], sent['group'], sent['repeatDays'], sent['dueDate']), ('Gebelik kontrolü', 'a1', null, null, veri.day(0)));
      expect(app.server.called('addTask').single, startsWith('addTask(pregnancyCheck, '));
      expect(sent['clientId'], _uuid);
    });

    testWidgets('PDF rapor ve Excel dosyası büyük sürüde de üretilir', (t) async {
      final animals = [for (var i = 0; i < 800; i++) veri.animals[i % veri.animals.length]];
      final pdf = await t.runAsync(() => buildHerdPdf(animals, owner: 'Mehmet Yılmaz', place: veri.kahramanmaras.label, date: '26.12.2026'));
      expect(ascii.decode(pdf!.sublist(0, 5)), '%PDF-');
      final rows = xls.Excel.decodeBytes(buildHerdXlsx(animals)).tables['Sürü']!.rows;
      expect(rows, hasLength(animals.length + 1));
      expect(rows[1][1]?.value, xls.TextCellValue('Sarıkız'));
      expect(rows[1][6]?.value, const xls.DoubleCellValue(24.5), reason: 'süt, Excel’de toplanabilsin diye sayı olarak yazılır');
    });

    testWidgets('gelir kaydı', (t) async {
      final app = await openApp(t, '/suru-yonetimi?sekme=gelir-gider');
      await press(t, 'Kayıt Ekle');
      await tap(t, find.descendant(of: find.byType(Dialog), matching: find.text('Gelir')));
      await _type(t, {'Tutar': '0'});
      await press(t, 'Kaydet');
      expect(find.text('Tutar sıfırdan büyük olmalı'), findsOneWidget);
      await _type(t, {'Tutar': '412.350,75', 'Not (isteğe bağlı)': 'Kasım sütü'});
      await press(t, 'Kaydet');
      expect(app.server.called('addFinance').single, startsWith('addFinance(milkSale, 412350.75, date: '));
      expect((app.server.bodies['addFinance']! as Map)['note'], 'Kasım sütü');
    });
  });

  group('ilan sayfasından talep', () {
    testWidgets('teklif', (t) async {
      final app = await openApp(t, '/ilan/ilan-animal');
      await press(t, 'Teklif Ver');
      await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(EditableText)).first, '118.500');
      await t.pump();
      await press(t, 'Teklifi Gönder');
      expect(app.server.calls, contains('offer(118500.0, animal, null)'));
      expect(app.browser.url, '/mesajlar?sohbet=c1');
    });

    testWidgets('kiralama: dolu güne dokunulamaz, seçilen aralık gider', (t) async {
      final app = await openApp(t, '/ilan/ilan-rental');
      await press(t, '#Sonraki ay');
      await tap(t, _day(12));
      await tap(t, _day(15));
      expect(find.text('4 gün'), findsOneWidget);
      await press(t, 'Teklif İste');
      final next = DateTime(veri.now.year, veri.now.month + 1);
      expect(app.server.bodies['requestRental'], {'start': DateTime(next.year, next.month, 12), 'end': DateTime(next.year, next.month, 15), 'note': null});
      // Seçim, dolu günlerin üstündeyken yapılamaz.
      app.server.calls.clear();
      final other = await openApp(t, '/ilan/ilan-rental');
      if (veri.day(3).month == veri.now.month) {
        await t.ensureVisible(_day(veri.day(3).day));
        await t.tap(_day(veri.day(3).day), warnIfMissed: false);
        await settle(t);
        expect(other.server.called('quote'), isEmpty);
      }
    });

    testWidgets('randevu, toplu sipariş, iş başvurusu ve taşıma', (t) async {
      var app = await openApp(t, '/ilan/ilan-vet');
      await press(t, '10:30');
      await press(t, 'Randevu Al');
      final tomorrow = veri.day(1);
      // Üstteki düğme bölüme kaydırır; talebi bölümdeki düğme yollar.
      if (app.server.called('requestAppointment').isEmpty) await tap(t, find.text('Randevu Al').last);
      expect(app.server.bodies['requestAppointment'], {'at': DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10, 30), 'service': null, 'note': null});

      app = await openApp(t, '/ilan/ilan-feed');
      await press(t, 'Teklif İste');
      expect(app.server.bodies['requestBulkOrder'], {'quantity': 50.0, 'unit': 'bale'});

      app = await openApp(t, '/ilan/ilan-job');
      await press(t, 'Başvur');
      await _type(t, {'Beklediğin aylık ücret (isteğe bağlı)': '42.000', 'Deneyimin (isteğe bağlı)': '6', 'Kendini kısaca tanıt (isteğe bağlı)': 'Oltu’da 200 baş koyuna baktım.'});
      await press(t, 'Başvuruyu Gönder');
      expect(app.server.bodies['applyToJob'], {'note': 'Oltu’da 200 baş koyuna baktım.', 'salary': 42000.0, 'experienceYears': 6});

      app = await openApp(t, '/ilan/ilan-transport');
      await press(t, 'Taşıma Talebi');
      await press(t, 'Tarih seç');
      await press(t, 'Tamam');
      await press(t, 'Talebi Gönder');
      final sent = app.server.bodies['requestTransport']! as Map;
      expect((sent['from'], sent['to'], sent['note']), (46, 6, null), reason: 'ilanın güzergâhı hazır gelir');
    });

    testWidgets('toplu sipariş: fiyatı yazmayan ilan ve alt sınıra yetmeyen stok', (t) async {
      final app = await openApp(t, '/ilan/ilan-feed', server: FakeServer()..details['ilan-feed'] = veri.bareDetail(ListingKind.feed));
      expect(find.text('Satıcıyla belirlenir'), findsOneWidget);
      await press(t, 'Teklif İste');
      expect(app.server.called('requestBulkOrder'), hasLength(1));

      await openApp(t, '/ilan/ilan-feed', server: FakeServer()..details['ilan-feed'] = veri.detail(ListingKind.feed, specs: {...veri.details[ListingKind.feed]!, 'stock_quantity': 40}));
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Yeterli stok kalmadı')).onPressed, isNull);
    });
  });

  group('üyelik', () {
    testWidgets('telefonla kayıt', (t) async {
      final app = await openApp(t, '/kayit?donus=%2Fmesajlar', server: FakeServer.visitor());
      await press(t, 'Veteriner');
      await press(t, 'Devam Et');
      await _type(t, {'Ad soyad': 'Zeynep Kara', 'Telefon numarası': '0532 111 22 33'});
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Hesap Oluştur')).onPressed, isNull, reason: 'aydınlatma metni onaylanmadan kayıt olunmaz');
      await press(t, 'KVKK aydınlatma metnini okudum.');
      await press(t, 'Hesap Oluştur');
      expect(app.server.bodies['signUpWithPhone'], {'full_name': 'Zeynep Kara', 'role': 'vet', 'phone': '+905321112233', 'kvkk_consent': true, 'kvkk_version': '1', 'marketing_consent': false});
      await _type(t, {'0532 111 22 33 numarasına gelen kod': '12345'});
      await press(t, 'Doğrula ve Devam Et');
      expect(app.server.called('verifyCode'), isEmpty, reason: 'eksik kod yollanmaz');
      await _type(t, {'0532 111 22 33 numarasına gelen kod': '123456'});
      await press(t, 'Doğrula ve Devam Et');
      expect(app.server.calls, contains('verifyCode(+905321112233, 123456)'));
      expect(app.browser.url, '/mesajlar', reason: 'kayıttan önceki sayfaya dönülür');
    });

    testWidgets('üye olmadan destek talebi', (t) async {
      final app = await openApp(t, '/yardim', server: FakeServer.visitor());
      await press(t, 'Bize yaz');
      await _type(t, {'Ad soyad': 'Ali Veli', 'E-posta veya telefon': 'ali', 'Mesajın': 'Giriş yapamıyorum'});
      await press(t, 'Talep Oluştur');
      expect(find.text('Geçerli bir e-posta ya da telefon yaz'), findsOneWidget);
      await _type(t, {'E-posta veya telefon': '0532 111 22 33'});
      await press(t, 'Talep Oluştur');
      expect(app.server.calls, contains('createTicket(listing, Giriş yapamıyorum, false, Ali Veli, 0532 111 22 33)'));
      expect(find.text('Talep no #512'), findsOneWidget);
    });
  });

  group('kurum', () {
    testWidgets('davet: bağlantı kopyalanır', (t) async {
      final app = await openApp(t, '/kurumsal', server: FakeServer()..organization = veri.organization(OrgRole.owner));
      await press(t, 'Üye Davet Et');
      await _type(t, {'E-posta': 'yanlis'});
      await press(t, 'Davet Oluştur');
      expect(find.text('Geçerli bir e-posta yaz'), findsOneWidget);
      await _type(t, {'E-posta': 'yeni@ornek.com'});
      await choose(t, 'Yetki', 'Editör');
      await press(t, 'Davet Oluştur');
      expect(app.server.calls, contains('invite(yeni@ornek.com, editor, null)'));
      await press(t, 'Bağlantıyı Kopyala');
      expect(app.browser.clipboard, endsWith('/kurumsal?davet=abc-123'));
    });

    testWidgets('CSV dosyası önizlenir ve satırları gider', (t) async {
      FileSelectorPlatform.instance = _Picker('stok.csv', 'Başlık;Fiyat;İl;İlçe;Tür;Irk;Yaş;Aşılı;Renk\nSimental düve;125.000;Erzurum;Oltu;Sığır;Simental;2 yaş;evet;sarı\nKoç;18.500,50;Erzrum;;Koyun;Merinos;8 ay;belki;\n');
      final app = await openApp(t, '/kurumsal', server: FakeServer()..organization = veri.organization(OrgRole.editor));
      await press(t, 'Excel veya CSV dosyanı seç');
      expect(find.text('Tanınmadığı için alınmayacak sütunlar: Renk'), findsOneWidget);
      expect(find.text('Satır 3: Aşılı anlaşılamadı: "belki"'), findsOneWidget);
      await press(t, '2 Satırı Al');
      expect(app.server.calls, contains('import(stok.csv, animal)'));
      expect(app.server.bodies['import'], [
        {'row': 2, 'title': 'Simental düve', 'price': 125000, 'province': 'Erzurum', 'district': 'Oltu', 'details': {'species': 'cattle', 'breed': 'Simental', 'age_months': 24, 'vaccinated': true}},
        {'row': 3, 'title': 'Koç', 'price': 18500.5, 'province': 'Erzrum', 'details': {'species': 'sheep', 'breed': 'Merinos', 'age_months': 8}},
      ]);
      expect(find.text('Yükleme Sonucu'), findsOneWidget);
    });

    testWidgets('zorunlu sütunu eksik ya da bozuk dosya alınmaz', (t) async {
      FileSelectorPlatform.instance = _Picker('eksik.csv', 'Ad;Tutar\nA;1\n');
      final app = await openApp(t, '/kurumsal', server: FakeServer()..organization = veri.organization(OrgRole.editor));
      await press(t, 'Excel veya CSV dosyanı seç');
      expect(find.textContaining('"Başlık" ve "İl" başlığı bulunamadı'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, '1 Satırı Al')).onPressed, isNull);
      await press(t, 'Vazgeç');
      FileSelectorPlatform.instance = _Picker('bozuk.xlsx', 'xlsx değil');
      await press(t, 'Excel veya CSV dosyanı seç');
      expect(toast('Dosya okunamadı'), findsOneWidget);
      expect(app.server.called('import'), isEmpty);
    });
  });

  testWidgets('kredi hesabı kaydedilir, kayda dokununca değerler geri gelir', (t) async {
    final app = await openApp(t, '/finansman');
    await press(t, 'Hesaplamayı Kaydet');
    final sent = app.server.bodies['saveCalculation']! as Map;
    expect(sent['input'], {'amount': 1000000.0, 'months': 36, 'monthly_rate': 2.0});
    expect((sent['result'] as Map)['installment'], closeTo(39232.85, 0.01));
    await press(t, '2.500.000 TL');
    expect(find.text('48 ay'), findsWidgets);
    expect(find.text('%3,25'), findsWidgets);
  });

  testWidgets('uyuşmazlık kaydı', (t) async {
    final app = await openApp(t, '/guven-sistemi');
    await press(t, 'Kayıt Aç');
    await _type(t, {'İlan No': '10482', 'Açıklama': 'Kısa'});
    await press(t, 'Kaydı Oluştur');
    expect(find.text('Biraz daha ayrıntı yaz'), findsOneWidget);
    await _type(t, {'Açıklama': 'Teslim edilen hayvanın küpesi ilandakiyle aynı değil.'});
    await choose(t, 'Sorun', 'Belge eksik ya da sahte');
    await press(t, 'Kaydı Oluştur');
    expect(app.server.calls, contains('openDispute(10482, missingDocument)'));
    expect(app.browser.url, '/guven-sistemi?kayit=d1');
  });

  group('yönetim paneli', () {
    FakeServer staff() => FakeServer(account: veri.account(admin: true));

    testWidgets('ilan reddi gerekçesiz olmaz', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, '#Reddet');
      await press(t, 'Reddet');
      expect(find.text('Bu alanı doldur'), findsOneWidget);
      await _type(t, {'Gerekçe': 'Açıklamada telefon numarası var.'});
      await press(t, 'Reddet');
      expect(app.server.calls, contains('setStatus(kuyruk, rejected, Açıklamada telefon numarası var.)'));
    });

    testWidgets('belge: onay rozetin yanında duracağı adı gösterir, reddin gerekçesi hatada kaybolmaz', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, 'Doğrulamalar (33)');
      for (final (type, shown) in const [(VerificationType.identity, 'Sitede görünen ad: Kaan Uçar Hayvancılık'), (VerificationType.company, 'Sitedeki kurum: Dulkadiroğlu Tarımsal')]) {
        await tap(t, find.byTooltip('Onayla').at(type.index));
        expect(find.descendant(of: find.byType(Dialog), matching: find.textContaining(shown)), findsOneWidget);
        await press(t, 'Onayla');
        expect(app.server.called('reviewVerification').last, 'reviewVerification(${type.name}, approve: true)');
      }

      await press(t, '#Reddet');
      await _type(t, {'Gerekçe': 'Belge okunmuyor.'});
      app.server.refusals['reviewVerification'] = const UnknownFailure();
      await press(t, 'Reddet');
      expect(find.text(const UnknownFailure().message), findsOneWidget);
      app.server.refusals.clear();
      await press(t, 'Reddet');
      expect(app.server.called('reviewVerification').last, 'reviewVerification(phone, approve: false, reason: Belge okunmuyor.)');
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('rozeti yalnızca yönetici, gerekçesini yazarak geri alır', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, 'Üyeler');
      await press(t, 'Rozeti Geri Al');
      final submit = find.widgetWithText(FilledButton, 'Rozeti Geri Al');
      await tap(t, submit);
      expect(find.text('Bu alanı doldur'), findsOneWidget);
      await _type(t, {'Gerekçe': 'Belgedeki ad farklı.'});
      await tap(t, submit);
      expect(app.server.called('revokeVerification'), ['revokeVerification(u1, identity, Belgedeki ad farklı.)']);

      await openApp(t, '/admin', server: FakeServer(account: veri.account(staff: true)));
      await press(t, 'Üyeler');
      expect(find.text(veri.ayse.displayName), findsWidgets);
      expect(find.text('Rozeti Geri Al'), findsNothing);
    });

    testWidgets('emanet ödeme anahtarı açılmaz', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, 'Ayarlar');
      await tap(t, find.byType(Switch).first);
      await press(t, 'Tamam');
      expect(t.widget<Switch>(find.byType(Switch).first).value, isFalse);
      expect(app.server.called('setSetting'), isEmpty);
    });

    testWidgets('piyasa fiyatı: okunamayan fiyat hiçbir şeyi kaydetmez', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, 'Piyasa fiyatı');
      await _type(t, {'Kaynak': 'Ulusal Süt Konseyi', 'Çiğ süt (TL/litre)': '1,5,6'});
      await press(t, 'Fiyatları Kaydet');
      expect(find.textContaining('Şu fiyatlar okunamadı: Çiğ süt'), findsOneWidget);
      expect(app.server.called('savePrices'), isEmpty);
      await _type(t, {'Çiğ süt (TL/litre)': '21,35', 'Besi yemi (%14 protein, dökme) (TL/ton)': '14.850'});
      await press(t, 'Fiyatları Kaydet');
      expect((app.server.bodies['savePrices']! as Map)['products'], {'cig-sut': 21.35, 'besi-yemi': 14850.0});
    });

    testWidgets('içerik: yeni ders adresini ve sırasını kendisi alır', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      for (final label in ['İçerik', 'Dersler', 'Yeni Ders']) {
        await press(t, label);
      }
      final inputs = find.descendant(of: find.byType(Dialog), matching: find.byType(EditableText));
      await t.enterText(inputs.at(0), 'Buzağı bakımı');
      await t.enterText(inputs.at(1), 'Hayvan sağlığı');
      await press(t, 'Kaydet');
      expect(app.server.calls, contains('saveContent(courses, true)'));
      expect(app.server.bodies['saveContent'], {'slug': 'buzagi-bakimi-2', 'title': 'Buzağı bakımı', 'category': 'Hayvan sağlığı', 'level': 'Başlangıç', 'summary': null, 'cover': null, 'sort_order': 2, 'is_published': false});
    });

    testWidgets('içerik düzenlemesi dokunulmayan alanı değiştirmez', (t) async {
      for (final (label, table) in [('Sık sorulanlar', 'faqs'), ('Hibe ve sigorta', 'info_cards'), ('Piyasa notları', 'market_bulletins'), ('Canlı seminerler', 'webinars'), ('Dersler', 'courses'), ('Piyasa ürünleri', 'market_products')]) {
        final app = await openApp(t, '/admin', server: staff());
        for (final step in ['İçerik', label, '#Düzenle', 'Kaydet']) {
          await press(t, step);
        }
        final before = {...veri.contentRows[table]!.first}..remove('slug');
        final after = {...app.server.bodies['saveContent']! as Map<String, dynamic>};
        if (table == 'webinars') {
          expect(DateTime.parse('${after.remove('starts_at')}'), DateTime.parse('${before.remove('starts_at')}'));
        }
        expect(after, before, reason: table);
      }
    });

    testWidgets('içerik: eksik bilgi ekranın dışında kalsa da görünür', (t) async {
      final app = await openApp(t, '/admin', server: staff(), size: phone);
      for (final label in ['İçerik', 'Canlı seminerler', 'Yeni Seminer']) {
        await press(t, label);
      }
      final inputs = find.descendant(of: find.byType(Dialog), matching: find.byType(EditableText));
      t.view.viewInsets = const FakeViewPadding(bottom: 340);
      await settle(t);
      final form = Scrollable.of(t.element(inputs.first)).position;
      form.jumpTo(form.maxScrollExtent);
      await press(t, 'Kaydet');
      expect(find.text('Bu alanı doldur').hitTestable(), findsOneWidget);
      await t.enterText(inputs.first, 'Kış beslemesi');
      await press(t, 'Kaydet');
      expect(find.text('Seminerin gününü ve saatini seç.').hitTestable(), findsOneWidget);
      expect(app.server.called('saveContent'), isEmpty);
    });

    testWidgets('ayar: sayı alanına yazı girilmez', (t) async {
      final app = await openApp(t, '/admin', server: staff());
      await press(t, 'Ayarlar');
      final row = find.ancestor(of: find.text('Kendiliğinden onaylanan en yüksek risk puanı'), matching: find.byType(Row)).first;
      await tap(t, find.descendant(of: row, matching: find.byTooltip('Değiştir')));
      await _type(t, {'Yeni değer': 'yirmi'});
      await press(t, 'Kaydet');
      expect(find.text('Tam sayı yaz'), findsOneWidget);
      await _type(t, {'Yeni değer': '-1'});
      await press(t, 'Kaydet');
      expect(app.server.calls, contains('setSetting(auto_approve_max_risk, -1)'));
    });
  });

  testWidgets('hekimin haftalık saatleri', (t) async {
    final app = await openApp(t, '/veteriner-hizmetleri', server: FakeServer(account: veri.account(role: UserRole.vet)));
    await press(t, 'Randevu Saatlerim');
    await tap(t, find.descendant(of: find.byType(Dialog), matching: find.text('Pzt')));
    await tap(t, find.descendant(of: find.byType(Dialog), matching: find.widgetWithText(ChoicePill, '14:30')));
    await press(t, 'Bütün günlere uygula');
    await press(t, 'Kaydet');
    expect(app.server.bodies['saveVetHours'], {for (var d = 1; d <= 7; d++) d: ['09:00', '10:30', '14:30']});
  });

  testWidgets('bu arada kapanmış acil çağrı: söylenir ve liste yenilenir', (t) async {
    final app = await openApp(t, '/veteriner-hizmetleri', server: FakeServer()..refusals['closeEmergency'] = const NotFoundFailure());
    app.server.calls.clear();
    await press(t, 'Çağrıyı İptal Et');
    expect(toast('Bu çağrı zaten kapanmış.'), findsOneWidget);
    expect(app.server.calls, containsAllInOrder(['closeEmergency(b1)', 'emergencies()']));
  });
}

@Timeout(Duration(minutes: 2))
library;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';
import 'package:th_backend_testing/th_backend_testing.dart';

import 'support.dart';

void main() {
  late LocalBackend backend;
  setUpAll(() async => backend = await LocalBackend.start());
  tearDownAll(() => backend.dispose());

  Future<void> approve(String id) => backend.sql(r"update public.listings set status = 'active', published_at = coalesce(published_at, now()) where id = $1::uuid", [id]);

  group('Mesajlaşma', () {
    test('sohbet açılır, mesaj canlı ulaşır, okunur, silinir', () async {
      final satici = await backend.createUser(fullName: 'Hasan Usta', phone: '+905051112233');
      final alici = await backend.createUser(fullName: 'Selin Ay');
      final ilan = await publish(satici, ListingKind.animal, approve: approve);

      final sohbet = await alici.client.messaging.start(listingId: ilan.listing.id);
      expect(sohbet.other?.displayName, 'Hasan U.');
      expect(sohbet.listing?.id, ilan.listing.id);
      expect((await alici.client.messaging.start(listingId: ilan.listing.id)).id, sohbet.id, reason: 'aynı ilan için tek sohbet');

      final saticiEkrani = containerFor(satici.client);
      saticiEkrani.listen(badgesProvider, (_, _) {});
      saticiEkrani.listen(conversationsProvider(''), (_, _) {});
      await saticiEkrani.read(badgesProvider.future);
      await alici.client.messaging.send(clientId: '6f1d2c3b-4a59-4c1e-9f00-000000000011', conversationId: sohbet.id, body: 'Merhaba, hayvan satılık mı?');
      await eventually(() => saticiEkrani.read(badgesProvider).value?.unreadMessages == 1, reason: 'mesaj rozeti canlı güncellenmedi');
      await eventually(() => saticiEkrani.read(conversationsProvider('')).value?.items.firstOrNull?.unreadCount == 1);

      // Sohbeti açınca okundu olur ve iki ekran birbirini canlı görür.
      saticiEkrani.listen(chatProvider(sohbet.id), (_, _) {});
      final acik = await saticiEkrani.read(chatProvider(sohbet.id).future);
      expect(acik.messages.single.body, 'Merhaba, hayvan satılık mı?');
      expect(acik.messages.single.isMine, isFalse);
      await eventually(() => saticiEkrani.read(badgesProvider).value?.unreadMessages == 0, reason: 'okundu bilgisi işlenmedi');

      final aliciEkrani = containerFor(alici.client);
      aliciEkrani.listen(chatProvider(sohbet.id), (_, _) {});
      await aliciEkrani.read(chatProvider(sohbet.id).future);
      await saticiEkrani.read(chatProvider(sohbet.id).notifier).send('Evet, satılık.');
      expect(saticiEkrani.read(chatProvider(sohbet.id)).value!.messages.last.isSending, isFalse);
      await eventually(() => aliciEkrani.read(chatProvider(sohbet.id)).value!.messages.last.body == 'Evet, satılık.', reason: 'yanıt canlı ulaşmadı');
      expect(saticiEkrani.read(chatProvider(sohbet.id)).value!.messages, hasLength(2), reason: 'gönderilen mesaj iki kez görünmemeli');

      await saticiEkrani.read(chatProvider(sohbet.id).notifier).sendFile(tinyJpeg, name: 'kupe.jpg', extension: 'jpg', contentType: 'image/jpeg');
      final foto = (await alici.client.messaging.messages(sohbet.id)).items.first;
      expect(foto.type, MessageType.image);
      expect(await alici.client.files.signedUrl(FileBucket.chatMedia, foto.attachmentPath!), contains('token='));
      final yabanci = await backend.createUser();
      await expectLater(yabanci.client.files.signedUrl(FileBucket.chatMedia, foto.attachmentPath!), failsWith<NotFoundFailure>());
      await expectLater(yabanci.client.messaging.messages(sohbet.id), failsWith<AppFailure>());

      final mine = (await satici.client.messaging.messages(sohbet.id)).items.firstWhere((m) => m.isMine && m.type == MessageType.text);
      await satici.client.messaging.deleteMessage(mine.id);
      expect((await alici.client.messaging.messages(sohbet.id)).items.firstWhere((m) => m.id == mine.id).deleted, isTrue);

      await expectLater(alici.client.messaging.revealPhone(sohbet.id), failsWith<ValidationFailure>('paylaşmıyor'));
      await satici.client.profiles.setShowPhone(on: true);
      expect(await alici.client.messaging.revealPhone(sohbet.id), contains('505'));
      expect((await alici.client.messaging.conversations(query: 'hasan')).items, hasLength(1));
      expect((await alici.client.messaging.conversations(query: 'olmayan')).items, isEmpty);
      await alici.client.messaging.archive(sohbet.id);
      expect((await alici.client.messaging.conversations()).items, isEmpty);
      expect((await alici.client.messaging.conversations(archived: true)).items, hasLength(1));

      await satici.client.profiles.block(alici.id);
      await expectLater(alici.client.messaging.send(clientId: '6f1d2c3b-4a59-4c1e-9f00-000000000012', conversationId: sohbet.id, body: 'Orada mısın?'), failsWith<AppFailure>());
      expect((await satici.client.messaging.conversation(sohbet.id)).blocked, isTrue);
    });

    test('eski mesajlar sayfa sayfa yüklenir', () async {
      final a = await backend.createUser(fullName: 'Ali Kaya');
      final b = await backend.createUser(fullName: 'Veli Can');
      final sohbet = await a.client.messaging.start(userId: b.id);
      await backend.sql(
        r"insert into public.messages (conversation_id, sender_id, body, created_at) select $1::uuid, $2::uuid, 'Mesaj ' || n, now() - interval '1 hour' + n * interval '1 second' from generate_series(1, 50) n",
        [sohbet.id, a.id],
      );
      final c = containerFor(b.client);
      c.listen(chatProvider(sohbet.id), (_, _) {});
      final ilk = await c.read(chatProvider(sohbet.id).future);
      expect(ilk.messages, hasLength(40));
      expect(ilk.messages.last.body, 'Mesaj 50');
      await c.read(chatProvider(sohbet.id).notifier).loadOlder();
      final hepsi = c.read(chatProvider(sohbet.id)).value!;
      expect(hepsi.messages.map((m) => m.body), [for (var i = 1; i <= 50; i++) 'Mesaj $i']);
      expect(hepsi.older, isNull);
    });

    test('teklif verilir, reddedilir, geri çekilir, kabul edilip tamamlanır', () async {
      final satici = await backend.createUser(fullName: 'Hasan Usta');
      final alici = await backend.createUser(fullName: 'Selin Ay');
      final ilan = await publish(satici, ListingKind.animal, approve: approve, price: 80000);
      final alan = alici.client.messaging;
      final satan = satici.client.messaging;

      final ilk = await alan.offer(listingId: ilan.listing.id, amount: 70000, note: 'Nakit alırım');
      expect(ilk.canWithdraw, isTrue);
      expect(ilk.summary, contains('70.000'));
      final kutu = (await satan.offers()).items.single;
      expect(kutu.offer.canRespond, isTrue);
      expect(kutu.other?.displayName, 'Selin A.');
      expect(kutu.listing?.id, ilan.listing.id);
      expect((await satan.badges()).pendingOffers, 1);
      expect((await satan.respond(ilk.id, accept: false, note: 'Son fiyat 78.000')).status, OfferStatus.rejected);

      final ikinci = await alan.offer(listingId: ilan.listing.id, amount: 75000);
      expect((await alan.withdraw(ikinci.id)).status, OfferStatus.withdrawn);
      final son = await alan.offer(listingId: ilan.listing.id, amount: 78000);
      expect((await satan.respond(son.id, accept: true)).status, OfferStatus.accepted);
      await expectLater(satan.respond(son.id, accept: true), failsWith<ConflictFailure>());
      expect((await satan.close(son.id, completed: true)).status, OfferStatus.completed);
      expect((await alan.offers(box: 'sent')).total, 3);
      expect((await alan.offers(box: 'sent', status: OfferStatus.completed)).total, 1);
      expect((await alan.messages(son.conversationId)).items.where((m) => m.offer != null), isNotEmpty);
      await expectLater(satan.offer(listingId: ilan.listing.id, amount: 100), failsWith<AppFailure>());
    });
  });

  group('Sürü yönetimi', () {
    test('hayvan, işlem, görev, takvim, süt, gelir-gider ve pano', () async {
      final uye = await backend.createUser(fullName: 'Ali Kaya');
      final herd = uye.client.herd;
      final bugun = DateTime.now();
      final gun = DateTime(bugun.year, bugun.month, bugun.day);

      final anne = await herd.saveAnimal({
        'ear_tag': 'TR250000000001', 'name': 'Sarıkız', 'species': 'cattle', 'breed': 'Simental', 'gender': 'female', //
        'birth_date': '2021-03-10', 'group': 'milking', 'status': 'healthy', 'weight_kg': 610, 'daily_milk_liters': 24, //
        'last_vaccine': {'title': 'Şap', 'date': '2026-11-01'},
      });
      expect(anne.displayName, 'Sarıkız');
      expect(anne.group, HerdGroup.milking);
      expect(anne.tag, 'TR25 000000 0001');
      expect(anne.lastVaccineLabel, 'Şap • 01.11.2026');
      final yavru = await herd.saveAnimal({'ear_tag': 'TR250000000002', 'name': 'Boncuk', 'species': 'cattle', 'gender': 'female', 'group': 'calf', 'status': 'healthy', 'mother_id': anne.id});
      await expectLater(herd.saveAnimal({'ear_tag': 'TR250000000002', 'species': 'cattle', 'gender': 'male', 'group': 'calf', 'status': 'healthy'}), failsWith<AppFailure>());
      final guncel = await herd.saveAnimal({'id': yavru.id, 'weight_kg': 90});
      expect(guncel.weightKg, 90);
      expect(guncel.name, 'Boncuk', reason: 'verilmeyen alan silinmemeli');

      expect((await herd.animals()).total, 2);
      expect((await herd.animals(group: HerdGroup.calf)).items.single.name, 'Boncuk');
      expect((await herd.animals(query: 'sarı')).items.single.name, 'Sarıkız');
      expect(await herd.export(), hasLength(2));

      await herd.addEvent(anne.id, HerdEventType.pregnancyCheck, title: 'Gebelik kontrolü', date: gun, note: 'Gebe');
      await herd.addEvent(anne.id, HerdEventType.weighing, title: 'Tartım', weightKg: 620);
      final detay = await herd.animal(yavru.id);
      expect(detay.pedigree['mother']?.name, 'Sarıkız');
      final anneDetay = await herd.animal(anne.id);
      expect(anneDetay.offspringCount, 1);
      expect(anneDetay.animal.weightKg, 620);
      expect(anneDetay.events.map((e) => e.type), containsAll([HerdEventType.pregnancyCheck, HerdEventType.weighing, HerdEventType.vaccination]));
      await herd.deleteEvent(anneDetay.events.firstWhere((e) => e.type == HerdEventType.weighing).id);

      await herd.addTask(HerdEventType.vaccination, title: 'Şap aşısı', dueDate: gun.add(const Duration(days: 2)), group: HerdGroup.milking);
      final pano = await herd.overview();
      expect(pano.animalCount, 2);
      final gorev = pano.tasks.firstWhere((t) => t.title == 'Şap aşısı');
      expect(gorev.daysLeft, 2);
      expect(gorev.targetCount, 1);
      expect(gorev.dueLabel, '2 gün kaldı');
      final ay = await herd.calendar(DateTime(gorev.dueDate.year, gorev.dueDate.month), DateTime(gorev.dueDate.year, gorev.dueDate.month + 1, 0));
      expect(ay.tasks.map((t) => t.id), contains(gorev.id));
      await herd.completeTask(gorev.id);
      expect((await herd.overview()).tasks.where((t) => t.id == gorev.id && !t.isDone), isEmpty);

      await herd.recordMilk(48.5);
      await herd.addFinance(HerdFinanceCategory.milkSale, 12000, note: 'Aralık sütü');
      await herd.addFinance(HerdFinanceCategory.feed, 5000);
      final son = await herd.overview();
      expect(son.milkToday, 48.5);
      expect(son.income, 12000);
      expect(son.expense, 5000);
      expect(son.net, 7000);
      expect(son.months, hasLength(12));
      expect(son.milkDays.single.liters, 48.5, reason: 'yalnızca kayıt girilen günler gelir');
      expect(son.expenseByCategory[HerdFinanceCategory.feed], 5000);
      expect(son.groupCounts[HerdGroup.calf], 1);
      final kayitlar = await herd.finance();
      expect(kayitlar.total, 2);
      await herd.deleteFinance(kayitlar.items.firstWhere((k) => k.category == HerdFinanceCategory.feed).id);
      expect((await herd.overview()).expense, 0);

      await herd.exit(yavru.id, HerdExit.sold, amount: 30000);
      expect((await herd.animals()).total, 1);
      expect((await herd.animals(exited: true)).items.single.exitType, 'sold');
      await herd.deleteAnimal(yavru.id);

      // Sürü başkasına kapalıdır.
      final baska = await backend.createUser();
      await expectLater(baska.client.herd.animal(anne.id), failsWith<NotFoundFailure>());
      expect((await baska.client.herd.overview()).animalCount, 0);
    });

    test('değişiklik sonrası sürü ekranları kendiliğinden yenilenir', () async {
      final uye = await backend.createUser();
      final c = containerFor(uye.client);
      const filtre = (query: '', group: null);
      c.listen(herdAnimalsProvider(filtre), (_, _) {});
      expect((await c.read(herdAnimalsProvider(filtre).future)).total, 0);
      await c.read(herdRevisionProvider.notifier).run((r) => r.saveAnimal({'ear_tag': 'TR250000000009', 'species': 'sheep', 'gender': 'female', 'group': 'other', 'status': 'healthy'}));
      await eventually(() => c.read(herdAnimalsProvider(filtre)).value?.total == 1);
    });
  });
}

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
  final simdi = DateTime.now();
  DateTime gun(int fark) => DateTime(simdi.year, simdi.month, simdi.day + fark);

  group('Hizmetler', () {
    test('kiralama: hesap, talep, kabul edilince takvim dolar', () async {
      final sahip = await backend.createUser(fullName: 'Kemal Er');
      final ciftci = await backend.createUser(fullName: 'Ali Kaya');
      final makine = await publish(sahip, ListingKind.rental, approve: approve);
      final s = ciftci.client.services;

      final hesap = await s.quote(makine.listing.id, gun(5), gun(7));
      expect((hesap.days, hesap.total, hesap.deposit), (3, 13500.0, 10000.0));
      expect(hesap.withOperator, isTrue);
      expect(hesap.available, isTrue);
      expect((await s.quote(makine.listing.id, gun(5), gun(5))).minDaysOk, isFalse);

      final talep = await s.requestRental(makine.listing.id, gun(5), gun(7), note: 'Yonca balyası');
      expect(talep.kind, OfferKind.rental);
      expect(talep.startDate, gun(5));
      await sahip.client.messaging.respond(talep.id, accept: true);
      final dolu = await s.busyDates(makine.listing.id);
      expect((dolu.single.from, dolu.single.to, dolu.single.manual), (gun(5), gun(7), false));
      expect((await s.quote(makine.listing.id, gun(6), gun(8))).available, isFalse);
      await expectLater(s.requestRental(makine.listing.id, gun(6), gun(8)), failsWith<AppFailure>('dolu'));
    });

    test('toplu sipariş, iş başvurusu, nakliye tahmini ve taşıma talebi', () async {
      final bayi = await backend.createUser(fullName: 'Osman Kurt', role: 'dealer');
      final ciftci = await backend.createUser(fullName: 'Ali Kaya');
      final s = ciftci.client.services;
      final yem = await publish(bayi, ListingKind.feed, approve: approve);
      await expectLater(s.requestBulkOrder(yem.listing.id, 2, unit: 'ton'), failsWith<ValidationFailure>('En az sipariş'));
      final siparis = await s.requestBulkOrder(yem.listing.id, 10, unit: 'ton', note: 'Aşkale teslim');
      expect((siparis.kind, siparis.quantity), (OfferKind.bulkOrder, 10.0));

      final is_ = await publish(bayi, ListingKind.job, approve: approve);
      final basvuru = await s.applyToJob(is_.listing.id, note: '5 yıl çobanlık yaptım', experienceYears: 5);
      expect(basvuru.kind, OfferKind.application);
      await expectLater(s.applyToJob(is_.listing.id), failsWith<ConflictFailure>());

      final arac = await publish(bayi, ListingKind.transport, approve: approve);
      final azOrnek = await s.estimateTransport(25, 6);
      expect(azOrnek.distanceKm, inInclusiveRange(700, 1000));
      expect(azOrnek.durationHours, greaterThan(8));
      expect((azOrnek.sampleCount, azOrnek.priceMin), (1, null), reason: 'üçten az ilanla fiyat tahmini gösterilmez');
      for (final km in [38, 46]) {
        await publish(bayi, ListingKind.transport, approve: approve, title: 'Hayvan nakliyesi $km', price: km.toDouble(), details: {'price_per_km': km});
      }
      final tahmin = await s.estimateTransport(25, 6);
      expect(tahmin.priceMin, inInclusiveRange(38 * tahmin.distanceKm - 100, tahmin.priceMax!));
      final tasima = await s.requestTransport(arac.listing.id, from: 25, to: 6, date: gun(3), note: '20 baş düve');
      expect(tasima.kind, OfferKind.transport);
      expect(tasima.summary, contains('Ankara'));
    });

    test('veteriner: çalışma saatleri, randevu ve acil çağrı', () async {
      final hekim = await backend.createUser(fullName: 'Ayşe Demir', role: 'vet');
      final ciftci = await backend.createUser(fullName: 'Ali Kaya', phone: '+905441112233');
      final ilan = await publish(hekim, ListingKind.vet, approve: approve);
      // Acil çağrı yalnızca diploması onaylanmış hekime gider (ekip onayı).
      await backend.sql(r'update public.profiles set vet_verified = true where id = $1::uuid', [hekim.id]);
      expect(await hekim.client.services.myVetHours(), hasLength(7));
      final saatler = await hekim.client.services.saveVetHours({for (var d = 1; d <= 7; d++) d: ['09:00', '11:00']});
      expect(saatler[1], ['09:00', '11:00']);

      final s = ciftci.client.services;
      final yarin = await s.vetSlots(ilan.listing.id, date: gun(1));
      expect(yarin.date, gun(1));
      expect(yarin.slots.map((x) => x.time), ['09:00', '11:00']);
      expect(yarin.slots.first.available, isTrue);
      final randevu = await s.requestAppointment(ilan.listing.id, yarin.slots.first.at, service: 'vaccination', animalCount: 12);
      expect(randevu.kind, OfferKind.appointment);
      await hekim.client.messaging.respond(randevu.id, accept: true);
      expect((await s.vetSlots(ilan.listing.id, date: gun(1))).slots.first.available, isFalse);

      expect((await s.emergencies()).mine, isNull);
      final cagri = await s.callEmergency(place: const PlaceRef(provinceId: 25, provinceName: 'Erzurum'), description: 'Güç doğum, buzağı ters geliyor');
      expect(cagri.isOpen, isTrue);
      expect(cagri.calledCount, 1);
      expect(cagri.vets.single.listing.id, ilan.listing.id);
      expect(cagri.nearest, isEmpty);
      final gelen = (await hekim.client.services.emergencies()).incoming.single;
      expect(gelen.phone, contains('544'));
      expect(gelen.distanceKm, isNotNull);
      final alinan = await hekim.client.services.acceptEmergency(cagri.id);
      expect(alinan.isAccepted, isTrue);
      final benim = (await s.emergencies()).mine!;
      expect(benim.vet?.displayName, 'Ayşe D.');
      expect(benim.conversationId, isNotNull);
      await s.closeEmergency(cagri.id);
      expect((await s.emergencies()).mine?.isOpen ?? false, isFalse);

      // Menzilde hekim yoksa en yakınlar önerilir.
      final uzak = await s.callEmergency(place: const PlaceRef(provinceId: 34, provinceName: 'İstanbul'), description: 'Şiddetli kanama var');
      expect(uzak.calledCount, 0);
      expect(uzak.nearest.first.distanceKm, greaterThan(500));
    });
  });

  group('Güven', () {
    test('emanet lisans gelene dek kapalıdır; uyuşmazlık açılır, yazışılır, sonuçlanır', () async {
      final satici = await backend.createUser(fullName: 'Hasan Usta');
      final alici = await backend.createUser(fullName: 'Selin Ay');
      final ekip = await backend.createUser(fullName: 'Ekip Kişisi');
      await backend.makeStaff(ekip.id, role: 'moderator');
      final ilan = await publish(satici, ListingKind.animal, approve: approve);
      final teklif = await alici.client.messaging.offer(listingId: ilan.listing.id, amount: 80000);
      await satici.client.messaging.respond(teklif.id, accept: true);

      final t = alici.client.trust;
      await expectLater(t.startEscrow(teklif.id), failsWith<ValidationFailure>('lisanslı ödeme kuruluşu'));
      expect(await t.escrows(), isEmpty);

      final kanit = await t.uploadEvidence(tinyJpeg, extension: 'jpg', contentType: 'image/jpeg');
      final kayit = await t.openDispute(listingRef: '${ilan.listing.publicNo}', reason: DisputeReason.healthIssue, description: 'Hayvan teslimde hastaydı, rapor ekte.', attachmentPaths: [kanit]);
      expect(kayit.isMine, isTrue);
      expect(kayit.other?.displayName, 'Hasan U.');
      expect((await t.dispute(kayit.id)).attachmentPaths, [kanit]);
      expect((await t.disputes()).single.listingTitle, ilan.listing.title);
      await satici.client.trust.replyDispute(kayit.id, 'Teslimde sağlıklıydı.');
      final acik = await t.dispute(kayit.id);
      expect(acik.messages.single.body, 'Teslimde sağlıklıydı.');
      expect(acik.messages.single.author, 'Hasan U.');
      expect((await ekip.client.admin.disputes()).items.single.id, kayit.id);
      expect(await ekip.client.files.signedUrl(FileBucket.escrowDocs, kanit), contains('token='));
      await ekip.client.trust.replyDispute(kayit.id, 'İki tarafı da dinledik.');
      await ekip.client.trust.closeDispute(kayit.id, resolution: 'Masraflar paylaşılacak.');
      final son = await t.dispute(kayit.id);
      expect(son.status.isOpen, isFalse);
      expect(son.resolution, 'Masraflar paylaşılacak.');
      expect(son.messages.any((m) => m.isStaff), isTrue);
    });
  });

  group('İçerik', () {
    test('finansman, piyasa, eğitim ve destek', () async {
      final uye = await backend.createUser(fullName: 'Ali Kaya');
      final ekip = await backend.createUser(fullName: 'Ekip Kişisi');
      await backend.makeStaff(ekip.id);
      final ziyaretci = backend.anonClient();

      final icerik = await ziyaretci.finance.content();
      expect(icerik.grants, isNotEmpty);
      expect(icerik.insurance.first.title, isNotEmpty);
      final hesap = await uye.client.finance.save('loan', input: {'amount': 100000, 'months': 12}, result: {'monthly': 9500}, title: 'Traktör kredisi');
      expect((await uye.client.finance.calculations('loan')).single.inputOf('amount'), 100000);
      await uye.client.finance.delete(hesap.id);
      expect(await uye.client.finance.calculations('loan'), isEmpty);

      final once = await ziyaretci.market.overview();
      expect(once.products, isNotEmpty);
      final urun = once.products.first;
      await expectLater(uye.client.market.savePrices(source: 'Borsa', products: {urun.slug: 1}), failsWith<ForbiddenFailure>());
      await ekip.client.market.savePrices(source: 'Erzurum Ticaret Borsası', products: {urun.slug: 512.5}, regions: [const RegionalPrice(region: Region.doguAnadolu, beef: 500, lamb: 560)]);
      final sonra = await ziyaretci.market.overview();
      final fiyatli = sonra.products.firstWhere((p) => p.slug == urun.slug);
      expect((fiyatli.price, fiyatli.source, fiyatli.fromListings), (512.5, 'Erzurum Ticaret Borsası', false));
      expect(sonra.regions.firstWhere((r) => r.region == Region.doguAnadolu).lamb, 560);
      expect(sonra.updatedAt, isNotNull);

      final kurslar = await uye.client.education.courses();
      expect(kurslar, hasLength(6));
      final kurs = await uye.client.education.course(kurslar.first.slug);
      expect(kurs.lessons.first.body, isNotEmpty);
      await uye.client.education.enroll(kurs.id, on: true);
      await uye.client.education.setLessonDone(kurs.lessons.first.id, done: true);
      final ilerleme = await uye.client.education.course(kurs.slug);
      expect((ilerleme.enrolled, ilerleme.doneCount), (true, 1));
      expect(await ziyaretci.education.webinars(), isEmpty, reason: 'uydurma webinar olmamalı');
      await ekip.client.admin.saveContent('webinars', {'title': 'Kışa hazırlık', 'host': 'Vet. Hek. Ayşe Demir', 'starts_at': gun(10).toUtc().toIso8601String(), 'minutes': 45, 'join_url': 'https://ornek.test/yayin'});
      final web = (await uye.client.education.webinars()).single;
      expect(web.registered, isFalse);
      await uye.client.education.registerWebinar(web.id, on: true);
      expect((await uye.client.education.webinars()).single.registered, isTrue);

      final soru = await uye.client.education.ask(QuestionTopic.vet, 'Buzağıda ishal için ilk ne yapmalıyım?');
      final hekim = await backend.createUser(fullName: 'Ayşe Demir', role: 'vet');
      final yanitli = await hekim.client.education.answer(soru.id, 'Önce sıvı kaybını karşılayın ve hekiminizi arayın.');
      expect(yanitli.answers.single.author?.displayName, 'Ayşe D.');
      expect((await ziyaretci.education.questions()).items.single.answerCount, 1);
      expect((await uye.client.education.question(soru.id)).isMine, isTrue);
      await uye.client.education.deleteQuestion(soru.id);

      final ayarlar = await ziyaretci.support.appConfig();
      expect(ayarlar.escrowEnabled, isFalse);
      expect(await ziyaretci.support.faqs(), hasLength(5));
      await expectLater(ziyaretci.support.create(topic: TicketTopic.other, body: 'İletişimsiz talep'), failsWith<AppFailure>());
      final misafir = await ziyaretci.support.create(topic: TicketTopic.other, body: 'Üye olamıyorum, yardım eder misiniz?', contactName: 'Can', contact: 'can@ornek.test');
      expect(misafir.publicNo, greaterThan(0));
      final talep = await uye.client.support.create(topic: TicketTopic.listing, body: 'İlanım neden onay bekliyor?');
      expect((await uye.client.support.tickets()).single.id, talep.id);
      final acik = await ekip.client.admin.tickets();
      expect(acik.total, 2);
      await ekip.client.support.reply(talep.id, 'İnceledik, yayına aldık.');
      final yanit = await uye.client.support.ticket(talep.id);
      expect(yanit.status, TicketStatus.answered);
      expect(yanit.messages.last.isStaff, isTrue);
      await uye.client.support.close(talep.id);
      expect((await uye.client.support.ticket(talep.id)).status, TicketStatus.closed);
    });
  });

  group('Kurum', () {
    test('kurum açılır, davet kabul edilir, rol değişir, tablo yüklenir', () async {
      final sahip = await backend.createUser(fullName: 'Kemal Er', role: 'enterprise');
      final calisan = await backend.createUser(fullName: 'Veli Can', email: 'veli@ornek.test');
      final o = sahip.client.organization;
      expect(await o.mine(), isNull);
      await o.save(name: 'Er Tarım Kooperatifi', type: OrganizationType.cooperative, place: const PlaceRef(provinceId: 25, provinceName: 'Erzurum'));
      final panel = (await o.mine())!;
      expect((panel.name, panel.myRole, panel.members.single.isMe), ('Er Tarım Kooperatifi', OrgRole.owner, true));
      expect((await sahip.client.profiles.myAccount()).organizationRole, OrgRole.owner);

      final davet = await o.invite(email: 'veli@ornek.test', role: OrgRole.editor, name: 'Veli');
      expect(davet.routePath, '/kurumsal?davet=${davet.token}');
      final ozet = await calisan.client.organization.invitePreview(davet.token);
      expect((ozet.organizationName, ozet.role), ('Er Tarım Kooperatifi', OrgRole.editor));
      await calisan.client.organization.respondInvite(davet.token, accept: true);
      expect((await o.mine())!.members, hasLength(2));
      await o.setRole(calisan.id, OrgRole.viewer);
      await expectLater(calisan.client.organization.import(fileName: 'x.csv', rows: [{'title': 'a'}]), failsWith<ForbiddenFailure>());
      await o.setRole(calisan.id, OrgRole.editor);

      final ilerleme = <int>[];
      final is_ = await calisan.client.organization.import(
        fileName: 'suru.xlsx',
        rows: [
          for (var i = 0; i < 130; i++) {'row': i + 2, 'title': 'Simental dana numara $i', 'province': 'Erzurum', 'price': 60000 + i, 'description': 'Toplu yükleme satırı'},
          {'row': 132, 'title': 'Yanlış ilde ilan', 'province': 'Olmayanil', 'price': 1000},
        ],
        onProgress: ilerleme.add,
      );
      expect((is_.importedCount, is_.failedCount, is_.done), (130, 1, true));
      expect(is_.errors.single.message, contains('İl bulunamadı'));
      expect(ilerleme, [100, 131]);
      expect((await o.mine())!.imports.single.fileName, 'suru.xlsx');

      final iptal = await o.invite(email: 'baska@ornek.test', role: OrgRole.viewer);
      await o.cancelInvite(iptal.id);
      await expectLater(calisan.client.organization.invitePreview(iptal.token), failsWith<NotFoundFailure>());
      await o.removeMember(calisan.id);
      expect((await o.mine())!.members, hasLength(1));
    });

    test('kurum devredilir ve kapatılır; ilanlar üyelerde kalır', () async {
      final eski = await backend.createUser(fullName: 'Kemal Er', role: 'enterprise');
      final yeni = await backend.createUser(fullName: 'Veli Can', email: 'yeni.sahip@ornek.test');
      final o = eski.client.organization;
      await o.save(name: 'Er Besi', type: OrganizationType.farm, place: const PlaceRef(provinceId: 25, provinceName: 'Erzurum'));
      await yeni.client.organization.respondInvite((await o.invite(email: 'yeni.sahip@ornek.test', role: OrgRole.admin)).token, accept: true);
      final ilan = await publish(yeni, ListingKind.animal, approve: approve);

      // Ekibi olan kurumun sahibi hesabını kapatamaz.
      await expectLater(eski.client.profiles.deleteAccount(), failsWith<ValidationFailure>('devret'));
      await expectLater(yeni.client.organization.close(), failsWith<ForbiddenFailure>());
      await o.transfer(yeni.id);
      expect((await o.mine())!.myRole, OrgRole.admin);
      expect((await yeni.client.organization.mine())!.myRole, OrgRole.owner);

      await yeni.client.organization.close();
      expect(await o.mine(), isNull);
      expect(await yeni.client.organization.mine(), isNull);
      expect((await yeni.client.listings.detail(ilan.listing.slug)).listing.status, ListingStatus.active);
      await eski.client.profiles.deleteAccount();
    });
  });

  group('Ana sayfa ve yönetim', () {
    test('özetler ziyaretçide boş, üyede dolu gelir', () async {
      final ziyaretci = containerFor(backend.anonClient());
      expect((await ziyaretci.read(dashboardProvider.future)).conversations, isEmpty);
      expect(await ziyaretci.read(accountProvider.future), isNull);
      expect(await ziyaretci.read(featuredListingsProvider.future), isA<List<Listing>>());

      final uye = await backend.createUser(fullName: 'Ali Kaya');
      await publish(uye, ListingKind.animal, approve: approve);
      final alici = await backend.createUser(fullName: 'Selin Ay');
      final ilan = (await uye.client.listings.mine()).items.single.listing;
      await alici.client.messaging.offer(listingId: ilan.id, amount: 70000);
      final c = containerFor(uye.client);
      final ana = await c.read(dashboardProvider.future);
      expect((ana.offersToday, ana.pendingOffers), (1, 1));
      expect(ana.conversations.single.other?.displayName, 'Selin A.');
      final sayilar = await c.read(profileStatsProvider.future);
      expect((sayilar.liveListings, sayilar.pendingOffers), (1, 1));
    });

    test('panel, sağlık, onay kuyruğu, üyeler, ayarlar ve içerik', () async {
      final uye = await backend.createUser(fullName: 'Zeki Alasya', email: 'zeki@ornek.test');
      final yonetici = await backend.createUser(fullName: 'Yönetici Kişi');
      await backend.makeStaff(yonetici.id);
      final a = yonetici.client.admin;
      await expectLater(uye.client.admin.overview(), failsWith<ForbiddenFailure>());

      final ilan = await uye.client.listings.create(listingBody(ListingKind.animal, title: 'Kapora gönderene ayrılır çok ucuz', price: 500));
      expect(ilan.listing.status, ListingStatus.pending);
      final kuyruk = await a.listingQueue();
      final sira = kuyruk.items.firstWhere((d) => d.listing.id == ilan.listing.id);
      expect(sira.riskScore, greaterThan(20));
      expect(sira.riskReasons, isNotEmpty);
      await yonetici.client.listings.setStatus(ilan.listing.id, ListingStatus.rejected, reason: 'Kapora istenemez.');
      final mine = (await uye.client.listings.mine()).items.single;
      expect((mine.listing.status, mine.rejectReason), (ListingStatus.rejected, 'Kapora istenemez.'));

      final ozet = await a.overview();
      expect(ozet.isAdmin, isTrue);
      expect(ozet.memberCount, greaterThan(1));
      expect(ozet.dailyListings, hasLength(14));
      final saglik = await a.health();
      expect(saglik.databaseMb, greaterThan(1));
      expect(saglik.maxConnections, greaterThan(0));

      final bulunan = (await a.users(query: 'zeki@ornek.test')).items.single;
      expect(bulunan.fullName, 'Zeki Alasya');
      await a.setSuspended(uye.id, suspended: true, reason: 'Kural ihlali');
      expect((await a.users(query: 'zeki@ornek.test')).items.single.isSuspended, isTrue);
      await expectLater(uye.client.listings.create(listingBody(ListingKind.animal)), failsWith<AppFailure>());
      await a.setSuspended(uye.id, suspended: false);
      await a.setStaff(uye.id, 'moderator');
      expect((await uye.client.profiles.myAccount()).isStaff, isTrue);
      await a.setStaff(uye.id, null);

      final ayar = (await a.settings()).firstWhere((s) => s.key == 'support_email');
      expect(ayar.description, isNotEmpty);
      await a.setSetting('support_email', 'destek@ornek.test');
      expect((await uye.client.support.appConfig()).supportEmail, 'destek@ornek.test');

      final sorular = await a.content('faqs', orderBy: 'sort_order');
      expect(sorular, hasLength(5));
      await a.saveContent('faqs', {'question': 'Deneme sorusu mu?', 'answer': 'Evet, deneme.', 'sort_order': 99});
      final eklenen = (await a.content('faqs', orderBy: 'sort_order')).last;
      await a.saveContent('faqs', {'id': eklenen['id'], 'answer': 'Güncellendi, tamam.'});
      expect((await uye.client.support.faqs()).last.answer, 'Güncellendi, tamam.');
      await a.deleteContent('faqs', eklenen['id'] as String);
      expect(await uye.client.support.faqs(), hasLength(5));
      await expectLater(uye.client.admin.saveContent('faqs', {'question': 'Sızma denemesi?', 'answer': 'Olmamalı.'}), failsWith<AppFailure>());
    });
  });
}

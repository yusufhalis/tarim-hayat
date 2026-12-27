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
  BackendConfig config() => BackendConfig(url: backend.url, key: backend.anonKey);

  group('Üyelik', () {
    test('kayıt bilgileri profile işlenir, giriş ve çıkış çalışır', () async {
      final client = backend.anonClient();
      final auth = AuthRepository(client, config());
      final options = await auth.options();
      expect(options, (phone: true, email: true, signupOpen: true, emailAutoConfirm: true));

      const form = SignUpForm(
        fullName: 'Mehmet Yılmaz',
        role: UserRole.vet,
        email: 'mehmet@ornek.test',
        phone: '+905321112233',
        password: 'Guclu1234',
        place: PlaceRef(provinceId: 25, provinceName: 'Erzurum'),
        kvkkConsent: true,
        marketingConsent: true,
      );
      expect(await auth.signUpWithEmail(form), isTrue);
      final me = await client.profiles.myAccount();
      expect(me.account.fullName, 'Mehmet Yılmaz');
      expect((me.name, me.displayName), ('Mehmet Yılmaz', 'Mehmet Y.'));
      expect(me.firstName, 'Mehmet');
      expect(me.profile.summary.role, UserRole.vet);
      expect(me.place?.provinceName, 'Erzurum');
      expect(me.account.phone, '+905321112233');
      expect(me.account.marketingConsent, isTrue);
      expect(me.account.kvkkConsentAt, isNotNull);
      expect(me.badges.phone, isFalse, reason: 'elle yazılan telefon doğrulanmış sayılmaz');
      expect(me.isStaff, isFalse);

      await auth.signOut();
      await expectLater(client.profiles.myAccount(), failsWith<UnauthorizedFailure>());
      await expectLater(auth.signInWithPassword('mehmet@ornek.test', 'yanlis'), failsWith<ValidationFailure>('E-posta ya da şifre hatalı'));
      await auth.signInWithPassword(' Mehmet@ornek.test ', 'Guclu1234');
      expect((await client.profiles.myAccount()).name, 'Mehmet Yılmaz');
      await expectLater(auth.signUpWithEmail(form), failsWith<ConflictFailure>('hesap var'));

      await auth.changePassword('Yeni12345');
      await auth.signOut();
      await auth.signInWithPassword('mehmet@ornek.test', 'Yeni12345');
    });

    test('e-posta onayı ve şifre yenileme bağlantıları', () async {
      final strict = await LocalBackend.start(emailAutoConfirm: false);
      addTearDown(strict.dispose);
      final auth = AuthRepository(strict.anonClient(), BackendConfig(url: strict.url, key: strict.anonKey));
      const mail = 'zeynep@ornek.test';
      expect(await auth.signUpWithEmail(const SignUpForm(fullName: 'Zeynep Arslan', role: UserRole.producer, email: mail, password: 'Guclu1234', kvkkConsent: true)), isFalse);
      expect(strict.mails.single.type, 'signup');

      // Onaysız hesapla giriş: yeni bağlantı gider.
      await expectLater(auth.signInWithPassword(mail, 'Guclu1234'), failsWith<ValidationFailure>('yeni bir onay bağlantısı'));
      expect(strict.mails, hasLength(2));
      final code = strict.mails.last.tokenHash;
      await auth.verifyEmailLink(code);
      await auth.signOut();
      await expectLater(auth.verifyEmailLink(code), failsWith<ValidationFailure>(), reason: 'bağlantı bir kez kullanılır');
      await auth.signInWithPassword(mail, 'Guclu1234');
      await auth.signOut();

      await auth.sendPasswordReset('kayitsiz@ornek.test');
      await auth.sendPasswordReset(mail);
      expect((strict.mails.last.email, strict.mails.last.type), (mail, 'recovery'));
      await auth.verifyEmailLink(strict.mails.last.tokenHash, recovery: true);
      await auth.changePassword('Yepyeni123');
      await auth.signOut();
      await auth.signInWithPassword(mail, 'Yepyeni123');
    });

    test('telefonla kayıt, SMS kodu ve doğrulanmış telefon', () async {
      final client = backend.anonClient();
      final auth = AuthRepository(client, config());
      await expectLater(auth.sendLoginCode('+905550001122'), failsWith<NotFoundFailure>());
      await auth.signUpWithPhone(const SignUpForm(fullName: 'Ayşe Demir', role: UserRole.producer, phone: '+905550001122', kvkkConsent: true));
      await expectLater(auth.verifyCode('+905550001122', '000000'), failsWith<ValidationFailure>('Kod hatalı'));
      await auth.verifyCode('+905550001122', LocalBackend.smsCode);
      final me = await client.profiles.myAccount();
      expect(me.badges.phone, isTrue);
      expect(me.account.phone, '+905550001122');
      await auth.signOut();
      await auth.sendLoginCode('+905550001122');
      await auth.verifyCode('+905550001122', LocalBackend.smsCode);
    });
  });

  group('Profil', () {
    test('bilgiler, ayarlar, fotoğraf, engelleme, tercihler', () async {
      final ali = await backend.createUser(fullName: 'Ali Kaya', phone: '+905441112233');
      final veli = await backend.createUser(fullName: 'Veli Can');
      final repo = ali.client.profiles;

      final updated = await repo.update(fullName: 'Ali Kayalı', bio: 'Süt sığırcılığı', role: UserRole.vet, place: const PlaceRef(provinceId: 6, provinceName: 'Ankara'));
      expect(updated.displayName, 'Ali K.');
      expect(updated.profile.bio, 'Süt sığırcılığı');
      expect(updated.place?.provinceName, 'Ankara');
      expect(updated.account.phone, '+905441112233');

      final muted = await repo.setNotification(NotificationTopic.campaigns, on: false);
      expect(muted.account.mutedTopics, contains(NotificationTopic.campaigns));
      expect((await repo.setNotification(NotificationTopic.campaigns, on: true)).account.mutedTopics, isNot(contains(NotificationTopic.campaigns)));
      expect((await repo.setShowPhone(on: false)).account.showPhoneOnListings, isFalse);

      final withPhoto = await repo.setAvatar(tinyJpeg);
      final path = withPhoto.profile.summary.avatarPath!;
      expect(path, startsWith('${ali.id}/'));
      expect(ali.client.files.publicUrl(FileBucket.avatars, path), startsWith(backend.url));

      final public = await veli.client.profiles.publicProfile(ali.id);
      expect(public.summary.displayName, 'Ali K.');
      expect(public.bio, 'Süt sığırcılığı');

      await repo.block(veli.id);
      expect((await repo.blockedUsers()).single.id, veli.id);
      await repo.block(veli.id, blocked: false);
      expect(await repo.blockedUsers(), isEmpty);

      await repo.setPref('kontrol_listesi', {'belge': true});
      expect(await repo.prefs(), {'kontrol_listesi': {'belge': true}});
      await repo.setPref('kontrol_listesi', null);
      expect(await repo.prefs(), isEmpty);
      await repo.touch();
    });

    test('kimlik doğrulama başvurusu personelce onaylanır', () async {
      final uye = await backend.createUser(fullName: 'Fatma Ak');
      final yonetici = await backend.createUser(fullName: 'Ekip Üyesi');
      await backend.makeStaff(yonetici.id);

      await uye.client.profiles.submitVerification(VerificationType.identity, tinyJpeg, extension: 'jpg', contentType: 'image/jpeg');
      final states = await uye.client.profiles.verifications();
      expect(states.firstWhere((s) => s.type == VerificationType.identity).status, VerificationStatus.pending);

      final request = (await yonetici.client.admin.verifications()).items.single;
      expect(request.fullName, 'Fatma Ak');
      final url = await yonetici.client.files.signedUrl(FileBucket.verificationDocs, request.documentPath);
      expect(url, contains('token='));
      // Başka bir üye belgeyi açamaz.
      final baska = await backend.createUser();
      await expectLater(baska.client.files.signedUrl(FileBucket.verificationDocs, request.documentPath), failsWith<NotFoundFailure>());
      await expectLater(baska.client.admin.verifications(), failsWith<ForbiddenFailure>());

      // Bekleyen belge silinemez; inceleme bitince üye silebilir, rozeti kalır.
      Future<VerificationEntry> kimlik() async => (await uye.client.profiles.verifications()).firstWhere((s) => s.type == VerificationType.identity);
      expect((await kimlik()).documentPath, isNull);
      await yonetici.client.admin.reviewVerification(request.id, approve: true);
      expect((await uye.client.profiles.myAccount()).badges.identity, isTrue);
      expect((await kimlik()).documentPath, request.documentPath);
      await uye.client.profiles.deleteVerificationDocument(VerificationType.identity, request.documentPath);
      expect((await kimlik()).documentPath, isNull);
      expect((await kimlik()).status, VerificationStatus.approved);
      expect(await backend.sql(r'select 1 from storage.objects where name = $1', [request.documentPath]), isEmpty);
    });

    test('hesap kapatınca dosyalar silinir ve oturum kapanır', () async {
      final uye = await backend.createUser(fullName: 'Silinecek Üye');
      await uye.client.profiles.setAvatar(tinyJpeg);
      await uye.client.profiles.deleteAccount();
      expect(uye.client.auth.currentSession, isNull);
      expect(await backend.sql(r'select 1 from storage.objects where owner_id = $1', [uye.id]), isEmpty);
      final public = await backend.anonClient().profiles.publicProfile(uye.id).then((p) => p.summary.displayName, onError: (Object _) => 'yok');
      expect(public, isNot(contains('Silinecek')));
    });
  });

  group('Konum', () {
    test('ilçeler alfabetik gelir, en yakın yer bulunur', () async {
      final repo = LocationRepository(backend.anonClient());
      final districts = await repo.districts(25);
      expect(districts.length, greaterThan(15));
      expect(districts.map((d) => d.name), contains('Oltu'));
      final near = await repo.nearest(const GeoPoint(40.55, 41.99));
      expect(near?.label, 'Erzurum / Oltu');
    });
  });

  group('İlan', () {
    test('her tür verilir, bulunur ve kartta doğru görünür', () async {
      final satici = await backend.createUser(fullName: 'Hasan Usta', phone: '+905051112233');
      final ziyaretci = backend.anonClient();
      final ilanlar = <ListingKind, ListingDetail>{};
      for (final kind in ListingKind.values) {
        ilanlar[kind] = await publish(satici, kind, approve: approve);
      }
      for (final MapEntry(key: kind, value: d) in ilanlar.entries) {
        final page = await ziyaretci.listings.search(ListingQuery(kinds: [kind]));
        final card = page.items.singleWhere((l) => l.id == d.listing.id);
        expect(card.kind, kind);
        expect(card.slug, isNotEmpty);
        expect(card.location, 'Erzurum');
        expect(card.seller?.displayName, 'Hasan U.');
        final detail = await ziyaretci.listings.detail(card.slug);
        expect(detail.description, contains('Bütünleşme'));
        expect(detail.isOwner, isFalse);
        expect(await ziyaretci.listings.facets(kind), isNotEmpty);
      }

      Future<Listing> kart(ListingKind k) async => (await ziyaretci.listings.detail(ilanlar[k]!.listing.slug)).listing;
      final animal = await kart(ListingKind.animal);
      expect(animal.priceLabel, '85.000 TL');
      expect(animal.specs.summary, containsAll(['1,5 yaşında', '420 kg']));
      expect(animal.specs.attributes['Irk'], 'Simental');
      expect((await kart(ListingKind.rental)).priceLabel, 'Günlük 4.500 TL');
      expect((await kart(ListingKind.feed)).priceLabel, contains('/ ton'));
      expect((await kart(ListingKind.transport)).specs.routeLabel, contains('Ankara'));

      final foto = await satici.client.listings.revealPhone(animal.id);
      expect(foto, contains('505'));
      final owner = await satici.client.listings.detail(animal.slug);
      expect(owner.isOwner, isTrue);
      expect(owner.canEdit, isTrue);
    });

    test('arama süzgeçleri, sıralama, yanlış yazım ve harita', () async {
      final satici = await backend.createUser(fullName: 'Kemal Er');
      final ucuz = await publish(satici, ListingKind.animal, approve: approve, title: 'Montofon süt ineği ucuz', price: 60000, province: 6, details: {'breed': 'Montofon', 'purposes': ['dairy'], 'daily_milk_liters': 24});
      await publish(satici, ListingKind.animal, approve: approve, title: 'Montofon süt ineği kaliteli', price: 140000, province: 6, details: {'breed': 'Montofon', 'purposes': ['dairy'], 'daily_milk_liters': 32});
      final repo = backend.anonClient().listings;

      const base = ListingQuery(kinds: [ListingKind.animal], filters: {'province_id': 6});
      expect((await repo.search(base)).total, 2);
      final asc = await repo.search(const ListingQuery(kinds: [ListingKind.animal], sort: ListingSort.priceAsc, filters: {'province_id': 6}));
      expect(asc.items.first.price, 60000);
      expect((await repo.search(const ListingQuery(kinds: [ListingKind.animal], filters: {'province_id': 6, 'max_price': 100000}))).total, 1);
      expect((await repo.search(const ListingQuery(text: 'montofon'))).total, greaterThanOrEqualTo(2));
      final typo = await repo.search(const ListingQuery(text: 'montafon'));
      expect(typo.items, isNotEmpty, reason: 'tek harf yanlış yazım da sonuç bulmalı');
      expect(await repo.map(base), hasLength(2));
      expect((await repo.map(base)).first.point, isNotNull);
      expect((await repo.byRefs([ucuz.listing.id])).single.id, ucuz.listing.id);
      expect(await repo.similar(ucuz.listing.id), isNotEmpty);
      expect(await repo.breeds(), isNotEmpty);
      expect(await repo.machineryBrands(), contains('New Holland'));
      expect((await repo.bySeller(satici.id)).total, 2);
      await repo.trackView(ucuz.listing.id);
    });

    test('fotoğraf, güncelleme, durum değişikliği ve silme', () async {
      final satici = await backend.createUser(fullName: 'Zeynep Taş', phone: '+905061112233');
      final repo = satici.client.listings;
      final photo = await repo.uploadPhoto(full: tinyJpeg, thumb: tinyJpeg, width: 1600, height: 1200);
      final body = {...listingBody(ListingKind.animal), 'photos': [photo], 'client_id': '6f1d2c3b-4a59-4c1e-9f00-000000000001'};
      final first = await repo.create(body);
      final again = await repo.create(body);
      expect(again.listing.id, first.listing.id, reason: 'aynı client_id ikinci ilan açmaz');
      expect(first.photos.single.width, 1600);
      expect(first.listing.coverPath, photo['path']);
      expect(thumbPath(first.listing.coverPath!), endsWith('_k.jpg'));

      await approve(first.listing.id);
      final updated = await repo.update(first.listing.id, {'price': 90000, 'title': 'Sağlıklı Simental düve — güncel'});
      expect(updated.listing.price, 90000);
      final mine = await repo.mine();
      expect(mine.items.single.listing.id, first.listing.id);
      expect((await repo.setStatus(first.listing.id, ListingStatus.sold)).listing.status, ListingStatus.sold);
      expect((await repo.mine(box: 'closed')).total, 1);
      await repo.delete(first.listing.id);
      expect((await repo.mine()).total, 0);
      await expectLater(repo.detail(first.listing.slug), failsWith<NotFoundFailure>());
      await expectLater(repo.create({...listingBody(ListingKind.animal), 'title': 'x'}), failsWith<ValidationFailure>());
      await expectLater(backend.anonClient().listings.create(listingBody(ListingKind.animal)), failsWith<AppFailure>());
    });

    test('yem karşılaştırması kilogram fiyatına göre sıralanır', () async {
      final rows = await backend.anonClient().listings.feedPrices();
      expect(rows, isNotEmpty);
      expect(rows.first.pricePerKg, greaterThan(0));
      expect(rows.first.feedType, 'Süt Yemi');
    });
  });

  group('Etkileşim', () {
    test('favori, kayıtlı arama, değerlendirme, şikâyet, bildirim', () async {
      final satici = await backend.createUser(fullName: 'Osman Kurt');
      final alici = await backend.createUser(fullName: 'Selin Ay');
      final ekip = await backend.createUser(fullName: 'Ekip Kişisi');
      await backend.makeStaff(ekip.id, role: 'moderator');
      final d = await publish(satici, ListingKind.feed, approve: approve, title: 'Yonca balyası birinci biçim', price: 6500, details: {'feed_type': 'alfalfa'});
      final repo = alici.client.engagement;

      await repo.setFavorite(d.listing.id, on: true);
      expect(await repo.favoriteIds(), {d.listing.id});
      expect((await repo.favorites()).items.single.title, 'Yonca balyası birinci biçim');
      expect(await repo.mergeFavorites({d.listing.id}), {d.listing.id});
      await repo.setFavorite(d.listing.id, on: false);
      expect(await repo.favoriteIds(), isEmpty);

      await repo.saveSearch(name: 'Yonca', query: const ListingQuery(text: 'yonca', kinds: [ListingKind.feed]), route: '/yem-ve-urunler?q=yonca');
      final saved = (await repo.savedSearches()).single;
      expect(saved.route, '/yem-ve-urunler?q=yonca');
      await repo.deleteSavedSearch(saved.id);
      expect(await repo.savedSearches(), isEmpty);

      await alici.client.listings.trackView(d.listing.id);
      expect((await repo.recent()).single.id, d.listing.id);

      // Değerlendirme için gerçek bir görüşme gerekir.
      await expectLater(repo.review(userId: satici.id, rating: 5), failsWith<AppFailure>());
      final offer = await alici.client.messaging.offer(listingId: d.listing.id, amount: 6000);
      await satici.client.messaging.respond(offer.id, accept: true);
      await repo.review(userId: satici.id, listingId: d.listing.id, rating: 5, comment: 'Söz verdiği gibi, temiz ürün.');
      final reviews = await backend.anonClient().engagement.reviews(satici.id);
      expect(reviews.items.single.rating, 5);
      expect(reviews.items.single.reviewer?.displayName, 'Selin A.');
      await satici.client.engagement.replyReview(reviews.items.single.id, 'Teşekkürler.');
      expect((await repo.reviews(satici.id)).items.single.reply, 'Teşekkürler.');
      expect((await alici.client.profiles.publicProfile(satici.id)).summary.ratingAvg, 5);

      await repo.report(target: 'listing', id: d.listing.id, reason: ReportReason.wrongInfo, detail: 'Fotoğraf başka ilandan.');
      final report = (await ekip.client.admin.reports()).items.single;
      expect(report.targetTitle, 'Yonca balyası birinci biçim');
      expect(report.targetRoute, startsWith('/ilan/'));
      expect(report.reporter?.displayName, 'Selin A.');
      await ekip.client.admin.resolveReport(report.id, 'dismiss', note: 'İncelendi.');
      expect((await ekip.client.admin.reports()).items, isEmpty);

      final notes = await satici.client.engagement.notifications();
      expect(notes.items, isNotEmpty);
      expect(notes.items.first.isUnread, isTrue);
      await satici.client.engagement.markNotificationsRead();
      expect((await satici.client.engagement.notifications()).items.every((n) => !n.isUnread), isTrue);
    });

    test('ziyaretçi favorileri girişte hesaba eklenir', () async {
      final uye = await backend.createUser(fullName: 'Can Yurt');
      final ilan = await publish(uye, ListingKind.other, approve: approve);
      final guest = MemoryGuestFavorites({ilan.listing.id});
      final c = containerFor(uye.client, guest: guest);
      expect(c.read(favoritesProvider), {ilan.listing.id});
      await eventually(() => guest.ids.isEmpty, reason: 'ziyaretçi favorileri hesaba geçmedi');
      expect(await uye.client.engagement.favoriteIds(), {ilan.listing.id});
      await c.read(favoritesProvider.notifier).toggle(ilan.listing.id);
      expect(c.read(favoritesProvider), isEmpty);
      expect(await uye.client.engagement.favoriteIds(), isEmpty);
    });
  });
}

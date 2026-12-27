// Gerçek depolar, ağa çıkmayan istemciyle: sunucuya giden gövde ve gelen yanıtın okunması.
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Sunucunun her zaman gönderdiği alanlar; gerisi eksik ya da null olabilir.
const _card = {'id': 'i1', 'slug': 'duve-1', 'kind': 'animal', 'title': 'Düve', 'created_at': '2026-12-20T10:00:00+00:00'};
const _member = {'id': 'u1', 'display_name': 'Ayşe', 'member_since': '2025-01-01T00:00:00+00:00'};

void main() {
  late FakeTransport t;
  setUp(() => t = FakeTransport());

  group('yanıtı okuma', () {
    ListingRepository listings() => ListingRepository(t.client, t.files);

    test('ilan: yalnızca zorunlu alanlarla', () async {
      t.replies['get_listing'] = _card;
      final d = await listings().detail('duve-1');
      final l = d.listing;
      expect((l.kind, l.status, l.priceUnit, l.price, l.place, l.point, l.seller), (ListingKind.animal, ListingStatus.active, PriceUnit.total, null, null, null, null));
      expect((l.location, l.priceLabel, d.photos.length, d.canEdit), ('Türkiye', 'Fiyat sorunuz', 0, false));
      expect(t.sent('get_listing'), {'p_ref': 'duve-1'});
    });

    test('ilan: null, bilinmeyen değer ve fazladan alan sorun olmaz', () async {
      t.replies['get_listing'] = {
        ..._card, 'kind': 'yeni_tur', 'price': '1250.50', 'price_unit': null, 'place': {'province_id': 25, 'province_name': 'Erzurum', 'district_id': null, 'district_name': null}, //
        'lat': 40.55, 'lng': null, 'details': null, 'photos': null, 'seller': {..._member, 'role': 'yeni_rol', 'response_rate': 96, 'rating_avg': null}, 'yeni_alan': {'x': 1},
      };
      final l = (await listings().detail('x')).listing;
      expect((l.kind, l.price, l.location, l.point), (ListingKind.other, 1250.5, 'Erzurum', null));
      expect((l.seller!.role, l.seller!.responseRate, l.seller!.ratingAvg), (UserRole.producer, 0.96, 0));
    });

    test('zorunlu alanı eksik yanıt sessizce geçmez', () async {
      t.replies['get_listing'] = {..._card}..remove('id');
      await expectLater(listings().detail('x'), throwsA(isA<FormatException>()));
    });

    test('mesaj, teklif ve sohbet', () async {
      final messaging = MessagingRepository(t.client, t.files);
      t.replies['list_messages'] = {
        'items': [
          {'id': 7, 'conversation_id': 'c1', 'type': 'offer', 'created_at': '2026-12-20T10:00:00Z', 'offer': {'id': 'o1', 'conversation_id': 'c1', 'created_at': '2026-12-20T10:00:00Z', 'amount': 118000, 'can_respond': true}}, //
          {'id': 6, 'conversation_id': 'c1', 'created_at': '2026-12-20T09:00:00Z', 'body': null, 'offer': null},
        ],
        'next_cursor': 6,
      };
      final page = await messaging.messages('c1', before: '9');
      expect(t.sent('list_messages'), {'p_conversation_id': 'c1', 'p_before': 9, 'p_limit': 40});
      expect((page.nextCursor, page.items.first.offer!.kind, page.items.first.offer!.canRespond, page.items.last.type), ('6', OfferKind.price, true, MessageType.text));
      t.replies['get_conversation'] = {'id': 'c1', 'created_at': '2026-12-20T10:00:00Z', 'other': null, 'listing': null};
      expect((await messaging.conversation('c1')).other, isNull, reason: 'karşı taraf hesabını kapatmış olabilir');
    });

    test('hesap: verilmeyen bildirim ayarı açık sayılır', () async {
      t.replies['my_account'] = {'profile': _member, 'account': {'full_name': null, 'notify_offers': false}};
      final me = await ProfileRepository(t.client, t.files).myAccount();
      expect((me.name, me.firstName, me.place, me.isStaff, me.organizationRole), ('Ayşe', 'Ayşe', null, false, null));
      expect(me.account.mutedTopics, {NotificationTopic.offers});
    });

    test('sürü: soy ağacında adı olmayan ata atlanır, yalın tarih kaymaz', () async {
      t.replies['get_herd_animal'] = {
        'id': 'a1', 'ear_tag': 'TR2500014482', 'species': 'cattle', 'gender': 'male', 'birth_date': '2023-03-12', //
        'pedigree': {'mother': {'id': 'a2', 'name': null, 'ear_tag': 'TR2500010000'}, 'father': {'id': null, 'name': null, 'ear_tag': null}, 'maternal_grandmother': null},
        'last_vaccine': {'title': 'Şap', 'date': '2026-11-12'},
      };
      final d = await HerdRepository(t.client).animal('a1');
      expect((d.animal.isFemale, d.animal.birthDate, d.animal.lastVaccineLabel), (false, DateTime(2023, 3, 12), 'Şap • 12.11.2026'));
      expect(d.pedigree.keys, ['mother']);
      expect(d.pedigree['mother']!.name, 'TR2500010000');
    });

    test('piyasa: bilinmeyen bölge ve fiyatsız ay atlanır', () async {
      t.replies['market_overview'] = {
        'products': [{'slug': 'sut', 'name': 'Çiğ süt', 'unit': 'TL/lt', 'price': null, 'series': [{'month': '2026-11', 'price': 20}, {'month': '2026-12', 'price': null}]}], //
        'regions': [{'region': 'ege', 'beef': 500}, {'region': 'trakya', 'beef': 1}],
      };
      final m = await MarketRepository(t.client).overview();
      expect(m.products.single.series, [(month: DateTime(2026, 11), price: 20.0)]);
      expect(m.regions.map((r) => (r.region, r.beef, r.lamb)), [(Region.ege, 500.0, null)]);
    });
  });

  group('gövde', () {
    test('arama: boş ölçüt gönderilmez', () async {
      t.replies['search_listings'] = {'items': <Object?>[], 'total': 0};
      await ListingRepository(t.client, t.files).search(const ListingQuery(text: '  ', kinds: [ListingKind.feed], filters: {'max_price': 500, 'breeds': null}, page: 2));
      expect(t.sent('search_listings'), {'p': {'kinds': ['feed'], 'max_price': 500, 'sort': 'recommended', 'page': 2, 'page_size': 24}});
    });

    test('profil: yalnızca değişen alanlar gider; ilçesiz konum eski ilçeyi siler', () async {
      t.replies['update_my_profile'] = {'profile': _member, 'account': <String, Object?>{}};
      final repo = ProfileRepository(t.client, t.files);
      await repo.update(bio: '');
      expect(t.sent('update_my_profile'), {'p': {'bio': ''}});
      await repo.update(place: const PlaceRef(provinceId: 25, provinceName: 'Erzurum'));
      expect(t.sent('update_my_profile'), {'p': {'province_id': 25, 'district_id': null}});
    });

    test('sürü kaydı: boşaltılan alan null gider, yeni kayda tekrar anahtarı eklenir', () async {
      t.replies['save_herd_animal'] = {'id': 'a1', 'ear_tag': 'TR2500014482', 'species': 'cattle'};
      final repo = HerdRepository(t.client);
      await repo.saveAnimal({'id': 'a1', 'breed': null});
      expect(t.sent('save_herd_animal'), {'p': {'id': 'a1', 'breed': null}});
      await repo.saveAnimal({'name': 'Sarıkız'});
      expect((t.sent('save_herd_animal')['p'] as Map).keys, containsAll(['client_id', 'name']));
      await repo.addFinance(HerdFinanceCategory.milkSale, 1500.5, date: DateTime(2026, 12, 5, 23));
      expect(t.sent('save_herd_finance')['p'], allOf(containsPair('entry_date', '2026-12-05'), containsPair('amount', 1500.5), isNot(contains('note'))));
    });

    test('kayıt formu', () {
      const form = SignUpForm(fullName: 'Ali Veli', role: UserRole.vet, kvkkConsent: true);
      expect(form.metadata, {'full_name': 'Ali Veli', 'role': 'vet', 'kvkk_consent': true, 'kvkk_version': '1', 'marketing_consent': false});
    });
  });

  test('toplu yükleme yüzer satırla gider; parçalar aynı işe yazılır', () async {
    t.replies['import_listings'] = (Object? body) => {'id': 'j1', 'file_name': 'x.csv', 'total_rows': 250, 'imported_count': 1, 'created_at': '2026-12-20T10:00:00Z', 'errors': [{'message': null}]};
    final progress = <int>[];
    final job = await OrganizationRepository(t.client).import(fileName: 'x.csv', rows: [for (var i = 0; i < 250; i++) {'row': i}], kind: ListingKind.feed, onProgress: progress.add);
    final bodies = [for (final r in t.requests) (r.body! as Map)['p'] as Map];
    expect(bodies.map((b) => (b['rows'] as List).length), [100, 100, 50]);
    expect(bodies.map((b) => b['job_id']), [null, 'j1', 'j1']);
    expect(progress, [100, 200, 250]);
    expect(job.errors.single.message, 'Satır okunamadı.');
  });

  group('dosyalar', () {
    test('fotoğraf önce küçük, sonra büyük hâliyle üyenin klasörüne yüklenir', () async {
      await t.signIn();
      t.replies['/storage/v1/object/listing-photos'] = {'Key': 'x', 'Id': 'x'};
      final photo = await ListingRepository(t.client, t.files).uploadPhoto(full: Uint8List(3), thumb: Uint8List(1), width: 1600, height: 1200);
      final path = photo['path'] as String;
      expect(path, matches(RegExp(r'^uye-1/[0-9a-f-]{36}\.jpg$')));
      expect([for (final r in t.requests) if (r.path.startsWith('/storage/')) r.path.split('/listing-photos/').last], [thumbPath(path), path]);
      expect([thumbPath('a/b.jpg'), thumbPath('a/b')], ['a/b_k.jpg', 'a/b_k']);
    });

    test('oturum yoksa yükleme sunucuya gitmeden durur', () async {
      await expectLater(t.files.upload(FileBucket.avatars, Uint8List(1), extension: 'jpg', contentType: 'image/jpeg'), failsWith<UnauthorizedFailure>());
      expect(t.requests, isEmpty);
    });

    test('silinemeyen dosya kalınca hesap kapatma sonsuz döngüye girmez', () async {
      await t.signIn();
      // 150 dosya; ilk 100 dosyadan 40'ı silinemiyor.
      final files = [for (var i = 0; i < 150; i++) 'd$i'];
      t.replies['/storage/v1/object/list/escrow-docs'] = (Object? body) {
        final offset = (body! as Map)['offset'] as int;
        return [for (final f in files.skip(offset).take(100)) {'name': f, 'id': f}];
      };
      t.replies['/storage/v1/object/escrow-docs'] = (Object? body) {
        final asked = [for (final p in (body! as Map)['prefixes'] as List) '$p'.split('/').last];
        final gone = asked.where((f) => int.parse(f.substring(1)) >= 40).toList();
        files.removeWhere(gone.contains);
        return [for (final f in gone) {'name': 'uye-1/$f'}];
      };
      await t.files.removeAllMine(FileBucket.escrowDocs);
      expect(files, [for (var i = 0; i < 40; i++) 'd$i']);
      expect(t.requests.length, lessThan(12));
    });

    test('sunucu hesap kapatmaya izin vermezse dosyalara dokunulmaz', () async {
      await t.signIn();
      t.requests.clear();
      t.replies['check_account_closing'] = failure(400, code: 'P0001', message: 'organization_has_members', details: 'Kurumunda başka üyeler var.');
      await expectLater(ProfileRepository(t.client, t.files).deleteAccount(), failsWith<ValidationFailure>('Kurumunda başka üyeler var.'));
      expect(t.requests.map((r) => r.path), ['check_account_closing']);
    });
  });

  test('açık giriş yolları sunucudan okunur', () async {
    Future<AuthOptions> options(http.Response reply) => http.runWithClient(() => AuthRepository(t.client, const BackendConfig(url: FakeTransport.url, key: 'k')).options(), () => MockClient((_) async => reply));
    expect(await options(http.Response('{"external":{"phone":true,"email":false},"disable_signup":true,"mailer_autoconfirm":true}', 200)), (phone: true, email: false, signupOpen: false, emailAutoConfirm: true));
    expect(await options(http.Response('{}', 200)), (phone: false, email: true, signupOpen: true, emailAutoConfirm: false));
    await expectLater(options(http.Response('', 503)), failsWith<NetworkFailure>());
  });
}

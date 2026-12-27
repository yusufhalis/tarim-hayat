import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

HerdAnimal animal({DateTime? born, String tag = 'TR2500014482', String? name, String? breed, bool female = true}) =>
    HerdAnimal(id: '1', earTag: tag, name: name, species: 'cattle', breed: breed, birthDate: born, isFemale: female, group: HerdGroup.milking, status: HerdStatus.healthy);

HerdTask task(int left, {DateTime? done, String? note, HerdGroup? group, int count = 0}) =>
    HerdTask(id: '1', type: HerdEventType.vaccination, title: 'Şap', dueDate: DateTime(2026, 3, 5), daysLeft: left, doneAt: done, note: note, group: group, targetCount: count);

SellerSummary seller({UserRole role = UserRole.producer, OrganizationType? type, String? organization, VerificationBadges badges = VerificationBadges.none, double rating = 0, int ratings = 0, DateTime? since, double? response, DateTime? seen}) =>
    SellerSummary(id: '1', displayName: 'Ali Veli', memberSince: since ?? DateTime(2026, 12), role: role, organizationType: type, organizationName: organization, badges: badges, ratingAvg: rating, ratingCount: ratings, responseRate: response, lastSeenAt: seen);

void main() {
  final now = DateTime(2026, 12, 26, 14);

  group('sürü', () {
    test('hayvanın yaşı ayın gününe göre hesaplanır', () {
      expect([
        for (final born in [DateTime(2026, 12, 26), DateTime(2026, 11, 27), DateTime(2026, 11, 26), DateTime(2025, 12, 27), DateTime(2025, 12, 26), DateTime(2022, 6), null]) animal(born: born).ageLabel(now),
      ], ['0 ay', '0 ay', '1 ay', '11 ay', '1 yaş', '4,5 yaş', Fmt.dash]);
    });

    test('küpe, ad, ırk ve aşı yazıları', () {
      expect([animal().tag, animal(tag: 'TR250001448201').tag], ['TR25 0001 4482', 'TR25 000144 8201']);
      expect([animal().displayName, animal(name: 'Sarıkız').displayName], ['TR25 0001 4482', 'Sarıkız']);
      expect([animal().breedLabel, animal(breed: 'Jersey').breedLabel, animal(female: false).genderLabel], ['Sığır', 'Jersey', 'Erkek']);
      expect(animal().lastVaccineLabel, Fmt.dash);
    });

    test('görevin kalan günü ve kapsamı', () {
      expect([for (final d in [-3, 0, 1, 5]) task(d).dueLabel], ['3 gün gecikti', 'Bugün', 'Yarın', '5 gün kaldı']);
      expect(task(-3, done: now).dueLabel, 'Yapıldı');
      expect([task(0).detail, task(0, group: HerdGroup.dry, count: 18).detail, task(0, note: 'Sabah', count: 1200).detail], ['Tüm sürü', 'Kuru grubu • 18 baş', 'Sabah • 1.200 baş']);
      expect((task(0).day, task(0).month), ('05', 'Mar'));
    });

    test('gösterilen süt: bugünkü, yoksa son kayıt, o da yoksa tahmin', () {
      const today = HerdOverview(milkToday: 0, milkLastLiters: 90, milkEstimated: 80);
      const last = HerdOverview(milkLastLiters: 90, milkEstimated: 80);
      const guess = HerdOverview(milkEstimated: 80);
      expect([today, last, guess, const HerdOverview()].map((o) => (o.milkShown, o.milkLabel)), [(0, 'Bugünkü süt'), (90, 'Son kayıtlı süt'), (80, 'Tahmini günlük süt'), (0, 'Bugünkü süt')]);
    });

    test('defterin boş sayılması', () {
      expect(HerdOverview(months: [(month: now, income: 0, expense: 0)]).isEmpty, isTrue);
      expect(HerdOverview(months: [(month: now, income: 0, expense: 5)]).isEmpty, isFalse);
      expect(const HerdOverview(animalCount: 1).isEmpty, isFalse);
      expect(HerdOverview(tasks: [task(1)]).isEmpty, isFalse);
    });
  });

  test('piyasa: fiyat yazısı ve en güncel gün', () {
    MarketProduct product(double? price, [DateTime? day]) => MarketProduct(slug: 'x', name: 'x', unit: 'TL', price: price, day: day);
    expect([product(9480), product(512.5), product(null)].map((p) => p.priceText), ['9.480', '512,50', Fmt.dash]);
    final market = MarketOverview(products: [product(1, DateTime(2026, 12, 1)), product(null, DateTime(2026, 12, 25)), product(2, DateTime(2026, 12, 9))]);
    expect(market.updatedAt, DateTime(2026, 12, 9), reason: 'fiyatı girilmemiş ürünün günü sayılmaz');
    expect(const MarketOverview().updatedAt, isNull);
  });

  group('konum', () {
    test('81 il eksiksiz ve plaka sırasında', () {
      expect(TurkeyProvinces.all.map((p) => p.id), [for (var i = 1; i <= 81; i++) i]);
      expect({for (final p in TurkeyProvinces.all) p.slug}, hasLength(81));
      for (final p in TurkeyProvinces.all) {
        expect(p.slug, p.name.trSlug);
        expect(p.center.isInTurkey, isTrue, reason: p.name);
      }
      expect([TurkeyProvinces.byId(0), TurkeyProvinces.byId(82), TurkeyProvinces.byId(null)], everyElement(isNull));
    });

    test('il arama: başlayanlar önce, Türkçe harf fark etmez', () {
      expect(TurkeyProvinces.search('ista').map((p) => p.name), ['İstanbul']);
      expect(TurkeyProvinces.search('SİV').map((p) => p.name), ['Sivas']);
      expect(TurkeyProvinces.search('kar').map((p) => p.name).take(3), ['Karabük', 'Karaman', 'Kars']);
      expect(TurkeyProvinces.search('  '), hasLength(81));
      expect(TurkeyProvinces.byName('hakkari')?.id, 30);
      expect(TurkeyProvinces.nearest(const GeoPoint(39.58, 32.14)).name, 'Ankara');
    });

    test('konum etiketi ve uzaklık', () {
      final oltu = PlaceRef.of(TurkeyProvinces.byId(25)!, district: const District(id: 1, provinceId: 25, name: 'Oltu', slug: 'oltu', lat: 40.55, lng: 41.99));
      expect([oltu.label, oltu.labelDistrictFirst, oltu.shortLabel, oltu.provinceOnly.label], ['Erzurum / Oltu', 'Oltu, Erzurum', 'Oltu', 'Erzurum']);
      expect(oltu.distanceKmFrom(TurkeyProvinces.byId(25)!.center), closeTo(94, 2));
      expect(oltu.provinceOnly.effectivePoint, TurkeyProvinces.byId(25)!.center);
      expect(oltu.distanceKmFrom(null), isNull);
    });
  });

  group('üye', () {
    test('güven puanı ve düzeyi', () {
      final full = seller(badges: const VerificationBadges(phone: true, identity: true, cks: true, vet: true), rating: 5, ratings: 40, since: DateTime(2020), response: 1).trust(now);
      expect((full.score, full.label), (100, 'Yüksek güven'));
      final fresh = seller(since: now).trust(now);
      expect((fresh.score, fresh.label), (0, 'Yeni üye'));
      // Tek bir yüksek puan, çok yorumlu satıcı kadar güven kazandırmaz.
      expect(seller(rating: 5, ratings: 1).trust(now).ratingPoints, lessThan(seller(rating: 5, ratings: 10).trust(now).ratingPoints));
      expect(full.breakdown.fold<int>(0, (sum, b) => sum + b.points), full.score);
      expect(const VerificationBadges(phone: true).isVerified, isFalse, reason: 'yalnızca telefon "onaylı satıcı" yapmaz');
    });

    test('rol, üyelik süresi ve çevrim içi yazıları', () {
      expect([seller(role: UserRole.vet).roleLabel, seller(role: UserRole.vet, type: OrganizationType.clinic).roleLabel, seller(type: OrganizationType.cooperative).roleLabel, seller(role: UserRole.carrier).roleLabel],
          ['Veteriner Hekim', 'Klinik', 'Kooperatif', 'Nakliyeci']);
      expect([seller(organization: 'Oltu Besi').subtitle, seller().subtitle], ['Oltu Besi', 'Bireysel Üretici']);
      expect([DateTime(2024, 12), DateTime(2026, 7), DateTime(2026, 12, 20)].map((d) => seller(since: d).tenureLabel(now)), ['2 yıldır üye', '5 aydır üye', 'Yeni üye']);
      expect([seller().ratingLabel, seller(rating: 4.8, ratings: 32).ratingLabel], ['Henüz değerlendirilmedi', '4,8 (32)']);
      expect([4, 5].map((m) => seller(seen: now.subtract(Duration(minutes: m))).isOnline(now)), [true, false]);
    });

    test('kurum yetkileri: sahibe dokunulamaz, yönetici yöneticiyi yönetemez', () {
      final can = {for (final me in OrgRole.values) me: [for (final other in OrgRole.values) if (me.canManage(other)) other]};
      expect(can, {
        OrgRole.owner: [OrgRole.admin, OrgRole.editor, OrgRole.viewer],
        OrgRole.admin: [OrgRole.editor, OrgRole.viewer],
        OrgRole.editor: isEmpty,
        OrgRole.viewer: isEmpty,
      });
      expect(OrgRole.values.where((r) => !r.canEdit), [OrgRole.viewer]);
    });
  });

  test('toplu siparişin tutarı satış birimine göre hesaplanır', () {
    double? total(double? price, PriceUnit unit, double quantity, String sold, {double? package}) =>
        bulkOrderTotal(Listing(id: '1', slug: '1', kind: ListingKind.feed, title: 'Yem', createdAt: now, price: price, priceUnit: unit, specs: ListingSpecs(ListingKind.feed, {'package_weight_kg': package})), quantity, sold);

    expect(total(8.455, PriceUnit.perKg, 50, 'ton'), 422750, reason: 'kilogram fiyatı yuvarlanmadan çarpılır');
    expect(total(555, PriceUnit.perBag, 500, 'bag', package: 50), 277500);
    expect(total(187.5, PriceUnit.perBale, 50, 'bale'), 9375);
    expect([total(14850, PriceUnit.perTon, 40, 'bag', package: 50), total(12.5, PriceUnit.perKg, 40, 'bag', package: 50), total(555, PriceUnit.perBag, 2, 'ton', package: 50)], [29700, 25000, 22200]);
    expect([total(null, PriceUnit.perTon, 5, 'ton'), total(0, PriceUnit.perTon, 5, 'ton'), total(12.5, PriceUnit.perKg, 40, 'bag'), total(1000, PriceUnit.total, 5, 'ton')], everyElement(isNull),
        reason: 'fiyat yoksa ya da birim çevrilemiyorsa tutar uydurulmaz');
  });

  test('sonuçlanan teklif yeniden yanıtlanamaz, yalnızca kabul edilen iptal edilebilir', () {
    final offer = Offer(id: '1', kind: OfferKind.price, status: OfferStatus.pending, conversationId: 'c', summary: '', createdAt: now, canRespond: true, canWithdraw: true);
    final accepted = offer.withStatus(OfferStatus.accepted);
    expect((accepted.canRespond, accepted.canWithdraw, accepted.canCancel), (false, false, true));
    final rejected = offer.withStatus(OfferStatus.rejected);
    expect((rejected.canRespond, rejected.canWithdraw, rejected.canCancel), (false, false, false));
  });

  group('sayfalama', () {
    test('sayfa sayısı ve sıra numaraları', () {
      final page = Paged.slice([for (var i = 1; i <= 45; i++) i], page: 3, pageSize: 20);
      expect(page.items, [41, 42, 43, 44, 45]);
      expect((page.totalPages, page.hasMore, page.hasPrevious, page.firstIndex, page.lastIndex), (3, false, true, 41, 45));
      expect(const Paged<int>.empty().totalPages, 0);
      expect(Paged.slice([1, 2], page: 9).items, isEmpty);
      expect(const Paged(items: [1], total: 10000, totalCapped: true).totalLabel, '10.000+');
    });

    test('"daha fazla" ile eklenen parçalar', () {
      expect(const CursorPage(items: [1, 2], nextCursor: 'a').append(const CursorPage(items: [3])).items, [1, 2, 3]);
      expect(const CursorPage(items: [1], nextCursor: 'a').append(const CursorPage(items: [2])).hasMore, isFalse);
      final merged = const Paged(items: [1], total: 9, pageSize: 1).append(const Paged(items: [2], total: 10, page: 2, pageSize: 1));
      expect(merged.items, [1, 2]);
      expect((merged.total, merged.page), (10, 2));
    });
  });
}

// Testlerin ortak örnek verisi. Uzun adlar ve büyük sayılar bilerek seçildi:
// dar ekranda taşan yerler burada görünsün.
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';

/// Günler "şimdi"ye göre verilir ki testler hangi gün koşarsa koşsun aynı sonucu versin.
final now = DateTime.now();

DateTime ago({int days = 0, int hours = 0, int minutes = 0}) => now.subtract(Duration(days: days, hours: hours, minutes: minutes));

DateTime day(int offset) => DateTime(now.year, now.month, now.day + offset);

/// Oturum sahibinin kimliği.
const myId = 'me';

const _longText = 'Aşıları tam, küpe ve pasaportu mevcut. Sürü ari işletmeden, sağlık raporu yanında verilir. '
    'Yerinde görülebilir, nakliye konusunda yardımcı oluruz; ciddi alıcılara pazarlık payı vardır.';

// ── Üyeler ───────────────────────────────────────────────────────────────

final kahramanmaras = PlaceRef.of(TurkeyProvinces.byId(46)!, district: const District(id: 612, provinceId: 46, name: 'Dulkadiroğlu', slug: 'dulkadiroglu', lat: 37.58, lng: 36.93));

SellerSummary member(String id, String name, {UserRole role = UserRole.producer, bool verified = false, int? seenMinutes, double rating = 0, int ratings = 0, String? organization}) => SellerSummary(
      id: id,
      displayName: name,
      memberSince: ago(days: 800),
      role: role,
      badges: verified ? const VerificationBadges(phone: true, identity: true, cks: true, professional: true) : VerificationBadges.none,
      ratingAvg: rating,
      ratingCount: ratings,
      listingCount: 12,
      organizationName: organization,
      responseRate: 0.96,
      responseTimeMinutes: 15,
      lastSeenAt: seenMinutes == null ? null : ago(minutes: seenMinutes),
      avatarPath: verified ? '$id/foto.jpg' : null,
    );

final mehmet = member(myId, 'Mehmet Yılmaz', verified: true, seenMinutes: 1, rating: 4.9, ratings: 1370);
final ayse = member('u1', 'Ayşe Demir', verified: true, seenMinutes: 2, rating: 4.7, ratings: 12);
final kaan = member('u2', 'Kaan Uçar Hayvancılık ve Tarım Ürünleri Ltd. Şti.', role: UserRole.enterprise, seenMinutes: 190, organization: 'Dulkadiroğlu Tarımsal Kalkınma Kooperatifi');
final veli = member('u3', 'Veli Çoban', role: UserRole.shepherd, seenMinutes: 60 * 30);
final zeynep = member('u4', 'Vet. Hek. Zeynep Karahasanoğlu', role: UserRole.vet, verified: true, rating: 5, ratings: 48);

/// Bütün alanları dolu üye. [diploma]: veteriner diploması onaylı mı; [since]: üye olduğu gün.
AppUser account({UserRole role = UserRole.producer, bool staff = false, bool admin = false, OrgRole? orgRole, String? phone = '+905321112233', bool phoneVerified = true, bool diploma = false, DateTime? since}) => AppUser(
      profile: Profile(
        summary: SellerSummary(
          id: myId,
          displayName: mehmet.displayName,
          memberSince: since ?? mehmet.memberSince,
          role: role,
          badges: VerificationBadges(phone: phoneVerified, identity: true, cks: true, vet: diploma),
          ratingAvg: 4.9,
          ratingCount: 1370,
          avatarPath: 'me/foto.jpg',
        ),
        bio: 'Dulkadiroğlu’nda üçüncü kuşak besici. Simental ve Montofon yetiştiriyoruz. $_longText',
        place: kahramanmaras,
        organizationId: orgRole == null ? null : 'org',
      ),
      account: AccountDetails(fullName: 'Mehmet Yılmaz', phone: phone, email: 'mehmet.yilmaz.uzun.adres@ornek-eposta.com', kvkkConsentAt: ago(days: 400), showPhoneOnListings: true, mutedTopics: const {NotificationTopic.campaigns}),
      isStaff: staff || admin,
      isAdmin: admin,
      organizationRole: orgRole,
    );

/// Yeni açılmış hesap: ad, telefon, konum ve fotoğraf yok.
final bareAccount = AppUser(profile: Profile(summary: SellerSummary(id: myId, displayName: 'Üye', memberSince: now)), account: const AccountDetails(fullName: ''));

/// Bildirimlerin ilk sayfası (yeniden eskiye); ilk üçü okunmamış.
final notifications = [
  for (final (i, (type, category)) in const [('offer.received', 'offers'), ('listing.rejected', 'listing_updates'), ('herd.birth_near', 'reminders'), ('message.new', 'messages'), ('bilinmeyen', 'yeni')].indexed)
    AppNotification(id: 9 - i, category: category, type: type, title: 'Düven için yeni teklif geldi, yanıtını bekliyor', body: 'Kaan Uçar Hayvancılık ve Tarım Ürünleri Ltd. Şti. 118.000 TL teklif verdi.', route: i == 4 ? null : '/mesajlar', createdAt: ago(hours: i * 20), readAt: i < 3 ? null : ago(hours: 1)),
];

/// "Daha eski bildirimler" ile gelen, hâlâ okunmamış bildirim.
final oldNotification = AppNotification(id: 2, category: 'saved_searches', type: 'search.match', title: 'Aradığın gibi 3 yeni ilan var', createdAt: ago(days: 12));

// ── İlanlar ──────────────────────────────────────────────────────────────

/// Sunucunun her ilan türü için döndürdüğü ayrıntı satırının tamamı.
const details = <ListingKind, Map<String, Object?>>{
  ListingKind.animal: {
    'animal_class': 'large_ruminant', 'species': 'cattle', 'purposes': ['breeding', 'dairy'], 'breed': 'Simental', 'gender': 'female', //
    'age_months': 26, 'weight_kg': 420.5, 'quantity': 3, 'ear_tag_no': 'TR2500014482', 'ear_tag_verified': true, 'vaccinated': true,
    'health_report': true, 'pregnant': true, 'pregnancy_months': 5, 'with_offspring': true, 'pedigree_registered': true, 'daily_milk_liters': 24.5, 'lactation_no': 2,
  },
  ListingKind.machinery: {
    'category': 'tractor', 'brand': 'New Holland', 'model': 'TT55', 'model_year': 2019, 'working_hours': 3200, 'horsepower': 75, //
    'capacity_label': '3 ton', 'condition': 'used', 'has_cabin': true, 'drive_type': '4wd', 'equipment_note': 'Pulluk, diskaro', 'with_operator': false,
  },
  ListingKind.rental: {
    'category': 'combine', 'brand': 'Claas', 'model': 'Lexion', 'model_year': 2021, 'horsepower': 320, 'capacity_label': '11 m tabla', 'condition': 'used', //
    'rental_period': 'daily', 'with_operator': true, 'min_days': 3, 'deposit_amount': 25000, 'fuel_included': true, 'equipment_note': 'Mısır tablası',
  },
  ListingKind.feed: {
    'feed_groups': ['feed'], 'feed_type': 'alfalfa', 'unit': 'bale', 'package_weight_kg': 22.5, 'protein_pct': 18.5, 'stock_quantity': 1200, //
    'min_order_quantity': 50, 'wholesale': true, 'delivery_included': true, 'organic': true, 'certified': true, 'harvest_year': 2026,
  },
  ListingKind.job: {
    'side': 'employer', 'position': 'shepherd', 'cattle_count': 40, 'sheep_count': 350, 'experience_years': 5, 'salary_min': 38000, 'salary_max': 45000, //
    'salary_period': 'seasonal', 'insurance': true, 'accommodation': true, 'family_housing': true, 'meals': true, 'seasonal': true, 'worker_count': 2, 'start_date': '2027-03-01',
  },
  ListingKind.vet: {
    'listing_type': 'provider', 'provider_type': 'clinic', 'clinic_name': 'Oltu Veteriner Kliniği', 'services': ['emergency_birth', 'examination', 'ultrasound', 'vaccination'], //
    'emergency_247': true, 'license_verified': true, 'service_radius_km': 60, 'consultation_fee': 750, 'experience_years': 8,
  },
  ListingKind.transport: {
    'transport_type': 'livestock', 'vehicle_type': 'double_deck', 'capacity_large_animals': 24, 'capacity_small_animals': 160, 'has_ramp': true, 'has_ventilation': true, //
    'has_permit': true, 'origin_province_id': 46, 'destination_province_id': 6, 'is_return_trip': true, 'available_from': '2027-01-10', 'price_per_km': 45.5,
    'origin_province_name': 'Kahramanmaraş', 'destination_province_name': 'Ankara',
  },
  ListingKind.other: {},
};

const _titles = {
  ListingKind.animal: 'Satılık damızlık Simental düve, 26 aylık, gebe, sağlık raporlu, küpeli ve pasaportlu, yerinde görülebilir',
  ListingKind.machinery: 'New Holland TT55 traktör, 3.200 saatte, bakımları yetkili serviste yapıldı',
  ListingKind.rental: 'Kiralık biçerdöver, operatörü ve mısır tablasıyla birlikte',
  ListingKind.feed: 'Yonca balyası, birinci biçim, kuru ve temiz, toplu alımda nakliye bizden',
  ListingKind.job: 'Kahramanmaraş’ta 350 başlık sürüye deneyimli çoban aranıyor',
  ListingKind.vet: 'Oltu Veteriner Kliniği: yerinde muayene, aşı ve doğum',
  ListingKind.transport: 'Çift katlı tır ile canlı hayvan taşıma, boş dönüş indirimli',
  ListingKind.other: 'Süt soğutma tankı',
};

const _units = {
  ListingKind.animal: PriceUnit.perHead,
  ListingKind.rental: PriceUnit.perDay,
  ListingKind.feed: PriceUnit.perBale,
  ListingKind.job: PriceUnit.perMonth,
  ListingKind.vet: PriceUnit.perVisit,
  ListingKind.transport: PriceUnit.perKm,
};

const _prices = {
  ListingKind.animal: 128450.0,
  ListingKind.machinery: 12750000.0,
  ListingKind.rental: 18500.0,
  ListingKind.feed: 187.5,
  ListingKind.vet: 750.0,
  ListingKind.transport: 45.5,
  ListingKind.other: 64000.0,
};

Listing listing(ListingKind kind, {String? id, ListingStatus status = ListingStatus.active, SellerSummary? seller, bool featured = false, bool urgent = false, bool photo = true, Map<String, Object?>? specs}) => Listing(
      id: id ?? kind.dbValue,
      publicNo: 10482 + kind.index,
      slug: 'ilan-${id ?? kind.dbValue}',
      kind: kind,
      status: status,
      title: _titles[kind]!,
      price: _prices[kind],
      priceUnit: _units[kind] ?? PriceUnit.total,
      negotiable: true,
      place: kahramanmaras,
      point: const GeoPoint(37.58, 36.93),
      coverPath: photo ? 'u1/kapak.jpg' : null,
      photoCount: photo ? 3 : 0,
      isFeatured: featured,
      isUrgent: urgent,
      viewCount: 128450,
      favoriteCount: 312,
      publishedAt: ago(days: 3),
      createdAt: ago(days: 4),
      specs: ListingSpecs(kind, specs ?? details[kind]!),
      seller: seller ?? ayse,
    );

ListingDetail detail(ListingKind kind, {bool mine = false, ListingStatus status = ListingStatus.active, Map<String, Object?>? specs, String? rejectReason}) => ListingDetail(
      listing: listing(kind, status: status, seller: mine ? mehmet : null, specs: specs, featured: true, urgent: true),
      description: _longText,
      photos: const [(path: 'u1/a.jpg', width: 1600, height: 1200), (path: 'u1/b.jpg', width: 1200, height: 1600), (path: 'u1/c.jpg', width: null, height: null)],
      expiresAt: ago(days: -40),
      isOwner: mine,
      canEdit: mine,
      rejectReason: rejectReason,
    );

/// Yalnızca zorunlu alanları dolu ilan: fiyat, fotoğraf, konum, satıcı ve ayrıntı yok.
ListingDetail bareDetail(ListingKind kind, {bool mine = false}) => ListingDetail(
      listing: Listing(id: kind.dbValue, slug: 'ilan-${kind.dbValue}', kind: kind, title: 'Satılık', createdAt: ago(days: 400), specs: ListingSpecs(kind)),
      isOwner: mine,
      canEdit: mine,
    );

/// Her türden bir ilan; ilki öne çıkan, ikincisi acil.
final listings = [
  for (final (i, kind) in ListingKind.values.indexed) listing(kind, featured: i == 0, urgent: i == 1, photo: i.isEven, seller: [ayse, kaan, veli, zeynep][i % 4]),
];

final myListings = [
  MyListing(listing: listing(ListingKind.animal, id: 'm1', seller: mehmet), expiresAt: ago(days: -44)),
  MyListing(listing: listing(ListingKind.machinery, id: 'm2', seller: mehmet, status: ListingStatus.reserved), expiresAt: ago(days: -12)),
  MyListing(listing: listing(ListingKind.animal, id: 'm3', seller: mehmet, status: ListingStatus.pending)),
  MyListing(listing: listing(ListingKind.animal, id: 'm4', seller: mehmet, status: ListingStatus.rejected), rejectReason: 'Fotoğraflarda telefon numarası görünüyor. Numarayı kaldırıp yeniden gönderebilirsin.'),
  MyListing(listing: listing(ListingKind.feed, id: 'm5', seller: mehmet, status: ListingStatus.draft)),
  MyListing(listing: listing(ListingKind.animal, id: 'm6', seller: mehmet, status: ListingStatus.sold)),
  MyListing(listing: listing(ListingKind.feed, id: 'm7', seller: mehmet, status: ListingStatus.expired)),
  MyListing(listing: listing(ListingKind.vet, id: 'm8', seller: mehmet, status: ListingStatus.archived)),
];

const breeds = <Breed>[
  (species: 'cattle', name: 'Simental', slug: 'simental'), (species: 'cattle', name: 'Holstein', slug: 'holstein'), (species: 'cattle', name: 'Montofon', slug: 'montofon'), //
  (species: 'cattle', name: 'Şarole', slug: 'sarole'), (species: 'cattle', name: 'Yerli Kara', slug: 'yerli-kara'), (species: 'buffalo', name: 'Anadolu Mandası', slug: 'anadolu-mandasi'),
  (species: 'sheep', name: 'Merinos', slug: 'merinos'), (species: 'sheep', name: 'Akkaraman', slug: 'akkaraman'), (species: 'goat', name: 'Halep', slug: 'halep'),
];

// ── Sohbet ve teklif ─────────────────────────────────────────────────────

Conversation talk(String id, SellerSummary? other, String last, {int unread = 0, bool mine = false, int hours = 1, Listing? about, bool owner = false, bool blocked = false}) => Conversation(
      id: id,
      createdAt: ago(days: 9),
      other: other,
      listing: about,
      lastMessage: last,
      lastMessageAt: ago(hours: hours),
      lastMessageMine: mine,
      unreadCount: unread,
      isListingOwner: owner,
      blocked: blocked,
      otherLastReadId: 9,
    );

final talks = [
  talk('c1', ayse, 'Teklif: 118.000 TL', unread: 2, about: listings.first),
  talk('c2', kaan, 'Yarın sabah gelip bakabilir miyiz, uygun olur mu acaba? Kapıda ararım.', unread: 120, hours: 5),
  talk('c3', veli, 'Teşekkürler', mine: true, hours: 30),
  talk('c4', null, 'Fotoğraf', hours: 80),
];

Offer offer(String id, OfferKind kind, OfferStatus status, {double? amount, bool mine = false, bool respond = false, bool withdraw = false, bool cancel = false, Map<String, Object?> info = const {}, String? note}) => Offer(
      id: id,
      kind: kind,
      status: status,
      conversationId: 'c1',
      summary: '${kind.label}: ${Fmt.price(amount ?? 0)}',
      createdAt: ago(hours: 2),
      amount: amount,
      startDate: day(12),
      endDate: day(17),
      scheduledAt: day(3).add(const Duration(hours: 14, minutes: 30)),
      isMine: mine,
      canRespond: respond,
      canWithdraw: withdraw,
      canCancel: cancel,
      details: info,
      note: note,
      responseNote: cancel ? 'Operatör sabah 07.00’de hazır olur.' : null,
    );

ChatMessage message(int id, String? body, {bool mine = false, MessageType type = MessageType.text, int minutes = 10, Offer? about, String? path, String? name, bool deleted = false}) =>
    ChatMessage(id: id, conversationId: 'c1', type: type, createdAt: ago(minutes: minutes), isMine: mine, body: body, offer: about, attachmentPath: path, attachmentName: name, deleted: deleted);

/// Her mesaj ve teklif türünden bir örnek (eskiden yeniye).
final messages = [
  message(1, 'Merhaba, düve hâlâ satılık mı?', mine: true, minutes: 60 * 26),
  message(2, 'Merhaba, evet satılık. $_longText', minutes: 60 * 25),
  message(3, null, type: MessageType.image, path: 'u1/a.jpg', name: 'düve.jpg', minutes: 60 * 25),
  message(4, 'Rapor ekte.', type: MessageType.file, path: 'u1/a.pdf', name: 'Veteriner sağlık raporu ve küpe kayıt belgesi 2026.pdf', minutes: 60 * 24),
  message(5, null, deleted: true, minutes: 50),
  message(6, null, type: MessageType.offer, mine: true, minutes: 45, about: offer('o1', OfferKind.price, OfferStatus.countered, amount: 110000, mine: true, info: {'listing_price': 128450})),
  message(7, null, type: MessageType.offer, minutes: 40, about: offer('o2', OfferKind.price, OfferStatus.pending, amount: 118000, respond: true, note: 'Nakliye sana ait olursa bu fiyata bırakırım.')),
  message(8, null, type: MessageType.offer, minutes: 39, about: offer('o3', OfferKind.rental, OfferStatus.accepted, amount: 111000, cancel: true)),
  message(9, null, type: MessageType.offer, minutes: 38, about: offer('o4', OfferKind.bulkOrder, OfferStatus.completed, amount: 1310000, info: {'delivery_included': true})),
  message(10, null, type: MessageType.offer, minutes: 37, about: offer('o5', OfferKind.appointment, OfferStatus.pending, respond: true, info: {'service': 'mass_vaccination', 'animal_count': 1400})),
  message(11, null, type: MessageType.offer, minutes: 36, about: offer('o6', OfferKind.application, OfferStatus.rejected, amount: 38000, info: {'direction': 'invite', 'experience_years': 6})),
  message(12, null, type: MessageType.offer, mine: true, minutes: 35, about: offer('o7', OfferKind.transport, OfferStatus.pending, amount: 18500, mine: true, withdraw: true, info: {'from': {'province_name': 'Kahramanmaraş'}, 'to': {'province_name': 'Afyonkarahisar'}, 'distance_km': 870})),
  message(13, 'Teklifin süresi doluyor.', type: MessageType.system, minutes: 30),
  message(14, 'Tamam, düşünüp döneceğim.', mine: true, minutes: 12),
];

// ── Sürü ─────────────────────────────────────────────────────────────────

HerdAnimal animal(String id, String tag, {String? name, String? breed = 'Simental', bool female = true, HerdGroup group = HerdGroup.milking, HerdStatus status = HerdStatus.healthy, double milk = 0, int months = 48, String? exit}) => HerdAnimal(
      id: id,
      earTag: tag,
      name: name,
      species: 'cattle',
      breed: breed,
      isFemale: female,
      birthDate: DateTime(now.year, now.month - months, 1),
      group: group,
      status: status,
      weightKg: 512.5,
      dailyMilk: milk,
      expectedBirth: status == HerdStatus.pregnant ? day(20) : null,
      notes: 'Sakin, elle sağıma alışkın.',
      exitType: exit,
      exitDate: exit == null ? null : day(-4),
      lastVaccine: 'Şap ve şarbon karma aşısı',
      lastVaccineDate: day(-40),
    );

final animals = [
  animal('a1', 'TR2500014482', name: 'Sarıkız', milk: 24.5),
  animal('a2', 'TR250001448201', name: 'Pamuk Prenses Hanımağa', status: HerdStatus.pregnant, group: HerdGroup.dry),
  animal('a3', 'TR2500014610', breed: null, female: false, group: HerdGroup.fattening, status: HerdStatus.treatment, months: 8),
];

final animalDetail = HerdAnimalDetail(
  animal: animals.first,
  pedigree: const {
    'mother': (id: 'a2', name: 'Pamuk Prenses Hanımağa', earTag: 'TR250001448201'), //
    'father': (id: null, name: 'Kara Boğa', earTag: null), 'maternal_grandmother': (id: null, name: 'Nazlı', earTag: null),
  },
  offspringCount: 3,
  lactation: const [(month: 1, liters: 22), (month: 2, liters: 27.5), (month: 3, liters: 25), (month: 4, liters: 21.5)],
  events: [
    HerdEvent(id: 'e1', type: HerdEventType.vaccination, title: 'Şap ve şarbon karma aşısı', date: day(-40), note: 'Dr. Zeynep yaptı, reaksiyon görülmedi.'),
    HerdEvent(id: 'e2', type: HerdEventType.weighing, title: 'Tartım', date: day(-60)),
  ],
);

HerdTask task(String id, String title, int daysLeft, {HerdEventType type = HerdEventType.vaccination, bool done = false}) =>
    HerdTask(id: id, type: type, title: title, dueDate: day(daysLeft), group: HerdGroup.milking, repeatDays: 180, targetCount: 18, daysLeft: daysLeft, doneAt: done ? now : null);

/// Tek hayvana planlanmış iş.
final birthTask = HerdTask(id: 't9', type: HerdEventType.birth, title: 'Doğum', dueDate: day(20), daysLeft: 20, animalIds: [animals[1].id], animalName: animals[1].name, targetCount: 1);

final herd = HerdOverview(
  animalCount: 1284,
  animalDeltaPct: 4.2,
  milkToday: 1248.5,
  milkDeltaPct: -3.1,
  milkDays: [for (var i = 0; i < 30; i++) (day: day(i - 29), liters: 1100 + (i % 7) * 25)],
  animalMilkDays: {day(-3)},
  groupCounts: const {HerdGroup.milking: 640, HerdGroup.fattening: 300},
  pregnantCount: 212,
  nearBirthCount: 18,
  treatmentCount: 7,
  pedigreeCount: 910,
  upcomingVaccineCount: 3,
  tasks: [task('t1', 'Şap ve şarbon karma aşısı, ikinci doz', -2), task('t2', 'Gebelik kontrolü', 0, type: HerdEventType.pregnancyCheck), task('t3', 'Tırnak bakımı', 1, type: HerdEventType.hoofCare), task('t4', 'Kırkım', 9, type: HerdEventType.shearing), birthTask],
  income: 1845000,
  expense: 1212000,
  net: 633000,
  netDeltaPct: 12.5,
  months: [for (var i = 11; i >= 0; i--) (month: DateTime(now.year, now.month - i), income: 1500000.0 + i * 31000, expense: 1100000.0 + i * 12000)],
  expenseByCategory: const {HerdFinanceCategory.feed: 800000, HerdFinanceCategory.labor: 210000, HerdFinanceCategory.vet: 92000, HerdFinanceCategory.energy: 70000, HerdFinanceCategory.otherExpense: 40000},
);

final HerdCalendar calendar = (
  tasks: [task('t1', 'Şap ve şarbon karma aşısı', 0), task('t5', 'Tartım', 0, type: HerdEventType.weighing, done: true)],
  births: [(animalId: 'a2', name: 'Pamuk Prenses Hanımağa', date: day(0))],
);

final ledger = [
  HerdFinanceEntry(id: 'f1', category: HerdFinanceCategory.feed, amount: 412350.75, date: day(-1), note: 'Süt yemi, 40 ton, vadeli ödeme'),
  HerdFinanceEntry(id: 'f2', category: HerdFinanceCategory.milkSale, amount: 685000, date: day(-2)),
];

// ── Piyasa, finans, eğitim ───────────────────────────────────────────────

MarketProduct product(String slug, String name, String unit, double? price, {double? change, int months = 12}) => MarketProduct(
      slug: slug,
      name: name,
      unit: unit,
      price: price,
      day: price == null ? null : day(-1),
      source: price == null ? null : 'Ulusal Süt Konseyi',
      changePct: change,
      series: [if (price != null) for (var i = months - 1; i >= 0; i--) (month: DateTime(now.year, now.month - i), price: price - i * 1.25)],
    );

final market = MarketOverview(
  products: [
    product('cig-sut', 'Çiğ süt', 'TL/litre', 21.35, change: 2.4),
    product('dana-karkas', 'Dana karkas', 'TL/kg', 512.5, change: -1.2),
    product('besi-yemi', 'Besi yemi (%14 protein, dökme)', 'TL/ton', 14850, change: 0),
    product('arpa', 'Arpa', 'TL/ton', 11200, months: 1),
    product('yonca', 'Yonca', 'TL/ton', null),
  ],
  regions: [for (final r in Region.values) RegionalPrice(region: r, beef: 505.5, lamb: r == Region.ege ? null : 560, day: day(-1), source: 'Et ve Süt Kurumu')],
  bulletins: [MarketBulletin(id: 'b1', title: 'Çiğ süt tavsiye fiyatı yenilendi', body: _longText, tone: 'gold', publishedOn: day(-3)), MarketBulletin(id: 'b2', title: 'Yem fiyatları sakin', body: _longText, tone: 'bilinmeyen', publishedOn: day(-9))],
);

const FinanceContent financeContent = (
  grants: [
    InfoCard(id: 'g1', title: 'IPARD III: süt üreten tarımsal işletmelerin fiziki varlıklarına yatırım', body: _longText, items: ['Ahır ve sağım ünitesi yapımı', 'Soğutma tankı ve makine alımı'], tag: 'IPARD', icon: 'dairy', url: 'https://www.tkdk.gov.tr'),
    InfoCard(id: 'g2', title: 'Buzağı desteği'),
  ],
  insurance: [InfoCard(id: 's1', title: 'Büyükbaş hayvan hayat sigortası', body: _longText, items: ['Ölüm ve mecburi kesim'], icon: 'insurance', url: 'https://www.tarsim.gov.tr')],
);

List<SavedCalculation> calculations(String kind) => [
      SavedCalculation(
        id: 'k1',
        kind: kind,
        input: const {'amount': 2500000, 'months': 48, 'monthly_rate': 3.25, 'heads': 40, 'days': 210, 'buy_price': 70000, 'sell_price_kg': 300, 'start_kg': 250, 'daily_gain_kg': 1.4, 'daily_feed_cost': 180},
        result: const {'installment': 103451.25, 'total': 4965660, 'profit': -125000.5},
        createdAt: ago(days: 5),
      ),
    ];

const course = Course(
  id: 'k1',
  slug: 'buzagi-bakimi',
  title: 'Buzağı bakımı: ilk 60 günde kayıpları azaltan pratik uygulamalar',
  category: 'Hayvan sağlığı',
  level: 'Başlangıç',
  summary: _longText,
  cover: 'asset:cattle/calf_01.jpg',
  lessonCount: 3,
  minutes: 100,
  enrolled: true,
  doneCount: 1,
  lessons: [
    Lesson(id: 'd1', title: 'Ağız sütü neden ilk iki saatte verilmeli?', minutes: 12, done: true, body: _longText),
    Lesson(id: 'd2', title: 'Göbek bakımı ve kulübe temizliği', minutes: 8, hasVideo: true, videoUrl: 'https://video.ornek.com/1', body: _longText),
    Lesson(id: 'd3', title: 'Sütten kesme', minutes: 80, body: _longText),
  ],
);

final courses = [course, const Course(id: 'k2', slug: 'dijital-ciftcilik', title: 'Dijital çiftçilik', category: 'Teknoloji', level: 'Orta', minutes: 45)];

final webinars = [
  Webinar(id: 'w1', title: 'Kış aylarında sürü beslemesi ve yem maliyetini düşürme yolları', description: _longText, host: 'Prof. Dr. Ayşegül Karaosmanoğlu', startsAt: ago(days: -6), minutes: 90, registered: true, joinUrl: 'https://yayin.ornek.com/1', registrationCount: 214),
  Webinar(id: 'w2', title: 'Hibe başvurusu', startsAt: ago(days: -20), minutes: 60),
];

final question = Question(
  id: 'q1',
  topic: QuestionTopic.vet,
  body: 'Gebe düveye hangi aşılar yapılır, hangi aydan sonra riskli olur ve arada kaç gün bırakmalıyım?',
  answerCount: 2,
  authorName: 'Kaan Uçar Hayvancılık',
  isMine: true,
  hasExpertAnswer: true,
  createdAt: ago(days: 2),
  answers: [Answer(id: 'y1', body: _longText, isExpert: true, author: zeynep, createdAt: ago(days: 1)), Answer(id: 'y2', body: 'Ben de merak ediyorum.', isMine: true, author: mehmet, createdAt: ago(hours: 3))],
);

// ── Güven, destek, kurum ─────────────────────────────────────────────────

final thread = [
  ThreadMessage(body: 'Teslim edilen hayvanın küpesi ilandakiyle aynı değil. $_longText', createdAt: ago(days: 2), isMine: true),
  ThreadMessage(body: 'Kaydını aldık, satıcıdan da bilgi istedik.', createdAt: ago(days: 1), isStaff: true),
  ThreadMessage(body: 'Küpe düşünce yenisi takıldı.', createdAt: ago(hours: 5), author: 'Ayşe Demir'),
];

Dispute dispute(String id, {DisputeStatus status = DisputeStatus.inReview}) => Dispute(
      id: id,
      publicNo: 77,
      listingNo: 10482,
      listingTitle: _titles[ListingKind.animal],
      reason: DisputeReason.notAsDescribed,
      description: _longText,
      status: status,
      resolution: status.isOpen ? null : 'Satıcı farkı iade etti.',
      isMine: true,
      opener: mehmet,
      other: kaan,
      escrowId: 'e1',
      attachmentPaths: const ['me/a.jpg', 'me/b.pdf'],
      messages: thread,
      createdAt: ago(days: 2),
    );

final escrows = [
  for (final (i, status) in EscrowStatus.values.indexed)
    Escrow(id: 'e$i', publicNo: 500 + i, amount: 1284500, status: status, isBuyer: i.isEven, buyer: mehmet, seller: kaan, listing: i == 1 ? null : listings.first, inspectionEndsAt: ago(days: -2), createdAt: ago(days: 5)),
];

SupportTicket ticket(String id, TicketStatus status, {bool guest = false}) => SupportTicket(
      id: id,
      publicNo: 512,
      topic: TicketTopic.account,
      status: status,
      isLive: guest,
      preview: 'ÇKS belgemi yükledim ama rozetim hâlâ görünmüyor, ne yapmalıyım? Belgeyi iki kez yükledim.',
      contactName: guest ? 'Hüseyin Karamanoğulları' : null,
      contact: guest ? 'huseyin@ornek.com' : null,
      user: guest ? null : mehmet,
      messages: thread,
      createdAt: ago(days: 2),
    );

const appConfig = AppConfig(escrowEnabled: true, supportEmail: 'destek@ornek.com', supportHours: 'Hafta içi 09:00 – 18:00', supportPhone: '02121112233');

const faqs = <Faq>[
  (id: 's1', question: 'Nasıl ilan verebilirim ve ilanım ne kadar süre yayında kalır?', answer: _longText), //
  (id: 's2', question: 'Telefon numaram görünür mü?', answer: 'Sen açmadıkça hayır.'),
];

OrganizationPanel organization(OrgRole role) => OrganizationPanel(
      id: 'org',
      name: 'Dulkadiroğlu Tarımsal Kalkınma Kooperatifi',
      slug: 'dulkadiroglu',
      type: OrganizationType.cooperative,
      place: kahramanmaras,
      description: _longText,
      myRole: role,
      stats: const OrganizationStats(liveListings: 1480, liveDeltaPct: 8.2, monthlySales: 12400000, salesDeltaPct: -3.4, pendingOffers: 270, memberCount: 42),
      members: [
        OrgMember(user: mehmet, role: role, joinedAt: ago(days: 200), isMe: true),
        OrgMember(user: ayse, role: OrgRole.admin, joinedAt: ago(days: 100)),
        OrgMember(user: kaan, role: OrgRole.editor, joinedAt: ago(days: 90)),
        OrgMember(user: veli, role: OrgRole.viewer, joinedAt: ago(days: 80)),
      ],
      invites: [
        OrgInvite(id: 'i1', token: 't1', email: 'zeynep.karahasanoglu@ornek-eposta.com', name: 'Zeynep Karahasanoğlu', role: OrgRole.editor, expiresAt: ago(days: -9)),
        OrgInvite(id: 'i2', token: 't2', email: 'emre@ornek.com', role: OrgRole.viewer, expiresAt: ago(days: 2), expired: true),
      ],
      imports: [
        ImportJob(id: 'j1', fileName: 'kasim_ayi_buyukbas_stok_listesi_son_hali.xlsx', totalRows: 1000, importedCount: 1000, failedCount: 0, createdAt: ago(days: 5)),
        ImportJob(id: 'j2', fileName: 'duveler.csv', totalRows: 60, importedCount: 57, failedCount: 3, createdAt: ago(days: 8), errors: const [ImportError(row: 4, title: 'Simental düve', message: 'İl bulunamadı: "Erzrum".')]),
        ImportJob(id: 'j3', fileName: 'yarim.csv', totalRows: 300, importedCount: 100, failedCount: 0, done: false, createdAt: ago(days: 9)),
      ],
    );

// ── Hizmetler ────────────────────────────────────────────────────────────

VetEmergency emergency(String id, {bool mine = false, bool accepted = false}) => VetEmergency(
      id: id,
      status: accepted ? 'accepted' : 'open',
      description: 'İneğim iki saattir doğuramıyor, buzağının ayağı göründü.',
      place: kahramanmaras,
      createdAt: ago(minutes: 20),
      isMine: mine,
      requester: kaan,
      phone: accepted ? '+905321112233' : null,
      vet: accepted ? zeynep : null,
      conversationId: accepted ? 'c1' : null,
      calledCount: 3,
      vets: [(listing: listing(ListingKind.vet, seller: zeynep), distanceKm: 12.4)],
      distanceKm: 0.8,
    );

// ── Yönetim ──────────────────────────────────────────────────────────────

final adminOverview = AdminOverview(
  listingsToday: 1284,
  listingsDeltaPct: 12.5,
  membersToday: 312,
  membersDeltaPct: -4,
  escrowTotal: 12450000,
  openDisputes: 7,
  pendingListings: 1412,
  pendingVerifications: 33,
  openReports: 9,
  openTickets: 21,
  dailyListings: [for (var i = 13; i >= 0; i--) (day: day(-i), count: 40 + i * 3)],
  isAdmin: true,
);

/// Sunucuda zamanı gelince kendiliğinden çalışan görevler.
const jobs = [
  'expire_listings', 'expire_offers', 'aggregate_listing_views', 'refresh_listing_facets', 'notify_price_drops', 'notify_saved_searches', 'service_housekeeping', //
  'escrow_housekeeping', 'send_webinar_reminders', 'send_herd_reminders', 'record_listing_prices', 'refresh_response_stats', 'maintain_partitions', 'cleanup_platform',
];

final adminHealth = AdminHealth(
  avgApiMs: 12.4,
  cacheHitPct: 99.1,
  connections: 18,
  maxConnections: 60,
  databaseMb: 212,
  jobs: [for (final job in jobs) (job: job, lastRunAt: ago(minutes: 8), error: job == 'notify_saved_searches' ? 'deadlock detected' : null)],
);

final reportEntries = [
  for (final target in ['listing', 'user', 'review', 'message', 'question', 'answer'])
    ReportEntry(id: 'r-$target', targetType: target, targetId: 'x', reason: ReportReason.fraud, detail: 'Kapora istedi, sonra numarasını kapattı. $_longText', reporter: kaan, openCount: 4, targetTitle: _titles[ListingKind.animal], targetRoute: target == 'listing' ? '/ilan/ilan-animal' : null, createdAt: ago(hours: 6)),
];

final adminUsers = [
  AdminUser(user: ayse, fullName: 'Ayşe Demir', email: 'ayse@ornek.com', phone: '+905321112233', isSuspended: true), //
  AdminUser(user: kaan, fullName: 'Kaan Uçar', email: 'kaan.ucar.hayvancilik.ve.tarim@ornek-eposta.com', staffRole: 'moderator'),
  AdminUser(user: mehmet, staffRole: 'admin'),
];

/// Sunucudaki ayarların tamamı.
final appSettings = [
  for (final MapEntry(key: key, value: (value, description)) in const <String, (Object, String)>{
    'auto_approve_max_risk': (20, 'Risk puanı (0-100) bu değere kadar olan ilan kendiliğinden yayına girer. -1 yazılırsa her ilan elle onay bekler, 100 yazılırsa hepsi anında yayınlanır'),
    'auto_publish_daily_limit': (20, 'Bir üyenin 24 saatte kendiliğinden yayına girebilecek ilan sayısı; sonrakiler elle onay bekler'),
    'conversation_daily_limit': (40, 'Bir kullanıcının günde başlatabileceği yeni sohbet sayısı'),
    'database_limit_mb': (500, 'Supabase planının veritabanı boyutu sınırı (ücretsiz plan 500 MB)'),
    'dispute_daily_limit': (5, 'Bir üyenin günlük uyuşmazlık kaydı sınırı'),
    'emergency_daily_limit': (5, 'Bir üyenin günlük acil hekim çağrısı sınırı'),
    'emergency_max_vets': (15, 'Bir acil çağrının gönderileceği en fazla hekim'),
    'escrow_enabled': (false, 'Emanet ödeme açık mı? Lisanslı bir ödeme kuruluşu bağlanmadan açma.'),
    'escrow_inspection_hours': (48, 'Teslimattan sonra alıcının itiraz süresi (saat)'),
    'herd_events_daily_limit': (20000, 'Bir üyenin 24 saatte sürü geçmişine yazabileceği satır (toplu iş her hayvana bir satır yazar)'),
    'herd_max_animals': (5000, 'Bir üyenin sürü defterindeki en fazla hayvan sayısı'),
    'herd_reminder_days': (2, 'Aşı / görev hatırlatması kaç gün önce gönderilsin (ayrıca aynı gün)'),
    'herd_write_hourly_limit': (1000, 'Bir üyenin saatte yapabileceği sürü kaydı (hayvan, olay, görev, süt, gelir-gider)'),
    'import_daily_rows': (5000, 'Bir kurumun günde toplu yükleyebileceği satır sayısı'),
    'listing_daily_limit': (10, 'Bir kullanıcının 24 saatte oluşturabileceği en fazla ilan'),
    'listing_daily_limit_enterprise': (50, 'Kurumsal / bayi hesapları için 24 saatlik ilan sınırı'),
    'listing_lifetime_days': (60, 'Yayına alınan ilanın yayında kalma süresi (gün)'),
    'listing_max_photos': (12, 'Bir ilana eklenebilecek en fazla fotoğraf'),
    'listing_publish_daily_limit': (200, 'Bir üyenin günde yayına gönderebileceği taslak sayısı'),
    'market_min_samples': (5, 'İlanlardan ortalama fiyat üretmek için gereken en az ilan sayısı'),
    'message_minute_limit': (30, 'Bir kullanıcının dakikada gönderebileceği mesaj sayısı'),
    'offer_hourly_limit': (20, 'Bir kullanıcının saatte verebileceği teklif sayısı'),
    'offer_lifetime_hours': (48, 'Yanıtlanmayan teklifin geçerlilik süresi (saat)'),
    'offer_min_ratio_pct': (50, 'Fiyat teklifi ilan fiyatının en az yüzde kaçı olabilir'),
    'org_invite_daily_limit': (30, 'Bir yöneticinin günlük davet sınırı'),
    'phone_reveal_daily_limit': (60, 'Bir kullanıcının günde görebileceği satıcı telefonu sayısı'),
    'phone_reveal_hourly_limit': (20, 'Bir kullanıcının saatte görebileceği satıcı telefonu sayısı'),
    'report_auto_hold_count': (5, 'Bir ilan bu kadar farklı üye tarafından şikâyet edilirse incelenene kadar yayından alınır'),
    'road_factor_pct': (130, 'Kuş uçuşu uzaklıktan yaklaşık yol uzunluğuna çevirme yüzdesi'),
    'support_email': ('', 'Yardım sayfasında gösterilecek e-posta adresi'),
    'support_hours': ('Hafta içi 09:00 – 18:00', 'Ekibin yanıt verdiği saatler (boşsa gösterilmez)'),
    'support_phone': ('', 'Yardım sayfasında gösterilecek telefon'),
    'transport_min_samples': (3, 'Ücret aralığı göstermek için gereken en az nakliye ilanı'),
    'upload_daily_limit': (600, 'Bir üyenin 24 saatte yükleyebileceği dosya sayısı (her fotoğraf iki dosyadır)'),
    'upload_daily_mb': (150, 'Bir üyenin 24 saatte yükleyebileceği toplam boyut (MB)'),
    'vet_default_slots': ('09:00,10:30,13:00,14:30,16:00', 'Saatlerini ayarlamamış hekimler için randevu saatleri (Pazar hariç)'),
    'view_events_keep_months': (2, 'Ham görüntülenme kayıtlarının saklanacağı ay sayısı (günlük toplamlar kalıcıdır)'),
  }.entries)
    AppSetting(key: key, value: value, description: description),
];

/// İçerik tablolarının satırları (yönetim panelindeki `content` çağrısı).
final contentRows = <String, List<JsonMap>>{
  'faqs': [{'id': 's1', 'question': 'Nasıl ilan verebilirim ve ilanım ne kadar süre yayında kalır?', 'answer': _longText, 'sort_order': 1, 'is_published': false}],
  'info_cards': [{'id': 'g1', 'section': 'grant', 'title': 'IPARD III', 'body': _longText, 'items': ['Ahır yapımı', 'Makine alımı'], 'tag': 'IPARD', 'icon': 'dairy', 'url': 'https://www.tkdk.gov.tr', 'sort_order': 4, 'is_published': true}],
  'market_bulletins': [{'id': 'b1', 'title': 'Çiğ süt tavsiye fiyatı yenilendi', 'body': _longText, 'tone': 'gold', 'published_on': '2026-12-20', 'is_published': true}],
  'webinars': [{'id': 'w1', 'title': 'Kış aylarında sürü beslemesi', 'description': _longText, 'host': 'Prof. Dr. Ayşegül Karaosmanoğlu', 'starts_at': '2027-01-14T17:00:00+00:00', 'minutes': 90, 'join_url': null, 'is_published': true}],
  'courses': [{'id': 'k1', 'slug': 'buzagi-bakimi', 'title': 'Buzağı bakımı', 'category': 'Hayvan sağlığı', 'level': 'Başlangıç', 'summary': null, 'cover': 'asset:cattle/calf_01.jpg', 'sort_order': 1, 'is_published': true}],
  'market_products': [{'id': 7, 'slug': 'cig-sut', 'name': 'Çiğ süt', 'unit': 'TL/litre', 'sort_order': 1, 'is_published': true}],
  'course_lessons': [{'id': 'd1', 'course_id': 'k1', 'title': 'Ağız sütü neden ilk iki saatte verilmeli?', 'body': _longText, 'video_url': null, 'minutes': 12, 'position': 1}],
};

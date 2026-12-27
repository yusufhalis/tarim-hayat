// Testlerin sahte sunucusu. Yalnızca test klasöründe bulunur; uygulama gerçek
// depolarla çalışır, burada depoların yerine bunlar verilir.
import 'dart:async';
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'veri.dart' as veri;

/// Bütün depoların yerine geçer: gelen çağrıları yazar, istenirse boş ya da hatalı yanıt verir.
class FakeServer {
  FakeServer({this._userId = veri.myId, this._account, this.empty = false, this.failure});

  /// Açık oturum yokken.
  FakeServer.visitor({bool empty = false, AppFailure? failure}) : this(userId: null, empty: empty, failure: failure);

  /// Listeler boş, kayıtlar yalnızca zorunlu alanlarıyla dönsün mü?
  bool empty;

  /// Doluysa her istek bu hatayla sonuçlanır.
  AppFailure? failure;

  /// Doluysa yanıtlar bu tamamlanana kadar bekler (meşgul düğme, çift dokunma).
  Completer<void>? hold;

  /// Kurumsal panel; `null` ise üyenin kurumu yoktur.
  OrganizationPanel? organization;

  /// Yalnızca bu çağrılar hatayla sonuçlanır (çağrı adı → hata).
  final refusals = <String, AppFailure>{};

  /// Örnek verinin yerine dönecek yanıtlar (çağrı adı → yanıt).
  final answers = <String, Object?>{};

  /// Örnek ilanların yerine dönecek ilan sayfaları (adres → sayfa).
  final details = <String, ListingDetail>{};

  /// Sunucunun açık giriş yolları.
  AuthOptions authOptions = (phone: true, email: true, signupOpen: true, emailAutoConfirm: false);

  /// Gelen çağrılar: `setFavorite(animal, on: true)`.
  final calls = <String>[];

  /// Çağrı adı → son gönderilen gövde.
  final bodies = <String, Object?>{};

  /// Gelen aramalar.
  final searches = <ListingQuery>[];

  final _sessions = StreamController<String?>.broadcast(sync: true);
  final _events = StreamController<RealtimeEvent>.broadcast(sync: true);

  /// Şifre yenileme bağlantısıyla gelindiğinde olay yazılır.
  final recovery = StreamController<void>.broadcast();

  AppUser? _account;
  AppUser get account => _account ?? (empty ? veri.bareAccount : veri.account(orgRole: organization?.myRole));
  set account(AppUser value) => _account = value;

  String? _userId;
  String? get userId => _userId;

  /// Oturum açar ya da ([id] null ise) kapatır.
  void session(String? id) => _sessions.add(_userId = id);

  /// Gerçek zamanlı olay yollar.
  void push(String name, [JsonMap payload = const {}]) => _events.add((name: name, payload: payload));

  /// [name] ile başlayan çağrılar.
  List<String> called(String name) => [for (final c in calls) if (c.startsWith('$name(')) c];

  Future<T> reply<T>(String call, T Function() data, {Object? body}) async {
    final name = call.split('(').first;
    calls.add(call);
    if (body != null) bodies[name] = body;
    await hold?.future;
    if (failure ?? refusals[name] case final f?) throw f;
    return answers.containsKey(name) ? answers[name] as T : data();
  }

  List<T> some<T>(List<T> items) => empty ? <T>[] : items;

  /// Birden çok sayfası olan sonuç; [empty] iken boş.
  Paged<T> page<T>(List<T> items, {int page = 1, int pageSize = 20}) => empty ? Paged<T>.empty() : Paged<T>(items: items, total: 1284, page: page, pageSize: pageSize);

  /// Uygulamaya verilecek sağlayıcılar.
  List<Override> get overrides => [
        currentUserIdProvider.overrideWith(() => _Session(this)),
        realtimeHubProvider.overrideWith((ref) => ref.watch(currentUserIdProvider) == null ? null : _Hub(this)),
        fileStoreProvider.overrideWithValue(_Files(this)),
        adminRepositoryProvider.overrideWithValue(_Admin(this)),
        authRepositoryProvider.overrideWithValue(_Auth(this)),
        educationRepositoryProvider.overrideWithValue(_Education(this)),
        engagementRepositoryProvider.overrideWithValue(_Engagement(this)),
        financeRepositoryProvider.overrideWithValue(_Finance(this)),
        herdRepositoryProvider.overrideWithValue(_Herd(this)),
        listingRepositoryProvider.overrideWithValue(_Listings(this)),
        locationRepositoryProvider.overrideWithValue(_Locations(this)),
        marketRepositoryProvider.overrideWithValue(_Market(this)),
        messagingRepositoryProvider.overrideWithValue(_Messaging(this)),
        organizationRepositoryProvider.overrideWithValue(_Organizations(this)),
        profileRepositoryProvider.overrideWithValue(_Profiles(this)),
        servicesRepositoryProvider.overrideWithValue(_Services(this)),
        supportRepositoryProvider.overrideWithValue(_Support(this)),
        trustRepositoryProvider.overrideWithValue(_Trust(this)),
        // Bu ikisi depo kullanmadan doğrudan veritabanı işlevini çağırır.
        dashboardProvider.overrideWith((ref) async {
          if (ref.watch(currentUserIdProvider) == null) return const DashboardData();
          ref.watch(herdRevisionProvider);
          return reply('dashboard()', () => empty ? const DashboardData() : DashboardData(offersToday: 2, pendingOffers: 9, tasksSoon: 4, vaccinesSoon: 1, herd: veri.herd, conversations: veri.talks.take(3).toList()));
        }),
        profileStatsProvider.overrideWith((ref) async {
          if (ref.watch(currentUserIdProvider) == null) return const ProfileStats();
          return reply('profileStats()', () => empty ? const ProfileStats() : const ProfileStats(liveListings: 12, views30d: 128450, viewsDeltaPct: 12.4, pendingOffers: 9, favoriteCount: 31));
        }),
      ];
}

class _Session extends CurrentUserIdNotifier {
  _Session(this._server);

  final FakeServer _server;

  @override
  String? build() {
    final sub = _server._sessions.stream.listen((id) => state = id);
    ref.onDispose(sub.cancel);
    return _server.userId;
  }
}

class _Hub implements RealtimeHub {
  _Hub(this._server);

  final FakeServer _server;

  @override
  Stream<RealtimeEvent> get events => _server._events.stream;
  @override
  Stream<void> get reconnected => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

/// Sonuç döndürmeyen bütün yazma çağrıları [noSuchMethod] ile karşılanır: yalnızca
/// kaydedilirler. Sonucu olan bir çağrı burada karşılanamaz; test tür hatasıyla durur.
abstract class _Repo {
  _Repo(this.s);

  final FakeServer s;

  static String _name(Symbol symbol) => '$symbol'.split('"')[1];
  static Object? _plain(Object? v) => v is Enum ? v.name : v;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final args = [
      for (final v in invocation.positionalArguments) _plain(v),
      for (final e in invocation.namedArguments.entries)
        if (e.value != null) '${_name(e.key)}: ${_plain(e.value)}',
    ];
    return s.reply<void>('${_name(invocation.memberName)}(${args.join(', ')})', () {}, body: {for (final e in invocation.namedArguments.entries) _name(e.key): e.value});
  }
}

class _Files extends _Repo implements FileStore {
  _Files(super.s);

  @override
  String publicUrl(FileBucket bucket, String path) => 'https://dosya.invalid/${bucket.id}/$path';
  @override
  Future<String> signedUrl(FileBucket bucket, String path, {Duration expiresIn = const Duration(minutes: 30)}) => s.reply('signedUrl($path)', () => publicUrl(bucket, path));
}

class _Listings extends _Repo implements ListingRepository {
  _Listings(super.s);

  List<Listing> _matching(ListingQuery q) => s.some([
        for (final l in veri.listings)
          if (q.kinds.isEmpty || q.kinds.contains(l.kind)) l,
      ]);

  @override
  Future<ListingPage> search(ListingQuery query) {
    s.searches.add(query);
    return s.reply('search(${query.kinds.map((k) => k.name).join('+')})', () {
      final items = _matching(query);
      return ListingPage(items: items, total: items.isEmpty ? 0 : 1284, page: query.page, pageSize: query.pageSize, fuzzy: query.text == 'simantal');
    });
  }

  @override
  Future<List<Listing>> map(ListingQuery query) => s.reply('map()', () => _matching(query));
  @override
  Future<Map<String, Map<String, int>>> facets(ListingKind kind) => s.reply('facets(${kind.name})', () => s.empty ? {} : {'breed': {'simental': 1284, 'merinos': 8}});

  @override
  Future<ListingDetail> detail(String ref) => s.reply('detail($ref)', () {
        if (s.details[ref] case final custom?) return custom;
        final mine = ref.startsWith('benim-') && s.userId != null;
        final kind = ListingKind.values.where((k) => ref.endsWith('-${k.dbValue}')).firstOrNull;
        if (kind == null) throw const NotFoundFailure('İlan bulunamadı.');
        return s.empty ? veri.bareDetail(kind, mine: mine) : veri.detail(kind, mine: mine);
      });

  @override
  Future<List<Listing>> byRefs(List<String> refs) => s.reply('byRefs(${refs.join('+')})', () => [for (final l in s.some(veri.listings)) if (refs.contains(l.id)) l]);
  @override
  Future<List<Listing>> similar(String id, {int limit = 4}) => s.reply('similar($id)', () => s.some(veri.listings.take(limit).toList()));
  @override
  Future<List<Listing>> featured({int limit = 8}) => s.reply('featured()', () => s.some(veri.listings));
  @override
  Future<Paged<Listing>> bySeller(String userId, {int page = 1}) => s.reply('bySeller($userId)', () => s.page(veri.listings, page: page));
  @override
  Future<List<FeedPriceRow>> feedPrices({int limit = 4}) => s.reply('feedPrices()', () => s.some(const [
        FeedPriceRow(slug: 'ilan-feed', title: 'Yonca balyası', feedType: 'Yonca', price: 187.5, priceUnit: PriceUnit.perBale, pricePerKg: 8.33, offerCount: 1284, proteinPct: 18.5), //
        FeedPriceRow(slug: 'ilan-feed', title: 'Arpa', feedType: 'Buzağı Yemi', price: 14850, priceUnit: PriceUnit.perTon, pricePerKg: 14.85, offerCount: 2),
      ]));
  @override
  Future<List<Breed>> breeds() => s.reply('breeds()', () => s.some(veri.breeds));
  @override
  Future<List<String>> machineryBrands() => s.reply('machineryBrands()', () => s.some(const ['New Holland', 'Massey Ferguson', 'Claas']));
  @override
  Future<ListingDetail> create(JsonMap body) => s.reply('create(${body['kind']})', () => veri.detail(ListingKind.fromDb('${body['kind']}'), mine: true), body: body);
  @override
  Future<ListingDetail> update(String id, JsonMap body) => s.reply('update($id)', () => veri.detail(ListingKind.fromDb(id), mine: true), body: body);
  @override
  Future<JsonMap> uploadPhoto({required Uint8List full, required Uint8List thumb, required int width, required int height}) =>
      s.reply('uploadPhoto()', () => {'path': 'me/foto${s.called('uploadPhoto').length}.jpg', 'width': width, 'height': height});
  @override
  Future<ListingDetail> setStatus(String id, ListingStatus status, {String? reason}) => s.reply(
        'setStatus($id, ${status.name}${reason == null ? '' : ', $reason'})',
        () => veri.detail(ListingKind.animal, mine: true, status: status == ListingStatus.pending ? ListingStatus.active : status),
      );
  @override
  Future<String> revealPhone(String listingId) => s.reply('revealPhone($listingId)', () => '+905321112233');
  @override
  Future<Paged<MyListing>> mine({String box = 'all', int page = 1, int pageSize = 24}) => s.reply('mine($box, $page)', () => s.page(veri.myListings, page: page, pageSize: pageSize));
}

class _Engagement extends _Repo implements EngagementRepository {
  _Engagement(super.s);

  @override
  Future<Set<String>> favoriteIds() => s.reply('favoriteIds()', () => s.empty ? {} : {'animal', 'feed'});
  @override
  Future<Set<String>> mergeFavorites(Set<String> ids) => s.reply('mergeFavorites(${ids.join('+')})', () => {'animal', ...ids});
  @override
  Future<Paged<Listing>> favorites({int page = 1, int pageSize = 24}) => s.reply('favorites()', () => s.page([...veri.listings, veri.listing(ListingKind.animal, id: 'eski', status: ListingStatus.sold)], pageSize: pageSize));
  @override
  Future<List<Listing>> recent({int limit = 8}) => s.reply('recent()', () => s.some(veri.listings));
  @override
  Future<List<SavedSearch>> savedSearches() => s.reply('savedSearches()', () => s.some(const [SavedSearch(id: 's1', name: 'Kahramanmaraş çevresinde gebe Simental düve', route: '/ilanlar/hayvan?il=46&irk=simental')]));
  @override
  Future<Paged<Review>> reviews(String userId, {int page = 1}) => s.reply('reviews($userId, $page)', () => s.page([
            Review(id: 'r1', rating: 5, comment: 'Anlattığı gibi çıktı, teslimat sorunsuzdu.', reply: 'Teşekkürler, yine bekleriz.', reviewer: veri.kaan, listingId: 'animal', listingTitle: veri.listings.first.title, createdAt: veri.ago(days: 12)), //
            Review(id: 'r2', rating: 2, reviewer: veri.mehmet, isMine: true, createdAt: veri.ago(days: 30)),
            Review(id: 'r3', rating: 4, createdAt: veri.ago(days: 60)),
          ], page: page));
  @override
  Future<CursorPage<AppNotification>> notifications({String? before, int limit = 20}) =>
      s.reply('notifications($before)', () => before == null ? CursorPage(items: s.some(veri.notifications), nextCursor: s.empty ? null : '${veri.notifications.last.id}') : CursorPage(items: [veri.oldNotification]));
}

class _Messaging extends _Repo implements MessagingRepository {
  _Messaging(super.s);

  Offer _offer(String id, OfferStatus status) => veri.offer(id, OfferKind.price, status, amount: 118000);

  @override
  Future<Conversation> start({String? listingId, String? userId}) => s.reply('start(${listingId ?? userId})', () => veri.talks.first);
  @override
  Future<CursorPage<Conversation>> conversations({String? query, bool archived = false, String? before, int limit = 30}) =>
      s.reply('conversations($query, $archived, $before)', () => CursorPage(items: s.some(veri.talks), nextCursor: s.empty || before != null ? null : 'x'));
  @override
  Future<Conversation> conversation(String id) => s.reply('conversation($id)', () {
        if (id == 'yok') throw const NotFoundFailure('Sohbet bulunamadı.');
        final found = veri.talks.where((t) => t.id == id).firstOrNull ?? veri.talk(id, veri.ayse, 'x', about: veri.listings.first);
        return s.empty ? Conversation(id: id, createdAt: veri.now, other: found.other) : found;
      });
  @override
  Future<CursorPage<ChatMessage>> messages(String conversationId, {String? before, int limit = 40}) =>
      s.reply('messages($conversationId, $before)', () => CursorPage(items: before == null ? s.some(veri.messages.reversed.toList()) : const [], nextCursor: s.empty || before != null ? null : '1'));
  @override
  Future<ChatMessage> send({required String clientId, String? conversationId, String? listingId, String? body, String? attachmentPath, String? attachmentName}) => s.reply(
        'send($body)',
        () => ChatMessage(id: 99, conversationId: conversationId ?? 'c1', type: MessageType.text, createdAt: DateTime.now(), isMine: true, body: body, clientId: clientId),
        body: {'clientId': clientId},
      );
  @override
  Future<ChatMessage> sendFile(String conversationId, Uint8List bytes, {required String name, required String extension, required String contentType, String? clientId}) => s.reply(
        'sendFile($name)',
        () => ChatMessage(id: 98, conversationId: conversationId, type: MessageType.file, createdAt: DateTime.now(), isMine: true, attachmentName: name, clientId: clientId),
        body: {'clientId': clientId},
      );
  @override
  Future<String> revealPhone(String conversationId) => s.reply('revealPhone($conversationId)', () => '+905321112233');
  @override
  Future<Offer> offer({required double amount, String? listingId, String? conversationId, String? note}) => s.reply('offer($amount, ${listingId ?? conversationId}, $note)', () => _offer('yeni', OfferStatus.pending));
  @override
  Future<Offer> respond(String offerId, {required bool accept, String? note}) => s.reply('respond($offerId, $accept)', () => _offer(offerId, accept ? OfferStatus.accepted : OfferStatus.rejected));
  @override
  Future<Offer> withdraw(String offerId) => s.reply('withdraw($offerId)', () => _offer(offerId, OfferStatus.withdrawn));
  @override
  Future<Offer> close(String offerId, {required bool completed, String? note}) => s.reply('close($offerId, $completed, $note)', () => _offer(offerId, completed ? OfferStatus.completed : OfferStatus.cancelled));
  @override
  Future<Paged<OfferEntry>> offers({String box = 'received', OfferStatus? status, OfferKind? kind, int page = 1}) =>
      s.reply('offers($box, $page)', () => s.page([for (final m in veri.messages) if (m.offer case final o?) (offer: o, listing: o.id == 'o3' ? null : veri.listings.first, other: o.id == 'o4' ? null : veri.kaan)], page: page));
  @override
  Future<Badges> badges() => s.reply('badges()', () => s.empty ? const Badges() : const Badges(unreadMessages: 122, unreadNotifications: 5, pendingOffers: 27));
}

class _Profiles extends _Repo implements ProfileRepository {
  _Profiles(super.s);

  @override
  Future<AppUser> myAccount() => s.reply('myAccount()', () => s.account);
  @override
  Future<AppUser> update({String? fullName, String? displayName, UserRole? role, String? bio, String? phone, PlaceRef? place, String? avatarPath}) => s.reply(
        'updateProfile($displayName)',
        () => s.account,
        body: {'fullName': fullName, 'displayName': displayName, 'role': role, 'bio': bio, 'phone': phone, 'place': place, 'avatarPath': avatarPath},
      );
  @override
  Future<AppUser> setNotification(NotificationTopic topic, {required bool on}) => s.reply('setNotification(${topic.name}, $on)', () => s.account);
  @override
  Future<AppUser> setShowPhone({required bool on}) => s.reply('setShowPhone($on)', () => s.account);
  @override
  Future<AppUser> setMarketing({required bool on}) => s.reply('setMarketing($on)', () => s.account);
  @override
  Future<void> deleteAccount() async {
    await s.reply('deleteAccount()', () {});
    s.session(null);
  }
  @override
  Future<Profile> publicProfile(String userId) => s.reply('publicProfile($userId)', () {
        if (userId == 'yok') throw const NotFoundFailure('Üye bulunamadı.');
        if (s.empty) return Profile(summary: SellerSummary(id: userId, displayName: 'Üye', memberSince: veri.now));
        final summary = [veri.mehmet, veri.ayse, veri.kaan, veri.veli, veri.zeynep].firstWhere((u) => u.id == userId);
        return Profile(summary: summary, bio: veri.account().profile.bio, place: veri.kahramanmaras, isSuspended: userId == 'u3');
      });
  @override
  Future<List<SellerSummary>> blockedUsers() => s.reply('blockedUsers()', () => s.some([veri.veli]));
  @override
  Future<List<VerificationEntry>> verifications() => s.reply('verifications()', () => s.some([
        (type: VerificationType.phone, status: VerificationStatus.none, rejectReason: null, documentPath: null), //
        (type: VerificationType.identity, status: VerificationStatus.approved, rejectReason: null, documentPath: 'me/kimlik.jpg'),
        (type: VerificationType.cks, status: VerificationStatus.rejected, rejectReason: 'Belge okunmuyor. Daha net bir fotoğraf yükleyebilir misin? Köşeleri de görünsün.', documentPath: 'me/cks.pdf'),
        (type: VerificationType.company, status: VerificationStatus.pending, rejectReason: null, documentPath: null),
      ]));
  @override
  Future<JsonMap> prefs() => s.reply('prefs()', () => s.empty ? {} : {'guven_listesi': ['rozet', 'kupe']});
}

class _Auth extends _Repo implements AuthRepository {
  _Auth(super.s);

  @override
  Stream<void> get passwordRecovery => s.recovery.stream;
  @override
  Future<AuthOptions> options() => s.reply('options()', () => s.authOptions);
  @override
  Future<void> signInWithPassword(String email, String password) async {
    await s.reply('signInWithPassword($email, $password)', () {});
    s.session(veri.myId);
  }

  @override
  Future<void> verifyCode(String phone, String code) async {
    await s.reply('verifyCode($phone, $code)', () {});
    s.session(veri.myId);
  }

  @override
  Future<void> signUpWithPhone(SignUpForm form) => s.reply('signUpWithPhone(${form.phone})', () {}, body: form.metadata);
  @override
  Future<bool> signUpWithEmail(SignUpForm form, {String? redirectTo}) => s.reply('signUpWithEmail(${form.email})', () => false, body: form.metadata);
  @override
  Future<void> signOut() async {
    await s.reply('signOut()', () {});
    s.session(null);
  }
}

class _Herd extends _Repo implements HerdRepository {
  _Herd(super.s);

  @override
  Future<HerdOverview> overview() => s.reply('herdOverview()', () => s.empty ? const HerdOverview() : veri.herd);
  @override
  Future<Paged<HerdAnimal>> animals({String? query, HerdGroup? group, HerdStatus? status, bool exited = false, int page = 1, int pageSize = 50}) => s.reply(
        'animals($query, ${group?.name}, ${status?.name}, $exited, $page)',
        () => s.page([for (final a in veri.animals) exited ? veri.animal(a.id, a.earTag, name: a.name, exit: 'sold') : a], page: page, pageSize: pageSize),
      );
  @override
  Future<List<HerdAnimal>> export() => s.reply('export()', () => s.some([for (var i = 0; i < 4; i++) ...veri.animals]));
  @override
  Future<HerdAnimalDetail> animal(String id) => s.reply('animal($id)', () => s.empty ? HerdAnimalDetail(animal: HerdAnimal(id: id, earTag: 'TR2500014482', species: 'cattle', isFemale: true, group: HerdGroup.other, status: HerdStatus.healthy)) : veri.animalDetail);
  @override
  Future<HerdAnimal> saveAnimal(JsonMap body) => s.reply('saveAnimal()', () => veri.animals.first, body: body);
  @override
  Future<HerdCalendar> calendar(DateTime from, DateTime to) => s.reply('calendar()', () => s.empty ? (tasks: const <HerdTask>[], births: const <({String animalId, String name, DateTime date})>[]) : veri.calendar);
  @override
  Future<Paged<HerdFinanceEntry>> finance({DateTime? month, int page = 1}) => s.reply('finance(${month?.month}, $page)', () => s.page(veri.ledger, page: page));
}

class _Services extends _Repo implements ServicesRepository {
  _Services(super.s);

  Future<Offer> _request(String call, OfferKind kind, Map<String, Object?> body) => s.reply(call, () => veri.offer('yeni', kind, OfferStatus.pending), body: body);

  @override
  Future<RentalQuote> quote(String listingId, DateTime start, DateTime end) => s.reply('quote($listingId)', () {
        final days = DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays + 1;
        return RentalQuote(days: days, available: true, total: 18500.0 * days, deposit: 25000, withOperator: true, fuelIncluded: false, minDays: 3, minDaysOk: days >= 3);
      });
  @override
  Future<List<BusyRange>> busyDates(String listingId, {DateTime? from, DateTime? to}) => s.reply('busyDates($listingId)', () => s.some([(from: veri.day(3), to: veri.day(4), manual: false), (from: veri.day(6), to: veri.day(6), manual: true)]));
  @override
  Future<Offer> requestRental(String listingId, DateTime start, DateTime end, {String? note}) => _request('requestRental($listingId)', OfferKind.rental, {'start': start, 'end': end, 'note': note});
  @override
  Future<Offer> requestBulkOrder(String listingId, double quantity, {String? unit, String? note}) => _request('requestBulkOrder($listingId)', OfferKind.bulkOrder, {'quantity': quantity, 'unit': unit});
  @override
  Future<Offer> applyToJob(String listingId, {String? note, double? salary, int? experienceYears, DateTime? startDate}) =>
      _request('applyToJob($listingId)', OfferKind.application, {'note': note, 'salary': salary, 'experienceYears': experienceYears});
  @override
  Future<TransportEstimate> estimateTransport(int fromProvinceId, int toProvinceId, {String type = 'livestock'}) =>
      s.reply('estimateTransport($fromProvinceId, $toProvinceId, $type)', () => s.empty ? const TransportEstimate(distanceKm: 870, durationHours: 12.4) : const TransportEstimate(distanceKm: 870, durationHours: 12.4, priceMin: 28500, priceMax: 41200, sampleCount: 14));
  @override
  Future<Offer> requestTransport(String listingId, {required int from, required int to, required DateTime date, String? note}) => _request('requestTransport($listingId)', OfferKind.transport, {'from': from, 'to': to, 'date': date, 'note': note});
  @override
  Future<({DateTime date, List<VetSlot> slots})> vetSlots(String listingId, {DateTime? date}) => s.reply('vetSlots($listingId)', () {
        final day = date ?? veri.day(1);
        return (date: day, slots: s.some([for (final h in [9, 10, 13, 14, 16]) (time: '${'$h'.padLeft(2, '0')}:30', at: DateTime(day.year, day.month, day.day, h, 30), available: h != 13)]));
      });
  @override
  Future<Offer> requestAppointment(String listingId, DateTime at, {String? service, int? animalCount, String? note}) => _request('requestAppointment($listingId)', OfferKind.appointment, {'at': at, 'service': service, 'note': note});
  @override
  Future<VetHours> myVetHours() => s.reply('myVetHours()', () => s.empty ? const {} : const {1: ['09:00', '10:30'], 2: ['09:00']});
  @override
  Future<VetHours> saveVetHours(VetHours hours) => s.reply('saveVetHours()', () => hours, body: hours);
  @override
  Future<VetEmergency> callEmergency({required PlaceRef place, required String description, String? phone}) => s.reply('callEmergency($phone)', () => veri.emergency('yeni', mine: true), body: {'place': place, 'description': description});
  @override
  Future<VetEmergency> acceptEmergency(String id) => s.reply('acceptEmergency($id)', () => veri.emergency(id, accepted: true));
  @override
  Future<({VetEmergency? mine, List<VetEmergency> incoming})> emergencies() =>
      s.reply('emergencies()', () => (mine: s.empty ? null : veri.emergency('b1', mine: true), incoming: s.some([veri.emergency('g1'), veri.emergency('g2', accepted: true)])));
}

class _Trust extends _Repo implements TrustRepository {
  _Trust(super.s);

  @override
  Future<Escrow> startEscrow(String offerId) => s.reply('startEscrow($offerId)', () => veri.escrows.first);
  @override
  Future<Escrow> updateEscrow(String id, String action, {String? note}) => s.reply('updateEscrow($id, $action)', () => veri.escrows.first);
  @override
  Future<List<Escrow>> escrows() => s.reply('escrows()', () => s.some(veri.escrows));
  @override
  Future<Dispute> openDispute({String? listingRef, String? escrowId, required DisputeReason reason, required String description, List<String> attachmentPaths = const [], String? clientId}) =>
      s.reply('openDispute(${listingRef ?? escrowId}, ${reason.name})', () => veri.dispute('d1'), body: {'description': description, 'files': attachmentPaths});
  @override
  Future<List<Dispute>> disputes() => s.reply('disputes()', () => s.some([for (final st in DisputeStatus.values) veri.dispute('d-${st.name}', status: st)]));
  @override
  Future<Dispute> dispute(String id) => s.reply('dispute($id)', () => s.empty ? Dispute(id: id, publicNo: 1, reason: DisputeReason.other, description: '', status: DisputeStatus.closed, createdAt: veri.now) : veri.dispute(id));
}

class _Finance extends _Repo implements FinanceRepository {
  _Finance(super.s);

  @override
  Future<FinanceContent> content() => s.reply('financeContent()', () => s.empty ? (grants: const <InfoCard>[], insurance: const <InfoCard>[]) : veri.financeContent);
  @override
  Future<List<SavedCalculation>> calculations(String kind) => s.reply('calculations($kind)', () => s.some(veri.calculations(kind)));
  @override
  Future<SavedCalculation> save(String kind, {required Map<String, num> input, required Map<String, num> result, String? title}) =>
      s.reply('saveCalculation($kind)', () => veri.calculations(kind).first, body: {'input': input, 'result': result});
}

class _Market extends _Repo implements MarketRepository {
  _Market(super.s);

  @override
  Future<MarketOverview> overview() => s.reply('marketOverview()', () => s.empty ? const MarketOverview() : veri.market);
}

class _Education extends _Repo implements EducationRepository {
  _Education(super.s);

  Question _question(String id) => s.empty ? Question(id: id, topic: QuestionTopic.agronomy, body: 'Soru', createdAt: veri.now) : veri.question;

  @override
  Future<List<Course>> courses() => s.reply('courses()', () => s.some(veri.courses));
  @override
  Future<Course> course(String slug) => s.reply('course($slug)', () => s.empty ? Course(id: 'k', slug: slug, title: 'Ders', category: 'Genel', level: 'Orta') : veri.course);
  @override
  Future<List<Webinar>> webinars() => s.reply('webinars()', () => s.some(veri.webinars));
  @override
  Future<Paged<Question>> questions({QuestionTopic? topic, int page = 1}) => s.reply('questions(${topic?.name}, $page)', () => s.page([veri.question], page: page));
  @override
  Future<Question> question(String id) => s.reply('question($id)', () => _question(id));
  @override
  Future<Question> ask(QuestionTopic topic, String body, {String? clientId}) => s.reply('ask(${topic.name}, $body)', () => veri.question);
  @override
  Future<Question> answer(String questionId, String body) => s.reply('answer($questionId, $body)', () => veri.question);
}

class _Support extends _Repo implements SupportRepository {
  _Support(super.s);

  @override
  Future<AppConfig> appConfig() => s.reply('appConfig()', () => s.empty ? const AppConfig() : veri.appConfig);
  @override
  Future<List<Faq>> faqs() => s.reply('faqs()', () => s.some(veri.faqs));
  @override
  Future<SupportTicket> create({required TicketTopic topic, required String body, bool isLive = false, String? contactName, String? contact, String? clientId}) =>
      s.reply('createTicket(${topic.name}, $body, $isLive, $contactName, $contact)', () => veri.ticket('t1', TicketStatus.open));
  @override
  Future<List<SupportTicket>> tickets() => s.reply('tickets()', () => s.some([for (final st in TicketStatus.values) veri.ticket('t-${st.name}', st)]));
  @override
  Future<SupportTicket> ticket(String id) => s.reply('ticket($id)', () {
        if (id == 'yok') throw const NotFoundFailure('Destek talebi bulunamadı.');
        return veri.ticket(id, s.empty ? TicketStatus.closed : TicketStatus.answered, guest: id == 'misafir');
      });
}

class _Organizations extends _Repo implements OrganizationRepository {
  _Organizations(super.s);

  @override
  Future<OrganizationPanel?> mine() => s.reply('myOrganization()', () => s.organization);
  @override
  Future<OrgInvite> invite({required String email, required OrgRole role, String? name}) => s.reply('invite($email, ${role.name}, $name)', () => OrgInvite(id: 'yeni', token: 'abc-123', email: email, name: name, role: role, expiresAt: veri.ago(days: -14)));
  @override
  Future<InvitePreview> invitePreview(String token) => s.reply('invitePreview($token)', () {
        if (token == 'bozuk') throw const NotFoundFailure('Bu davet kullanılmış, iptal edilmiş ya da süresi dolmuş.');
        return const InvitePreview(organizationName: 'Dulkadiroğlu Tarımsal Kalkınma Kooperatifi', organizationType: OrganizationType.cooperative, role: OrgRole.editor, inviter: 'Ayşe Demir');
      });
  @override
  Future<ImportJob> import({required String fileName, required List<JsonMap> rows, ListingKind kind = ListingKind.animal, void Function(int done)? onProgress}) =>
      s.reply('import($fileName, ${kind.name})', () => ImportJob(id: 'yeni', fileName: fileName, totalRows: rows.length, importedCount: rows.length - 1, failedCount: 1, createdAt: veri.now, errors: const [ImportError(row: 3, title: 'Koç', message: 'İl bulunamadı: "Erzrum".')]), body: rows);
}

class _Locations extends _Repo implements LocationRepository {
  _Locations(super.s);

  @override
  Future<List<District>> districts(int provinceId) => s.reply('districts($provinceId)', () => s.some([
        District(id: provinceId * 10 + 1, provinceId: provinceId, name: 'Dulkadiroğlu', slug: 'dulkadiroglu', lat: 37.58, lng: 36.93), //
        District(id: provinceId * 10 + 2, provinceId: provinceId, name: 'Onikişubat', slug: 'onikisubat'),
      ]));
  @override
  Future<PlaceRef?> nearest(GeoPoint point) => s.reply('nearest()', () => veri.kahramanmaras);
}

class _Admin extends _Repo implements AdminRepository {
  _Admin(super.s);

  @override
  Future<AdminOverview> overview() => s.reply('adminOverview()', () => s.empty ? AdminOverview(isAdmin: true, dailyListings: [(day: veri.day(0), count: 0)]) : veri.adminOverview);
  @override
  Future<AdminHealth> health() => s.reply('adminHealth()', () => s.empty ? const AdminHealth() : veri.adminHealth);
  @override
  Future<Paged<ListingDetail>> listingQueue({int page = 1}) => s.reply('listingQueue($page)', () => s.page([
            ListingDetail(listing: veri.listing(ListingKind.animal, id: 'kuyruk', status: ListingStatus.pending, seller: veri.kaan), riskScore: 72, riskReasons: const ['Yeni üye', 'Açıklamada telefon numarası var'], photos: const [(path: 'u2/a.jpg', width: 1, height: 1)], description: 'Açıklama'), //
            veri.bareDetail(ListingKind.other),
          ]));
  @override
  Future<Paged<VerificationRequest>> verifications({int page = 1}) => s.reply('verificationQueue($page)', () => s.page([
            for (final t in VerificationType.values) VerificationRequest(id: t.name, type: t, documentPath: t == VerificationType.cks ? 'u2/belge.pdf' : 'u2/belge.jpg', fullName: 'Kaan Uçar', user: veri.kaan, note: 'Belgenin aslı kooperatifte, isterseniz getirebilirim.', createdAt: veri.ago(hours: 9)),
          ]));
  @override
  Future<Paged<ReportEntry>> reports({int page = 1}) => s.reply('reports($page)', () => s.page(veri.reportEntries));
  @override
  Future<Paged<Dispute>> disputes({bool open = true, int page = 1}) => s.reply('adminDisputes($open, $page)', () => s.page([veri.dispute('d1', status: open ? DisputeStatus.open : DisputeStatus.resolved)], page: page));
  @override
  Future<Paged<SupportTicket>> tickets({TicketStatus status = TicketStatus.open, int page = 1}) => s.reply('adminTickets(${status.name}, $page)', () => s.page([veri.ticket('t1', status), veri.ticket('misafir', status, guest: true)], page: page));
  @override
  Future<Paged<AdminUser>> users({String? query, int page = 1}) => s.reply('users($query, $page)', () => s.page(veri.adminUsers, page: page));
  @override
  Future<List<AppSetting>> settings() => s.reply('settings()', () => s.some(veri.appSettings));
  @override
  Future<CursorPage<AuditEntry>> audit({String? before}) => s.reply('audit($before)', () => CursorPage(
        items: s.some([
          for (final (i, action) in const ['listing_status', 'setting_changed', 'update', 'bilinmeyen_islem'].indexed) AuditEntry(id: i + (before == null ? 10 : 0), action: action, entity: 'faqs', entityId: 'auto_approve_max_risk', actor: i == 3 ? null : 'Kaan Uçar Hayvancılık ve Tarım Ürünleri Ltd. Şti.', createdAt: veri.ago(hours: i)),
        ]),
        nextCursor: s.empty || before != null ? null : '10',
      ));
  @override
  Future<List<JsonMap>> content(String table, {required String orderBy, bool ascending = true, Map<String, Object> match = const {}}) => s.reply('content($table)', () => s.some(veri.contentRows[table]!));
  @override
  Future<void> saveContent(String table, JsonMap row, {bool isNew = false}) => s.reply('saveContent($table, $isNew)', () {}, body: row);
}

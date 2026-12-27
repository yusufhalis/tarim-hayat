// Sağlayıcıların kendi mantığı: favoriler, hesap güncellemeleri ve açık sohbet.
import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

class _User extends CurrentUserIdNotifier {
  _User(this.id);
  final String? id;
  @override
  String? build() => id;
  void set(String? value) => state = value;
}

class _Guest implements GuestFavoritesStore {
  Set<String> ids = const {};
  @override
  Set<String> read() => ids;
  @override
  Future<void> write(Set<String> ids) async => this.ids = ids;
}

class _Hub implements RealtimeHub {
  final controller = StreamController<RealtimeEvent>.broadcast(sync: true);
  @override
  Stream<RealtimeEvent> get events => controller.stream;
  @override
  Stream<void> get reconnected => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

class _Engagement implements EngagementRepository {
  AppFailure? failure;
  final calls = <String>[];
  Set<String> server = {'a'};

  @override
  Future<Set<String>> favoriteIds() async => server;
  @override
  Future<Set<String>> mergeFavorites(Set<String> ids) async => server = {...server, ...ids};
  @override
  Future<void> setFavorite(String listingId, {required bool on}) async {
    calls.add('$listingId $on');
    if (failure case final f?) throw f;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profiles implements ProfileRepository {
  @override
  Future<AppUser> myAccount() async => _named('ilk');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AppUser _named(String name) => AppUser(profile: Profile(summary: SellerSummary(id: 'me', displayName: name, memberSince: DateTime(2026))), account: AccountDetails(fullName: name));

ChatMessage _message(int id, {String? clientId, Offer? offer}) => ChatMessage(id: id, conversationId: 'c1', type: offer == null ? MessageType.text : MessageType.offer, createdAt: DateTime(2026, 1, 1, 0, id), clientId: clientId, offer: offer);

class _Messaging implements MessagingRepository {
  /// Sunucudaki mesajlar (eskiden yeniye).
  List<ChatMessage> server = [for (var i = 1; i <= 100; i++) _message(i)];
  AppFailure? failure;
  Completer<ChatMessage>? sending;
  int unread = 0;
  int reads = 0;

  @override
  Future<Conversation> conversation(String id) async => Conversation(id: id, createdAt: DateTime(2026), unreadCount: unread);
  @override
  Future<CursorPage<ChatMessage>> messages(String conversationId, {String? before, int limit = 40}) async {
    final older = [for (final m in server.reversed) if (before == null || m.id < int.parse(before)) m];
    final items = older.take(limit).toList();
    return CursorPage(items: items, nextCursor: older.length > limit ? '${items.last.id}' : null);
  }

  @override
  Future<ChatMessage> send({required String clientId, String? conversationId, String? listingId, String? body, String? attachmentPath, String? attachmentName}) {
    if (failure case final f?) return Future.error(f);
    final sent = _message(server.last.id + 1, clientId: clientId);
    server.add(sent);
    return sending?.future ?? Future.value(sent);
  }

  @override
  Future<void> markRead(String conversationId) async => reads++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bekleyen bütün yanıtlar işlensin.
Future<void> settled() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  group('favoriler', () {
    ProviderContainer container(_Engagement repo, _Guest guest, {String? user}) {
      final c = ProviderContainer(overrides: [engagementRepositoryProvider.overrideWithValue(repo), guestFavoritesProvider.overrideWithValue(guest), currentUserIdProvider.overrideWith(() => _User(user))]);
      addTearDown(c.dispose);
      c.listen(favoritesProvider, (_, _) {});
      return c;
    }

    test('ziyaretçinin favorisi tarayıcıda durur, giriş yapınca hesaba bir kez taşınır', () async {
      final repo = _Engagement();
      final guest = _Guest();
      final c = container(repo, guest);
      await c.read(favoritesProvider.notifier).toggle('b');
      expect(guest.ids, {'b'});
      expect(repo.calls, isEmpty);
      (c.read(currentUserIdProvider.notifier) as _User).set('me');
      expect(c.read(favoritesProvider), {'b'}, reason: 'sunucu yanıtı beklenirken kalpler sönmez');
      await settled();
      expect(c.read(favoritesProvider), {'a', 'b'});
      expect(guest.ids, isEmpty, reason: 'çıkış yapınca başkasının favorisi görünmesin');
    });

    test('sunucu reddederse kalp eski hâline döner', () async {
      final repo = _Engagement();
      final c = container(repo, _Guest(), user: 'me');
      await settled();
      repo.failure = const NetworkFailure();
      final toggling = c.read(favoritesProvider.notifier).toggle('x');
      expect(c.read(favoritesProvider), {'a', 'x'}, reason: 'kalp hemen dolar');
      await expectLater(toggling, throwsA(isA<NetworkFailure>()));
      expect(c.read(favoritesProvider), {'a'});
      expect(repo.calls, ['x true']);
    });
  });

  test('hesap güncellemeleri sırayla gider; hata sonrakini engellemez; çıkış yapanın hesabı geri gelmez', () async {
    final c = ProviderContainer(overrides: [profileRepositoryProvider.overrideWithValue(_Profiles()), currentUserIdProvider.overrideWith(() => _User('me'))]);
    addTearDown(c.dispose);
    c.listen(accountProvider, (_, _) {});
    await c.read(accountProvider.future);
    final log = <String>[];
    final gates = {for (final name in ['a', 'c', 'geç']) name: Completer<void>()};
    Future<AppUser> slow(String name) async {
      log.add('başla $name');
      await gates[name]!.future;
      log.add('bitti $name');
      return _named(name);
    }

    final account = c.read(accountProvider.notifier);
    final a = account.apply((_) => slow('a'));
    final b = account.apply((_) async => throw const NetworkFailure());
    final d = account.apply((_) => slow('c'));
    gates['c']!.complete();
    await settled();
    expect(log, ['başla a'], reason: 'ikinci istek birinciyi bekler');
    gates['a']!.complete();
    await a;
    await expectLater(b, throwsA(isA<NetworkFailure>()));
    await d;
    expect(log, ['başla a', 'bitti a', 'başla c', 'bitti c']);
    expect(c.read(accountProvider).value!.name, 'c');

    final late_ = account.apply((_) => slow('geç'));
    await settled();
    (c.read(currentUserIdProvider.notifier) as _User).set(null);
    gates['geç']!.complete();
    await late_.then((_) {}, onError: (Object _) {});
    await settled();
    expect(c.read(accountProvider).value, isNull);
  });

  group('açık sohbet', () {
    late _Messaging repo;
    late _Hub hub;
    late ProviderContainer c;

    List<int> ids() => [for (final m in c.read(chatProvider('c1')).value!.messages) m.id];
    ChatNotifier chat() => c.read(chatProvider('c1').notifier);

    setUp(() async {
      repo = _Messaging();
      hub = _Hub();
      c = ProviderContainer(overrides: [messagingRepositoryProvider.overrideWithValue(repo), currentUserIdProvider.overrideWith(() => _User('me')), realtimeHubProvider.overrideWithValue(hub)]);
      addTearDown(c.dispose);
      c.listen(chatProvider('c1'), (_, _) {});
      await c.read(chatProvider('c1').future);
    });

    test('son 40 mesajla açılır, eskiler sırayla eklenir', () async {
      expect(ids(), [for (var i = 61; i <= 100; i++) i]);
      await chat().loadOlder();
      await chat().loadOlder();
      expect(ids(), [for (var i = 1; i <= 100; i++) i]);
      expect(c.read(chatProvider('c1')).value!.older, isNull);
    });

    test('gönderilen mesaj hemen görünür, sunucudaki kaydıyla yer değiştirir', () async {
      repo.sending = Completer();
      final sending = chat().send('Selam');
      expect(c.read(chatProvider('c1')).value!.messages.last.isSending, isTrue);
      // Yanıt gelmeden canlı olay gelirse mesaj iki kez görünmez.
      hub.controller.add((name: 'message.new', payload: {'conversation_id': 'c1'}));
      await settled();
      repo.sending!.complete(repo.server.last);
      await sending;
      expect(ids().where((id) => id == 0 || id == 101), [101]);
    });

    test('gönderilemeyen mesaj geri alınır ve hata bildirilir', () async {
      repo.failure = const NetworkFailure();
      await expectLater(chat().send('Selam'), throwsA(isA<NetworkFailure>()));
      expect(ids().last, 100);
    });

    test('canlı olay yeni mesajı getirir ve okundu yapar; başka sohbetin olayı etkilemez', () async {
      repo.server.add(_message(101));
      hub.controller.add((name: 'message.new', payload: {'conversation_id': 'başka'}));
      await settled();
      expect(ids().last, 100);
      repo.unread = 1;
      hub.controller.add((name: 'message.new', payload: {'conversation_id': 'c1'}));
      await settled();
      expect((ids().last, repo.reads), (101, 1));
    });

    test('uzun kopukluktan sonra arada boşluk bırakmaz', () async {
      repo.server.addAll([for (var i = 101; i <= 200; i++) _message(i)]);
      await chat().refresh();
      expect(ids(), [for (var i = 161; i <= 200; i++) i]);
      await chat().loadOlder();
      expect(ids().first, 121, reason: 'atlanan mesajlar yukarı kaydırınca gelir');
    });

    test('sonuçlanan teklifin kartı, son sayfada olmasa da güncellenir', () async {
      final offer = Offer(id: 'o1', kind: OfferKind.price, status: OfferStatus.pending, conversationId: 'c1', summary: '', createdAt: DateTime(2026), canRespond: true);
      repo.server[1] = _message(2, offer: offer);
      await chat().loadOlder();
      await chat().loadOlder();
      hub.controller.add((name: 'offer.updated', payload: {'conversation_id': 'c1', 'offer_id': 'o1', 'status': 'accepted'}));
      await settled();
      final card = c.read(chatProvider('c1')).value!.messages.firstWhere((m) => m.id == 2).offer!;
      expect((card.status, card.canRespond), (OfferStatus.accepted, false));
    });
  });
}

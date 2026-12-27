import 'dart:async';
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/files.dart';
import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../listing/listing_mappers.dart';
import '../profile/profile_mappers.dart';
import 'messaging_mappers.dart';

/// Sohbet, mesaj ve teklifler.
class MessagingRepository {
  /// Depoyu oluşturur.
  MessagingRepository(this._db, this._files);

  final SupabaseClient _db;
  final FileStore _files;
  final _ids = ClientIds();

  /// İlan sahibiyle ya da üyeyle sohbeti bulur / açar.
  Future<Conversation> start({String? listingId, String? userId}) async =>
      conversationFromJson(await _db.callMap('start_conversation', {'p_listing_id': listingId, 'p_user_id': userId}));

  /// Sohbetler (son mesaja göre).
  Future<CursorPage<Conversation>> conversations({String? query, bool archived = false, String? before, int limit = 30}) async =>
      cursorPageFromJson(await _db.callMap('list_conversations', {'p_query': query, 'p_archived': archived, 'p_before': before, 'p_limit': limit}), conversationFromJson);

  /// Tek sohbet.
  Future<Conversation> conversation(String id) async => conversationFromJson(await _db.callMap('get_conversation', {'p_id': id}));

  /// Mesajlar (yeniden eskiye).
  Future<CursorPage<ChatMessage>> messages(String conversationId, {String? before, int limit = 40}) async => cursorPageFromJson(
        await _db.callMap('list_messages', {'p_conversation_id': conversationId, 'p_before': before == null ? null : int.parse(before), 'p_limit': limit}),
        messageFromJson,
      );

  /// Metin gönderir.
  Future<ChatMessage> send({required String clientId, String? conversationId, String? listingId, String? body, String? attachmentPath, String? attachmentName}) async =>
      messageFromJson(await _db.callMap('send_message', {
        'p': compact({
          'conversation_id': conversationId,
          'listing_id': listingId,
          'body': body,
          'attachment_path': attachmentPath,
          'attachment_name': attachmentName,
          'client_id': clientId,
        }),
      }));

  /// Dosya yükler ve mesaj olarak gönderir (en çok 10 MB). Yeniden denemede aynı
  /// [clientId] verilirse sunucu ikinci kez yazmaz.
  Future<ChatMessage> sendFile(String conversationId, Uint8List bytes, {required String name, required String extension, required String contentType, String? clientId}) async {
    final path = await _files.upload(FileBucket.chatMedia, bytes, extension: extension, contentType: contentType);
    return send(clientId: clientId ?? const Uuid().v4(), conversationId: conversationId, attachmentPath: path, attachmentName: name);
  }

  /// Okundu yapar.
  Future<void> markRead(String conversationId) => _db.call<void>('mark_conversation_read', {'p_conversation_id': conversationId});

  /// Arşivler / arşivden çıkarır.
  Future<void> archive(String conversationId, {bool archived = true}) => _db.call<void>('archive_conversation', {'p_conversation_id': conversationId, 'p_archived': archived});

  /// Kendi mesajını siler (ilk bir saat).
  Future<void> deleteMessage(int id) => _db.call<void>('delete_message', {'p_id': id});

  /// Karşı tarafın telefonu (izin verdiyse).
  Future<String> revealPhone(String conversationId) => _db.call<String>('reveal_contact_phone', {'p_conversation_id': conversationId});

  /// Fiyat teklifi verir.
  Future<Offer> offer({required double amount, String? listingId, String? conversationId, String? note}) => _ids.create(
        _db,
        'make_offer',
        compact({'listing_id': listingId, 'conversation_id': conversationId, 'amount': amount, 'note': note}),
        offerFromJson,
        isOpen: (o) => o.status == OfferStatus.pending,
      );

  /// Gelen teklifi / talebi yanıtlar.
  Future<Offer> respond(String offerId, {required bool accept, String? note}) async =>
      offerFromJson(await _db.callMap('respond_offer', {'p_offer_id': offerId, 'p_accept': accept, 'p_note': note}));

  /// Verdiği teklifi geri çeker.
  Future<Offer> withdraw(String offerId) async => offerFromJson(await _db.callMap('withdraw_offer', {'p_offer_id': offerId}));

  /// Kabul edilmiş kaydı tamamlar ya da iptal eder.
  Future<Offer> close(String offerId, {required bool completed, String? note}) async =>
      offerFromJson(await _db.callMap('close_offer', {'p_offer_id': offerId, 'p_completed': completed, 'p_note': note}));

  /// Teklif kutusu; [box]: `received` ya da `sent`.
  Future<Paged<OfferEntry>> offers({String box = 'received', OfferStatus? status, OfferKind? kind, int page = 1}) async => pagedFromJson(
        await _db.callMap('my_offers', {'p_box': box, 'p_status': status?.dbValue, 'p_kind': kind?.dbValue, 'p_page': page}),
        (j) => (offer: offerFromJson(j), listing: listingOrNull(j.mapOrNull('listing')), other: sellerOrNull(j.mapOrNull('other'))),
      );

  /// Menü rozetleri.
  Future<Badges> badges() async {
    final j = await _db.callMap('my_badges');
    return Badges(
      unreadMessages: j.intOrNull('unread_messages') ?? 0,
      unreadNotifications: j.intOrNull('unread_notifications') ?? 0,
      pendingOffers: j.intOrNull('pending_offers') ?? 0,
    );
  }
}

/// Mesajlaşma deposu.
final messagingRepositoryProvider = Provider<MessagingRepository>((ref) => MessagingRepository(ref.watch(supabaseClientProvider), ref.watch(fileStoreProvider)));

/// Menü rozetleri; anlık olaylarla yenilenir.
final badgesProvider = FutureProvider<Badges>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const Badges();
  ref.refreshOn(const ['message.new', 'conversation.read', 'offer.updated', 'notification.new']);
  return ref.watch(messagingRepositoryProvider).badges();
});

/// Sohbet listesi; parametre arama metnidir (boş = hepsi).
final conversationsProvider = FutureProvider.autoDispose.family<CursorPage<Conversation>, String>((ref, query) async {
  if (ref.watch(currentUserIdProvider) == null) return const CursorPage.empty();
  ref.refreshOn(const ['message.new', 'conversation.read', 'offer.updated']);
  return ref.watch(messagingRepositoryProvider).conversations(query: query.isEmpty ? null : query);
});

/// Arşivlenmiş sohbetler; parametre arama metnidir (boş = hepsi).
final archivedConversationsProvider = FutureProvider.autoDispose.family<CursorPage<Conversation>, String>((ref, query) async {
  if (ref.watch(currentUserIdProvider) == null) return const CursorPage.empty();
  ref.refreshOn(const ['message.new', 'conversation.read']);
  return ref.watch(messagingRepositoryProvider).conversations(query: query.isEmpty ? null : query, archived: true);
});

/// Teklif kutusu; parametre `received` ya da `sent`.
final offersProvider = FutureProvider.autoDispose.family<Paged<OfferEntry>, String>((ref, box) async {
  if (ref.watch(currentUserIdProvider) == null) return const Paged.empty();
  ref.refreshOn(const ['offer.updated', 'message.new']);
  return ref.watch(messagingRepositoryProvider).offers(box: box);
});

/// Açık sohbetin mesajları (eskiden yeniye).
typedef ChatState = ({List<ChatMessage> messages, String? older, Conversation conversation});

/// Sohbet ekranı: ilk mesajlar, eskiye doğru yükleme, gönderme ve canlı akış.
class ChatNotifier extends AsyncNotifier<ChatState> {
  /// [id] sohbeti.
  ChatNotifier(this.id);

  /// Sohbet kimliği.
  final String id;

  MessagingRepository get _repo => ref.read(messagingRepositoryProvider);

  @override
  Future<ChatState> build() async {
    final repo = ref.watch(messagingRepositoryProvider);
    ref.watch(currentUserIdProvider);
    final hub = ref.watch(realtimeHubProvider);
    if (hub != null) {
      final events = hub.events.where((e) => e.payload['conversation_id'] == id).listen((e) {
        if (e.name == 'offer.updated') _setOfferStatus('${e.payload['offer_id']}', OfferStatus.fromDb('${e.payload['status']}'));
        refresh();
      });
      final again = hub.reconnected.listen((_) => refresh());
      ref.onDispose(() {
        events.cancel();
        again.cancel();
      });
    }
    final (conversation, page) = await _read(repo);
    if (conversation.unreadCount > 0) _markRead();
    return (messages: page.items.reversed.toList(), older: page.nextCursor, conversation: conversation);
  }

  /// Sohbet bilgisi ve son mesajlar (iki istek aynı anda gider).
  Future<(Conversation, CursorPage<ChatMessage>)> _read(MessagingRepository repo) async {
    final messages = repo.messages(id)..ignore();
    return (await repo.conversation(id), await messages);
  }

  void _markRead() => _repo.markRead(id).then((_) {
        if (!ref.mounted) return;
        ref
          ..invalidate(badgesProvider)
          ..invalidate(conversationsProvider)
          ..invalidate(archivedConversationsProvider);
      }, onError: (Object _) {});

  /// Son mesajları ve sohbet bilgisini yeniden okur.
  Future<void> refresh() async {
    try {
      final (conversation, page) = await _read(_repo);
      if (!ref.mounted) return;
      final current = state.value;
      if (current == null) return;
      final fresh = page.items.reversed.toList();
      final oldest = fresh.isEmpty ? 0 : fresh.first.id;
      final newest = fresh.isEmpty ? 0 : fresh.last.id;
      final known = current.messages.where((m) => m.id > 0 && m.id < oldest).toList();
      // Bağlantı uzun süre koptuysa arada okunmamış mesaj kalabilir; o zaman
      // eskiler bırakılır, yukarı kaydırınca sırayla yeniden yüklenir.
      final gap = page.nextCursor != null && !current.messages.any((m) => m.id >= oldest);
      state = AsyncData((
        messages: [
          if (!gap) ...known,
          ...fresh,
          // Bu okuma geç dönmüş olabilir: ondan sonra gelen ya da gönderilen mesaj ekranda kalır.
          ...current.messages.where((m) => m.isSending ? !fresh.any((f) => f.clientId == m.clientId) : m.id > newest),
        ],
        older: gap ? page.nextCursor : current.older,
        conversation: conversation,
      ));
      if (conversation.unreadCount > 0) _markRead();
    } on Object {
      // Bir sonraki olayda yeniden denenir.
    }
  }

  /// Daha eski mesajları ekler.
  Future<void> loadOlder() async {
    final cursor = state.value?.older;
    if (cursor == null) return;
    final page = await _repo.messages(id, before: cursor);
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null || current.older != cursor) return;
    state = AsyncData((messages: [...page.items.reversed, ...current.messages], older: page.nextCursor, conversation: current.conversation));
  }

  /// Yanıtı gelmeyen (ağ hatası) son mesaj; sunucuya yazılmış olabilir.
  ({String body, String clientId})? _unsure;

  /// Mesajı gönderir; ekranda hemen görünür, hata olursa geri alınır.
  ///
  /// Yanıtı gelmeyen mesaj aynı metinle yeniden gönderilirse aynı kimlikle gider;
  /// sunucu ikinci kez yazmaz. Kimliği kendi tutan ekran onu [clientId] ile verir.
  Future<void> send(String body, {String? clientId}) async {
    final current = state.value;
    if (current == null) return;
    clientId ??= _unsure?.body == body ? _unsure!.clientId : const Uuid().v4();
    _unsure = null;
    // İlk deneme ulaşmış ve canlı akışla ekrana gelmiş: yeniden göndermeye gerek yok.
    if (current.messages.any((m) => m.clientId == clientId)) return;
    final draft = ChatMessage(id: 0, conversationId: id, type: MessageType.text, isMine: true, body: body, clientId: clientId, createdAt: DateTime.now(), isSending: true);
    state = AsyncData((messages: [...current.messages, draft], older: current.older, conversation: current.conversation));
    try {
      _replace(clientId, await _repo.send(clientId: clientId, conversationId: id, body: body));
    } on AppFailure catch (e) {
      if (e is NetworkFailure) _unsure = (body: body, clientId: clientId);
      _replace(clientId, null);
      rethrow;
    }
  }

  /// Fotoğraf ya da belge gönderir; [clientId] için bkz. [send].
  Future<void> sendFile(Uint8List bytes, {required String name, required String extension, required String contentType, String? clientId}) async {
    await _repo.sendFile(id, bytes, name: name, extension: extension, contentType: contentType, clientId: clientId);
    await refresh();
  }

  /// Teklif işlemi yapar ve sohbeti tazeler.
  Future<void> act(Future<Object?> Function(MessagingRepository repo) action) async {
    final Object? result;
    try {
      result = await action(_repo);
    } on AppFailure {
      // Teklif bu arada sonuçlanmış ya da süresi dolmuş olabilir: kart güncel hâlini göstersin.
      unawaited(refresh());
      rethrow;
    }
    if (result is Offer) _setOfferStatus(result.id, result.status);
    await refresh();
  }

  /// [refresh] yalnızca son sayfayı okur; daha yukarıdaki teklif kartı burada güncellenir.
  void _setOfferStatus(String offerId, OfferStatus status) {
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null || !current.messages.any((m) => m.offer?.id == offerId)) return;
    state = AsyncData((
      messages: [for (final m in current.messages) m.offer?.id == offerId ? m.withOfferStatus(status) : m],
      older: current.older,
      conversation: current.conversation,
    ));
  }

  void _replace(String clientId, ChatMessage? sent) {
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    final already = sent != null && current.messages.any((m) => m.id == sent.id);
    state = AsyncData((
      messages: [
        for (final m in current.messages)
          if (m.clientId != clientId || !m.isSending) m else if (sent != null && !already) sent,
      ],
      older: current.older,
      conversation: current.conversation,
    ));
  }
}

/// Bkz. [ChatNotifier].
final chatProvider = AsyncNotifierProvider.autoDispose.family<ChatNotifier, ChatState, String>(ChatNotifier.new);

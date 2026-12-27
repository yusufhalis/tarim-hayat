import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/json.dart';
import '../backend/rpc.dart';
import '../listing/listing_mappers.dart';
import '../profile/profile_mappers.dart';

/// Kayıt açan isteklerin (teklif, talep, acil çağrı) `client_id`'si.
///
/// Yanıt yolda kaybolursa kayıt açılmış olabilir. Aynı istek yeniden gönderilince
/// aynı kimlikle gider; sunucu ikinci kaydı açmaz, ilkini döndürür.
class ClientIds {
  /// Yanıtı gelmeyen istek → gönderildiği kimlik.
  final _unsure = <String, String>{};

  /// [fn] işlevini `{p: body + client_id}` gövdesiyle çağırır, yanıtı [read] ile okur.
  ///
  /// Eski kimlikle dönen kayıt [isOpen] değilse çoktan sonuçlanmıştır; üye aynı
  /// talebi yeni baştan veriyordur, istek yeni kimlikle bir kez daha gider.
  Future<T> create<T>(SupabaseClient db, String fn, JsonMap body, T Function(JsonMap json) read, {required bool Function(T created) isOpen}) async {
    final key = '$fn ${jsonEncode(body)}';
    final retried = _unsure.remove(key);
    final id = retried ?? const Uuid().v4();
    final T created;
    try {
      created = read(await db.callMap(fn, {'p': {...body, 'client_id': id}}));
    } on NetworkFailure {
      _unsure[key] = id;
      rethrow;
    }
    return retried == null || isOpen(created) ? created : create(db, fn, body, read, isOpen: isOpen);
  }
}

/// Teklif belgesi (`private.offer_json`).
Offer offerFromJson(JsonMap j) => Offer(
      id: j.str('id'),
      kind: OfferKind.fromDb(j.strOrNull('kind')),
      status: OfferStatus.fromDb(j.strOrNull('status')),
      conversationId: j.str('conversation_id'),
      listingId: j.strOrNull('listing_id'),
      amount: j.dblOrNull('amount'),
      quantity: j.dblOrNull('quantity'),
      startDate: j.timeOrNull('start_date'),
      endDate: j.timeOrNull('end_date'),
      scheduledAt: j.timeOrNull('scheduled_at'),
      note: j.strOrNull('note'),
      responseNote: j.strOrNull('response_note'),
      details: j.mapOrNull('details') ?? const {},
      summary: j.strOrNull('summary') ?? '',
      createdAt: j.time('created_at'),
      isMine: j.boolean('is_mine'),
      canRespond: j.boolean('can_respond'),
      canWithdraw: j.boolean('can_withdraw'),
      canCancel: j.boolean('can_cancel'),
    );

/// Mesaj belgesi.
ChatMessage messageFromJson(JsonMap j) => ChatMessage(
      id: j.integer('id'),
      conversationId: j.str('conversation_id'),
      isMine: j.boolean('is_mine'),
      type: MessageType.fromDb(j.strOrNull('type')),
      body: j.strOrNull('body'),
      attachmentPath: j.strOrNull('attachment_path'),
      attachmentName: j.strOrNull('attachment_name'),
      offer: switch (j.mapOrNull('offer')) { final o? => offerFromJson(o), _ => null },
      clientId: j.strOrNull('client_id'),
      createdAt: j.time('created_at'),
      deleted: j.boolean('deleted'),
    );

/// Sohbet belgesi.
Conversation conversationFromJson(JsonMap j) => Conversation(
      id: j.str('id'),
      createdAt: j.time('created_at'),
      other: sellerOrNull(j.mapOrNull('other')),
      listing: listingOrNull(j.mapOrNull('listing')),
      lastMessage: j.strOrNull('last_message'),
      lastMessageAt: j.timeOrNull('last_message_at'),
      lastMessageMine: j.boolean('last_message_mine'),
      unreadCount: j.intOrNull('unread_count') ?? 0,
      archived: j.boolean('archived'),
      otherLastReadId: j.intOrNull('other_last_read_id'),
      isListingOwner: j.boolean('is_listing_owner'),
      blocked: j.boolean('blocked'),
    );

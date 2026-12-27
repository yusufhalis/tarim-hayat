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

/// Yazışma satırı.
ThreadMessage threadMessageFromJson(JsonMap j) => ThreadMessage(
      body: j.str('body'),
      createdAt: j.time('created_at'),
      isStaff: j.boolean('is_staff'),
      isMine: j.boolean('is_mine'),
      author: j.mapOrNull('author')?.strOrNull('display_name') ?? j.strOrNull('author'),
    );

/// Uyuşmazlık belgesi.
Dispute disputeFromJson(JsonMap j) => Dispute(
      id: j.str('id'),
      publicNo: j.integer('public_no'),
      listingNo: j.intOrNull('listing_no'),
      listingTitle: j.strOrNull('listing_title'),
      reason: DisputeReason.fromDb(j.strOrNull('reason')),
      description: j.strOrNull('description') ?? '',
      status: DisputeStatus.fromDb(j.strOrNull('status')),
      resolution: j.strOrNull('resolution'),
      isMine: j.boolean('is_mine'),
      opener: sellerOrNull(j.mapOrNull('opener')),
      other: sellerOrNull(j.mapOrNull('other')),
      escrowId: j.strOrNull('escrow_id'),
      escrowStatus: EscrowStatus.values.tryByDb(j.strOrNull('escrow_status')),
      attachmentPaths: j.strList('attachment_paths'),
      messages: j.listOf('messages', threadMessageFromJson),
      createdAt: j.time('created_at'),
    );

Escrow _escrow(JsonMap j) => Escrow(
      id: j.str('id'),
      publicNo: j.integer('public_no'),
      amount: j.dbl('amount'),
      status: EscrowStatus.fromDb(j.strOrNull('status')),
      isBuyer: j.boolean('is_buyer'),
      buyer: sellerOrNull(j.mapOrNull('buyer')),
      seller: sellerOrNull(j.mapOrNull('seller')),
      listing: listingOrNull(j.mapOrNull('listing')),
      inspectionEndsAt: j.timeOrNull('inspection_ends_at'),
      createdAt: j.time('created_at'),
    );

/// Güvenli ödeme ve uyuşmazlık.
class TrustRepository {
  /// Depoyu oluşturur.
  TrustRepository(this._db, this._files);

  final SupabaseClient _db;
  final FileStore _files;

  /// Kabul edilmiş teklif için emanet başlatır.
  Future<Escrow> startEscrow(String offerId) async => _escrow(await _db.callMap('start_escrow', {'p_offer_id': offerId}));

  /// `cancel`, `deliver` ya da `approve`.
  Future<Escrow> updateEscrow(String id, String action, {String? note}) async =>
      _escrow(await _db.callMap('update_escrow', {'p_id': id, 'p_action': action, 'p_note': note}));

  /// Emanetlerim.
  Future<List<Escrow>> escrows() async => (await _db.callList('my_escrows')).map(_escrow).toList();

  /// Uyuşmazlıktaki emaneti satıcıya aktarır ([release]) ya da alıcıya iade eder (yalnızca yönetici).
  Future<void> settleEscrow(String id, {required bool release, required String note}) => _db.call<void>('settle_escrow', {'p_id': id, 'p_release': release, 'p_note': note});

  /// Uyuşmazlık açar; [listingRef] ilan numarası ya da kimliğidir. Emanet işlemi için [escrowId] yeter.
  /// Aynı [clientId] ile yeniden deneme ikinci kayıt açmaz.
  Future<Dispute> openDispute({String? listingRef, String? escrowId, required DisputeReason reason, required String description, List<String> attachmentPaths = const [], String? clientId}) async =>
      disputeFromJson(await _db.callMap('open_dispute', {
        'p': {
          'listing_ref': ?listingRef,
          'escrow_id': ?escrowId,
          'reason': reason.dbValue,
          'description': description,
          if (attachmentPaths.isNotEmpty) 'attachment_paths': attachmentPaths,
          'client_id': clientId ?? const Uuid().v4(),
        },
      }));

  /// Kanıt dosyası yükler; yolunu döndürür.
  Future<String> uploadEvidence(Uint8List bytes, {required String extension, required String contentType}) =>
      _files.upload(FileBucket.escrowDocs, bytes, extension: extension, contentType: contentType);

  /// Uyuşmazlıklarım.
  Future<List<Dispute>> disputes() async => (await _db.callList('my_disputes')).map(disputeFromJson).toList();

  /// Uyuşmazlık sayfası.
  Future<Dispute> dispute(String id) async => disputeFromJson(await _db.callMap('get_dispute', {'p_id': id}));

  /// Mesaj ekler.
  Future<void> replyDispute(String id, String body) => _db.call<void>('reply_dispute', {'p_id': id, 'p_body': body});

  /// Kapatır (personel çözüm yazarak sonuçlandırır).
  Future<void> closeDispute(String id, {String? resolution}) => _db.call<void>('close_dispute', {'p_id': id, 'p_resolution': resolution});
}

/// Güven deposu.
final trustRepositoryProvider = Provider<TrustRepository>((ref) => TrustRepository(ref.watch(supabaseClientProvider), ref.watch(fileStoreProvider)));

/// Emanetlerim.
final escrowsProvider = FutureProvider.autoDispose<List<Escrow>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  ref.refreshOn(const ['notification.new']);
  return ref.watch(trustRepositoryProvider).escrows();
});

/// Uyuşmazlıklarım.
final disputesProvider = FutureProvider.autoDispose<List<Dispute>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  ref.refreshOn(const ['notification.new']);
  return ref.watch(trustRepositoryProvider).disputes();
});

/// Uyuşmazlık sayfası.
final disputeProvider = FutureProvider.autoDispose.family<Dispute, String>((ref, id) {
  ref.refreshOn(const ['notification.new']);
  return ref.watch(trustRepositoryProvider).dispute(id);
});

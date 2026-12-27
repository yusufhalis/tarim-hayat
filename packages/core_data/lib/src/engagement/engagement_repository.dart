import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../listing/listing_mappers.dart';
import '../listing/listing_repository.dart';
import '../profile/profile_mappers.dart';

/// Değerlendirme belgesi.
Review reviewFromJson(JsonMap j) => Review(
      id: j.str('id'),
      rating: j.integer('rating'),
      comment: j.strOrNull('comment'),
      reply: j.strOrNull('reply'),
      reviewer: sellerOrNull(j.mapOrNull('reviewer')),
      listingId: j.strOrNull('listing_id'),
      listingTitle: j.strOrNull('listing_title'),
      isMine: j.boolean('is_mine'),
      createdAt: j.time('created_at'),
    );

/// Favori, kayıtlı arama, değerlendirme, şikâyet ve bildirim.
class EngagementRepository {
  /// Depoyu oluşturur.
  EngagementRepository(this._db);

  final SupabaseClient _db;

  /// Favoriye ekler / çıkarır.
  Future<void> setFavorite(String listingId, {required bool on}) => _db.call<void>('set_favorite', {'p_listing_id': listingId, 'p_on': on});

  /// Favori ilan kimlikleri.
  Future<Set<String>> favoriteIds() async => {for (final id in await _db.call<List<dynamic>>('my_favorite_ids')) '$id'};

  /// Ziyaretçiyken seçilen favorileri hesaba ekler.
  Future<Set<String>> mergeFavorites(Set<String> ids) async =>
      {for (final id in await _db.call<List<dynamic>>('merge_favorites', {'p_listing_ids': ids.toList()})) '$id'};

  /// Favori ilanlar.
  Future<Paged<Listing>> favorites({int page = 1, int pageSize = 24}) async =>
      pagedFromJson(await _db.callMap('my_favorites', {'p_page': page, 'p_page_size': pageSize}), listingFromJson);

  /// Son bakılan ilanlar.
  Future<List<Listing>> recent({int limit = 8}) async => (await _db.callList('my_recent_listings', {'p_limit': limit})).map(listingFromJson).toList();

  /// Aramayı kaydeder.
  Future<void> saveSearch({required String name, required ListingQuery query, required String route}) => _db.call<void>('save_search', {
        'p': {'name': name, 'params': queryToJson(query), 'route': route},
      });

  /// Kayıtlı aramalar.
  Future<List<SavedSearch>> savedSearches() async => [
        for (final j in await _db.callList('my_saved_searches')) SavedSearch(id: j.str('id'), name: j.str('name'), route: j.str('route'), notify: j.boolean('notify', orElse: true)),
      ];

  /// Kayıtlı aramayı siler.
  Future<void> deleteSavedSearch(String id) => _db.call<void>('delete_saved_search', {'p_id': id});

  /// Üyenin aldığı değerlendirmeler.
  Future<Paged<Review>> reviews(String userId, {int page = 1}) async =>
      pagedFromJson(await _db.callMap('list_reviews', {'p_user_id': userId, 'p_page': page}), reviewFromJson);

  /// Üyeyi değerlendirir.
  Future<void> review({required String userId, required int rating, String? listingId, String? comment}) => _db.call<void>('submit_review', {
        'p': compact({'user_id': userId, 'listing_id': listingId, 'rating': rating, 'comment': comment}),
      });

  /// Değerlendirmeyi yanıtlar.
  Future<void> replyReview(String id, String reply) => _db.call<void>('reply_review', {'p_id': id, 'p_reply': reply});

  /// Şikâyet gönderir; [target]: `listing`, `user`, `review`, `message`, `question`, `answer`.
  Future<void> report({required String target, required String id, required ReportReason reason, String? detail}) => _db.call<void>('submit_report', {
        'p': compact({'target_type': target, 'target_id': id, 'reason': reason.dbValue, 'detail': detail}),
      });

  /// Bildirimler (yeniden eskiye).
  Future<CursorPage<AppNotification>> notifications({String? before, int limit = 20}) async => cursorPageFromJson(
        await _db.callMap('list_notifications', {'p_before': before, 'p_limit': limit}),
        (j) => AppNotification(
          id: j.integer('id'),
          category: j.str('category'),
          type: j.str('type'),
          title: j.str('title'),
          body: j.strOrNull('body'),
          route: j.strOrNull('route'),
          readAt: j.timeOrNull('read_at'),
          createdAt: j.time('created_at'),
        ),
      );

  /// Bildirimleri okundu yapar ([ids] verilmezse hepsi).
  Future<void> markNotificationsRead([List<int>? ids]) => _db.call<void>('mark_notifications_read', {'p_ids': ids});
}

/// Etkileşim deposu.
final engagementRepositoryProvider = Provider<EngagementRepository>((ref) => EngagementRepository(ref.watch(supabaseClientProvider)));

/// Ziyaretçi favorilerinin saklandığı yer (uygulama, tarayıcı deposuyla verir).
abstract interface class GuestFavoritesStore {
  /// Saklanan kimlikler.
  Set<String> read();

  /// Kimlikleri yazar.
  Future<void> write(Set<String> ids);
}

/// Bkz. [GuestFavoritesStore].
final guestFavoritesProvider = Provider<GuestFavoritesStore>((ref) => throw StateError('guestFavoritesProvider uygulama açılışında verilmeli'));

/// Favori ilan kimlikleri. Ziyaretçide tarayıcıda, üyede sunucuda saklanır;
/// giriş yapılınca ziyaretçi favorileri hesaba eklenir.
class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final guest = ref.watch(guestFavoritesProvider);
    if (ref.watch(currentUserIdProvider) == null) return guest.read();
    _load(guest);
    return guest.read();
  }

  Future<void> _load(GuestFavoritesStore guest) async {
    final repo = ref.read(engagementRepositoryProvider);
    final pending = guest.read();
    try {
      final ids = pending.isEmpty ? await repo.favoriteIds() : await repo.mergeFavorites(pending);
      if (pending.isNotEmpty) await guest.write(const {});
      if (ref.mounted) state = ids;
    } on AppFailure {
      // Kalpler bir sonraki açılışta yeniden okunur.
    }
  }

  /// Favoriye ekler / çıkarır; sunucu reddederse geri alır.
  Future<void> toggle(String id) async {
    final before = state;
    final on = !before.contains(id);
    state = on ? {...before, id} : ({...before}..remove(id));
    if (ref.read(currentUserIdProvider) == null) return ref.read(guestFavoritesProvider).write(state);
    try {
      await ref.read(engagementRepositoryProvider).setFavorite(id, on: on);
      ref.invalidate(favoriteListingsProvider);
    } on AppFailure {
      if (ref.mounted) state = before;
      rethrow;
    }
  }
}

/// Bkz. [FavoritesNotifier].
final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);

/// Favori ilanlar (ziyaretçide tarayıcıdaki kimliklerden).
final favoriteListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) {
    return ref.watch(listingRepositoryProvider).byRefs(ref.watch(favoritesProvider).toList());
  }
  return (await ref.watch(engagementRepositoryProvider).favorites(pageSize: 50)).items;
});

/// Son bakılan ilanlar; ziyaretçide boş.
final recentListingsProvider = FutureProvider.autoDispose<List<Listing>>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const [] : ref.watch(engagementRepositoryProvider).recent(),
);

/// Kayıtlı aramalar.
final savedSearchesProvider = FutureProvider.autoDispose<List<SavedSearch>>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const [] : ref.watch(engagementRepositoryProvider).savedSearches(),
);

/// Üyenin değerlendirmeleri.
final reviewsProvider = FutureProvider.autoDispose.family<Paged<Review>, ({String userId, int page})>(
  (ref, q) => ref.watch(engagementRepositoryProvider).reviews(q.userId, page: q.page),
);

/// Son bildirimler; yalnızca liste açıkken okunur, yeni bildirimde kendiliğinden yenilenir.
final notificationsProvider = FutureProvider.autoDispose<CursorPage<AppNotification>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const CursorPage.empty();
  ref.refreshOn(const ['notification.new']);
  return ref.watch(engagementRepositoryProvider).notifications(limit: 50);
});

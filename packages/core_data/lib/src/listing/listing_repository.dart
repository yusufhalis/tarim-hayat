import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/errors.dart';
import '../backend/files.dart';
import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import 'listing_mappers.dart';

/// İlan arama, okuma ve yazma.
class ListingRepository {
  /// Depoyu oluşturur.
  ListingRepository(this._db, this._files);

  final SupabaseClient _db;
  final FileStore _files;

  /// Arama.
  Future<ListingPage> search(ListingQuery query) async {
    final j = await _db.callMap('search_listings', {'p': queryToJson(query)});
    return ListingPage(
      items: j.listOf('items', listingFromJson),
      total: j.intOrNull('total') ?? 0,
      totalCapped: j.boolean('total_capped'),
      page: j.intOrNull('page') ?? 1,
      pageSize: j.intOrNull('page_size') ?? query.pageSize,
      fuzzy: j.boolean('fuzzy'),
    );
  }

  /// Harita noktaları (en çok 300).
  Future<List<Listing>> map(ListingQuery query) async =>
      (await _db.callList('map_listings', {'p': queryToJson(query)..remove('page')..remove('page_size')})).map(listingFromJson).toList();

  /// Süzgeç sayıları: süzgeç → değer → ilan sayısı.
  Future<Map<String, Map<String, int>>> facets(ListingKind kind) async {
    final j = await _db.callMap('listing_facets', {'p_kind': kind.dbValue});
    return {for (final key in j.keys) key: {for (final e in j.obj(key).entries) e.key: (e.value as num).toInt()}};
  }

  /// İlan sayfası; [ref] adres parçası, kimlik ya da ilan numarasıdır.
  Future<ListingDetail> detail(String ref) async => listingDetailFromJson(await _db.callMap('get_listing', {'p_ref': ref}));

  /// Birden çok ilan (karşılaştırma, ziyaretçi favorileri).
  Future<List<Listing>> byRefs(List<String> refs) async =>
      refs.isEmpty ? const [] : (await _db.callList('get_listings', {'p_refs': refs})).map(listingFromJson).toList();

  /// Benzer ilanlar.
  Future<List<Listing>> similar(String id, {int limit = 4}) async =>
      (await _db.callList('similar_listings', {'p_id': id, 'p_limit': limit})).map(listingFromJson).toList();

  /// Görüntülenmeyi kaydeder.
  Future<void> trackView(String id) => _db.call<void>('track_listing_view', {'p_id': id});

  /// Karşılama sayfası vitrini.
  Future<List<Listing>> featured({int limit = 8}) async =>
      (await _db.callMap('home_feed', {'p_limit': limit})).listOf('featured', listingFromJson);

  /// Üyenin yayındaki ilanları.
  Future<Paged<Listing>> bySeller(String userId, {int page = 1}) async =>
      pagedFromJson(await _db.callMap('seller_listings', {'p_user_id': userId, 'p_page': page}), listingFromJson);

  /// Yem türlerine göre en uygun fiyatlar.
  Future<List<FeedPriceRow>> feedPrices({int limit = 4}) async => [
        for (final j in await _db.callList('feed_price_comparison', {'p_limit': limit}))
          FeedPriceRow(
            slug: j.str('slug'),
            title: j.str('title'),
            feedType: ListingLabels.feedType[j.str('feed_type')] ?? 'Diğer',
            price: j.dbl('price'),
            priceUnit: PriceUnit.fromDb(j.strOrNull('price_unit')),
            pricePerKg: j.dbl('price_per_kg'),
            offerCount: j.integer('offer_count'),
            proteinPct: j.dblOrNull('protein_pct'),
          ),
      ];

  /// Irk sözlüğü (süzgeç ve form önerileri).
  Future<List<Breed>> breeds() => guard(() async => [
        for (final j in await _db.from('breeds').select('species, name, slug').eq('is_active', true).order('species', ascending: true).order('sort_order', ascending: true).limit(300))
          (species: j.str('species'), name: j.str('name'), slug: j.str('slug')),
      ]);

  /// Makine markaları.
  Future<List<String>> machineryBrands() => guard(() async => [
        for (final j in await _db.from('machinery_brands').select('name').eq('is_active', true).order('sort_order', ascending: true).order('name', ascending: true).limit(300)) j.str('name'),
      ]);

  /// İlan verir. [body] `create_listing` gövdesidir (`client_id` eklenmişse
  /// yeniden deneme ikinci ilan açmaz).
  Future<ListingDetail> create(JsonMap body) async => listingDetailFromJson(await _db.callMap('create_listing', {'p': body}));

  /// İlanı kısmi günceller.
  Future<ListingDetail> update(String id, JsonMap body) async => listingDetailFromJson(await _db.callMap('update_listing', {'p_id': id, 'p': body}));

  /// Durum değiştirir (yayından kaldır, satıldı, yeniden yayınla; personel: onay / ret).
  Future<ListingDetail> setStatus(String id, ListingStatus status, {String? reason}) async =>
      listingDetailFromJson(await _db.callMap('set_listing_status', {'p_id': id, 'p_status': status.dbValue, 'p_reason': reason}));

  /// Siler. Fotoğrafları da küçük kopyalarıyla birlikte depodan kaldırılır;
  /// kova herkese açık olduğundan kalsalar adresini bilen açabilirdi.
  Future<void> delete(String id) async {
    final photos = (await detail(id)).photos;
    await _db.call<void>('delete_listing', {'p_id': id});
    try {
      await _files.remove(FileBucket.listingPhotos, [for (final p in photos) ...[p.path, thumbPath(p.path)]]);
    } on AppFailure {
      // İlan silindi; dosyanın kalması üyeye hata olarak gösterilmez.
    }
  }

  /// Satıcının telefonu (kayıt altına alınır).
  Future<String> revealPhone(String listingId) => _db.call<String>('reveal_seller_phone', {'p_listing_id': listingId});

  /// İlanlarım; [box]: `all`, `live`, `waiting`, `closed`.
  Future<Paged<MyListing>> mine({String box = 'all', int page = 1, int pageSize = 24}) async => pagedFromJson(
        await _db.callMap('my_listings', {'p_status': box, 'p_page': page, 'p_page_size': pageSize}),
        (j) => MyListing(listing: listingFromJson(j), rejectReason: j.strOrNull('reject_reason'), expiresAt: j.timeOrNull('expires_at')),
      );

  /// Fotoğrafı büyük ve küçük hâliyle yükler; `create` gövdesine konacak
  /// kaydı döndürür.
  Future<JsonMap> uploadPhoto({required Uint8List full, required Uint8List thumb, required int width, required int height}) async {
    final name = const Uuid().v4();
    // Küçük resim önce: kart, büyük dosya bağlanınca eksik görsel istemesin.
    await _files.upload(FileBucket.listingPhotos, thumb, extension: 'jpg', contentType: 'image/jpeg', name: '${name}_k');
    final path = await _files.upload(FileBucket.listingPhotos, full, extension: 'jpg', contentType: 'image/jpeg', name: name);
    return {'path': path, 'width': width, 'height': height};
  }
}

/// İlan deposu.
final listingRepositoryProvider = Provider<ListingRepository>((ref) => ListingRepository(ref.watch(supabaseClientProvider), ref.watch(fileStoreProvider)));

/// Arama sonucu.
final listingSearchProvider = FutureProvider.autoDispose.family<ListingPage, ListingQuery>((ref, query) => ref.watch(listingRepositoryProvider).search(query));

/// Harita noktaları.
final listingMapProvider = FutureProvider.autoDispose.family<List<Listing>, ListingQuery>((ref, query) => ref.watch(listingRepositoryProvider).map(query));

/// Süzgeç sayıları.
final listingFacetsProvider = FutureProvider.autoDispose.family<Map<String, Map<String, int>>, ListingKind>((ref, kind) => ref.watch(listingRepositoryProvider).facets(kind));

/// İlan sayfası. Oturum değişince yenilenir (sahibine ek alanlar gelir).
final listingDetailProvider = FutureProvider.autoDispose.family<ListingDetail, String>((ref, slug) {
  ref.watch(currentUserIdProvider);
  return ref.watch(listingRepositoryProvider).detail(slug);
});

/// Benzer ilanlar.
final similarListingsProvider = FutureProvider.autoDispose.family<List<Listing>, String>((ref, id) => ref.watch(listingRepositoryProvider).similar(id));

/// Vitrin. Sayfa her açıldığında yenilenir: yeni verilen ilan görünsün, kalkan ilan kalmasın.
final featuredListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) => ref.watch(listingRepositoryProvider).featured());

/// Üyenin ilanları (ilk sayfa).
final sellerListingsProvider = FutureProvider.autoDispose.family<Paged<Listing>, String>((ref, id) => ref.watch(listingRepositoryProvider).bySeller(id));

/// Yem fiyat karşılaştırması.
final feedPricesProvider = FutureProvider.autoDispose<List<FeedPriceRow>>((ref) => ref.watch(listingRepositoryProvider).feedPrices());

/// Irk sözlüğü.
final breedsProvider = FutureProvider<List<Breed>>((ref) => ref.watch(listingRepositoryProvider).breeds());

/// Makine markaları.
final machineryBrandsProvider = FutureProvider<List<String>>((ref) => ref.watch(listingRepositoryProvider).machineryBrands());

/// İlanlarım (ilk 50).
final myListingsProvider = FutureProvider.autoDispose<Paged<MyListing>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const Paged.empty();
  return ref.watch(listingRepositoryProvider).mine(pageSize: 50);
});

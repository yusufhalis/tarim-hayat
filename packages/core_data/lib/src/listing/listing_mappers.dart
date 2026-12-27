import 'package:core_domain/core_domain.dart';

import '../backend/json.dart';
import '../profile/profile_mappers.dart';

/// İlan kartı belgesi (`private.listing_card_json`).
Listing listingFromJson(JsonMap j) {
  final kind = ListingKind.fromDb(j.strOrNull('kind'));
  final lat = j.dblOrNull('lat');
  final lng = j.dblOrNull('lng');
  return Listing(
    id: j.str('id'),
    publicNo: j.intOrNull('public_no') ?? 0,
    slug: j.str('slug'),
    kind: kind,
    status: ListingStatus.fromDb(j.strOrNull('status')),
    title: j.str('title'),
    price: j.dblOrNull('price'),
    priceUnit: PriceUnit.fromDb(j.strOrNull('price_unit')),
    negotiable: j.boolean('negotiable'),
    place: placeFromJson(j.mapOrNull('place')),
    point: lat == null || lng == null ? null : GeoPoint(lat, lng),
    coverPath: j.strOrNull('cover_path'),
    photoCount: j.intOrNull('photo_count') ?? 0,
    isFeatured: j.boolean('is_featured'),
    isUrgent: j.boolean('is_urgent'),
    viewCount: j.intOrNull('view_count') ?? 0,
    favoriteCount: j.intOrNull('favorite_count') ?? 0,
    publishedAt: j.timeOrNull('published_at'),
    createdAt: j.time('created_at'),
    specs: ListingSpecs(kind, j.mapOrNull('details') ?? const {}),
    seller: sellerOrNull(j.mapOrNull('seller')),
  );
}

/// İlan kartı ya da `null`.
Listing? listingOrNull(JsonMap? j) => j == null ? null : listingFromJson(j);

/// İlan sayfası belgesi.
ListingDetail listingDetailFromJson(JsonMap j) => ListingDetail(
      listing: listingFromJson(j),
      description: j.strOrNull('description') ?? '',
      photos: j.listOf('photos', (p) => (path: p.str('path'), width: p.intOrNull('width'), height: p.intOrNull('height'))),
      expiresAt: j.timeOrNull('expires_at'),
      isOwner: j.boolean('is_owner'),
      canEdit: j.boolean('can_edit'),
      addressText: j.strOrNull('address_text'),
      rejectReason: j.strOrNull('reject_reason'),
      riskScore: j.intOrNull('risk_score'),
      riskReasons: j.strList('risk_reasons'),
    );

/// `search_listings` gövdesi.
JsonMap queryToJson(ListingQuery q) => compact({
      ...q.filters,
      'q': q.text?.trim().isEmpty ?? true ? null : q.text!.trim(),
      'kinds': q.kinds.isEmpty ? null : [for (final k in q.kinds) k.dbValue],
      'sort': q.sort.dbValue,
      'prefer_province_id': q.preferProvinceId,
      'page': q.page,
      'page_size': q.pageSize,
    });

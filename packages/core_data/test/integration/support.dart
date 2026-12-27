import 'dart:convert';
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

/// 1×1 JPEG (kova türü denetiminden geçer).
final Uint8List tinyJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/yQALCAABAAEBAREA/8wABgAQEAX/2gAIAQEAAD8A0s8g/9k=',
);

/// Oturuma bağlı depolar.
extension Repos on SupabaseClient {
  FileStore get files => FileStore(this);
  ListingRepository get listings => ListingRepository(this, files);
  ProfileRepository get profiles => ProfileRepository(this, files);
  EngagementRepository get engagement => EngagementRepository(this);
  MessagingRepository get messaging => MessagingRepository(this, files);
  HerdRepository get herd => HerdRepository(this);
  ServicesRepository get services => ServicesRepository(this);
  TrustRepository get trust => TrustRepository(this, files);
  FinanceRepository get finance => FinanceRepository(this);
  MarketRepository get market => MarketRepository(this);
  EducationRepository get education => EducationRepository(this);
  SupportRepository get support => SupportRepository(this);
  OrganizationRepository get organization => OrganizationRepository(this);
  AdminRepository get admin => AdminRepository(this);
}

/// Bellekte ziyaretçi favorileri.
class MemoryGuestFavorites implements GuestFavoritesStore {
  MemoryGuestFavorites([this.ids = const {}]);
  Set<String> ids;
  @override
  Set<String> read() => ids;
  @override
  Future<void> write(Set<String> value) async => ids = value;
}

/// Sağlayıcıları [client] ile çalıştıran kapsayıcı.
ProviderContainer containerFor(SupabaseClient client, {GuestFavoritesStore? guest}) {
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      supabaseClientProvider.overrideWithValue(client),
      guestFavoritesProvider.overrideWithValue(guest ?? MemoryGuestFavorites()),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// [T] türünde, iletisi [text] içeren hata.
Matcher failsWith<T extends AppFailure>([String? text]) {
  var m = isA<T>();
  if (text != null) m = m.having((f) => f.message, 'ileti', contains(text));
  return throwsA(m);
}

/// Koşul sağlanana dek bekler (canlı olaylar için).
Future<void> eventually(bool Function() check, {String reason = 'beklenen durum oluşmadı'}) async {
  for (var i = 0; i < 100; i++) {
    if (check()) return;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  fail(reason);
}

/// Her tür için geçerli bir ilan gövdesi.
Map<String, dynamic> listingBody(ListingKind kind, {String? title, double? price, int province = 25, Map<String, dynamic> details = const {}}) => {
      'kind': kind.dbValue,
      'title': title ?? _samples[kind]!.$1,
      'description': 'Bütünleşme testi için hazırlanmış açıklama metni.',
      'price': price ?? _samples[kind]!.$2,
      'price_unit': _samples[kind]!.$3.dbValue,
      'province_id': province,
      'details': {..._samples[kind]!.$4, ...details},
    };

const _samples = <ListingKind, (String, double, PriceUnit, Map<String, dynamic>)>{
  ListingKind.animal: (
    'Sağlıklı Simental düve',
    85000,
    PriceUnit.total,
    {'animal_class': 'large_ruminant', 'species': 'cattle', 'purposes': ['breeding'], 'breed': 'Simental', 'gender': 'female', 'age_months': 18, 'weight_kg': 420, 'vaccinated': true, 'health_report': true},
  ),
  ListingKind.machinery: (
    'New Holland traktör',
    1450000,
    PriceUnit.total,
    {'category': 'tractor', 'brand': 'New Holland', 'model': 'TT 75', 'model_year': 2019, 'working_hours': 2400, 'horsepower': 75, 'condition': 'used', 'drive_type': '4wd', 'has_cabin': true},
  ),
  ListingKind.rental: (
    'Günlük kiralık balya makinesi',
    4500,
    PriceUnit.perDay,
    {'category': 'baler', 'brand': 'Claas', 'rental_period': 'daily', 'with_operator': true, 'min_days': 2, 'deposit_amount': 10000, 'fuel_included': false},
  ),
  ListingKind.feed: (
    'Kaliteli süt yemi 19 protein',
    14500,
    PriceUnit.perTon,
    {'feed_groups': ['feed'], 'feed_type': 'dairy_feed', 'unit': 'ton', 'protein_pct': 19, 'min_order_quantity': 5, 'wholesale': true, 'delivery_included': true, 'certified': true},
  ),
  ListingKind.job: (
    'Deneyimli çoban aranıyor',
    45000,
    PriceUnit.perMonth,
    {'side': 'employer', 'position': 'shepherd', 'sheep_count': 200, 'experience_years': 3, 'salary_min': 40000, 'salary_max': 45000, 'insurance': true, 'accommodation': true},
  ),
  ListingKind.vet: (
    'Büyükbaş veteriner hekim',
    1500,
    PriceUnit.perVisit,
    {'listing_type': 'service', 'provider_type': 'vet', 'services': ['examination', 'vaccination'], 'emergency_247': true, 'service_radius_km': 80, 'experience_years': 12},
  ),
  ListingKind.transport: (
    'Çift katlı hayvan nakliyesi',
    40,
    PriceUnit.perKm,
    {'transport_type': 'livestock', 'vehicle_type': 'double_deck', 'capacity_large_animals': 24, 'capacity_small_animals': 120, 'has_ramp': true, 'origin_province_id': 25, 'destination_province_id': 6, 'price_per_km': 40},
  ),
  ListingKind.other: ('Köy tipi doğal çiçek balı', 450, PriceUnit.perKg, {}),
};

/// İlan verir ve (gerekirse) yayına alır.
Future<ListingDetail> publish(TestUserLike user, ListingKind kind, {required Future<void> Function(String id) approve, String? title, double? price, int province = 25, Map<String, dynamic> details = const {}}) async {
  final d = await user.client.listings.create(listingBody(kind, title: title, price: price, province: province, details: details));
  if (!d.listing.status.isLive) await approve(d.listing.id);
  return d;
}

/// `TestUser` ile uyumlu en küçük kayıt.
typedef TestUserLike = ({String id, SupabaseClient client, String email, String? phone, String password});

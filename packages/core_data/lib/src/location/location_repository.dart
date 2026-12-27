import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/errors.dart';
import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../profile/profile_mappers.dart';

/// İl / ilçe verisi. İller sabittir ([TurkeyProvinces]); ilçeler veritabanından gelir.
class LocationRepository {
  /// Depoyu oluşturur.
  LocationRepository(this._db);

  final SupabaseClient _db;

  /// İlin ilçeleri (alfabetik).
  Future<List<District>> districts(int provinceId) => guard(() async {
        final rows = await _db.from('districts').select('id, province_id, name, slug, lat, lng').eq('province_id', provinceId).limit(100);
        return TrText.sortedBy(
          [
            for (final j in rows)
              District(id: j.integer('id'), provinceId: j.integer('province_id'), name: j.str('name'), slug: j.str('slug'), lat: j.dblOrNull('lat'), lng: j.dblOrNull('lng')),
          ],
          (d) => d.name,
        );
      });

  /// Koordinata en yakın il / ilçe.
  Future<PlaceRef?> nearest(GeoPoint point) async =>
      placeFromJson(await _db.callMapOrNull('nearest_place', {'p_lat': point.lat, 'p_lng': point.lng}), lat: point.lat, lng: point.lng);
}

/// Konum deposu.
final locationRepositoryProvider = Provider<LocationRepository>((ref) => LocationRepository(ref.watch(supabaseClientProvider)));

/// İlin ilçeleri (oturum boyunca saklanır).
final districtsProvider = FutureProvider.family<List<District>, int>((ref, provinceId) => ref.watch(locationRepositoryProvider).districts(provinceId));

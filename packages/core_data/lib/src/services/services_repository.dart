import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../listing/listing_mappers.dart';
import '../messaging/messaging_mappers.dart';
import '../profile/profile_mappers.dart';

EmergencyVet _emergencyVet(JsonMap j) => (listing: listingFromJson(j), distanceKm: j.dblOrNull('distance_km'));

VetEmergency _emergency(JsonMap j) => VetEmergency(
      id: j.str('id'),
      status: j.str('status'),
      description: j.strOrNull('description') ?? '',
      place: placeFromJson(j.mapOrNull('place')),
      createdAt: j.time('created_at'),
      isMine: j.boolean('is_mine'),
      requester: sellerOrNull(j.mapOrNull('requester')),
      phone: j.strOrNull('phone'),
      vet: sellerOrNull(j.mapOrNull('vet')),
      conversationId: j.strOrNull('conversation_id'),
      calledCount: j.intOrNull('called_count') ?? 0,
      vets: j.listOf('vets', _emergencyVet),
      nearest: j.listOf('nearest', _emergencyVet),
      distanceKm: j.dblOrNull('distance_km'),
    );

/// Kiralama, toplu sipariş, iş, nakliye ve veteriner işlemleri.
class ServicesRepository {
  /// Depoyu oluşturur.
  ServicesRepository(this._db);

  final SupabaseClient _db;
  final _ids = ClientIds();

  Future<Offer> _request(String fn, JsonMap body) => _ids.create(_db, fn, compact(body), offerFromJson, isOpen: (o) => o.status == OfferStatus.pending);

  /// Kira hesabı.
  Future<RentalQuote> quote(String listingId, DateTime start, DateTime end) async {
    final j = await _db.callMap('rental_quote', {'p_listing_id': listingId, 'p_start': dateOnly(start), 'p_end': dateOnly(end)});
    return RentalQuote(
      days: j.integer('days'),
      total: j.dblOrNull('total'),
      deposit: j.dblOrNull('deposit_amount'),
      withOperator: j.boolean('with_operator'),
      fuelIncluded: j['fuel_included'] as bool?,
      minDays: j.intOrNull('min_days'),
      minDaysOk: j.boolean('min_days_ok', orElse: true),
      available: j.boolean('available', orElse: true),
    );
  }

  /// Dolu tarihler.
  Future<List<BusyRange>> busyDates(String listingId, {DateTime? from, DateTime? to}) async =>
      _busy(await _db.callMap('rental_availability', {'p_listing_id': listingId, 'p_from': dateOnly(from), 'p_to': dateOnly(to)}));

  List<BusyRange> _busy(JsonMap j) => j.listOf('busy', (b) => (from: b.time('from'), to: b.time('to'), manual: b.boolean('manual')));

  /// Sahibi günleri elle kapatır / açar (bakım, kendi kullanımı).
  Future<void> setRentalBlocked(String listingId, DateTime start, DateTime end, {required bool blocked}) =>
      _db.call<void>('set_rental_blocked', {'p_listing_id': listingId, 'p_start': dateOnly(start), 'p_end': dateOnly(end), 'p_blocked': blocked});

  /// Kiralama talebi.
  Future<Offer> requestRental(String listingId, DateTime start, DateTime end, {String? note}) =>
      _request('request_rental', {'listing_id': listingId, 'start_date': dateOnly(start), 'end_date': dateOnly(end), 'note': note});

  /// Toplu sipariş talebi; [unit] yem satış birimidir.
  Future<Offer> requestBulkOrder(String listingId, double quantity, {String? unit, String? note}) =>
      _request('request_bulk_order', {'listing_id': listingId, 'quantity': quantity, 'quantity_unit': unit, 'note': note});

  /// İşe başvuru (işveren ilanı) ya da iş teklifi (çoban ilanı).
  Future<Offer> applyToJob(String listingId, {String? note, double? salary, int? experienceYears, DateTime? startDate}) =>
      _request('apply_to_job', {'listing_id': listingId, 'note': note, 'salary': salary, 'experience_years': experienceYears, 'start_date': dateOnly(startDate)});

  /// Nakliye tahmini.
  Future<TransportEstimate> estimateTransport(int fromProvinceId, int toProvinceId, {String type = 'livestock'}) async {
    final j = await _db.callMap('transport_estimate', {'p_from': fromProvinceId, 'p_to': toProvinceId, 'p_type': type});
    return TransportEstimate(
      distanceKm: j.integer('distance_km'),
      durationHours: j.dbl('duration_hours'),
      priceMin: j.dblOrNull('price_min'),
      priceMax: j.dblOrNull('price_max'),
      sampleCount: j.intOrNull('sample_count') ?? 0,
    );
  }

  /// Nakliyeciye taşıma talebi.
  Future<Offer> requestTransport(String listingId, {required int from, required int to, required DateTime date, String? note}) =>
      _request('request_transport', {'listing_id': listingId, 'from_province_id': from, 'to_province_id': to, 'start_date': dateOnly(date), 'note': note});

  /// Hekimin randevu saatleri; [date] verilmezse boş saati olan ilk gün.
  Future<({DateTime date, List<VetSlot> slots})> vetSlots(String listingId, {DateTime? date}) async {
    final j = await _db.callMap('vet_slots', {'p_listing_id': listingId, 'p_date': dateOnly(date)});
    return (
      date: j.timeOrNull('date') ?? date ?? DateTime.now(),
      slots: j.listOf('slots', (s) => (time: s.str('time'), at: s.time('scheduled_at'), available: s.boolean('available'))),
    );
  }

  /// Randevu talebi.
  Future<Offer> requestAppointment(String listingId, DateTime at, {String? service, int? animalCount, String? note}) =>
      _request('request_appointment', {'listing_id': listingId, 'scheduled_at': at.toUtc().toIso8601String(), 'service': service, 'animal_count': animalCount, 'note': note});

  /// Hekimin haftalık saatleri.
  Future<VetHours> myVetHours() async => _hours(await _db.callList('my_vet_hours'));

  /// Haftalık saatleri yazar.
  Future<VetHours> saveVetHours(VetHours hours) async => _hours(await _db.callList('save_vet_hours', {
        'p': [for (final e in hours.entries) {'weekday': e.key, 'slots': e.value}],
      }));

  VetHours _hours(List<JsonMap> rows) => {for (final j in rows) j.integer('weekday'): j.strList('slots')};

  /// Menzildeki, diploması onaylı 7/24 hekimlere acil çağrı gönderir.
  Future<VetEmergency> callEmergency({required PlaceRef place, required String description, String? phone}) => _ids.create(
        _db,
        'call_emergency_vet',
        compact({
          'province_id': place.provinceId,
          'district_id': place.districtId,
          'lat': place.point?.lat,
          'lng': place.point?.lng,
          'phone': phone,
          'description': description,
        }),
        _emergency,
        isOpen: (e) => e.isOpen || e.isAccepted,
      );

  /// Hekim çağrıyı üstlenir.
  Future<VetEmergency> acceptEmergency(String id) async => _emergency(await _db.callMap('accept_emergency', {'p_id': id}));

  /// Çağrıyı kapatır.
  Future<void> closeEmergency(String id) => _db.call<void>('close_emergency', {'p_id': id});

  /// Açık çağrım ve bana gelen çağrılar.
  Future<({VetEmergency? mine, List<VetEmergency> incoming})> emergencies() async {
    final j = await _db.callMap('my_emergencies');
    return (mine: j.listOf('mine', _emergency).firstOrNull, incoming: j.listOf('incoming', _emergency));
  }
}

/// Hizmet deposu.
final servicesRepositoryProvider = Provider<ServicesRepository>((ref) => ServicesRepository(ref.watch(supabaseClientProvider)));

/// Makinenin bir yıl içindeki dolu tarihleri.
final rentalBusyProvider = FutureProvider.autoDispose.family<List<BusyRange>, String>((ref, listingId) {
  ref.refreshOn(const ['offer.updated']);
  final today = ref.watch(clockProvider)();
  return ref.watch(servicesRepositoryProvider).busyDates(listingId, from: today, to: today.add(const Duration(days: 365)));
});

/// Kira hesabı.
final rentalQuoteProvider = FutureProvider.autoDispose.family<RentalQuote, ({String listingId, DateTime start, DateTime end})>(
  (ref, q) => ref.watch(servicesRepositoryProvider).quote(q.listingId, q.start, q.end),
);

/// Nakliye tahmini.
final transportEstimateProvider = FutureProvider.autoDispose.family<TransportEstimate, ({int from, int to, String type})>(
  (ref, q) => ref.watch(servicesRepositoryProvider).estimateTransport(q.from, q.to, type: q.type),
);

/// Randevu saatleri.
final vetSlotsProvider = FutureProvider.autoDispose.family<({DateTime date, List<VetSlot> slots}), ({String listingId, DateTime? date})>((ref, q) {
  ref.refreshOn(const ['offer.updated']);
  return ref.watch(servicesRepositoryProvider).vetSlots(q.listingId, date: q.date);
});

/// Acil çağrılar; ziyaretçide boş.
final emergenciesProvider = FutureProvider.autoDispose<({VetEmergency? mine, List<VetEmergency> incoming})>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return (mine: null, incoming: const <VetEmergency>[]);
  ref.refreshOn(const ['notification.new', 'offer.updated', 'emergency.updated']);
  return ref.watch(servicesRepositoryProvider).emergencies();
});

/// Hekimin haftalık saatleri.
final myVetHoursProvider = FutureProvider.autoDispose<VetHours>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const {} : ref.watch(servicesRepositoryProvider).myVetHours(),
);

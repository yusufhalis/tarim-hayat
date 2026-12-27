import 'package:meta/meta.dart';

import '../common/fmt.dart';
import '../common/value_equality.dart';
import 'listing_enums.dart';
import 'listing_labels.dart';

/// İlanın türe özel ayrıntıları ve bunların ekranda gösterilen biçimleri.
///
/// Anahtarlar `listing_<tür>` tablolarının sütun adlarıdır; form da aynı
/// anahtarlarla gönderir. Bilinmeyen / boş alanlar hiç gösterilmez.
@immutable
class ListingSpecs with ValueEquality {
  /// [values]: sütun adı → değer.
  const ListingSpecs(this.kind, [this.values = const {}]);

  /// İlan türü.
  final ListingKind kind;

  /// Ham değerler.
  final Map<String, Object?> values;

  /// Metin alanı.
  String? text(String key) {
    final v = values[key]?.toString().trim();
    return v == null || v.isEmpty ? null : v;
  }

  /// Sayı alanı. NaN ve sonsuz yok sayılır: yazıya çevrilemez, sayfayı çökertir.
  num? number(String key) {
    final n = switch (values[key]) { final num n => n, final String s => num.tryParse(s), _ => null };
    return n != null && n.isFinite ? n : null;
  }

  /// Açık mı?
  bool flag(String key) => values[key] == true;

  /// Dizi alanı.
  List<String> list(String key) => switch (values[key]) {
        final List<Object?> l => [for (final e in l) '$e'],
        _ => const [],
      };

  String? _label(String key, Map<String, String> labels) => labels[text(key)];

  String? _count(String key, String unit) {
    final n = number(key);
    return n == null || n <= 0 ? null : '${Fmt.number(n, decimals: 1)} $unit';
  }

  /// Tarih alanı.
  DateTime? date(String key) => DateTime.tryParse(text(key) ?? '');

  // ── Hayvan ──────────────────────────────────────────────────────────

  /// `2 yaşında`, `3 aylık`.
  String? get ageLabel {
    final months = number('age_months');
    return months == null ? null : Fmt.ageFromMonths(months.toInt());
  }

  /// `5 aylık gebe`, `Gebe`.
  String? get pregnancyLabel {
    if (!flag('pregnant')) return null;
    final months = number('pregnancy_months');
    return months == null || months <= 0 ? 'Gebe' : '${months.toInt()} aylık gebe';
  }

  String? get _offspringLabel {
    if (!flag('with_offspring')) return null;
    return switch (text('species')) { 'sheep' => 'Kuzulu', 'goat' => 'Oğlaklı', 'cattle' || 'buffalo' => 'Buzağılı', _ => 'Yavrulu' };
  }

  String? get _headCount {
    final n = number('quantity');
    return n == null || n <= 1 ? null : Fmt.heads(n.toInt());
  }

  // ── İş ──────────────────────────────────────────────────────────────

  /// İş arayan (çoban) ilanı mı?
  bool get isJobSeeker => text('side') == 'seeker';

  String? get _animalCounts {
    final sheep = number('sheep_count') ?? 0;
    final cattle = number('cattle_count') ?? 0;
    final parts = [if (sheep > 0) '${Fmt.count(sheep)} küçükbaş', if (cattle > 0) '${Fmt.count(cattle)} büyükbaş'];
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// `42.000 TL / ay`, `38.000 – 45.000 TL / ay`.
  String? get salaryLabel {
    final min = number('salary_min');
    final max = number('salary_max');
    if (min == null && max == null) return null;
    final unit = switch (text('salary_period')) { 'daily' => 'gün', 'seasonal' => 'sezon', _ => 'ay' };
    return '${Fmt.priceRange(min ?? max, max ?? min)} / $unit';
  }

  // ── Nakliye ─────────────────────────────────────────────────────────

  /// `Konya → Erzurum`, `Mersin → Tüm Türkiye`; güzergâh yoksa `null`.
  String? get routeLabel {
    final from = text('origin_province_name');
    final to = text('destination_province_name');
    if (from == null && to == null) return null;
    return '${from ?? 'Her yerden'} → ${to ?? 'Tüm Türkiye'}';
  }

  String? _capacity(String separator) {
    final parts = [?_count('capacity_large_animals', 'büyükbaş'), ?_count('capacity_small_animals', 'küçükbaş'), ?_count('capacity_tons', 'ton')];
    return parts.isEmpty ? null : parts.join(separator);
  }

  // ── Yem ─────────────────────────────────────────────────────────────

  String get _feedUnit => ListingLabels.feedUnit[text('unit')] ?? 'ton';

  /// `50 kg çuval`; ağırlık yoksa `null`. Tonla satılan yemde `50 kg paket`.
  String? get packageLabel {
    final kg = number('package_weight_kg');
    return kg == null ? null : '${Fmt.weightKg(kg)} ${const {'bag', 'bale'}.contains(text('unit')) ? _feedUnit : 'paket'}';
  }

  // ── Veteriner ───────────────────────────────────────────────────────

  /// Verilen hizmetlerin etiketleri.
  List<String> get serviceLabels => [for (final s in list('services')) ?ListingLabels.vetService[s]];

  // ── Ortak görünümler ────────────────────────────────────────────────

  /// Kart altındaki kısa özellikler (en çok 3).
  List<String> get summary {
    final hp = _count('horsepower', 'HP');
    final hours = number('working_hours');
    final all = switch (kind) {
      ListingKind.animal => [
          ?ageLabel,
          if (number('weight_kg') case final kg?) Fmt.weightKg(kg),
          ?_headCount,
          if (number('daily_milk_liters') case final lt? when lt > 0) '${Fmt.number(lt, decimals: 1)} lt/gün',
          ?pregnancyLabel,
          ?_offspringLabel,
          ?summaryBreed,
        ],
      ListingKind.machinery => [
          ?text('model_year'),
          if (hours != null) Fmt.hours(hours),
          ?hp,
          ?text('capacity_label'),
          ?_label('condition', ListingLabels.condition),
        ],
      ListingKind.rental => [
          ?hp,
          if (flag('with_operator')) 'Operatörlü',
          ?text('equipment_note'),
          ?text('capacity_label'),
          ?_label('rental_period', ListingLabels.rentalPeriod),
        ],
      ListingKind.feed => [
          if (flag('organic')) 'Organik',
          ?packageLabel,
          if (number('protein_pct') case final p?) '${Fmt.percent(p)} protein',
          if (flag('wholesale')) 'Toptan',
          if (flag('delivery_included')) 'Nakliye dahil',
          if (text('harvest_year') case final y?) '$y mahsulü',
          if (text('feed_type') case final t? when t != 'other') ?ListingLabels.feedType[t],
        ],
      ListingKind.job when isJobSeeker => [
          if (number('experience_years') case final y? when y > 0) 'Deneyim: ${Fmt.years(y.toInt())}',
          ?_label('position', ListingLabels.jobPosition),
          if (number('verified_reference_count') case final r? when r > 0) '${r.toInt()} referans',
          ?_animalCounts,
        ],
      ListingKind.job => [
          ?_animalCounts,
          ?_count('worker_count', 'kişi'),
          if (flag('insurance')) 'SSK',
          if (flag('family_housing')) 'Aile evi' else if (flag('accommodation')) 'Konaklama',
          if (flag('meals')) 'Yemek dahil',
          ?_label('position', ListingLabels.jobPosition),
        ],
      ListingKind.vet => [
          ...serviceLabels.take(2),
          if (number('experience_years') case final y? when y > 0) '${y.toInt()} yıl deneyim',
          ?_count('service_radius_km', 'km çevre'),
        ],
      ListingKind.transport => [
          ?routeLabel,
          ?_capacity(' / '),
          if (flag('has_ramp') || flag('has_ventilation')) [if (flag('has_ramp')) 'Rampa', if (flag('has_ventilation')) 'Havalandırma'].join(' • '),
          ?_label('vehicle_type', ListingLabels.vehicle),
        ],
      ListingKind.other => const <String>[],
    };
    return all.take(3).toList();
  }

  /// Yaşı ve ağırlığı belirtilmemiş hayvanda ırk öne çıkar.
  String? get summaryBreed => ageLabel == null && number('weight_kg') == null ? text('breed') : null;

  /// Süzgeç etiketleri (`Büyükbaş`, `Damızlık`, `Satılık`, `Traktör` …).
  List<String> get tags => switch (kind) {
        ListingKind.animal => [
            ?_label('animal_class', ListingLabels.animalClass),
            for (final p in list('purposes'))
              if (p != 'general') ?ListingLabels.purpose[p],
          ],
        ListingKind.machinery => ['Satılık', ?_label('category', ListingLabels.machinery)],
        ListingKind.rental => ['Kiralık', ?_label('category', ListingLabels.machinery)],
        ListingKind.feed => [for (final g in list('feed_groups')) ?ListingLabels.feedGroup[g]],
        ListingKind.job => [isJobSeeker ? 'İş Arayan' : 'İş Veren'],
        ListingKind.vet => [text('listing_type') == 'service' ? 'Hizmet' : 'Veteriner'],
        ListingKind.transport => [?_label('transport_type', ListingLabels.transportType), if (flag('is_return_trip')) 'Boş Dönüş'],
        ListingKind.other => const [],
      };

  /// Kart rozeti (`İşveren`, `Çoban`, `7/24 Acil`, `Boş Dönüş`).
  String? get badge => switch (kind) {
        ListingKind.job => isJobSeeker ? 'Çoban' : 'İşveren',
        ListingKind.vet when flag('emergency_247') => '7/24 Acil',
        ListingKind.transport when flag('is_return_trip') => 'Boş Dönüş',
        _ => null,
      };

  /// İlan sayfasındaki özellik tablosu (etiket → değer, gösterim sırasıyla).
  ///
  /// Evet / hayır alanı yalnızca açıkken yazılır: işaretlenmemiş kutu "yok"
  /// demek değildir, satıcı belirtmemiş de olabilir.
  Map<String, String> get attributes {
    final out = <String, String>{};
    void put(String label, String? value) {
      if (value != null && value.isNotEmpty) out[label] = value;
    }

    String? yes(String key, String value) => flag(key) ? value : null;

    switch (kind) {
      case ListingKind.animal:
        put('Irk', text('breed'));
        put('Cinsiyet', _label('gender', ListingLabels.gender));
        put('Yaş', ageLabel);
        put('Canlı Ağırlık', number('weight_kg') == null ? null : Fmt.weightKg(number('weight_kg')!));
        put('Adet', _headCount);
        put('Günlük Süt', _count('daily_milk_liters', 'litre'));
        put('Laktasyon', number('lactation_no') == null ? null : '${number('lactation_no')!.toInt()}. laktasyon');
        put('Gebelik', pregnancyLabel);
        put('Küpe No', text('ear_tag_no') == null ? null : '${text('ear_tag_no')}${flag('ear_tag_verified') ? ' (doğrulandı)' : ''}');
        put('Aşı Durumu', yes('vaccinated', 'Tam'));
        put('Sağlık Raporu', yes('health_report', 'Var'));
        put('Soy Kütüğü', yes('pedigree_registered', 'Kayıtlı'));
        put('Durum', _offspringLabel);
        put('Tür', _label('species', ListingLabels.species));
      case ListingKind.machinery:
        put('Marka', text('brand'));
        put('Model', text('model'));
        put('Model Yılı', text('model_year'));
        put('Çalışma Saati', number('working_hours') == null ? null : Fmt.hours(number('working_hours')!));
        put('Motor Gücü', _count('horsepower', 'HP'));
        put('Çekiş', _label('drive_type', ListingLabels.driveType));
        put('Kabin', yes('has_cabin', 'Var'));
        put('Kapasite', text('capacity_label'));
        put('Ekipman', text('equipment_note'));
        put('Durum', _label('condition', ListingLabels.condition));
        put('Tür', _label('category', ListingLabels.machinery));
      case ListingKind.rental:
        put('Motor Gücü', _count('horsepower', 'HP'));
        put('Operatör', yes('with_operator', 'Dahil'));
        put('En Az Süre', _count('min_days', 'gün'));
        put('Depozito', switch (number('deposit_amount')) { null => null, 0 => 'Yok', final d => Fmt.price(d) });
        put('Yakıt', yes('fuel_included', 'Dahil'));
        put('Ekipman', text('equipment_note'));
        put('Kiralama', _label('rental_period', ListingLabels.rentalPeriod));
        put('Marka', text('brand'));
        put('Model', text('model'));
        put('Model Yılı', text('model_year'));
        put('Kapasite', text('capacity_label'));
        put('Tür', _label('category', ListingLabels.machinery));
      case ListingKind.feed:
        put('Tür', _label('feed_type', ListingLabels.feedType));
        put('Ambalaj', packageLabel);
        put('Ham Protein', number('protein_pct') == null ? null : Fmt.percent(number('protein_pct')!));
        put('Nakliye', yes('delivery_included', 'Dahil'));
        put('Satış', yes('wholesale', 'Toptan'));
        put('En Az Sipariş', _count('min_order_quantity', _feedUnit));
        put('Stok', _count('stock_quantity', _feedUnit));
        put('Mahsul Yılı', text('harvest_year'));
        put('Sertifika', [if (flag('organic')) 'Organik', if (flag('certified')) 'Sertifikalı'].join(' • '));
      case ListingKind.job:
        put(isJobSeeker ? 'Beklenen Maaş' : 'Maaş', salaryLabel);
        put('Pozisyon', _label('position', ListingLabels.jobPosition));
        put('Hayvan Sayısı', _animalCounts);
        put('Deneyim', _count('experience_years', isJobSeeker ? 'yıl' : 'yıl ve üzeri'));
        put('Sigorta', yes('insurance', 'SSK var'));
        put('Konaklama', yes('family_housing', 'Aile evi') ?? yes('accommodation', 'Var'));
        put('Yemek', yes('meals', 'Dahil'));
        put('Kişi Sayısı', _count('worker_count', 'kişi'));
        put('Süre', yes('seasonal', 'Sezonluk'));
        put('Başlangıç', date('start_date') == null ? null : Fmt.dateLong(date('start_date')!));
        final refs = number('verified_reference_count') ?? 0;
        put('Referans', refs > 0 ? '${refs.toInt()} doğrulanmış işveren' : null);
      case ListingKind.vet:
        put('Hizmetler', serviceLabels.join(', '));
        put('Klinik', text('clinic_name'));
        put('Deneyim', _count('experience_years', 'yıl'));
        put('Hizmet Alanı', _count('service_radius_km', 'km çevre'));
        put('Acil', yes('emergency_247', '7/24'));
        put('Diploma', yes('license_verified', 'Onaylı'));
        put('Muayene Ücreti', number('consultation_fee') == null ? null : Fmt.price(number('consultation_fee')!));
      case ListingKind.transport:
        put('Araç', _label('vehicle_type', ListingLabels.vehicle));
        put('Kapasite', _capacity(' / '));
        put('Güzergâh', routeLabel);
        put('Tarih', date('available_from') == null ? null : Fmt.dateLong(date('available_from')!));
        put('Rampa', yes('has_ramp', 'Var'));
        put('Havalandırma', yes('has_ventilation', 'Var'));
        put('Yetki Belgesi', yes('has_permit', 'Var (satıcı beyanı)'));
        put('Yük', _label('transport_type', ListingLabels.transportType));
      case ListingKind.other:
        break;
    }
    return out;
  }

  @override
  List<Object?> get props => [kind, values];
}

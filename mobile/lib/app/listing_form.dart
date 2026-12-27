import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';

import 'icons.dart';

/// Alanın giriş biçimi.
enum FieldInput {
  text,

  /// Öneri listeli metin (ırk, marka).
  suggest,
  number,

  /// Sayı + yıl / ay seçimi; sunucuya ay olarak gider.
  age,

  /// Tek seçim.
  choice,

  /// Çoklu seçim.
  many,
  flag,
  date,
  province,
}

/// İlan formunda türe özel alan. [key], sunucudaki `listing_<tür>` sütunudur.
class ListingField {
  const ListingField(
    this.key,
    this.label,
    this.input, {
    this.options = const {},
    this.initial,
    this.hint,
    this.suffix,
    this.required = false,
    this.decimal = false,
    this.min = 0,
    this.max = 999999999,
    this.when = const {},
  });

  final String key;
  final String label;
  final FieldInput input;

  /// Seçenekler: sunucudaki değer → etiket.
  final Map<String, String> options;

  /// Seçim yapılmadan geçerli olan değer.
  final String? initial;

  /// Örnek değer; aç / kapa alanında, açıkken altında görünen not.
  final String? hint;
  final String? suffix;
  final bool required;

  /// Virgüllü sayı girilebilir mi?
  final bool decimal;
  final num min;

  /// Sayıda üst sınır, metinde en çok karakter.
  final num max;

  /// Görünme koşulu: başka alanın anahtarı → kabul edilen değerleri.
  final Map<String, List<Object?>> when;
}

/// Bir ilan türünün formu.
class ListingForm {
  const ListingForm({
    required this.icon,
    required this.label,
    required this.title,
    required this.description,
    required this.fields,
    this.price = 'Fiyat',
  });

  final IconData icon;
  final String label;

  /// Başlık ve açıklama alanlarındaki örnekler.
  final String title;
  final String description;
  final List<ListingField> fields;

  /// Fiyat alanının adı; `null` ise fiyat sorulmaz (iş ilanında ücret ayrıdır).
  final String? price;
}

const _female = {
  'gender': [null, 'female'],
};
const _employer = {
  'side': ['employer'],
};

/// Ortalama gebelik süresi (gün).
const _gestation = {'cattle': 283, 'buffalo': 310, 'sheep': 150, 'goat': 150};

/// Sürüdeki hayvanın ilan formundaki karşılığı ve başlık önerisi (`Simental düve, 2 yaşında`).
({String title, ListingSpecs specs}) herdListing(HerdAnimal a, DateTime now) {
  final born = a.birthDate;
  final age = born == null ? null : (now.year - born.year) * 12 + now.month - born.month - (now.day < born.day ? 1 : 0);
  final noun = switch ((a.species, a.group)) {
    ('cattle', HerdGroup.milking || HerdGroup.dry) => 'inek',
    ('cattle', HerdGroup.heifer) => 'düve',
    ('cattle', HerdGroup.calf) => 'buzağı',
    ('cattle', HerdGroup.fattening) when !a.isFemale => 'tosun',
    ('buffalo', HerdGroup.calf) => 'malak',
    ('sheep', HerdGroup.calf) => 'kuzu',
    ('goat', HerdGroup.calf) => 'oğlak',
    ('other', _) => 'hayvan',
    _ => (ListingLabels.species[a.species] ?? 'hayvan').trLower,
  };
  // "Kıl Keçisi" ve "Anadolu Mandası" türü zaten söyler.
  final name = a.breed == null
      ? 'Satılık $noun'
      : a.breed!.trNormalized.contains(noun.trNormalized)
      ? a.breed!
      : '${a.breed} $noun';
  // Gebeliğin kaçıncı ayı, beklenen doğuma kalan günden bulunur.
  final pregnant = switch ((_gestation[a.species], a.expectedBirth?.difference(now).inDays)) {
    (final term?, final left?) => (term - left) ~/ 30.4,
    _ => 0,
  };
  return (
    title: age == null ? name : '$name, ${Fmt.ageFromMonths(age).trLower}',
    specs: ListingSpecs(ListingKind.animal, {
      'species': a.species,
      'breed': a.breed,
      'gender': a.isFemale ? 'female' : 'male',
      'age_months': age,
      'weight_kg': a.weightKg,
      'daily_milk_liters': a.dailyMilk > 0 ? a.dailyMilk : null,
      'ear_tag_no': a.tag,
      'purposes': [
        ?switch (a.group) {
          HerdGroup.milking || HerdGroup.dry => 'dairy',
          HerdGroup.heifer => 'breeding',
          HerdGroup.fattening => 'fattening',
          _ => null,
        },
      ],
      'pregnant': a.isPregnant,
      'pregnancy_months': pregnant >= 1 && pregnant <= 10 ? pregnant : null,
    }),
  );
}

/// İlan türleri, ilan verme sayfasındaki sırayla.
const Map<ListingKind, ListingForm> listingForms = {
  ListingKind.animal: ListingForm(
    icon: AppIcons.cow,
    label: 'Hayvan Satışı',
    title: 'Satılık Simental Düve',
    description: 'Aşıları tam, küpe ve pasaportu mevcut. Yerinde görülebilir.',
    fields: [
      ListingField(
        'species',
        'Hayvan türü',
        FieldInput.choice,
        options: ListingLabels.species,
        initial: 'cattle',
        required: true,
      ),
      ListingField('breed', 'Irk', FieldInput.suggest, hint: 'Simental', max: 80),
      ListingField('gender', 'Cinsiyet', FieldInput.choice, options: ListingLabels.gender),
      ListingField('age_months', 'Yaş', FieldInput.age, hint: '2', max: 600),
      ListingField(
        'weight_kg',
        'Canlı ağırlık',
        FieldInput.number,
        hint: '450',
        suffix: 'kg',
        decimal: true,
        min: 1,
        max: 4999,
      ),
      ListingField('quantity', 'Kaç baş', FieldInput.number, hint: '1', suffix: 'baş', min: 1, max: 100000),
      ListingField(
        'daily_milk_liters',
        'Günlük süt',
        FieldInput.number,
        hint: '24',
        suffix: 'litre',
        decimal: true,
        max: 200,
        when: _female,
      ),
      ListingField('ear_tag_no', 'Küpe numarası', FieldInput.text, hint: 'TR 25 1234 5678', max: 30),
      ListingField(
        'purposes',
        'Kullanım amacı',
        FieldInput.many,
        options: {'breeding': 'Damızlık', 'dairy': 'Süt Hayvanı', 'fattening': 'Besilik', 'sacrificial': 'Kurbanlık'},
      ),
      ListingField('vaccinated', 'Aşıları tam', FieldInput.flag),
      ListingField('health_report', 'Sağlık raporu var', FieldInput.flag),
      ListingField('pedigree_registered', 'Soy kütüğü kayıtlı', FieldInput.flag),
      ListingField('with_offspring', 'Yavrulu', FieldInput.flag, when: _female),
      ListingField('pregnant', 'Gebe', FieldInput.flag, when: _female),
      ListingField(
        'pregnancy_months',
        'Kaç aylık gebe',
        FieldInput.number,
        hint: '5',
        suffix: 'ay',
        max: 11,
        when: {
          'pregnant': [true],
          ..._female,
        },
      ),
    ],
  ),
  ListingKind.job: ListingForm(
    icon: AppIcons.shepherd,
    label: 'Çoban İlanı',
    title: 'Çoban Aranıyor',
    description: 'Sigorta ve konaklama sağlanır. Deneyimli çoban arıyoruz.',
    price: null,
    fields: [
      ListingField(
        'side',
        'İlanın türü',
        FieldInput.choice,
        options: {'employer': 'Çoban arıyorum', 'seeker': 'İş arıyorum'},
        initial: 'employer',
        required: true,
      ),
      ListingField(
        'position',
        'Pozisyon',
        FieldInput.choice,
        options: ListingLabels.jobPosition,
        initial: 'shepherd',
        required: true,
      ),
      ListingField('salary_min', 'Ücret (en az)', FieldInput.number, hint: '38.000', suffix: 'TL'),
      ListingField('salary_max', 'Ücret (en çok)', FieldInput.number, hint: '45.000', suffix: 'TL'),
      ListingField(
        'salary_period',
        'Ücret dönemi',
        FieldInput.choice,
        options: {'monthly': 'Aylık', 'daily': 'Günlük', 'seasonal': 'Sezonluk'},
        initial: 'monthly',
      ),
      ListingField('experience_years', 'Deneyim', FieldInput.number, hint: '5', suffix: 'yıl', max: 80),
      ListingField('sheep_count', 'Küçükbaş sayısı', FieldInput.number, hint: '300', suffix: 'baş', max: 1000000),
      ListingField('cattle_count', 'Büyükbaş sayısı', FieldInput.number, hint: '40', suffix: 'baş', max: 1000000),
      ListingField(
        'worker_count',
        'Kaç kişi aranıyor',
        FieldInput.number,
        hint: '1',
        suffix: 'kişi',
        min: 1,
        max: 1000,
        when: _employer,
      ),
      ListingField('start_date', 'Başlangıç tarihi', FieldInput.date),
      ListingField('insurance', 'SSK / sigorta var', FieldInput.flag, when: _employer),
      ListingField('accommodation', 'Konaklama var', FieldInput.flag, when: _employer),
      ListingField('family_housing', 'Aile evi var', FieldInput.flag, when: _employer),
      ListingField('meals', 'Yemek dahil', FieldInput.flag, when: _employer),
      ListingField('seasonal', 'Sezonluk iş', FieldInput.flag),
    ],
  ),
  ListingKind.machinery: ListingForm(
    icon: AppIcons.tractor,
    label: 'Tarım Makinesi',
    title: 'Satılık Traktör',
    description: 'Bakımları düzenli yapılmıştır, masrafsızdır.',
    fields: [
      ListingField('category', 'Makine türü', FieldInput.choice, options: ListingLabels.machinery, required: true),
      ListingField('brand', 'Marka', FieldInput.suggest, hint: 'New Holland', max: 60),
      ListingField('model', 'Model', FieldInput.text, hint: 'TT55', max: 80),
      ListingField('model_year', 'Model yılı', FieldInput.number, hint: '2019', min: 1950, max: 2100),
      ListingField('working_hours', 'Çalışma saati', FieldInput.number, hint: '3.200', suffix: 'saat', max: 1000000),
      ListingField('horsepower', 'Motor gücü', FieldInput.number, hint: '75', suffix: 'HP', min: 1, max: 2000),
      ListingField('condition', 'Durumu', FieldInput.choice, options: ListingLabels.condition, initial: 'used'),
      ListingField('drive_type', 'Çekiş', FieldInput.choice, options: ListingLabels.driveType),
      ListingField('capacity_label', 'Kapasite', FieldInput.text, hint: '10 ton', max: 40),
      ListingField('equipment_note', 'Yanında verilen ekipman', FieldInput.text, hint: 'Pulluk, diskaro', max: 120),
      ListingField('has_cabin', 'Kabinli', FieldInput.flag),
    ],
  ),
  ListingKind.rental: ListingForm(
    icon: AppIcons.rental,
    label: 'Kiralama',
    title: 'Kiralık Traktör',
    description: 'Günlük veya sezonluk kiralanır, operatör dahildir.',
    price: 'Kira ücreti',
    fields: [
      ListingField('category', 'Makine türü', FieldInput.choice, options: ListingLabels.machinery, required: true),
      ListingField('brand', 'Marka', FieldInput.suggest, hint: 'New Holland', max: 60),
      ListingField('model', 'Model', FieldInput.text, hint: 'TT55', max: 80),
      ListingField('horsepower', 'Motor gücü', FieldInput.number, hint: '75', suffix: 'HP', min: 1, max: 2000),
      ListingField('min_days', 'En az kiralama süresi', FieldInput.number, hint: '1', suffix: 'gün', min: 1, max: 365),
      ListingField('deposit_amount', 'Depozito', FieldInput.number, hint: '5.000', suffix: 'TL'),
      ListingField('capacity_label', 'Kapasite', FieldInput.text, hint: '10 ton', max: 40),
      ListingField('equipment_note', 'Yanında verilen ekipman', FieldInput.text, hint: 'Pulluk, diskaro', max: 120),
      ListingField('with_operator', 'Operatör dahil', FieldInput.flag),
      ListingField('fuel_included', 'Yakıt dahil', FieldInput.flag),
    ],
  ),
  ListingKind.feed: ListingForm(
    icon: AppIcons.feed,
    label: 'Yem ve Ürün',
    title: 'Yonca Balyası',
    description: 'Kuru ve temiz. Toplu alımda nakliye konuşulur.',
    fields: [
      ListingField('feed_type', 'Ürün', FieldInput.choice, options: ListingLabels.feedType, required: true),
      ListingField(
        'unit',
        'Satış birimi',
        FieldInput.choice,
        options: {'ton': 'Ton', 'bag': 'Çuval', 'bale': 'Balya', 'kg': 'Kilogram'},
        initial: 'ton',
        required: true,
      ),
      ListingField(
        'package_weight_kg',
        'Bir çuval / balya kaç kg',
        FieldInput.number,
        hint: '50',
        suffix: 'kg',
        decimal: true,
        min: 1,
        max: 99999,
        required: true,
        when: {
          'unit': ['bag', 'bale'],
        },
      ),
      ListingField('protein_pct', 'Ham protein', FieldInput.number, hint: '21', suffix: '%', decimal: true, max: 100),
      ListingField('stock_quantity', 'Stok miktarı', FieldInput.number, hint: '100', decimal: true),
      ListingField('min_order_quantity', 'En az sipariş', FieldInput.number, hint: '5', decimal: true),
      ListingField('harvest_year', 'Mahsul yılı', FieldInput.number, hint: '2026', min: 2000, max: 2100),
      ListingField('delivery_included', 'Nakliye fiyata dahil', FieldInput.flag),
      ListingField('wholesale', 'Toptan satış', FieldInput.flag),
      ListingField('organic', 'Organik', FieldInput.flag),
      ListingField('certified', 'Sertifikalı', FieldInput.flag),
    ],
  ),
  ListingKind.vet: ListingForm(
    icon: AppIcons.vet,
    label: 'Veteriner',
    title: 'Büyükbaş Veteriner Hekim',
    description: 'Yerinde muayene, aşılama ve gebelik kontrolü.',
    price: 'Ücret',
    fields: [
      ListingField(
        'listing_type',
        'İlanın türü',
        FieldInput.choice,
        options: {'provider': 'Hekim / klinik tanıtımı', 'service': 'Tek hizmet'},
        initial: 'provider',
        required: true,
      ),
      ListingField(
        'provider_type',
        'Hizmeti veren',
        FieldInput.choice,
        options: ListingLabels.vetProvider,
        initial: 'vet',
        required: true,
      ),
      ListingField(
        'clinic_name',
        'Klinik adı',
        FieldInput.text,
        max: 120,
        when: {
          'provider_type': ['clinic'],
        },
      ),
      ListingField('experience_years', 'Deneyim', FieldInput.number, hint: '8', suffix: 'yıl', max: 80),
      ListingField(
        'service_radius_km',
        'Gittiğin en uzak mesafe',
        FieldInput.number,
        hint: '50',
        suffix: 'km',
        min: 1,
        max: 1000,
      ),
      ListingField('services', 'Verilen hizmetler', FieldInput.many, options: ListingLabels.vetService, required: true),
      ListingField(
        'emergency_247',
        '7/24 acil çağrıya açığım',
        FieldInput.flag,
        hint: 'Acil çağrılar yalnızca diploması onaylı hekimlere gider. Diploman henüz onaylı değilse Güven Sistemi sayfasından yükle.',
      ),
    ],
  ),
  ListingKind.transport: ListingForm(
    icon: AppIcons.truck,
    label: 'Nakliye',
    title: 'Hayvan Nakliyesi',
    description: 'Rampalı ve havalandırmalı araçla güvenli taşıma.',
    price: 'Taşıma ücreti',
    fields: [
      ListingField(
        'transport_type',
        'Yük',
        FieldInput.choice,
        options: ListingLabels.transportType,
        initial: 'livestock',
        required: true,
      ),
      ListingField(
        'vehicle_type',
        'Araç',
        FieldInput.choice,
        options: ListingLabels.vehicle,
        initial: 'truck',
        required: true,
      ),
      ListingField(
        'capacity_large_animals',
        'Büyükbaş kapasitesi',
        FieldInput.number,
        hint: '12',
        suffix: 'baş',
        max: 1000,
        when: {
          'transport_type': ['livestock'],
        },
      ),
      ListingField(
        'capacity_small_animals',
        'Küçükbaş kapasitesi',
        FieldInput.number,
        hint: '80',
        suffix: 'baş',
        max: 5000,
        when: {
          'transport_type': ['livestock'],
        },
      ),
      ListingField(
        'capacity_tons',
        'Taşıma kapasitesi',
        FieldInput.number,
        hint: '10',
        suffix: 'ton',
        decimal: true,
        max: 1000,
        when: {
          'transport_type': ['produce'],
        },
      ),
      ListingField('origin_province_id', 'Nereden', FieldInput.province, hint: 'Her yerden'),
      ListingField('destination_province_id', 'Nereye', FieldInput.province, hint: 'Tüm Türkiye'),
      ListingField('available_from', 'Müsait olduğun gün', FieldInput.date),
      ListingField('has_ramp', 'Rampa var', FieldInput.flag),
      ListingField('has_ventilation', 'Havalandırma var', FieldInput.flag),
      ListingField('has_permit', 'Nakil yetki belgem var', FieldInput.flag),
      ListingField('is_return_trip', 'Boş dönüş (indirimli)', FieldInput.flag),
    ],
  ),
  ListingKind.other: ListingForm(
    icon: AppIcons.all,
    label: 'Diğer',
    title: 'Süt Soğutma Tankı',
    description: 'Ürününü veya hizmetini anlat.',
    fields: [],
  ),
};

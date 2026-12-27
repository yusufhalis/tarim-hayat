import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Listing listing(ListingKind kind, {double? price, PriceUnit unit = PriceUnit.total, Map<String, Object?> specs = const {}}) =>
    Listing(id: '1', slug: 'x', kind: kind, title: 'x', createdAt: DateTime(2026), price: price, priceUnit: unit, specs: ListingSpecs(kind, specs));

void main() {
  test('fiyat yazısı türe ve birime göre değişir', () {
    String label(ListingKind kind, double? price, PriceUnit unit, [Map<String, Object?> specs = const {}]) => listing(kind, price: price, unit: unit, specs: specs).priceLabel;
    expect(label(ListingKind.animal, 125000, PriceUnit.perHead), '125.000 TL / baş');
    expect(label(ListingKind.machinery, 640000, PriceUnit.total), '640.000 TL');
    expect(label(ListingKind.feed, 187.5, PriceUnit.perBale), '187,50 TL / balya');
    expect(label(ListingKind.rental, 5000, PriceUnit.perDay), 'Günlük 5.000 TL');
    expect(label(ListingKind.rental, 900, PriceUnit.perDecare), '900 TL / dekar');
    expect(label(ListingKind.animal, null, PriceUnit.total), 'Fiyat sorunuz');
    expect(label(ListingKind.animal, 0, PriceUnit.total), 'Fiyat sorunuz');
    expect(label(ListingKind.job, null, PriceUnit.perMonth, {'salary_min': 38000, 'salary_max': 45000}), '38.000 – 45.000 TL / ay');
    expect(label(ListingKind.job, null, PriceUnit.perDay, {'salary_max': 1500, 'salary_period': 'daily'}), '1.500 TL / gün');
    expect(label(ListingKind.job, null, PriceUnit.perMonth), 'Fiyat sorunuz');
  });

  test('yemde kilogram fiyatı', () {
    double? perKg(double? price, PriceUnit unit, [Object? package]) => listing(ListingKind.feed, price: price, unit: unit, specs: {'package_weight_kg': package}).pricePerKg;
    expect(perKg(14850, PriceUnit.perTon), 14.85);
    expect(perKg(12.5, PriceUnit.perKg), 12.5);
    expect(perKg(187.5, PriceUnit.perBale, 22.5), 8.33);
    expect(perKg(900, PriceUnit.perBag, '50'), 18, reason: 'numeric alan metin olarak da gelebilir');
    expect([perKg(900, PriceUnit.perBag), perKg(900, PriceUnit.perBag, 0), perKg(900, PriceUnit.total), perKg(null, PriceUnit.perKg), perKg(0, PriceUnit.perKg)], everyElement(isNull));
  });

  test('sunulan fiyat birimleri', () {
    for (final kind in ListingKind.values) {
      expect(PriceUnit.forKind(kind), isNotEmpty, reason: kind.name);
    }
    // Satış birimi ne seçilirse seçilsin karşılığı olan bir fiyat birimi var.
    for (final unit in ListingLabels.feedUnit.keys) {
      expect(PriceUnit.forKind(ListingKind.feed), contains(PriceUnit.fromDb('per_$unit')), reason: unit);
    }
  });

  group('özellikler', () {
    test('kart özeti en çok üç bilgi verir ve boşları atlar', () {
      expect(const ListingSpecs(ListingKind.animal, {'age_months': 26, 'weight_kg': 420, 'quantity': 3, 'daily_milk_liters': 24.5, 'pregnant': true}).summary, ['2 yaşında', '420 kg', '3 baş']);
      expect(const ListingSpecs(ListingKind.animal, {'breed': 'Simental', 'quantity': 1, 'pregnant': true, 'pregnancy_months': 5, 'with_offspring': true, 'species': 'sheep'}).summary, ['5 aylık gebe', 'Kuzulu', 'Simental']);
      expect(const ListingSpecs(ListingKind.machinery, {'model_year': 2019, 'working_hours': 3200, 'horsepower': 75}).summary, ['2019', '3.200 saat', '75 HP']);
      expect(const ListingSpecs(ListingKind.rental, {'horsepower': 320, 'with_operator': true}).summary, ['320 HP', 'Operatörlü']);
      expect(const ListingSpecs(ListingKind.feed, {'unit': 'bag', 'package_weight_kg': 50, 'protein_pct': 21, 'delivery_included': true}).summary, ['50 kg çuval', '%21 protein', 'Nakliye dahil']);
      expect(const ListingSpecs(ListingKind.job, {'side': 'employer', 'sheep_count': 350, 'cattle_count': 40, 'insurance': true, 'family_housing': true}).summary, ['350 küçükbaş, 40 büyükbaş', 'SSK', 'Aile evi']);
      expect(const ListingSpecs(ListingKind.job, {'side': 'seeker', 'experience_years': 12, 'position': 'milker'}).summary, ['Deneyim: 12 yıl', 'Sağımcı']);
      expect(const ListingSpecs(ListingKind.vet, {'services': ['examination', 'yeni_hizmet', 'surgery'], 'experience_years': 8}).summary, ['Muayene', 'Operasyon', '8 yıl deneyim']);
      expect(const ListingSpecs(ListingKind.transport, {'destination_province_name': 'Ankara', 'capacity_large_animals': 24, 'has_ramp': true, 'has_ventilation': true}).summary, ['Her yerden → Ankara', '24 büyükbaş', 'Rampa • Havalandırma']);
      expect([for (final k in ListingKind.values) if (k != ListingKind.rental && k != ListingKind.feed) ...ListingSpecs(k).summary], isEmpty);
    });

    test('özellik tablosu', () {
      expect(
        const ListingSpecs(ListingKind.animal, {'breed': 'Simental', 'gender': 'female', 'age_months': 3, 'weight_kg': 80.5, 'ear_tag_no': 'TR25', 'ear_tag_verified': true, 'vaccinated': true, 'health_report': false, 'species': 'cattle'}).attributes,
        {'Irk': 'Simental', 'Cinsiyet': 'Dişi', 'Yaş': '3 aylık', 'Canlı Ağırlık': '80,5 kg', 'Küpe No': 'TR25 (doğrulandı)', 'Aşı Durumu': 'Tam', 'Tür': 'Sığır'},
      );
      expect(const ListingSpecs(ListingKind.rental, {'deposit_amount': 5000, 'fuel_included': false, 'min_days': 3}).attributes, containsPair('Depozito', '5.000 TL'));
      expect(const ListingSpecs(ListingKind.job, {'side': 'seeker', 'salary_min': 40000, 'start_date': '2027-03-01'}).attributes, {'Beklenen Maaş': '40.000 TL / ay', 'Başlangıç': '1 Mart 2027'});
      // Bozuk ya da boş değerler satır açmaz.
      expect(const ListingSpecs(ListingKind.animal, {'breed': '  ', 'age_months': 'abc', 'gender': 'yok', 'quantity': null}).attributes, isEmpty);
      expect(const ListingSpecs(ListingKind.other, {'x': 1}).attributes, isEmpty);
    });

    test('etiket ve rozet', () {
      expect(const ListingSpecs(ListingKind.animal, {'animal_class': 'large_ruminant', 'purposes': ['breeding', 'general']}).tags, ['Büyükbaş', 'Damızlık']);
      expect(const ListingSpecs(ListingKind.rental, {'category': 'combine'}).tags, ['Kiralık', 'Biçerdöver']);
      expect({
        for (final (kind, values) in const [(ListingKind.job, {'side': 'seeker'}), (ListingKind.job, <String, Object?>{}), (ListingKind.vet, {'emergency_247': true}), (ListingKind.transport, {'is_return_trip': true}), (ListingKind.animal, <String, Object?>{})])
          ListingSpecs(kind, values).badge,
      }, {'Çoban', 'İşveren', '7/24 Acil', 'Boş Dönüş', null});
    });
  });

  test('arama ölçütü içeriğiyle karşılaştırılır (aynı arama iki kez istenmesin)', () {
    ListingQuery query(List<String> breeds) => ListingQuery(text: 'düve', kinds: const [ListingKind.animal], filters: {'breeds': breeds, 'max_price': 5});
    expect(query(['simental']), query(['simental']));
    expect(query(['simental']).hashCode, query(['simental']).hashCode);
    expect(query(['simental']), isNot(query(['holstein'])));
    expect(query(const []).at(3), isNot(query(const [])));
    expect(query(const []).at(3).at(1), query(const []));
  });

  test('sonuç sayfası', () {
    const page = ListingPage(items: [], total: 10000, totalCapped: true);
    expect(page.totalLabel, '10.000+');
    expect(page.hasMore, isFalse, reason: 'boş gelen sayfadan sonra yenisi istenmez');
    expect(const ListingPage(items: [], total: 1284).totalLabel, '1.284');
  });
}

// İlan verme formu: her tür için doğru gövde gitmeli, düzenlemede hiçbir bilgi kaybolmamalı.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tarimhayat_web/app/listing_form.dart';
import 'package:tarimhayat_web/widgets/ui.dart';

import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

final _today = DateTime.now().toIso8601String().substring(0, 10);

/// Forma girilecek değerler (sunucudaki sütun adlarıyla).
final _values = <ListingKind, Map<String, Object>>{
  ListingKind.animal: {
    'species': 'sheep', 'breed': 'Merinos', 'gender': 'female', 'age_months': 8, 'weight_kg': 62.5, 'quantity': 40, 'daily_milk_liters': 1.5, 'ear_tag_no': 'TR2500014610', //
    'purposes': ['dairy', 'breeding'], 'vaccinated': true, 'health_report': true, 'pedigree_registered': true, 'with_offspring': true, 'pregnant': true, 'pregnancy_months': 3,
  },
  ListingKind.job: {
    'side': 'employer', 'position': 'milker', 'salary_min': 1500, 'salary_max': 2000, 'salary_period': 'daily', 'experience_years': 5, 'sheep_count': 300, 'cattle_count': 40, //
    'worker_count': 2, 'start_date': _today, 'insurance': true, 'accommodation': true, 'family_housing': true, 'meals': true, 'seasonal': true,
  },
  ListingKind.machinery: {
    'category': 'tractor', 'brand': 'New Holland', 'model': 'TT55', 'model_year': 2019, 'working_hours': 3200, 'horsepower': 75, 'condition': 'brand_new', 'drive_type': '4wd', //
    'capacity_label': '10 ton', 'equipment_note': 'Pulluk', 'has_cabin': true,
  },
  ListingKind.rental: {
    'category': 'combine', 'brand': 'Claas', 'model': 'Lexion', 'horsepower': 320, 'min_days': 3, 'deposit_amount': 25000, 'capacity_label': '11 m', 'equipment_note': 'Mısır tablası', 'with_operator': true, 'fuel_included': true, //
  },
  ListingKind.feed: {
    'feed_type': 'alfalfa', 'unit': 'bale', 'package_weight_kg': 22.5, 'protein_pct': 18.5, 'stock_quantity': 1200, 'min_order_quantity': 50, 'harvest_year': 2026, //
    'delivery_included': true, 'wholesale': true, 'organic': true, 'certified': true,
  },
  ListingKind.vet: {'listing_type': 'service', 'provider_type': 'clinic', 'clinic_name': 'Oltu Klinik', 'experience_years': 8, 'service_radius_km': 60, 'services': ['vaccination', 'surgery'], 'emergency_247': true},
  ListingKind.transport: {
    'transport_type': 'produce', 'vehicle_type': 'semi', 'capacity_tons': 22.5, 'origin_province_id': 46, 'destination_province_id': 6, 'available_from': _today, //
    'has_ramp': true, 'has_ventilation': true, 'has_permit': true, 'is_return_trip': true,
  },
  ListingKind.other: {},
};

/// Fiyat birimi listesinden seçilen satır ve sunucuya giden karşılığı.
const _units = {
  ListingKind.animal: ('/ baş', 'per_head'),
  ListingKind.rental: ('/ hafta', 'per_week'),
  ListingKind.vet: ('/ uygulama', 'per_service'),
  ListingKind.transport: ('Toplam', 'total'),
  ListingKind.other: ('/ kg', 'per_kg'),
};

/// [value] değerini alana kullanıcı gibi girer.
Future<void> _enter(WidgetTester t, ListingField f, Object value) async {
  final label = f.required || f.input == FieldInput.many ? f.label : '${f.label} (isteğe bağlı)';
  switch (f.input) {
    case FieldInput.text || FieldInput.suggest:
      await t.enterText(field(label), '$value');
    case FieldInput.number:
      await t.enterText(field(label), '$value'.replaceAll('.', ','));
    case FieldInput.age:
      await tap(t, inField(label, find.text('Ay')));
      await t.enterText(field(label), '$value');
    case FieldInput.choice when f.options.length <= 3:
      await tap(t, inField(label, find.text(f.options[value]!)));
    case FieldInput.choice:
      await choose(t, label, f.options[value]!);
    case FieldInput.many:
      for (final v in value as List<String>) {
        await tap(t, inField(label, find.text(f.options[v]!)));
      }
    case FieldInput.flag:
      await tap(t, find.widgetWithText(ChoicePill, f.label));
    case FieldInput.date:
      await tap(t, inField(label, find.byType(InputDecorator)));
      await press(t, 'Tamam');
    case FieldInput.province:
      final name = TurkeyProvinces.nameOf(value as int)!;
      await tap(t, inField(label, find.byType(InputDecorator)));
      await t.enterText(find.widgetWithText(TextField, 'İl ara'), name);
      await settle(t);
      await tap(t, find.text(name).last);
  }
  await t.pump();
}

void main() {
  group('yeni ilan', () {
    for (final kind in listingForms.keys) {
      testWidgets(kind.label, (t) async {
        final form = listingForms[kind]!;
        final values = _values[kind]!;
        final app = await openApp(t, '/ilan-ver');
        await tap(t, find.widgetWithText(CategoryTile, form.label));
        await t.enterText(field('İlan başlığı'), ' Deneme ilanı başlığı ');
        await t.enterText(field('Açıklama'), 'Açıklama metni\nikinci satır');
        for (final f in form.fields) {
          if (values[f.key] case final value?) await _enter(t, f, value);
        }
        if (form.price case final price?) {
          await t.enterText(field(price), '1.250,50');
          await t.pump();
          if (_units[kind] case (final unit, _)) {
            await tap(t, inField(price, find.byWidgetPredicate((w) => w is DropdownButton)));
            await tap(t, find.text(unit).last);
          }
          await press(t, 'Pazarlık payı var');
        }
        await press(t, 'Acil');
        await press(t, 'Devam Et');
        await press(t, 'Devam Et');
        await press(t, 'İlanı Yayınla');

        final body = {...app.server.bodies['create']! as Map<String, dynamic>};
        expect(body.remove('client_id'), matches(RegExp(r'^[0-9a-f-]{36}$')), reason: 'yeniden denemede ikinci ilan açılmasın');
        expect(body, {
          'kind': kind.dbValue,
          'title': 'Deneme ilanı başlığı',
          'description': 'Açıklama metni\nikinci satır',
          'price': kind == ListingKind.job ? null : 1250.5,
          'price_unit': _units[kind]?.$2 ?? {ListingKind.job: 'per_month', ListingKind.feed: 'per_bale'}[kind] ?? 'total',
          'negotiable': kind != ListingKind.job,
          'is_urgent': true,
          'province_id': 46,
          'district_id': 612,
          'lat': 37.58,
          'lng': 36.93,
          'details': {
            for (final f in form.fields) f.key: values[f.key],
            if (kind == ListingKind.rental) 'rental_period': 'weekly',
          },
          'photos': <Object>[],
        });
        expect(app.browser.url, '/ilan/ilan-${kind.dbValue}');
        expect(toast('İlanın yayında.'), findsOneWidget);
      });
    }

    testWidgets('başlıksız ilan ilk adımda durur', (t) async {
      await openApp(t, '/ilan-ver');
      await press(t, 'Devam Et');
      expect(find.text('İlan tipi'), findsOneWidget, reason: 'ilk adımda kalınmalı');
    });

    testWidgets('hatalı alan uyarılır ve sonraki adıma geçilmez', (t) async {
      await openApp(t, '/ilan-ver?tur=job');
      await t.enterText(field('İlan başlığı'), 'Çoban aranıyor');
      await t.enterText(field('Ücret (en az) (isteğe bağlı)'), '45.000');
      await t.enterText(field('Ücret (en çok) (isteğe bağlı)'), '38.000');
      await press(t, 'Devam Et');
      expect(find.text('En az ücretten küçük olamaz'), findsOneWidget);
      expect(toast('Kırmızı işaretli alanları düzelt.'), findsOneWidget);
      await press(t, 'Tarım Makinesi');
      await press(t, 'Devam Et');
      expect(find.text('Seçim yap'), findsOneWidget, reason: 'makine türü zorunlu');
    });

    testWidgets('koşulu kalkan alanın değeri gönderilmez', (t) async {
      final app = await openApp(t, '/ilan-ver');
      await t.enterText(field('İlan başlığı'), 'Satılık tosun');
      await tap(t, find.widgetWithText(ChoicePill, 'Gebe'));
      await t.enterText(field('Kaç aylık gebe (isteğe bağlı)'), '5');
      await tap(t, inField('Cinsiyet (isteğe bağlı)', find.text('Erkek')));
      expect(find.text('Kaç aylık gebe (isteğe bağlı)'), findsNothing);
      for (final step in ['Devam Et', 'Devam Et', 'İlanı Yayınla']) {
        await press(t, step);
      }
      final details = (app.server.bodies['create']! as Map)['details'] as Map;
      expect([details['gender'], details['pregnant'], details['pregnancy_months']], ['male', null, null]);
    });

    testWidgets('sunucu reddedince form durur, ikinci denemede aynı kimlik gider', (t) async {
      final app = await openApp(t, '/ilan-ver');
      await t.enterText(field('İlan başlığı'), 'Satılık tosun');
      await press(t, 'Devam Et');
      await press(t, 'Devam Et');
      app.server.failure = const RateLimitFailure(message: 'Bugün en fazla 10 ilan verebilirsin.');
      await press(t, 'İlanı Yayınla');
      expect(toast('Bugün en fazla 10 ilan verebilirsin.'), findsOneWidget);
      final first = (app.server.bodies['create']! as Map)['client_id'];
      app.server.failure = null;
      await press(t, 'İlanı Yayınla');
      expect((app.server.bodies['create']! as Map)['client_id'], first);
      expect(app.browser.url, '/ilan/ilan-animal');
    });
  });

  group('düzenleme', () {
    /// İlanı açıp hiçbir şeye dokunmadan kaydeder; gönderilen gövdeyi döndürür.
    Future<Map<String, dynamic>> resave(WidgetTester t, String slug, {FakeServer? server}) async {
      final app = await openApp(t, '/ilan-ver?duzenle=$slug', server: server);
      for (final step in ['Devam Et', 'Devam Et', 'Değişiklikleri Kaydet']) {
        await press(t, step);
      }
      return app.server.bodies['update']! as Map<String, dynamic>;
    }

    for (final kind in ListingKind.values) {
      testWidgets('${kind.label}: dokunulmayan bilgi aynı kalır', (t) async {
        final body = await resave(t, 'benim-${kind.dbValue}');
        final before = veri.detail(kind, mine: true);
        final l = before.listing;
        expect({...body}..remove('details'), {
          'title': l.title, 'description': before.description, 'price': kind == ListingKind.job ? null : l.price, 'price_unit': l.priceUnit.dbValue, 'negotiable': kind != ListingKind.job, //
          'is_urgent': true, 'province_id': 46, 'district_id': 612, 'photos': [for (final p in before.photos) {'path': p.path, 'width': p.width, 'height': p.height}],
        }, reason: 'konum değişmediyse işaretin yeri hiç gönderilmez');
        // İşaretlenmemiş seçenek sunucuda boş da olabilir, "hayır" da.
        Object? plain(Object? v) => v == false ? null : v;
        final sent = body['details'] as Map<String, Object?>;
        expect({for (final key in sent.keys) key: plain(sent[key])}, {for (final key in sent.keys) key: plain(l.specs.values[key])});
      });
    }

    testWidgets('yemde fiyat birimi satış biriminden farklıysa değişmez', (t) async {
      // Excel ile yüklenen ilanda satış birimi "ton", fiyat birimi "kg" olabilir.
      final server = FakeServer()
        ..details['benim-feed'] = ListingDetail(
          listing: Listing(id: 'feed', slug: 'benim-feed', kind: ListingKind.feed, title: 'Süt yemi', createdAt: veri.now, price: 14.5, priceUnit: PriceUnit.perKg, place: veri.kahramanmaras, specs: const ListingSpecs(ListingKind.feed, {'feed_type': 'dairy_feed', 'unit': 'ton'})),
          canEdit: true,
        );
      expect((await resave(t, 'benim-feed', server: server))['price_unit'], 'per_kg');
    });
  });
}

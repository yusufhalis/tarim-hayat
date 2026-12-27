// Pazar süzgeçleri: ekrandan seçilen her süzgeç adrese yazılır ve sunucuya gider;
// aynı adres yeniden açılınca (yenileme, paylaşılan bağlantı) aynı arama yapılır.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tarimhayat_web/widgets/listing_results.dart';

import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

Map<String, String> _address(App app) => Uri.parse(app.browser.url).queryParameters;

/// [title] sürgüsünün alt ucunu [low]., üst ucunu [high]. durağa çeker.
Future<void> _slide(WidgetTester t, String title, {int? low, int? high}) async {
  final slider = find.descendant(of: find.widgetWithText(FilterGroup, title), matching: find.byType(RangeSlider));
  await t.ensureVisible(slider);
  await t.pump();
  final last = t.widget<RangeSlider>(slider).divisions!;
  final box = t.getRect(slider);
  // Sürgünün çizgisi iki yandan 24 piksel içeridedir.
  Offset at(int stop) => Offset(box.left + 24 + (box.width - 48) * stop / last, box.center.dy);
  for (final (from, to) in [if (low != null) (0, low), if (high != null) (last, high)]) {
    await t.dragFrom(at(from), at(to) - at(from));
    await settle(t);
  }
}

Future<void> _pickPlace(WidgetTester t, String province, String district) async {
  await t.enterText(find.widgetWithText(TextField, 'İl ara'), province);
  await settle(t);
  await tap(t, find.text(province).last);
  await press(t, district);
}

/// Süzgeçleri [pick] ile seçer; adresi, aramayı, yeniden açılışı ve temizlemeyi dener.
void _market(String path, Future<void> Function(WidgetTester t) pick, {Size size = desktop, required Map<String, Object?> filters, required Map<String, String> address, List<String> shows = const []}) {
  testWidgets('$path, ${size.width.round()} px', (t) async {
    final app = await openApp(t, path, size: size);
    await pick(t);
    final sent = app.server.searches.last;
    expect(sent.filters, filters);
    expect(_address(app), address);

    final again = await openApp(t, app.browser.url, size: size);
    expect(again.server.searches.last, sent);
    for (final text in shows) {
      expect(find.text(text), findsWidgets);
    }

    final none = await openApp(t, app.browser.url, server: FakeServer(empty: true), size: size);
    await press(t, 'Filtreleri Temizle');
    expect({..._address(none)}..remove('sekme'), isEmpty);
  });
}

void main() {
  _market(
    '/ilanlar/hayvan',
    (t) async {
      await _slide(t, 'Fiyat aralığı', low: 20, high: 40);
      await _slide(t, 'Yaş', low: 4, high: 8);
      await _slide(t, 'Canlı ağırlık', low: 12);
      await press(t, 'Tüm Türkiye');
      await _pickPlace(t, 'Kahramanmaraş', 'Onikişubat');
    },
    filters: {'province_id': 46, 'district_id': 462, 'min_price': 100000, 'max_price': 200000, 'min_age_months': 6, 'max_age_months': 24, 'min_weight_kg': 200},
    address: {'min': '100000', 'max': '200000', 'yas_min': '6', 'yas_max': '24', 'kilo_min': '200', 'il': '46', 'ilce': '462'},
    shows: ['100.000 TL – 200.000 TL', '6 ay – 2 yaş', '200 kg ve üstü', 'Kahramanmaraş / Onikişubat'],
  );
  _market(
    '/ilanlar/hayvan?q=simental',
    size: phone,
    (t) async {
      await press(t, 'Filtrele');
      await _slide(t, 'Yaş', low: 11);
      expect(find.text('5 yaş ve üstü'), findsOneWidget);
      await _slide(t, 'Canlı ağırlık', high: 0);
      expect(find.text('10 kg ve altı'), findsOneWidget);
      await press(t, '1.284 İlanı Göster');
      // Hayvana özel süzgeç seçilince öbür pazarlar aranmaz.
      expect(find.text('Bütün pazarlarda aranıyor.'), findsNothing);
    },
    filters: {'min_age_months': 60, 'max_weight_kg': 10},
    address: {'q': 'simental', 'yas_min': '60', 'kilo_max': '10'},
  );
  _market(
    '/makine-pazari',
    (t) async {
      await press(t, 'Filtrele');
      await t.enterText(field('En eski model yılı (isteğe bağlı)'), '15');
      await t.enterText(field('En çok çalışma saati (isteğe bağlı)'), '3.000');
      await press(t, 'Uygula');
      expect(find.text('En az 1950 yaz'), findsOneWidget);
      await t.enterText(field('En eski model yılı (isteğe bağlı)'), '2015');
      await choose(t, 'Marka', 'New Holland');
      await press(t, 'Uygula');
    },
    filters: {'brands': ['New Holland'], 'min_year': 2015, 'max_hours': 3000},
    address: {'marka': 'New Holland', 'yil': '2015', 'saat': '3000'},
    shows: ['2015 ve sonrası', 'En çok 3.000 saat'],
  );
  _market(
    '/kiralama',
    size: phone,
    (t) async {
      await press(t, 'Operatörlü');
      await press(t, 'Filtrele');
      await choose(t, 'Kiralama dönemi', 'Haftalık');
      await press(t, 'Uygula');
    },
    filters: {'rental_period': 'weekly', 'with_operator': true},
    address: {'donem': 'haftalik', 'operatorlu': '1'},
    shows: ['Haftalık'],
  );
  _market(
    '/yem-ve-urunler',
    (t) async {
      await press(t, 'Toptan');
      await press(t, 'Filtrele');
      await choose(t, 'Ürün', 'Mısır Silajı');
      await t.enterText(field('En az protein (isteğe bağlı)'), '8');
      await press(t, 'Uygula');
    },
    filters: {'feed_groups': ['feed'], 'feed_types': ['corn_silage'], 'min_protein': 8, 'wholesale': true},
    address: {'toptan': '1', 'urun': 'misir-silaji', 'protein': '8'},
    shows: ['Mısır Silajı', 'En az %8 protein'],
  );
  _market(
    '/coban-ilanlari',
    (t) async {
      await press(t, 'Filtrele');
      await choose(t, 'Pozisyon', 'Çiftlik İşçisi');
      await t.enterText(field('En az aylık maaş (isteğe bağlı)'), '30.000');
      await press(t, 'Uygula');
    },
    filters: {'side': 'employer', 'positions': ['farm_worker'], 'min_salary': 30000},
    address: {'pozisyon': 'ciftlik-iscisi', 'maas': '30000'},
    shows: ['Çiftlik İşçisi', 'En az 30.000 TL maaş'],
  );
  _market(
    '/veteriner-hizmetleri',
    size: phone,
    (t) async {
      await press(t, 'Klinikler');
      await press(t, 'Tüm Türkiye');
      await _pickPlace(t, 'Adana', 'Dulkadiroğlu');
    },
    filters: {'province_id': 1, 'district_id': 11, 'vet_listing_type': 'provider', 'provider_type': 'clinic'},
    address: {'sekme': 'klinik', 'il': '1', 'ilce': '11'},
    shows: ['Adana / Dulkadiroğlu'],
  );
  _market(
    '/nakliye-agi',
    (t) async {
      await press(t, 'Çift Katlı Tır');
      await press(t, 'Nakil belgesi olanlar');
    },
    filters: {'transport_type': 'livestock', 'vehicle_types': ['double_deck'], 'has_permit': true},
    address: {'arac': 'cift-katli-tir', 'belgeli': '1'},
  );

  testWidgets('sekme değişince yalnızca eski sekmede anlamlı süzgeçler kalkar', (t) async {
    for (final (from, tab, address, filters) in <(String, String, Map<String, String>, Map<String, Object?>)>[
      ('/makine-pazari?marka=Claas&yil=2015&saat=3000', 'Kiralık', {'sekme': 'kiralik', 'marka': 'Claas'}, {'brands': ['Claas']}),
      ('/makine-pazari?yil=2015&saat=3000', 'Tüm İlanlar', {'sekme': 'tum', 'yil': '2015'}, {'min_year': 2015}),
      ('/kiralama?donem=haftalik&operatorlu=1', 'Satılık', {'sekme': 'satilik'}, {}),
      ('/yem-ve-urunler?urun=arpa&protein=15', 'Tarımsal Ürün', {'sekme': 'urun', 'urun': 'arpa', 'protein': '15'}, {'feed_groups': ['crop'], 'feed_types': ['barley'], 'min_protein': 15}),
      ('/yem-ve-urunler?urun=yonca&protein=15&toptan=1', 'Diğer', {'sekme': 'diger', 'toptan': '1'}, {'feed_groups': ['other'], 'wholesale': true}),
      ('/coban-ilanlari?pozisyon=coban&maas=30000&sigorta=1', 'İş Arayan', {'sekme': 'arayan', 'pozisyon': 'coban'}, {'side': 'seeker', 'positions': ['shepherd']}),
      ('/nakliye-agi?arac=tir&belgeli=1', 'Ürün Nakli', {'sekme': 'urun', 'arac': 'tir'}, {'transport_type': 'produce', 'vehicle_types': ['semi']}),
    ]) {
      final app = await openApp(t, from);
      await press(t, tab);
      expect(_address(app), address);
      expect(app.server.searches.last.filters, filters);
    }
  });

  testWidgets('adresteki anlamsız ya da o sekmeye ait olmayan değer yok sayılır', (t) async {
    for (final (path, filters) in <(String, Map<String, Object?>)>[
      ('/ilanlar/hayvan?ilce=461&yas_min=abc&yas_max=9999&kilo_min=-5&kilo_max=NaN&min=x', {}),
      ('/ilanlar/hayvan?il=46&ilce=31', {'province_id': 46}),
      ('/ilanlar/hayvan?il=99&ilce=461', {}),
      ('/makine-pazari?yil=15&saat=-1&donem=haftalik&operatorlu=1', {}),
      ('/kiralama?sekme=yok&donem=yillik&saat=3000&yil=2015', {}),
      ('/yem-ve-urunler?sekme=yok&urun=altin&protein=300', {'feed_groups': ['feed']}),
      ('/yem-ve-urunler?sekme=diger&urun=yonca&protein=15', {'feed_groups': ['other']}),
      ('/coban-ilanlari?pozisyon=kral&maas=cok&deneyim=1', {'side': 'employer'}),
      ('/veteriner-hizmetleri?sekme=yok', {'vet_listing_type': 'provider', 'provider_type': 'vet'}),
      ('/veteriner-hizmetleri?sekme=hizmet', {'vet_listing_type': 'service'}),
      ('/nakliye-agi?sekme=urun&arac=ucak&belgeli=1', {'transport_type': 'produce'}),
    ]) {
      final app = await openApp(t, path);
      expect(app.server.searches.last.filters, filters, reason: path);
    }
  });

  testWidgets('il değişince ya da kalkınca ilçe de değişir', (t) async {
    final animals = await openApp(t, '/ilanlar/hayvan?il=46&ilce=462');
    await press(t, 'Kahramanmaraş / Onikişubat');
    await _pickPlace(t, 'Adana', 'Tüm Adana');
    expect(_address(animals), {'il': '1'});
    await press(t, '#Konum seçimini kaldır');
    expect(_address(animals), isEmpty);

    final feeds = await openApp(t, '/yem-ve-urunler?il=46&ilce=462');
    await press(t, 'Kahramanmaraş / Onikişubat');
    expect(_address(feeds), isEmpty);
  });

  testWidgets('kayıtlı arama süzgeçleri ve adresi birlikte saklar', (t) async {
    final app = await openApp(t, '/yem-ve-urunler?il=46&ilce=462&urun=yonca&protein=15&sayfa=2');
    await press(t, '#Aramayı kaydet, yeni ilan gelince haber ver');
    await press(t, 'Kaydet');
    final saved = app.server.bodies['saveSearch']! as Map;
    expect(saved['name'], 'Yonca ilanları');
    expect((saved['query'] as ListingQuery).filters, {'province_id': 46, 'district_id': 462, 'feed_groups': ['feed'], 'feed_types': ['alfalfa'], 'min_protein': 15});
    expect(saved['route'], '/yem-ve-urunler?il=46&ilce=462&urun=yonca&protein=15');
  });

  testWidgets('ana sayfa seçili konuma en yakın ilanla başlar', (t) async {
    final app = await openApp(t, '/ana-sayfa', prefs: {'th_konum': '{"il":46,"ilce":462,"ad":"Onikişubat","lat":37.6,"lng":36.8}'});
    final query = app.server.searches.last;
    expect(query.sort, ListingSort.nearest);
    expect(query.filters, {'province_id': 46, 'lat': 37.6, 'lng': 36.8});
  });

  testWidgets('karşılaştırma listesi yenilemede durur, silinen ilan yer tutmaz', (t) async {
    const id = '11111111-1111-4111-8111-111111111111';
    const deleted = '22222222-2222-4222-8222-222222222222';
    Future<List<String>?> saved() async => (await SharedPreferences.getInstance()).getStringList('th_karsilastir');
    final listing = veri.listing(ListingKind.animal, id: id);
    veri.listings.add(listing);
    addTearDown(() => veri.listings.remove(listing));

    await openApp(t, '/ilan/duve', server: FakeServer()..details['duve'] = ListingDetail(listing: listing));
    await press(t, 'Karşılaştır');
    expect(await saved(), [id]);

    // Bağlantı yokken silinip silinmediği bilinmez: liste olduğu gibi kalır.
    await openApp(t, '/ilanlar/hayvan', server: FakeServer(failure: const NetworkFailure()), prefs: {'th_karsilastir': [id, deleted, 'bozuk']});
    expect(find.text('Karşılaştır (2)'), findsOneWidget);

    await openApp(t, '/ilanlar/hayvan', prefs: {'th_karsilastir': [id, deleted, 'bozuk']});
    expect(find.text('Karşılaştır (1)'), findsOneWidget);
    expect(await saved(), [id]);
  });
}

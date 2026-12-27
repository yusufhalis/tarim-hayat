// Makine, yem ve nakliye pazarları ile üye sayfası: süzgeçler, güzergâh, talepler ve değerlendirme.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/kit/kit.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

/// 'Filtrele' sayfasındaki sayı kutusu.
Finder _number(String title) =>
    find.descendant(of: find.widgetWithText(FilterGroup, title), matching: find.byType(EditableText));

/// Alttan açılan sayfadaki düğme.
Finder _inSheet(String label) => find.descendant(of: find.byType(AppSheet), matching: find.text(label));

/// Süren acil çağrı yok.
const _noCall = (mine: null, incoming: <VetEmergency>[]);

void main() {
  testWidgets('sekme değişince yalnızca eski sekmede anlamlı süzgeçler kalkar', (t) async {
    for (final (from, tab, filters) in <(String, String, Map<String, Object?>)>[
      (
        '/makine-pazari?marka=Claas&yil=2015&saat=3000',
        'Kiralık',
        {
          'brands': ['Claas'],
        },
      ),
      ('/makine-pazari?yil=2015&saat=3000', 'Tüm İlanlar', {'min_year': 2015}),
      ('/kiralama?donem=haftalik&operatorlu=1', 'Satılık', {}),
      (
        '/yem-ve-urunler?urun=arpa&protein=15',
        'Tarımsal Ürün',
        {
          'feed_groups': ['crop'],
          'feed_types': ['barley'],
          'min_protein': 15,
        },
      ),
      (
        '/yem-ve-urunler?urun=yonca&protein=15&toptan=1',
        'Diğer',
        {
          'feed_groups': ['other'],
          'wholesale': true,
        },
      ),
      (
        '/nakliye-agi?arac=tir&belgeli=1',
        'Ürün Nakli',
        {
          'transport_type': 'produce',
          'vehicle_types': ['semi'],
        },
      ),
    ]) {
      final app = await openApp(t, from);
      await press(t, tab);
      expect(app.server.searches.last.filters, filters, reason: '$from → $tab');
    }
  });

  testWidgets('adresteki anlamsız ya da o sekmeye ait olmayan değer yok sayılır', (t) async {
    for (final (path, filters) in <(String, Map<String, Object?>)>[
      ('/makine-pazari?yil=15&saat=-1&donem=haftalik&operatorlu=1', {}),
      ('/kiralama?sekme=yok&donem=yillik&saat=3000&yil=2015', {}),
      (
        '/yem-ve-urunler?sekme=yok&urun=altin&protein=300',
        {
          'feed_groups': ['feed'],
        },
      ),
      (
        '/yem-ve-urunler?sekme=diger&urun=yonca&protein=15',
        {
          'feed_groups': ['other'],
        },
      ),
      ('/nakliye-agi?sekme=urun&arac=ucak&belgeli=1&nereden=99', {'transport_type': 'produce'}),
    ]) {
      final app = await openApp(t, path);
      expect(app.server.searches.last.filters, filters, reason: path);
    }
  });

  testWidgets('hayvan pazarında yazılan kelime hayvanlarda, genel aramadan gelen kelime her pazarda aranır', (t) async {
    var app = await openApp(t, '/ilanlar');
    void asked(String? text, List<ListingKind> kinds) {
      expect(app.server.searches.last.text, text);
      expect(app.server.searches.last.kinds, kinds, reason: '$text');
    }

    Future<void> type(String word) async {
      await t.enterText(find.byType(EditableText).last, word);
      await settle(t);
    }

    await type('simental');
    asked('simental', [ListingKind.animal]);
    await press(t, '#Aramayı kaydet');
    await press(t, 'Kaydet');
    expect((app.server.bodies['saveSearch']! as Map)['route'], '/ilanlar/hayvan?q=simental&tur=animal');

    // "Temizle" kelimeyi bırakır; aramayı bütün pazarlara da yaymaz.
    await press(t, 'Filtrele');
    await press(t, 'Dişi');
    // Sonuç listesinin üstünde de bir "Temizle" var; penceredeki sondakidir.
    await tap(t, find.text('Temizle').last);
    asked('simental', [ListingKind.animal]);
    expect(app.server.searches.last.filters, isEmpty);
    await app.back();
    await type('');
    asked(null, [ListingKind.animal]);

    app = await openApp(t, '/ilanlar/hayvan?q=saman');
    asked('saman', []);
    await type('traktör');
    asked('traktör', []);
    await press(t, 'Yalnızca hayvanlar');
    asked('traktör', [ListingKind.animal]);
  });

  testWidgets('aramadaki "Filtrele", pazarı bulunan ilanların sekmesiyle açar', (t) async {
    for (final (market, kind, specs, address) in <(String, ListingKind, Map<String, Object?>, String)>[
      (
        'Yem ve ürün',
        ListingKind.feed,
        {
          'feed_groups': ['feed', 'crop'],
        },
        '/yem-ve-urunler?q=saman',
      ),
      (
        'Yem ve ürün',
        ListingKind.feed,
        {
          'feed_groups': ['other', 'crop'],
        },
        '/yem-ve-urunler?q=saman&sekme=urun',
      ),
      ('Yem ve ürün', ListingKind.other, {}, '/yem-ve-urunler?q=saman&sekme=diger'),
      ('Çoban', ListingKind.job, {'side': 'seeker'}, '/coban-ilanlari?q=saman&sekme=arayan'),
      (
        'Veteriner',
        ListingKind.vet,
        {'listing_type': 'provider', 'provider_type': 'clinic'},
        '/veteriner-hizmetleri?q=saman&sekme=klinik',
      ),
      ('Nakliye', ListingKind.transport, {'transport_type': 'produce'}, '/nakliye-agi?q=saman&sekme=urun'),
      ('Hayvan', ListingKind.animal, {}, '/ilanlar/hayvan?q=saman&tur=animal'),
    ]) {
      final app = await openApp(t, '/ara', server: FakeServer()..answers['emergencies'] = _noCall);
      app.server.answers['search'] = ListingPage(items: [veri.listing(kind, specs: specs)], total: 3);
      await t.enterText(find.byType(EditableText).last, 'saman');
      await settle(t);
      await press(t, market);
      await press(t, 'Filtrele');
      expect(app.location, address);
    }
  });

  testWidgets('randevu penceresindeki "Hekime Yaz" gönderilemeyince nedeni pencerenin üstünde görünür', (t) async {
    final app = await openApp(t, '/veteriner-hizmetleri', server: FakeServer()..answers['emergencies'] = _noCall);
    app.server.answers['vetSlots'] = (date: veri.day(1), slots: const <VetSlot>[]);
    await press(t, 'Randevu Al');
    app.server.refusals['start'] = const NetworkFailure();
    await press(t, 'Hekime Yaz');
    expect(find.byType(AppSheet), findsOne);
    expect(find.descendant(of: find.byType(BottomSheet), matching: toast(const NetworkFailure().message)), findsOne);
    app.server.refusals.clear();
    await press(t, 'Hekime Yaz');
    expect(find.byType(AppSheet), findsNothing);
    expect(app.location, '/sohbet/c1');
  });

  testWidgets('harita uygulaması olmayan telefonda konum tarayıcıda açılır', (t) async {
    final app = await openApp(t, '/ilan/ilan-animal');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (
      m,
    ) async {
      final url = '${(m.arguments as Map)['url']}';
      if (url.startsWith('geo:')) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
      app.log.add(url);
      return true;
    });
    await press(t, 'Haritada Aç');
    expect(app.log.single, startsWith('https://www.google.com/maps/'));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('makine süzgeçleri sunucuya gider; sayıyı yazıp hemen kapatınca da kaybolmaz', (t) async {
    final app = await openApp(t, '/makine-pazari');
    await press(t, 'Traktör');
    await press(t, 'Filtrele');
    await press(t, 'Tüm markalar');
    await press(t, 'Massey Ferguson');
    await press(t, 'Onaylı satıcı');
    await t.enterText(_number('En az fiyat'), '250.000');
    await t.enterText(_number('En eski model yılı'), '2015');
    await settle(t);
    await t.enterText(_number('En çok çalışma saati'), '3.000');
    await t.tap(_inSheet('1.284 İlanı Göster'));
    await settle(t);
    expect(find.byType(AppSheet), findsNothing);
    expect(app.server.searches.last.kinds, [ListingKind.machinery]);
    expect(app.server.searches.last.filters, {
      'categories': ['tractor'],
      'brands': ['Massey Ferguson'],
      'min_price': 250000,
      'min_year': 2015,
      'max_hours': 3000,
      'verified': true,
    });
    expect(find.text('Filtre (5)'), findsOne);
  });

  testWidgets('yem araması süzgeçleriyle kaydedilir; karşılaştırma ilanı açar, sipariş teklifi gider', (t) async {
    final app = await openApp(t, '/yem-ve-urunler?il=46&ilce=462');
    await press(t, 'Yonca');
    await press(t, 'Filtrele');
    await t.enterText(_number('En az protein'), '15');
    await settle(t);
    await press(t, '1.284 İlanı Göster');
    await press(t, '#Aramayı kaydet');
    await press(t, 'Kaydet');
    final saved = app.server.bodies['saveSearch']! as Map;
    expect(saved['name'], 'Yonca ilanları');
    expect(saved['route'], '/yem-ve-urunler?il=46&ilce=462&urun=yonca&protein=15');
    expect((saved['query'] as ListingQuery).filters, {
      'province_id': 46,
      'district_id': 462,
      'feed_groups': ['feed'],
      'feed_types': ['alfalfa'],
      'min_protein': 15,
    });

    await press(t, 'Kilogram fiyatı karşılaştırması');
    await press(t, '8,33 TL/kg');
    expect(app.location, '/ilan/ilan-feed');
    await app.back();

    await press(t, 'Teklif İste');
    await tap(t, _inSheet('Teklif İste'));
    expect(app.server.called('requestBulkOrder'), ['requestBulkOrder(feed)']);
    expect(app.location, startsWith('/sohbet/'));
    await app.back();
    expect(app.location, startsWith('/yem-ve-urunler'), reason: 'sohbetten dönünce liste görünür');
  });

  testWidgets('nakliye: tahmin, arama ve talep seçilen güzergâhı izler', (t) async {
    final app = await openApp(t, '/nakliye-agi');
    await press(t, 'Nereden');
    await press(t, 'Ankara');
    expect(app.server.called('estimateTransport'), isEmpty);
    await press(t, 'Nereye');
    await press(t, 'Adana');
    expect(app.server.called('estimateTransport'), ['estimateTransport(6, 1, livestock)']);
    expect(find.text('28.500 TL – 41.200 TL'), findsOne);

    await press(t, '#Yer değiştir');
    await press(t, 'Ürün Nakli');
    expect(app.server.called('estimateTransport').last, 'estimateTransport(1, 6, produce)');
    expect(app.server.searches.last.filters, {
      'transport_type': 'produce',
      'origin_province_id': 1,
      'destination_province_id': 6,
    });

    await press(t, 'Taşıma İste');
    await press(t, 'Tarih seç');
    await press(t, 'Tamam');
    await t.enterText(field('Yükün (isteğe bağlı)'), '12 ton buğday');
    await press(t, 'Talebi Gönder');
    expect(app.server.bodies['requestTransport'], containsPair('from', 1));
    expect(app.server.bodies['requestTransport'], containsPair('to', 6));
    expect(app.server.bodies['requestTransport'], containsPair('note', '12 ton buğday'));
  });

  testWidgets('kendi ilanında talep düğmesi çıkmaz', (t) async {
    for (final (path, kind, shows, hides) in const [
      ('/kiralama', ListingKind.rental, 'Günleri Yönet', 'Gün Seç'),
      ('/yem-ve-urunler', ListingKind.feed, 'Senin ilanın', 'Teklif İste'),
    ]) {
      final mine = veri.listing(kind, seller: veri.mehmet);
      await openApp(
        t,
        path,
        server: FakeServer()..answers['search'] = ListingPage(items: [mine], total: 1, page: 1, pageSize: 24),
      );
      expect(find.text(shows), findsOne);
      expect(find.text(hides), findsNothing);
    }
  });

  testWidgets('değerlendirme reddedilince nedeni klavye açıkken de görünür, puan ve yorum durur', (t) async {
    const refusal = 'Yalnızca yazıştığın üyeyi değerlendirebilirsin.';
    const comment = 'Hayvan anlattığı gibiydi.';
    final app = await openApp(t, '/uye/u2', size: smallPhone, textScale: 1.35);
    await press(t, 'Değerlendir');
    expect(find.text('Kötü'), findsOne, reason: 'önceki değerlendirmem iki yıldızdı');
    await press(t, '#İyi');
    await t.enterText(field('Yorumun (isteğe bağlı)'), comment);
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    app.server.refusals['review'] = const ForbiddenFailure(refusal);
    await press(t, 'Kaydet');
    expect(find.text(refusal).hitTestable(), findsOne);
    expect(find.text('İyi'), findsOne);
    expect(t.widget<EditableText>(field('Yorumun (isteğe bağlı)')).controller.text, comment);

    app.server.refusals.clear();
    app.server.calls.clear();
    await press(t, 'Kaydet');
    expect(app.server.bodies['review'], {'userId': 'u2', 'listingId': null, 'rating': 4, 'comment': comment});
    expect(toast('Değerlendirmen kaydedildi.'), findsOne);
    expect(app.server.called('reviews'), isNotEmpty, reason: 'liste yenilenir');
  });

  testWidgets('kendi sayfamda yoruma yanıt yazılır; bana mesaj, şikâyet ve değerlendirme düğmesi çıkmaz', (t) async {
    final app = await openApp(t, '/uye/me');
    expect(find.text('Profilimi Düzenle'), findsOne);
    expect(find.text('Mesaj Gönder'), findsNothing);
    expect(find.text('Değerlendir'), findsNothing);
    expect(find.byTooltip('Seçenekler'), findsNothing);
    await press(t, 'Yanıtı düzenle');
    await t.enterText(field('Yanıtın'), 'Teşekkürler, yolun açık olsun.');
    await press(t, 'Kaydet');
    expect(app.server.called('replyReview'), ['replyReview(r1, Teşekkürler, yolun açık olsun.)']);
    expect(toast('Yanıtın yayınlandı.'), findsOne);
  });

  testWidgets('engellemek önce sorulur; engel sürerken mesaj düğmesinin yerini kaldırma düğmesi alır', (t) async {
    final app = await openApp(t, '/uye/u2');
    for (final answer in ['Vazgeç', 'Engelle']) {
      await press(t, '#Seçenekler');
      await press(t, 'Engelle');
      expect(app.server.called('block'), isEmpty);
      app.server.answers['blockedUsers'] = [veri.kaan];
      await tap(t, _inSheet(answer));
    }
    expect(app.server.called('block'), ['block(u2, blocked: true)']);
    expect(find.text('Bu üyeyi engelledin'), findsOne);
    expect(find.text('Mesaj Gönder'), findsNothing);

    app.server.answers['blockedUsers'] = <SellerSummary>[];
    await press(t, 'Engeli Kaldır');
    expect(app.server.called('block').last, 'block(u2, blocked: false)');
    expect(find.text('Mesaj Gönder'), findsOne);
  });

  testWidgets('üyenin bütün ilanları sıralanır; kaydedilen arama aynı sıralamayla açılır', (t) async {
    final app = await openApp(t, '/uye/u2');
    await press(t, 'Tümünü Gör');
    await press(t, '#Sırala');
    await press(t, ListingSort.newest.labelFor(const []));
    expect(app.server.searches.last.sort, ListingSort.newest);
    expect(app.server.searches.last.filters, {'seller_id': 'u2'});
    await press(t, '#Aramayı kaydet');
    await press(t, 'Kaydet');

    final route = '${(app.server.bodies['saveSearch']! as Map)['route']}';
    final again = await openApp(t, route);
    expect(find.text('Üyenin İlanları'), findsOne);
    expect(again.server.searches.last.sort, ListingSort.newest);
  });

  testWidgets('ziyaretçi talep, mesaj, değerlendirme ve engelleme için girişe yönlendirilir', (t) async {
    for (final (path, steps) in const [
      ('/nakliye-agi', ['Taşıma İste']),
      ('/uye/u2', ['Mesaj Gönder']),
      ('/uye/u2', ['Değerlendir']),
      ('/uye/u2', ['#Seçenekler', 'Engelle']),
    ]) {
      final app = await openApp(t, path, server: FakeServer.visitor());
      for (final step in steps) {
        await press(t, step);
      }
      expect(app.location, '/giris', reason: '$path → ${steps.last}');
      await app.back();
      expect(app.location, path);
    }
  });
}

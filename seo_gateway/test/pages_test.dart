import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seo_gateway/seo_gateway.dart';
import 'package:seo_gateway/src/site_map.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'support.dart';

const _photoUrl = '$backendUrl/storage/v1/object/public/listing-photos/$sellerId/kapak.jpg';

void main() {
  late TestSite site;
  setUp(() async => site = await TestSite.create());

  /// `/ilan/…` sayfası; [extra] ilanın alanlarını değiştirir.
  Future<String> listingPage([Map<String, Object?> extra = const {}]) {
    site.backend.answers['get_listing'] = (_) => listingJson(extra);
    return site.html('/ilan/simental-duve-erzurum-10001');
  }

  test('sayfa kabuğu: genel etiketler ayıklanır, uygulama ve metin yerinde kalır', () async {
    final html = await listingPage();
    expect('<title>'.allMatches(html), hasLength(1));
    expect('name="description"'.allMatches(html), hasLength(1));
    expect('property="og:title"'.allMatches(html), hasLength(1));
    expect(html, isNot(contains('Genel')));
    expect(html, contains('<meta name="theme-color" content="#0C120E">'));
    expect(html.indexOf('<div id="splash">'), lessThan(html.indexOf('<main id="seo">')));
    expect(html, contains('<script src="flutter_bootstrap.js" async></script>'));
  });

  group('ilan', () {
    test('başlık, açıklama, asıl adres, paylaşım etiketleri ve metin', () async {
      final html = await listingPage();
      expect(title(html), 'Simental düve – 128.500 TL • TarımHayat');
      expect(meta(html, 'description'), allOf(startsWith('128.500 TL • Erzurum'), contains('Aşıları tam, sakin huylu.')));
      expect(meta(html, 'robots'), startsWith('index, follow'));
      expect(canonical(html), '$siteUrl/ilan/simental-duve-erzurum-10001');
      expect(meta(html, 'og:url'), canonical(html));
      expect(meta(html, 'og:title'), title(html));
      expect((meta(html, 'og:image'), meta(html, 'og:image:width'), meta(html, 'og:image:height'), meta(html, 'og:image:alt')), (_photoUrl, '1600', '1066', 'Simental düve'));
      expect((meta(html, 'twitter:card'), meta(html, 'twitter:image')), ('summary_large_image', _photoUrl));

      final text = mainText(html);
      expect(text, contains('<h1>Simental düve</h1>'));
      expect(text, contains('<p>Aşıları tam, sakin huylu.</p>'));
      expect(text, contains('<a href="/uye/$sellerId">Ali K.</a>'));
      expect(text, contains('<a href="/ilanlar/hayvan?il=25">Erzurum</a>'));
    });

    test('JSON-LD: Product, Offer ve sayfa yolu', () async {
      final html = await listingPage();
      final product = node(html, 'Product')!;
      expect((product['name'], product['sku'], product['description']), ('Simental düve', '10001', 'Aşıları tam, sakin huylu.'));
      expect(product['image'], [_photoUrl]);
      expect(product['offers'], {
        '@type': 'Offer',
        'url': '$siteUrl/ilan/simental-duve-erzurum-10001',
        'price': '128500.00',
        'priceCurrency': 'TRY',
        'availability': 'https://schema.org/InStock',
        'priceValidUntil': '2027-02-18',
        'seller': {'@type': 'Person', 'name': 'Ali K.', 'url': '$siteUrl/uye/$sellerId'},
      });
      final trail = (node(html, 'BreadcrumbList')!['itemListElement']! as List).cast<Map<String, Object?>>();
      expect([for (final x in trail) (x['position'], x['name'], x['item'])], [
        (1, 'TarımHayat', '$siteUrl/'),
        (2, 'Hayvan Pazarı', '$siteUrl/ilanlar/hayvan'),
        (3, 'Erzurum', '$siteUrl/ilanlar/hayvan?il=25'),
        (4, 'Simental düve', '$siteUrl/ilan/simental-duve-erzurum-10001'),
      ]);
    });

    test('kullanıcının yazdığı hiçbir şey etikete dönüşmez', () async {
      const attack = '"><img src=x onerror=alert(1)></title></script><script>alert(1)</script>';
      final html = await listingPage({
        'title': 'Düve $attack',
        'description': 'Metin $attack',
        'place': {'province_id': 25, 'province_name': 'Erzurum $attack', 'district_id': null, 'district_name': null},
        'details': {'breed': attack},
        'seller': sellerJson({'display_name': 'Ali $attack', 'organization_name': attack}),
        'photos': [
          {'path': '$sellerId/a.jpg"><script>alert(1)</script>', 'width': 1, 'height': 1},
        ],
      });
      expect(html, isNot(contains('<img src=x')));
      expect(html, isNot(contains('<script>alert(1)')));
      expect(title(html), startsWith('Düve &quot;&gt;&lt;img src=x onerror=alert(1)&gt;'));
      // Yapısal veri yine çözülebilir ve metni aynen taşır.
      expect(node(html, 'Product')!['name'], 'Düve $attack');
      // Etiket sayısı saldırısız sayfadakiyle aynı kalır.
      site.now = site.now.add(const Duration(minutes: 5));
      final clean = await listingPage();
      expect('<script'.allMatches(html), hasLength('<script'.allMatches(clean).length));
      expect('<img'.allMatches(html), hasLength('<img'.allMatches(clean).length));
    });

    test('uzun açıklama başlık etiketlerinde kısalır, sayfada tam durur', () async {
      final long = 'Merada yetişmiş sağlıklı hayvan. ' * 40;
      final html = await listingPage({'description': long});
      expect(meta(html, 'description')!.length, lessThanOrEqualTo(170));
      expect(meta(html, 'description'), endsWith('…'));
      expect(mainText(html), contains(long.trim()));
    });

    test('kilo fiyatı toplam fiyat gibi gösterilmez', () async {
      final offer = node(await listingPage({'kind': 'other', 'price': 450.0, 'price_unit': 'per_kg', 'details': <String, Object>{}}), 'Product')!['offers']! as Map<String, Object?>;
      expect(offer.containsKey('price'), isFalse);
      expect(offer['priceSpecification'], {'@type': 'UnitPriceSpecification', 'price': '450.00', 'priceCurrency': 'TRY', 'unitText': 'kg', 'unitCode': 'KGM'});
    });

    test('fiyatı olmayan ilan ürün sayılmaz', () async {
      final html = await listingPage({'price': null});
      expect(title(html), 'Simental düve • TarımHayat');
      expect(node(html, 'Product'), isNull);
      expect(node(html, 'WebPage')!['name'], 'Simental düve');
    });

    test('iş ilanı: yalnızca kurumun açtığı ilan JobPosting olur', () async {
      const details = {'side': 'employer', 'salary_min': 45000.0, 'salary_period': 'monthly'};
      final job = {'kind': 'job', 'title': 'Sağımcı aranıyor', 'price': null, 'price_unit': 'per_month', 'details': details};
      final posting = node(await listingPage({...job, 'seller': sellerJson({'organization_name': 'Bereket Kooperatifi'})}), 'JobPosting')!;
      expect(posting['hiringOrganization'], {'@type': 'Organization', 'name': 'Bereket Kooperatifi', 'url': '$siteUrl/uye/$sellerId'});
      expect((posting['title'], posting['datePosted'], posting['validThrough']), ('Sağımcı aranıyor', '2026-12-20T09:00:00.000Z', '2027-02-18T09:00:00.000Z'));
      expect(((posting['jobLocation']! as Map)['address'] as Map)['addressRegion'], 'Erzurum');
      expect(((posting['baseSalary']! as Map)['value'] as Map)['minValue'], 45000.0);

      // Kişinin açtığı ilanda Google'ın zorunlu tuttuğu kurum adı yoktur.
      for (final extra in [job, {...job, 'details': {...details, 'side': 'seeker'}, 'seller': sellerJson({'organization_name': 'Bereket Kooperatifi'})}]) {
        site.now = site.now.add(const Duration(minutes: 5));
        final html = await listingPage(extra);
        expect(node(html, 'JobPosting'), isNull);
        expect(node(html, 'WebPage'), isNotNull);
      }
    });

    test('veteriner ve nakliye hizmet olarak tanımlanır', () async {
      expect(node(await listingPage({'kind': 'vet', 'details': <String, Object>{}}), 'Service')!['serviceType'], 'Veteriner hizmeti');
      site.now = site.now.add(const Duration(minutes: 5));
      expect(node(await listingPage({'kind': 'transport', 'details': <String, Object>{}}), 'Service')!['serviceType'], 'Nakliye');
    });

    test('satılmış ilan açılır ama aramaya kapanır', () async {
      final html = await listingPage({'status': 'sold'});
      expect(meta(html, 'robots'), 'noindex');
      expect(mainText(html), contains('<strong>Satıldı</strong>'));
      expect((node(html, 'Product')!['offers']! as Map)['availability'], 'https://schema.org/SoldOut');
    });

    test('fotoğrafı olmayan ilan simgeyle ve küçük kartla paylaşılır', () async {
      final html = await listingPage({'photos': <Object>[], 'cover_path': null});
      expect((meta(html, 'og:image'), meta(html, 'twitter:card')), ('$siteUrl/icons/Icon-512.png', 'summary'));
      expect(mainText(html), isNot(contains('<img')));
      expect(node(html, 'Product')!.containsKey('image'), isFalse);
    });

    test('yok ya da kaldırılmış: 404, aramaya kapalı, uygulama yine açılır', () async {
      final html = await site.html('/ilan/olmayan-ilan-99999', status: 404);
      expect((title(html), meta(html, 'robots'), canonical(html)), ('İlan bulunamadı • TarımHayat', 'noindex', null));
      expect(html, contains('flutter_bootstrap.js'));
      expect(node(html, 'Product'), isNull);
    });

    test('hiçbir ilana ait olamayacak adres sunucuya sorulmaz', () async {
      for (final ref in ['%3Cscript%3E', 'a%2Fb', 'a%20b', 'simental-duve', 'x' * 5000]) {
        await site.html('/ilan/$ref', status: 404);
      }
      expect(site.backend.calls, isEmpty);
    });
  });

  group('üye', () {
    Future<String> memberPage({Map<String, Object?> extra = const {}, List<Object>? listings}) {
      site.backend.answers['get_public_profile'] = (_) => sellerJson({
            'bio': 'Süt sığırcılığı yapıyorum.',
            'place': {'province_id': 25, 'province_name': 'Erzurum', 'district_id': null, 'district_name': null},
            ...extra,
          });
      site.backend.answers['seller_listings'] = (_) => FakeBackend.page(listings ?? [listingJson()]);
      return site.html('/uye/$sellerId');
    }

    test('adı, bilgileri ve yayındaki ilanları', () async {
      final html = await memberPage(extra: {'avatar_path': '$sellerId/yuz.jpg'});
      expect(title(html), 'Ali K. • TarımHayat');
      expect(meta(html, 'description'), allOf(contains('Erzurum'), contains('1 ilan yayında'), contains('Süt sığırcılığı')));
      expect(canonical(html), '$siteUrl/uye/$sellerId');
      expect(meta(html, 'robots'), startsWith('index'));
      expect(meta(html, 'og:image'), '$backendUrl/storage/v1/object/public/avatars/$sellerId/yuz.jpg');
      expect(mainText(html), contains('<a href="/ilan/simental-duve-erzurum-10001">Simental düve</a>'));
      expect(node(html, 'ProfilePage')!['mainEntity'], containsPair('@type', 'Person'));
    });

    test('kurum hesabında kişi, kurumun üyesi olarak yazılır', () async {
      final person = node(await memberPage(extra: {'organization_name': 'Bereket Kooperatifi'}), 'ProfilePage')!['mainEntity']! as Map<String, Object?>;
      expect(person['name'], 'Ali K.');
      expect(person['memberOf'], {'@type': 'Organization', 'name': 'Bereket Kooperatifi'});
    });

    test('yayında ilanı olmayan üye aramaya kapalıdır', () async => expect(meta(await memberPage(listings: const []), 'robots'), 'noindex'));

    test('yok: 404; bozuk kimlik sunucuya sorulmaz', () async {
      expect(title(await site.html('/uye/bozuk', status: 404)), 'Üye bulunamadı • TarımHayat');
      expect(site.backend.calls, isEmpty);
      await site.html('/uye/$sellerId', status: 404);
    });
  });

  group('pazar', () {
    setUp(() {
      site.backend.answers['search_listings'] = (params) => FakeBackend.page([listingJson()], total: (params['p']! as Map)['province_id'] == null ? 8 : 5);
      site.backend.answers['listing_facets'] = (_) => {
            'total': {'all': 8},
            'province': {'25': 5, '42': 2, '6': 3},
          };
    });

    test('ilk sayfanın ilanlarına ve ilanı yeterli illere bağlantı verir', () async {
      final html = await site.html('/ilanlar/hayvan');
      expect((title(html), canonical(html)), ('Hayvan Pazarı • TarımHayat', '$siteUrl/ilanlar/hayvan'));
      final text = mainText(html);
      expect(text, contains('<p>8 ilan yayında.</p>'));
      expect(text, contains('<li><a href="/ilan/simental-duve-erzurum-10001">Simental düve</a> – 128.500 TL, Erzurum</li>'));
      expect(text, contains('<li><a href="/ilanlar/hayvan?il=25">Erzurum</a> (5)</li>'));
      expect(text, contains('?il=6"'));
      expect(text, isNot(contains('?il=42"')));
      expect((site.backend.calls.firstWhere((c) => c.name == 'search_listings').params['p']! as Map)['kinds'], ['animal']);
    });

    test('süzgeç ve sayfa numarası aynı sayfayı gösterir', () async {
      final plain = await site.html('/ilanlar/hayvan');
      expect(await site.html('/ilanlar/hayvan?irk=Simental&sayfa=3'), plain);
      expect(site.backend.count('search_listings'), 1);
    });

    test('il sayfasının kendi başlığı ve adresi vardır', () async {
      final html = await site.html('/ilanlar/hayvan?il=25&sirala=ucuz');
      expect((title(html), canonical(html)), ('Erzurum Hayvan Pazarı • TarımHayat', '$siteUrl/ilanlar/hayvan?il=25'));
      expect(meta(html, 'description'), startsWith('Erzurum ilinde 5 ilan yayında.'));
    });

    test('ilanı az olan ilin asıl adresi pazarın kendisidir', () async {
      site.backend.answers['search_listings'] = (_) => FakeBackend.page([listingJson()], total: 2);
      expect(canonical(await site.html('/ilanlar/hayvan?il=42')), '$siteUrl/ilanlar/hayvan');
      site.backend.answers['search_listings'] = (_) => FakeBackend.page(const []);
      final html = await site.html('/ilanlar/hayvan?il=1');
      expect((title(html), canonical(html)), ('Hayvan Pazarı • TarımHayat', '$siteUrl/ilanlar/hayvan'));
    });
  });

  test('ana sayfa: seçme ilanlar, bütün bölümler, WebSite verisi', () async {
    site.backend.answers['home_feed'] = (_) => {
          'featured': [listingJson()],
        };
    final html = await site.html('/');
    expect((title(html), canonical(html)), (siteTitle, '$siteUrl/'));
    expect(node(html, 'WebSite')!['url'], '$siteUrl/');
    expect(mainText(html), contains('href="/ilan/simental-duve-erzurum-10001"'));
    for (final s in publicSections) {
      expect(mainText(html), contains('href="${s.path}"'));
    }
  });

  test('eğitim: kurslar ve kursun kendi sayfası', () async {
    site.backend.answers['list_courses'] = (_) => [courseJson()];
    site.backend.answers['list_webinars'] = (_) => [
          {'id': '1', 'title': 'Kışa hazırlık', 'host': 'Vet. Hekim Ayşe T.', 'starts_at': '2027-01-10T17:30:00Z', 'minutes': 60},
        ];
    site.backend.answers['get_course'] = (params) => params['p_slug'] == 'buzagi-bakimi' ? courseJson() : null;

    final list = mainText(await site.html('/egitim-danismanlik'));
    expect(list, contains('<a href="/egitim-danismanlik?kurs=buzagi-bakimi">Buzağı bakımı</a> (Başlangıç • 1 ders • 12 dakika): İlk 60 günde yapılacaklar.'));
    // Saat, sunucunun saat dilimine göre değil Türkiye saatine göre yazılır.
    expect(list, contains('10 Ocak 2027 20:30 • Kışa hazırlık • Vet. Hekim Ayşe T.'));

    final html = await site.html('/egitim-danismanlik?kurs=buzagi-bakimi');
    expect((title(html), canonical(html)), ('Buzağı bakımı • TarımHayat', '$siteUrl/egitim-danismanlik?kurs=buzagi-bakimi'));
    expect(node(html, 'Course')!['image'], '$siteUrl/assets/packages/core_ui/assets/images/vet/calf_care_01.jpg');
    expect(mainText(html), contains('<h2>Ağız sütü</h2><p>İlk iki saatte ver.</p><ul><li>Isıt</li><li>Ölç</li></ul>'));

    // Kaldırılmış kurs aramadan düşer; uygulama yerine eğitim sayfasını gösterir.
    expect(title(await site.html('/egitim-danismanlik?kurs=yok', status: 404)), 'Kurs bulunamadı • TarımHayat');
  });

  test('yardım: sorular sayfada ve FAQPage verisinde', () async {
    site.backend.answers['list_faqs'] = (_) => [
          {'id': '1', 'question': 'Ücretli mi?', 'answer': 'Hayır & hiçbir zaman.'},
        ];
    final html = await site.html('/yardim');
    expect(mainText(html), contains('<h3>Ücretli mi?</h3><p>Hayır &amp; hiçbir zaman.</p>'));
    expect(node(html, 'FAQPage')!['mainEntity'], [
      {
        '@type': 'Question',
        'name': 'Ücretli mi?',
        'acceptedAnswer': {'@type': 'Answer', 'text': 'Hayır & hiçbir zaman.'},
      },
    ]);
  });

  test('finansman ve piyasa: yalnızca sunucudaki içerik', () async {
    site.backend.answers['finance_content'] = (_) => {
          'grants': [
            {'id': '1', 'title': 'Buzağı desteği', 'body': 'Doğan her buzağı için.', 'items': ['e-Devlet başvurusu'], 'tag': null, 'icon': null, 'url': 'javascript:alert(1)'},
          ],
          'insurance': <Object>[],
        };
    final finance = mainText(await site.html('/finansman'));
    expect(finance, contains('<h3>Buzağı desteği</h3><p>Doğan her buzağı için.</p><ul><li>e-Devlet başvurusu</li></ul>'));
    expect(finance, isNot(contains('javascript:')));
    expect(finance, isNot(contains('Tarım sigortaları')));

    expect(mainText(await site.html('/piyasa-raporlari')), isNot(contains('Güncel fiyatlar')));
    site.backend.answers['market_overview'] = (_) => {
          'regions': <Object>[],
          'products': [
            {'slug': 'cig-sut', 'name': 'Çiğ süt', 'unit': '₺/lt', 'price': 24.5, 'day': '2026-12-24', 'source': 'USK', 'origin': 'manual', 'change_pct': null, 'series': <Object>[]},
          ],
          'bulletins': [
            {'id': '1', 'title': 'Yem fiyatları', 'body': 'Arpa yatay.', 'tone': 'neutral', 'published_on': '2026-12-23'},
          ],
        };
    site.now = site.now.add(const Duration(minutes: 5));
    final market = mainText(await site.html('/piyasa-raporlari'));
    expect(market, matches(RegExp(r'<li>Çiğ süt: 24,50? ₺/lt • 24 Aralık 2026 • Kaynak: USK</li>')));
    expect(market, contains('<h3>Yem fiyatları</h3><p>23 Aralık 2026</p><p>Arpa yatay.</p>'));
  });

  test('kişisel sayfalar aramaya kapalıdır ve sunucuya istek atmaz', () async {
    for (final s in siteSections.where((s) => s.isPrivate)) {
      final html = await site.html(s.path);
      expect((title(html), meta(html, 'robots')), ('${s.title} • TarımHayat', 'noindex'), reason: s.path);
    }
    expect(site.backend.calls, isEmpty);
  });

  test('sunucu ayarı yoksa genel başlık sunulur, içerik uydurulmaz', () async {
    site = await TestSite.create(withBackend: false);
    final listing = await site.html('/ilan/simental-duve-erzurum-10001');
    expect((title(listing), meta(listing, 'robots')), (siteTitle, 'noindex'));
    expect(title(await site.html('/uye/$sellerId')), siteTitle);
    expect(title(await site.html('/ilanlar/hayvan')), 'Hayvan Pazarı • TarımHayat');
    final help = await site.html('/yardim');
    expect(node(help, 'FAQPage'), isNull);
    expect(mainText(help), isNot(contains('Sık sorulan sorular')));
  });

  group('sunucu yanıt vermiyor', () {
    void expectGeneral(String html) {
      expect((title(html), canonical(html)), (siteTitle, null));
      expect(html, contains('flutter_bootstrap.js'));
    }

    test('kapalı: ilan, üye ve kurs sayfası genel başlıkla açılır, robotlar sonra yine gelir', () async {
      site.backend.isDown = true;
      for (final path in ['/ilan/simental-duve-erzurum-10001', '/uye/$sellerId', '/egitim-danismanlik?kurs=buzagi-bakimi']) {
        expectGeneral(await site.html(path, status: 503));
        expect((await site.send(path)).headers['retry-after'], '120');
      }
    });

    test('sunucunun bozuk yanıtı "ilan yok" sayılmaz ve günlüğe tek satır yazılır', () async {
      // Aradaki bir sunucunun düz metin yanıtı; `error` sözcüğü bizim hata kodlarımıza benzer.
      for (final (status, body) in [(502, '<html>\nBad Gateway\n</html>'), (500, 'error'), (429, '{"message":"rate"}'), (200, '[]')]) {
        final logs = <String>[];
        final gateway = Gateway(
          site.config,
          content: SiteContent(site.config.backend, httpClient: MockClient((request) async => http.Response(body, status, request: request))),
          log: logs.add,
        );
        addTearDown(gateway.close);
        final response = await gateway.handle(Request('GET', Uri.parse('$siteUrl/ilan/x-10001')));
        expect(response.statusCode, 503, reason: body);
        expect(logs.single, isNot(contains('\n')));
      }
    });

    test('kapalı: sabit sayfalar kendi başlığıyla, listesiz açılır', () async {
      site.backend.isDown = true;
      for (final s in publicSections) {
        final html = await site.html(s.path);
        expect((title(html), canonical(html)), (s == homeSection ? siteTitle : '${s.title} • TarımHayat', '$siteUrl${s.path}'));
        expect(mainText(html), isNot(contains('href="/ilan/')));
      }
      // İlde ilan olup olmadığı bilinmiyor; pazar sayfasının kopyası denmez.
      expect(canonical(await site.html('/ilanlar/hayvan?il=25')), isNull);
    });

    test('yavaş: süre dolunca beklemez', () async {
      site = await TestSite.create(timeout: const Duration(milliseconds: 50));
      site.backend
        ..delay = const Duration(seconds: 3)
        ..answers['get_listing'] = (_) => listingJson();
      final watch = Stopwatch()..start();
      expectGeneral(await site.html('/ilan/simental-duve-erzurum-10001', status: 503));
      expect(title(await site.html('/ilanlar/hayvan')), 'Hayvan Pazarı • TarımHayat');
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('yalnız benzer ilanlar gelmezse ilan sayfası eksiksiz sunulur', () async {
      site.backend.answers
        ..['get_listing'] = ((_) => listingJson())
        ..remove('similar_listings');
      final html = await site.html('/ilan/simental-duve-erzurum-10001');
      expect(title(html), 'Simental düve – 128.500 TL • TarımHayat');
      expect(mainText(html), isNot(contains('Benzer ilanlar')));

      // Fiyat değişince eski sayfaya dönülmez.
      site.now = site.now.add(const Duration(minutes: 2));
      site.backend.answers['get_listing'] = (_) => listingJson({'price': 99000.0});
      expect(title(await site.html('/ilan/simental-duve-erzurum-10001')), 'Simental düve – 99.000 TL • TarımHayat');
    });
  });
}

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:seo_gateway/src/site_map.dart';
import 'package:seo_gateway/src/sitemap.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  group('siteSections uygulamayla aynı', () {
    test('adresler ve başlıklar yönlendiricidekilerle eşleşir', () async {
      final router = File(p.join((await repoRoot()).path, 'apps/web/lib/app/router.dart')).readAsStringSync();
      final routes = {for (final m in RegExp(r"_page\('([^']+)', (?:'([^']*)'|null),").allMatches(router)) m[1]!: m[2]};
      expect(routes, isNotEmpty);
      // Kendi sayfa kurucusu olanlar.
      for (final path in ['/ilan/:slug', '/uye/:id', '/ana-sayfa']) {
        expect(routes.containsKey(path), isTrue, reason: path);
        routes.remove(path);
      }
      expect({for (final s in siteSections) s.path: s.title}, routes);
    });

    test('paylaşım görselleri uygulamayla gelir', () async {
      final root = (await repoRoot()).path;
      const prefix = '/assets/packages/core_ui/';
      for (final s in siteSections) {
        expect(s.image.url, startsWith(prefix));
        expect(File(p.join(root, 'packages/core_ui', s.image.url.substring(prefix.length))).existsSync(), isTrue, reason: s.image.url);
      }
    });

    test('açıklamalar arama sonucuna sığar', () {
      for (final s in publicSections) {
        expect(s.description.length, inInclusiveRange(60, 170), reason: s.path);
      }
    });
  });

  group('PageAddress', () {
    PageAddress? parse(String url) {
      final uri = Uri.parse(url);
      return PageAddress.tryParse(uri.pathSegments, uri.queryParameters);
    }

    test('içeriği değiştirmeyen parametreleri atar', () {
      expect(parse('/ilanlar/hayvan?irk=Simental&sayfa=3&utm_source=x')!.key, '/ilanlar/hayvan');
      expect(parse('/ilanlar/hayvan?il=25&sirala=ucuz')!.key, '/ilanlar/hayvan?il=25');
      expect(parse('/ilanlar/hayvan?il=025')!.key, '/ilanlar/hayvan?il=25');
      expect(parse('/egitim-danismanlik?kurs=buzagi-bakimi&x=1')!.key, '/egitim-danismanlik?kurs=buzagi-bakimi');
    });

    test('geçersiz değeri yok sayar', () {
      expect(parse('/ilanlar/hayvan?il=99')!.key, '/ilanlar/hayvan');
      expect(parse('/ilanlar/hayvan?il=<b>')!.key, '/ilanlar/hayvan');
      expect(parse('/egitim-danismanlik?kurs=<b>')!.key, '/egitim-danismanlik');
      // Nakliyede il süzgeci yok.
      expect(parse('/nakliye-agi?il=25')!.key, '/nakliye-agi');
    });

    test('ilanda yalnızca numara ya da kimlik, sunucunun aradığı gibi', () {
      for (final slug in ['simental-duve-10001', 'uydurma-10001', '10001', '0010001', 'x-10001?ref=y']) {
        expect(parse('/ilan/$slug')!.key, '/ilan/10001', reason: slug);
      }
      // Sunucu sondaki en çok 12 haneye bakar.
      expect(parse('/ilan/999000000010001')!.listing, '10001');
      expect(parse('/ilan/${sellerId.toUpperCase()}')!.listing, sellerId);
      for (final slug in ['', 'simental', 'x-1234', '10001-x', '%3Cscript%3E', 'a%2Fb']) {
        expect(parse('/ilan/$slug')!.listing, '', reason: slug);
      }
    });

    test('üye kimliğinin harf büyüklüğü fark etmez', () {
      expect(parse('/uye/${sellerId.toUpperCase()}')!.key, '/uye/$sellerId');
      expect(parse('/uye/bozuk')!.member, '');
    });

    test('pano, ana sayfa sayılır', () => expect(parse('/ana-sayfa')!.key, '/'));

    test('tanımadığı adres', () {
      for (final url in ['/yok', '/ilan', '/ilan/a/b', '/ilanlar/hayvan/x', '/assets/a.js']) {
        expect(parse(url), isNull, reason: url);
      }
    });
  });

  group('buildSitemaps', () {
    final updatedAt = DateTime.parse('2026-12-20T10:00:00+03:00');

    Future<Map<String, String>> build(List<SitemapUrl> urls, {int maxUrls = maxUrlsPerSitemap}) async {
      final request = Request('GET', Uri.parse('$siteUrl/sitemap.xml'));
      final files = await buildSitemaps(siteUrl, Stream.fromIterable(urls), maxUrls: maxUrls);
      return {for (final e in files.entries) e.key: await e.value.respond(request).readAsString()};
    }

    test('adresleri kaçışlar, değişiklik zamanını yazar', () async {
      final files = await build([(path: '/ilanlar/hayvan?il=25&x=1', updatedAt: null), (path: '/ilan/a-1', updatedAt: updatedAt)]);
      expect(files.keys, ['sitemap.xml']);
      expect(files['sitemap.xml'], contains('<url><loc>$siteUrl/ilanlar/hayvan?il=25&amp;x=1</loc></url>'));
      expect(files['sitemap.xml'], contains('<url><loc>$siteUrl/ilan/a-1</loc><lastmod>2026-12-20T07:00:00Z</lastmod></url>'));
    });

    test('sınırı aşınca dizin ve parçalar üretir', () async {
      final urls = <SitemapUrl>[for (var i = 1; i <= 5; i++) (path: '/ilan/a-$i', updatedAt: null)];
      expect((await build(urls, maxUrls: 5)).keys, ['sitemap.xml']);

      final files = await build(urls, maxUrls: 2);
      expect(files.keys, ['sitemap.xml', 'sitemap-1.xml', 'sitemap-2.xml', 'sitemap-3.xml']);
      expect(files['sitemap.xml'], contains('<sitemapindex'));
      expect(files['sitemap.xml'], contains('<loc>$siteUrl/sitemap-3.xml</loc>'));
      final locations = [for (final name in files.keys.skip(1)) ...RegExp('<loc>([^<]*)</loc>').allMatches(files[name]!).map((m) => m[1])];
      expect(locations, [for (final u in urls) '$siteUrl${u.path}']);
    });
  });

  test('robots.txt kişisel sayfaları kapatır, site haritasını gösterir', () {
    final lines = buildRobots(siteUrl).split('\n');
    const private = ['/giris', '/kayit', '/sifre-yenile', '/onay', '/mesajlar', '/profil', '/kurumsal', '/admin', '/ilan-ver', '/karsilastir'];
    expect(lines.where((l) => l.startsWith('Disallow')), unorderedEquals([for (final path in private) 'Disallow: $path']));
    expect(lines, contains('Sitemap: $siteUrl/sitemap.xml'));
  });
}

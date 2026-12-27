import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:seo_gateway/seo_gateway.dart';
import 'package:seo_gateway/src/static_files.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'support.dart';

const _listing = '/ilan/simental-duve-erzurum-10001';

void main() {
  late TestSite site;
  setUp(() async {
    site = await TestSite.create();
    site.backend.answers['get_listing'] = (_) => listingJson();
  });

  group('sayfa önbelleği', () {
    test('aynı sayfa bir dakika sunucuya yeniden sorulmaz', () async {
      await site.html(_listing);
      site.now = site.now.add(const Duration(seconds: 59));
      await site.html(_listing);
      expect(site.backend.count('get_listing'), 1);
      site.now = site.now.add(const Duration(seconds: 2));
      await site.html(_listing);
      expect(site.backend.count('get_listing'), 2);
    });

    test('aynı anda gelen istekler tek sorgu açar', () async {
      site.backend.delay = const Duration(milliseconds: 50);
      final pages = await Future.wait([for (var i = 0; i < 20; i++) site.html(_listing)]);
      expect(pages.toSet(), hasLength(1));
      expect(site.backend.count('get_listing'), 1);
    });

    test('bulunamayan ilan kısa süre hatırlanır', () async {
      site.backend.answers.remove('get_listing');
      await site.html(_listing, status: 404);
      site.backend.answers['get_listing'] = (_) => listingJson();
      await site.html(_listing, status: 404);
      site.now = site.now.add(const Duration(seconds: 16));
      await site.html(_listing);
    });

    test('uydurma adresler ne sunucuya yeniden sorulur ne de gerçek sayfaları önbellekten atar', () async {
      await site.html(_listing);
      for (var i = 0; i < 50; i++) {
        // Numarası doğru, başlığı uydurma: önbellekteki sayfadan yönlenir.
        final response = await site.send('/ilan/uydurma-$i-10001');
        expect((response.statusCode, response.headers['location']), (301, _listing));
      }
      expect(site.backend.count('get_listing'), 1);

      site.backend.answers['get_listing'] = (params) => params['p_ref'] == '10001' ? listingJson() : null;
      for (var i = 0; i < 1100; i++) {
        await site.html('/ilan/yok-${20000 + i}', status: 404);
      }
      site.backend.calls.clear();
      await site.html(_listing);
      expect(site.backend.calls, isEmpty);
    });

    test('sunucu kapanınca son sağlam sayfa bir süre daha kullanılır, sonra bırakılır', () async {
      final fresh = await site.html(_listing);
      site.backend.isDown = true;
      site.now = site.now.add(const Duration(minutes: 5));
      expect(await site.html(_listing), fresh);
      site.now = site.now.add(const Duration(minutes: 6));
      await site.html(_listing, status: 503);
      // Sunucu dönünce sayfa saniyeler içinde düzelir.
      site.backend.isDown = false;
      site.now = site.now.add(const Duration(seconds: 6));
      expect(await site.html(_listing), fresh);
    });

    test('kapalı sunucu günlüğü doldurmaz', () async {
      site.backend.isDown = true;
      for (var i = 0; i < 10; i++) {
        await site.html('/ilan/x-1000$i', status: 503);
      }
      expect(site.logs, hasLength(1));
      site.now = site.now.add(const Duration(seconds: 61));
      await site.html('/ilan/x-20000', status: 503);
      expect(site.logs, hasLength(2));
      expect(site.logs.last, contains('9 benzer hata'));
    });

    test('yanıt vermeyen sunucuya ara verilir; ziyaretçi beklemez', () async {
      site.backend.isDown = true;
      for (var i = 0; i < 40; i++) {
        await site.html('/ilan/x-${10000 + i}', status: 503);
      }
      expect(site.backend.calls.length, 5);
    });
  });

  group('tarayıcı önbelleği', () {
    test('HTML her seferinde doğrulanır; değişmediyse 304', () async {
      final first = await site.send(_listing);
      final tag = first.headers['etag']!;
      expect(first.headers['cache-control'], 'no-cache');
      final again = await site.send(_listing, headers: {'if-none-match': tag});
      expect(again.statusCode, 304);
      expect(await again.readAsString(), isEmpty);
      expect((await site.send(_listing, headers: {'if-none-match': 'W/$tag'})).statusCode, 304);
      expect((await site.send(_listing, headers: {'if-none-match': '"eski", $tag'})).statusCode, 304);
      expect((await site.send(_listing, headers: {'if-none-match': '"eski"'})).statusCode, 200);
    });

    test('güvenlik kuralı değişince HTML yeniden iner', () async {
      final tag = (await site.send('/kvkk')).headers['etag']!;
      site.write('flutter_bootstrap.js', '_flutter.buildConfig = {};');
      site.now = site.now.add(const Duration(seconds: 2));
      final response = await site.send('/kvkk', headers: {'if-none-match': tag});
      expect(response.statusCode, 200);
      expect(response.headers['content-security-policy'], contains('https://www.gstatic.com'));
    });

    test('kişisel sayfalar ve hatalar hiçbir yerde saklanmaz', () async {
      for (final path in ['/profil', '/mesajlar', '/admin', '/giris', '/boyle-bir-sayfa-yok']) {
        expect((await site.send(path)).headers['cache-control'], 'no-store', reason: path);
      }
      site.backend.isDown = true;
      final response = await site.send('/ilan/x-10002');
      expect((response.statusCode, response.headers['cache-control']), (503, 'no-store'));
    });

    test('bulunamayan sayfa 304 ile "var" gibi gösterilmez', () async {
      site.backend.answers.remove('get_listing');
      final tag = (await site.send(_listing)).headers['etag']!;
      expect((await site.send(_listing, headers: {'if-none-match': tag})).statusCode, 404);
    });

    test('sürümü adında yazmayan betik ve yazı tipleri doğrulanır, yalnız fotoğraflar saklanır', () async {
      for (final file in ['main.dart.js', 'flutter_bootstrap.js', 'canvaskit/canvaskit.wasm', 'assets/fonts/yazi.ttf', 'assets/FontManifest.json']) {
        final response = await site.send('/$file');
        expect((response.statusCode, response.headers['cache-control']), (200, 'no-cache'), reason: file);
        expect((await site.send('/$file', headers: {'if-none-match': response.headers['etag']!})).statusCode, 304, reason: file);
      }
      expect((await site.send('/assets/foto.jpg')).headers['cache-control'], 'public, max-age=86400');
    });

    test('dosya değişince etiketi de değişir', () async {
      final before = (await site.send('/main.dart.js')).headers['etag'];
      site.write('main.dart.js', '// yeni sürüm');
      final after = await site.send('/main.dart.js', headers: {'if-none-match': before!});
      expect(after.statusCode, 200);
      expect(await after.readAsString(), '// yeni sürüm');
    });
  });

  group('dosyalar', () {
    test('türleri doğrudur', () async {
      const types = {
        '/main.dart.js': 'text/javascript; charset=utf-8',
        '/canvaskit/canvaskit.wasm': 'application/wasm',
        '/assets/fonts/yazi.ttf': 'font/ttf',
        '/assets/FontManifest.json': 'application/json; charset=utf-8',
        '/assets/foto.jpg': 'image/jpeg',
      };
      for (final e in types.entries) {
        expect((await site.send(e.key)).headers['content-type'], e.value);
      }
    });

    test('metin dosyaları sıkışır, içerik aynı kalır', () async {
      final original = File('${site.root.path}/main.dart.js').readAsBytesSync();
      final packed = await site.send('/main.dart.js', headers: {'accept-encoding': 'gzip, deflate, br'});
      expect((packed.headers['content-encoding'], packed.headers['vary']), ('gzip', 'Accept-Encoding'));
      final bytes = await packed.read().expand((x) => x).toList();
      expect(packed.contentLength, bytes.length);
      expect(bytes.length, lessThan(original.length ~/ 10));
      expect(gzip.decode(bytes), original);

      for (final accept in [null, 'br', 'gzip;q=0, br']) {
        final plain = await site.send('/main.dart.js', headers: {'accept-encoding': ?accept});
        expect(plain.headers.containsKey('content-encoding'), isFalse, reason: accept);
        expect(await plain.read().expand((x) => x).toList(), original);
        // İki hâlin etiketi farklıdır; biri ötekinin yerine kullanılmaz.
        expect(plain.headers['etag'], isNot(packed.headers['etag']));
      }
      expect((await site.send('/assets/foto.jpg', headers: {'accept-encoding': 'gzip'})).headers.containsKey('content-encoding'), isFalse);
    });

    test('HEAD: başlıklar GET ile aynı, gövde yok', () async {
      for (final path in ['/main.dart.js', _listing, '/robots.txt', '/sitemap.xml']) {
        for (final headers in [const <String, String>{}, const {'accept-encoding': 'gzip'}]) {
          final get = await site.send(path, headers: headers);
          final head = await site.send(path, method: 'HEAD', headers: headers);
          expect(head.headers, get.headers, reason: path);
          expect(head.contentLength, await get.read().fold<int>(0, (sum, x) => sum + x.length), reason: path);
          expect(await head.read().toList(), isEmpty, reason: path);
        }
      }
    });

    test('olmayan dosya için uygulama kabuğu değil düz 404 döner', () async {
      for (final path in ['/foo.js', '/main.dart.js.map', '/assets/yok', '/assets/yok.png', '/canvaskit/yok', '/icons/yok', '/favicon.ico']) {
        final response = await site.send(path);
        expect((response.statusCode, response.headers['content-type']), (404, 'text/plain; charset=utf-8'), reason: path);
        expect(response.headers['cache-control'], 'no-store', reason: path);
      }
    });

    test('klasörün dışına çıkılamaz, gizli dosya okunamaz', () async {
      const paths = [
        '/..%2fgizli.txt',
        '/..%5cgizli.txt',
        '/%2e%2e%2fgizli.txt',
        '/assets/..%2f..%2fgizli.txt',
        '/assets/..%5c..%5cgizli.txt',
        '/assets%2f..%2f..%2fgizli.txt',
        '/.last_build_id',
        '/.last_build_id%20',
        '/.last_build_id.',
        '/LAST_B~1',
        '/assets/FONTMA~1.JSO',
        '/main.dart.js%00.png',
        '/main.dart.js::\$DATA',
        '/C:%5cWindows%5cwin.ini',
        '/con',
        '/nul.txt',
      ];
      for (final path in paths) {
        final response = await site.send(path);
        expect(response.statusCode, 404, reason: path);
        expect(await response.readAsString(), isNot(contains('gizli')), reason: path);
      }
    });

    test('harf büyüklüğü değiştirilmiş yol ikinci kez belleğe alınmaz', () async {
      final files = StaticFiles(site.root.path);
      final script = await files.find(['main.dart.js']);
      final variant = await files.find(['MAIN.Dart.JS']);
      // Harf ayırmayan dosya sistemlerinde (Windows) aynı kayıt, ötekilerde dosya yok.
      expect(variant, anyOf(isNull, same(script)));
    });

    test('warmUp büyük dosyaları önceden hazırlar', () async {
      await site.gateway.warmUp();
      expect((await site.send('/main.dart.js', headers: {'accept-encoding': 'gzip'})).headers['content-encoding'], 'gzip');
    });
  });

  group('adresler', () {
    test('tanınmayan adres: 404 ve uygulama kabuğu', () async {
      final html = await site.html('/boyle-bir-sayfa-yok', status: 404);
      expect((title(html), meta(html, 'robots')), ('Sayfa bulunamadı • TarımHayat', 'noindex'));
      expect(html, contains('flutter_bootstrap.js'));
    });

    test('yönlendirmeler', () async {
      const redirects = {
        '/ilanlar': '/ilanlar/hayvan',
        '/ilanlar/': '/ilanlar/hayvan',
        '/ilanlar?il=25': '/ilanlar/hayvan?il=25',
        '/index.html': '/',
        '/kiralama/': '/kiralama',
        '/ilanlar/hayvan/?il=25': '/ilanlar/hayvan?il=25',
        // İlan numarası ve eski başlıklı adres bugünkü adrese gider.
        '/ilan/10001?ref=x': '$_listing?ref=x',
        '/ilan/eski-baslik-10001': _listing,
        '/uye/D3737CEC-4014-45ED-835C-088594250EE2': '/uye/$sellerId',
      };
      site.backend.answers['get_public_profile'] = (_) => sellerJson();
      for (final e in redirects.entries) {
        final response = await site.send(e.key);
        expect((response.statusCode, response.headers['location']), (301, e.value), reason: e.key);
      }
    });

    test('başka siteye yönlendirilemez', () async {
      for (final path in ['//kotu.test/', '//kotu.test/kiralama/', '/%2f%2fkotu.test/', '/ilan//kotu.test/']) {
        final response = await site.gateway.handle(Request('GET', Uri.parse('$siteUrl$path')));
        expect(response.headers['location'], anyOf(isNull, matches(r'^/[^/\\]')), reason: path);
      }
    });

    test('yazma istekleri reddedilir', () async {
      for (final method in ['POST', 'PUT', 'DELETE', 'OPTIONS']) {
        final response = await site.send('/', method: method);
        expect((response.statusCode, response.headers['allow']), (405, 'GET, HEAD'));
      }
    });

    test('/saglik', () async => expect((await site.send('/saglik')).statusCode, 200));
  });

  group('güvenlik başlıkları', () {
    test('her yanıtta temel başlıklar, HTML yanıtında çerçeve yasağı ve CSP', () async {
      for (final path in ['/', '/main.dart.js', '/foo.js', '/robots.txt', '/ilanlar']) {
        final headers = (await site.send(path)).headers;
        expect((headers['x-content-type-options'], headers['referrer-policy']), ('nosniff', 'strict-origin-when-cross-origin'), reason: path);
        expect(headers['strict-transport-security'], startsWith('max-age='), reason: path);
      }
      for (final path in ['/', '/yok', '/mesajlar']) {
        final headers = (await site.send(path)).headers;
        expect(headers['x-frame-options'], 'DENY');
        expect(headers['content-security-policy'], contains("frame-ancestors 'none'"));
      }
    });

    test('CSP yalnızca sayfanın kendi betiklerine ve kendi sunucusuna izin verir', () async {
      final response = await site.send('/');
      final policy = {for (final rule in response.headers['content-security-policy']!.split('; ')) rule.split(' ').first: rule.split(' ').skip(1).toList()};
      expect(policy['connect-src'], containsAll([backendUrl, 'wss://deneme.supabase.co']));
      expect(policy['img-src'], contains(backendUrl));
      expect(policy['script-src'], isNot(anyElement(anyOf("'unsafe-inline'", "'unsafe-eval'", 'https://www.gstatic.com'))));
      // Çalışan her satır içi betiğin özeti listededir.
      final html = await response.readAsString();
      final scripts = [for (final m in RegExp(r'<script>([\s\S]*?)</script>').allMatches(html)) m[1]!];
      expect(scripts, hasLength(2));
      expect(policy['script-src'], containsAll([for (final s in scripts) "'sha256-${base64.encode(sha256.convert(utf8.encode(s)).bytes)}'"]));
    });

    test('CanvasKit Google’dan geliyorsa ona da izin verilir', () async {
      site.write('flutter_bootstrap.js', '_flutter.buildConfig = {};');
      expect((await site.send('/')).headers['content-security-policy'], contains('https://www.gstatic.com'));
    });

    test('uygulama başka sunucuya göre derlenmişse CSP gönderilmez, uyarı yazılır', () async {
      site.write('main.dart.js', "var url = 'https://baska.supabase.co';");
      expect((await site.send('/')).headers.containsKey('content-security-policy'), isFalse);
      expect(site.logs.single, contains('SUPABASE_URL'));
    });
  });

  group('yeni derleme', () {
    test('index.html değişince yeni kabuk kullanılır', () async {
      await site.html(_listing);
      site.write('index.html', indexHtml.replaceFirst('<div id="splash">', '<div id="splash" class="yeni">'));
      site.now = site.now.add(const Duration(seconds: 2));
      expect(await site.html(_listing), contains('class="yeni"'));
    });

    test('derleme sürerken (index.html yarım) eski kabukla devam edilir', () async {
      await site.html(_listing);
      site.write('index.html', '<!DOCTYPE html><html>');
      site.now = site.now.add(const Duration(seconds: 2));
      expect(await site.html(_listing), contains('flutter_bootstrap.js'));
      File('${site.root.path}/index.html').deleteSync();
      site.now = site.now.add(const Duration(seconds: 2));
      expect(await site.html(_listing), contains('flutter_bootstrap.js'));
    });

    test('uygulama hiç derlenmemişse geçit başlamaz', () {
      File('${site.root.path}/index.html').deleteSync();
      expect(() => site.gateway, throwsA(isA<ConfigException>().having((e) => e.message, 'message', contains('flutter build web'))));
      // `tearDown` geçidi kapatabilsin.
      site.write('index.html', indexHtml);
    });
  });

  group('site haritası', () {
    /// [total] ilanı `p_after` / `p_limit` ile parça parça verir.
    void serveListings(int total) => site.backend.answers['sitemap_listings'] = (params) {
          final after = (params['p_after']! as num).toInt();
          final end = min(after + (params['p_limit']! as num).toInt(), total);
          return {
            'items': [for (var i = after + 1; i <= end; i++) {'slug': 'ilan-$i', 'updated_at': '2026-12-20T10:00:00+03:00'}],
            'next_after': end < total ? end : null,
          };
        };

    Future<String> read(String path) async {
      final response = await site.send(path);
      expect((response.statusCode, response.headers['content-type'], response.headers['cache-control']), (200, 'application/xml; charset=utf-8', 'public, max-age=600'));
      return response.readAsString();
    }

    test('sabit sayfalar, il sayfaları, kurslar ve ilanlar; kişisel sayfalar yok', () async {
      serveListings(2);
      site.backend.answers['list_courses'] = (_) => [courseJson()];
      site.backend.answers['listing_facets'] = (params) => params['p_kind'] == 'animal'
          ? {
              'province': {'25': 3, '42': 2},
            }
          : <String, Object>{};
      final xml = await read('/sitemap.xml');
      for (final path in ['/', '/ilanlar/hayvan', '/ilanlar/hayvan?il=25', '/egitim-danismanlik?kurs=buzagi-bakimi', '/kvkk']) {
        expect(xml, contains('<loc>$siteUrl$path</loc>'));
      }
      expect(xml, contains('<loc>$siteUrl/ilan/ilan-2</loc><lastmod>2026-12-20T07:00:00Z</lastmod>'));
      for (final path in ['?il=42', '/giris', '/mesajlar', '/admin', '/ana-sayfa']) {
        expect(xml, isNot(contains('$path<')));
      }
    });

    test('50.000 adresten fazlasında dizin ve parçalar', () async {
      serveListings(50010);
      final index = await read('/sitemap.xml');
      expect(index, contains('<sitemapindex'));
      final parts = [for (final m in RegExp('<loc>$siteUrl(/[^<]*)</loc>').allMatches(index)) m[1]!];
      expect(parts, ['/sitemap-1.xml', '/sitemap-2.xml']);
      final locations = [for (final part in parts) ...RegExp('<loc>([^<]*)</loc>').allMatches(await read(part)).map((m) => m[1])];
      expect(locations.where((l) => l!.contains('/ilan/')).toSet(), hasLength(50010));
      expect((await site.send('/sitemap-3.xml')).statusCode, 404);
      // İlanlar 5.000'lik parçalarla ve bir kez okunur.
      expect(site.backend.count('sitemap_listings'), 11);
    });

    test('on dakika saklanır; sunucu kapanırsa eski harita sunulur', () async {
      serveListings(1);
      final xml = await read('/sitemap.xml');
      site.now = site.now.add(const Duration(minutes: 9));
      await read('/sitemap.xml');
      expect(site.backend.count('sitemap_listings'), 1);
      site.backend.isDown = true;
      site.now = site.now.add(const Duration(minutes: 2));
      expect(await read('/sitemap.xml'), xml);
    });

    test('hiç okunamadıysa eksik harita yerine 503', () async {
      site.backend.isDown = true;
      final response = await site.send('/sitemap.xml');
      expect((response.statusCode, response.headers['retry-after']), (503, '120'));
      expect(await response.readAsString(), isNot(contains('<url')));
    });

    test('robots.txt', () async {
      final response = await site.send('/robots.txt');
      expect((response.headers['content-type'], response.headers['cache-control']), ('text/plain; charset=utf-8', 'public, max-age=600'));
      expect(await response.readAsString(), allOf(contains('Disallow: /mesajlar\n'), contains('Sitemap: $siteUrl/sitemap.xml\n')));
    });
  });
}

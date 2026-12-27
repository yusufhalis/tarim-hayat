import 'dart:convert';
import 'dart:io';

import 'package:seo_gateway/seo_gateway.dart';
import 'package:test/test.dart';

GatewayConfig parse(List<String> args, {Map<String, String> env = const {}, Map<String, String> files = const {}}) =>
    GatewayConfig.parse(args, env: env, readFile: (path) => files[path] ?? (throw const FileSystemException('dosya yok')));

Matcher failsWith(String text) => throwsA(isA<ConfigException>().having((e) => e.message, 'message', contains(text)));

void main() {
  test('varsayılanlar: sunucusuz, yalnızca bu bilgisayardan erişilir', () {
    final c = parse(const []);
    expect((c.webRoot, c.port, c.host, c.siteUrl), ('apps/web/build/web', 8080, '127.0.0.1', 'http://localhost:8080'));
    expect(c.backend.isConfigured, isFalse);
  });

  test('ortam değişkenleri', () {
    final c = parse(const [], env: {
      'SUPABASE_URL': 'https://abcd.supabase.co/',
      'SUPABASE_KEY': 'sb_publishable_x',
      'SITE_URL': 'https://tarimhayat.test/',
      'PORT': '9000',
      'HOST': '0.0.0.0',
      'WEB_ROOT': '/srv/web',
    });
    expect((c.webRoot, c.port, c.host, c.siteUrl), ('/srv/web', 9000, '0.0.0.0', 'https://tarimhayat.test'));
    expect((c.backend.url, c.backend.key), ('https://abcd.supabase.co', 'sb_publishable_x'));
  });

  test('komut satırı ortam değişkeninden, ayar dosyası da ortam değişkeninden önce gelir', () {
    final c = parse(
      const ['build/yerel', '54500', '--config=yerel.json'],
      env: {'WEB_ROOT': '/srv/web', 'PORT': '9000', 'SUPABASE_URL': 'https://ortam.supabase.co', 'SUPABASE_KEY': 'ortam', 'SITE_URL': 'https://tarimhayat.test'},
      files: {'yerel.json': '{"SUPABASE_URL": "http://127.0.0.1:54400", "SUPABASE_KEY": "dosya", "PORT": 7000}'},
    );
    expect((c.webRoot, c.port, c.siteUrl), ('build/yerel', 54500, 'https://tarimhayat.test'));
    expect((c.backend.url, c.backend.key), ('http://127.0.0.1:54400', 'dosya'));
    // Komut satırında port yoksa dosyadaki geçerlidir.
    expect(parse(const ['--config=a.json'], files: {'a.json': '{"PORT": 7000}'}).port, 7000);
  });

  group('hatalı ayar anlaşılır iletiyle reddedilir', () {
    test('port', () {
      expect(() => parse(const ['web', 'seksen']), failsWith('"seksen"'));
      expect(() => parse(const [], env: {'PORT': '70000'}), failsWith('Port 0 ile 65535'));
    });

    test('bilinmeyen seçenek ve fazladan değer', () {
      expect(() => parse(const ['--prot=80']), failsWith('Bilinmeyen seçenek: --prot=80'));
      expect(() => parse(const ['web', '80', 'x']), failsWith('Fazladan değer: x'));
    });

    test('yarım sunucu ayarı', () {
      expect(() => parse(const [], env: {'SUPABASE_URL': 'https://abcd.supabase.co'}), failsWith('SUPABASE_KEY eksik'));
      expect(() => parse(const [], env: {'SUPABASE_KEY': 'x'}), failsWith('SUPABASE_URL eksik'));
    });

    test('adres biçimi', () {
      for (final url in ['tarimhayat.test', 'https://tarimhayat.test/alt', 'https://tarimhayat.test?x=1', 'ftp://tarimhayat.test', 'https://']) {
        expect(() => parse(const [], env: {'SITE_URL': url}), failsWith('SITE_URL'), reason: url);
      }
    });

    test('dışarıya açılan sunucuda site adresi zorunludur', () {
      for (final host in ['0.0.0.0', '::', '192.168.1.20']) {
        expect(() => parse(const [], env: {'HOST': host}), failsWith('SITE_URL eksik'), reason: host);
        expect(parse(const [], env: {'HOST': host, 'SITE_URL': 'https://tarimhayat.test'}).host, host);
      }
      for (final host in ['localhost', '127.0.0.1', '::1']) {
        expect(parse(const [], env: {'HOST': host}).siteUrl, 'http://localhost:8080', reason: host);
      }
    });

    test('ayar dosyası', () {
      expect(() => parse(const ['--config=yok.json']), failsWith('okunamadı: yok.json'));
      expect(() => parse(const ['--config=a.json'], files: {'a.json': '{bozuk'}), failsWith('geçerli JSON değil'));
      expect(() => parse(const ['--config=a.json'], files: {'a.json': '[1]'}), failsWith('biçiminde olmalı'));
    });

    test('gizli anahtar kabul edilmez ve iletide yazılmaz', () {
      final jwt = ['{"alg":"HS256"}', '{"role":"service_role"}', 'imza'].map((x) => base64Url.encode(utf8.encode(x)).replaceAll('=', '')).join('.');
      for (final key in ['sb_secret_deneme', jwt]) {
        expect(
          () => parse(const [], env: {'SUPABASE_URL': 'https://abcd.supabase.co', 'SUPABASE_KEY': key}),
          throwsA(isA<ConfigException>().having((e) => e.message, 'message', allOf(contains('gizli'), isNot(contains(key))))),
        );
      }
    });
  });

  test('herkese açık (anon) JWT kabul edilir', () {
    final jwt = ['{"alg":"HS256"}', '{"role":"anon"}', 'imza'].map((x) => base64Url.encode(utf8.encode(x)).replaceAll('=', '')).join('.');
    expect(parse(const [], env: {'SUPABASE_URL': 'https://abcd.supabase.co', 'SUPABASE_KEY': jwt}).backend.isConfigured, isTrue);
  });
}

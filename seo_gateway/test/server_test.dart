import 'dart:convert';
import 'dart:io';

import 'package:seo_gateway/seo_gateway.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Gerçek bir bağlantı üzerinden: HTTP katmanının değiştirebileceği davranışlar.
void main() {
  late TestSite site;
  late GatewayServer server;
  setUp(() async {
    site = await TestSite.create();
    server = await GatewayServer.start(site.gateway);
    addTearDown(() => server.close(drain: Duration.zero));
  });

  /// Ham isteği yazar; `HttpClient` adresi düzeltmesin diye soket kullanılır.
  Future<({int status, Map<String, String> headers, String body})> raw(String requestLine, {String host = 'tarimhayat.test', List<String> headers = const []}) async {
    final socket = await Socket.connect('127.0.0.1', server.port);
    socket.write(['$requestLine HTTP/1.1', 'Host: $host', 'Connection: close', ...headers, '', ''].join('\r\n'));
    final text = utf8.decode(await socket.expand((x) => x).toList(), allowMalformed: true);
    final end = text.indexOf('\r\n\r\n');
    final lines = text.substring(0, end).split('\r\n');
    return (
      status: int.parse(lines.first.split(' ')[1]),
      headers: {for (final l in lines.skip(1)) l.substring(0, l.indexOf(':')).toLowerCase(): l.substring(l.indexOf(':') + 1).trim()},
      body: text.substring(end + 4),
    );
  }

  group('sayfayı yalnızca istek satırı belirler', () {
    test('Host ve X-Forwarded-* başlıkları başka bir dosya döndürtemez', () async {
      final script = (await raw('GET /main.dart.js')).body;
      for (final header in ['X-Forwarded-Host: x/robots.txt?', 'X-Forwarded-Host: x/assets/foto.jpg?', 'X-Forwarded-Host: a.com, b.com', 'X-Forwarded-Host: [', 'X-Forwarded-Proto: http://x/robots.txt?']) {
        final answer = await raw('GET /main.dart.js', headers: [header]);
        expect((answer.status, answer.body), (200, script), reason: header);
      }
      for (final host in ['x/robots.txt?', 'a b', '[', '']) {
        final answer = await raw('GET /main.dart.js', host: host);
        expect((answer.status, answer.body), (200, script), reason: host);
      }
    });

    test('asıl adrese istekteki sunucu adı yazılmaz', () async {
      final answer = await raw('GET /kvkk', host: 'kotu.test', headers: ['X-Forwarded-Host: kotu.test', 'X-Forwarded-Proto: http']);
      expect(canonical(answer.body), '$siteUrl/kvkk');
      expect(answer.body, isNot(contains('kotu.test')));
    });

    test('tam adresli istek (vekil sunucu) yoluyla yanıtlanır', () async {
      expect(title((await raw('GET http://kotu.test/kvkk')).body), 'KVKK Aydınlatma Metni • TarımHayat');
    });
  });

  test('adresteki satır sonu yanıta başlık ekletemez', () async {
    for (final path in ['/kiralama/?a=%0d%0aX-Kotu:%201', '/ilan/x%0d%0aX-Kotu:%201/', '/%FF%0d%0aX-Kotu:%201']) {
      final answer = await raw('GET $path');
      expect(answer.headers, isNot(contains('x-kotu')), reason: path);
      expect(answer.headers['location'], anyOf(isNull, isNot(contains('\n'))), reason: path);
    }
  });

  test('ham adresle klasörün dışına çıkılamaz', () async {
    for (final path in ['/../gizli.txt', '/assets/../../gizli.txt', '/..%2fgizli.txt', '//gizli.txt', '/assets/..%5c..%5cgizli.txt']) {
      final answer = await raw('GET $path');
      expect(answer.status, 404, reason: path);
      expect(answer.body, isNot(contains('gizli')), reason: path);
    }
  });

  test('çözülemeyen adres, okunabilen hâline yönlendirilir', () async {
    const redirects = {
      '/ilanlar/hayvan?q=%E7oban&il=25': '/ilanlar/hayvan?q=oban&il=25',
      '/ilan/%FEehir-10001': '/ilan/ehir-10001',
      '/ilan/%C3%28': '/ilan/%28',
      // Kalan yol başka bir siteye götürmemeli.
      '/%FF/kotu.test/x': '/kotu.test/x',
    };
    for (final e in redirects.entries) {
      final answer = await raw('GET ${e.key}');
      expect((answer.status, answer.headers['location']), (301, e.value), reason: e.key);
      expect(answer.headers['x-content-type-options'], 'nosniff');
    }
    // Harf çözülüyorsa dokunulmaz.
    expect((await raw('GET /ilanlar/hayvan?q=%C3%A7oban')).status, 200);
    expect((await raw('GET /%zz')).status, 404);
    expect(site.logs, isEmpty);
  });

  test('HEAD yanıtı content-length taşır, gövde taşımaz', () async {
    final answer = await raw('HEAD /main.dart.js');
    expect((answer.status, answer.headers['content-length'], answer.body), (200, '${File('${site.root.path}/main.dart.js').lengthSync()}', ''));
  });

  test('304 yanıtı boy bildirmez', () async {
    final tag = (await raw('GET /main.dart.js')).headers['etag'];
    final answer = await raw('GET /main.dart.js', headers: ['If-None-Match: $tag']);
    expect((answer.status, answer.body), (304, ''));
    expect(answer.headers, isNot(contains('content-length')));
    expect(answer.headers['etag'], tag);
  });

  test('sıkıştırılmış içerik tarayıcıda açılır; aynı bağlantıda yeniden istenince 304', () async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    Future<HttpClientResponse> get([String? tag]) async {
      final request = await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/main.dart.js'));
      if (tag != null) request.headers.set('if-none-match', tag);
      return request.close();
    }

    final response = await get();
    expect(response.compressionState, HttpClientResponseCompressionState.decompressed);
    expect(await utf8.decodeStream(response), File('${site.root.path}/main.dart.js').readAsStringSync());
    final again = await get(response.headers.value('etag'));
    expect(again.statusCode, 304);
    expect(await again.length, 0);
    expect((await get()).statusCode, 200);
  });

  test('yarıda ayrılan ziyaretçi sunucuyu etkilemez', () async {
    site.write('assets/buyuk.bin', 'z' * 3000000);
    for (var i = 0; i < 5; i++) {
      final socket = await Socket.connect('127.0.0.1', server.port);
      socket.write('GET /assets/buyuk.bin HTTP/1.1\r\nHost: x\r\n\r\n');
      await socket.first;
      socket.destroy();
    }
    expect((await raw('GET /saglik')).body, 'tamam\n');
    expect(site.logs, isEmpty);
  });

  test('kapanırken süren isteği bitirir', () async {
    site.backend.delay = const Duration(milliseconds: 300);
    final page = raw('GET /yardim');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await server.close();
    expect((await page).status, 200);
    await expectLater(Socket.connect('127.0.0.1', server.port), throwsA(isA<SocketException>()));
  });
}

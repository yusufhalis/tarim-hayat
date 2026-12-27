import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:core_data/core_data.dart' show BackendConfig;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:seo_gateway/seo_gateway.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

const backendUrl = 'https://deneme.supabase.co';
const siteUrl = 'https://tarimhayat.test';
const sellerId = 'd3737cec-4014-45ed-835c-088594250ee2';

/// Yalnızca testlerde: Supabase'in yerine geçen, yanıtlarını testin belirlediği sunucu.
class FakeBackend {
  /// İşlev adı → yanıt; yanıt `null` ise "kayıt yok" (PT404) döner.
  final answers = <String, Object? Function(Map<String, Object?> params)>{
    'search_listings': (_) => page(const []),
    'home_feed': (_) => {'featured': <Object>[]},
    'similar_listings': (_) => <Object>[],
    'listing_facets': (_) => <String, Object>{},
    'seller_listings': (_) => page(const []),
    'list_courses': (_) => <Object>[],
    'list_webinars': (_) => <Object>[],
    'list_faqs': (_) => <Object>[],
    'finance_content': (_) => {'grants': <Object>[], 'insurance': <Object>[]},
    'market_overview': (_) => {'products': <Object>[], 'regions': <Object>[], 'bulletins': <Object>[]},
    'sitemap_listings': (_) => {'items': <Object>[], 'next_after': null},
  };

  /// Gelen çağrılar, sırayla.
  final calls = <({String name, Map<String, Object?> params})>[];

  /// Bağlantı kurulamıyor.
  bool isDown = false;

  /// Yanıtın gecikmesi.
  Duration delay = Duration.zero;

  late final http.Client client = MockClient((request) async {
    final name = request.url.pathSegments.last;
    final params = (jsonDecode(request.body) as Map).cast<String, Object?>();
    calls.add((name: name, params: params));
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (isDown) throw http.ClientException('bağlantı kurulamadı');
    final answer = answers[name]?.call(params);
    final body = answer ?? {'code': 'PT404', 'details': 'Kayıt bulunamadı.', 'hint': null, 'message': 'not_found'};
    return http.Response.bytes(utf8.encode(jsonEncode(body)), answer == null ? 404 : 200, headers: {'content-type': 'application/json; charset=utf-8'}, request: request);
  });

  /// [name] işlevi kaç kez çağrıldı?
  int count(String name) => calls.where((c) => c.name == name).length;

  /// `search_listings` / `seller_listings` yanıtı.
  static Map<String, Object?> page(List<Object> items, {int? total}) => {'items': items, 'total': total ?? items.length, 'total_capped': false, 'page': 1, 'page_size': 48, 'fuzzy': false};
}

/// `get_listing` yanıtı; [extra] alanların yerine geçer.
Map<String, Object?> listingJson([Map<String, Object?> extra = const {}]) => {
      'id': '556a08be-d983-49e1-8f0c-180ade37179e',
      'public_no': 10001,
      'slug': 'simental-duve-erzurum-10001',
      'kind': 'animal',
      'status': 'active',
      'title': 'Simental düve',
      'price': 128500.0,
      'price_unit': 'total',
      'place': {'province_id': 25, 'province_name': 'Erzurum', 'district_id': null, 'district_name': null},
      'cover_path': '$sellerId/kapak.jpg',
      'photo_count': 1,
      'photos': [
        {'path': '$sellerId/kapak.jpg', 'width': 1600, 'height': 1066},
      ],
      'created_at': '2026-12-20T10:00:00+03:00',
      'published_at': '2026-12-20T12:00:00+03:00',
      'expires_at': '2027-02-18T12:00:00+03:00',
      'description': 'Aşıları tam, sakin huylu.',
      'details': {'breed': 'Simental', 'gender': 'female', 'age_months': 24, 'weight_kg': 540.0},
      'seller': sellerJson(),
      ...extra,
    };

/// Üye belgesi (`get_public_profile` ve ilandaki `seller`).
Map<String, Object?> sellerJson([Map<String, Object?> extra = const {}]) => {
      'id': sellerId,
      'display_name': 'Ali K.',
      'role': 'producer',
      'avatar_path': null,
      'member_since': '2025-03-01T09:00:00+03:00',
      'rating_avg': 0,
      'rating_count': 0,
      'listing_count': 1,
      'phone_verified': true,
      ...extra,
    };

/// `list_courses` / `get_course` yanıtı.
Map<String, Object?> courseJson([Map<String, Object?> extra = const {}]) => {
      'id': '0d5c8a3e-6a1f-4c55-9d0e-3b1b6a8f2c11',
      'slug': 'buzagi-bakimi',
      'title': 'Buzağı bakımı',
      'category': 'Hayvancılık',
      'level': 'Başlangıç',
      'summary': 'İlk 60 günde yapılacaklar.',
      'cover': 'asset:vet/calf_care_01.jpg',
      'lesson_count': 1,
      'minutes': 12,
      'lessons': [
        {'id': '7f8e2c1a-1b2c-4d3e-8f90-a1b2c3d4e5f6', 'title': 'Ağız sütü', 'minutes': 12, 'has_video': false, 'body': 'İlk iki saatte ver.\n\n• Isıt\n• Ölç'},
      ],
      ...extra,
    };

/// Geçidi, geçici bir uygulama klasörü ve sahte sunucuyla kurar.
class TestSite {
  TestSite._(this.root, this._withBackend, this._timeout);

  /// [withBackend] kapalıysa geçit hiç sunucu ayarı almamış gibi çalışır.
  static Future<TestSite> create({bool withBackend = true, Duration timeout = const Duration(seconds: 5)}) async {
    final parent = await Directory.systemTemp.createTemp('th_gecit_');
    addTearDown(() => parent.delete(recursive: true));
    final site = TestSite._(await Directory(p.join(parent.path, 'web')).create(), withBackend, timeout);
    // Klasörün dışındaki dosya hiçbir yolla okunamamalı.
    File(p.join(parent.path, 'gizli.txt')).writeAsStringSync('gizli');
    site
      ..write('index.html', indexHtml)
      ..write('main.dart.js', "var url = '$backendUrl';\n${'console.log("ışık");\n' * 5000}")
      ..write('flutter_bootstrap.js', '_flutter.buildConfig = {"useLocalCanvasKit":true};')
      ..write('.last_build_id', 'gizli')
      ..write('canvaskit/canvaskit.wasm', 'x' * 2000)
      ..write('assets/FontManifest.json', '[]')
      ..write('assets/fonts/yazi.ttf', 'y' * 2000)
      ..write('assets/foto.jpg', 'z' * 2000);
    addTearDown(() => site.gateway.close());
    return site;
  }

  /// Derlenmiş uygulamanın klasörü.
  final Directory root;
  final bool _withBackend;
  final Duration _timeout;

  final backend = FakeBackend();

  /// Geçidin saati; önbellek süreleri bununla ilerletilir.
  DateTime now = DateTime.utc(2026, 12, 25, 12);

  /// Günlüğe yazılanlar.
  final logs = <String>[];

  late final GatewayConfig config = GatewayConfig(
    webRoot: root.path,
    siteUrl: siteUrl,
    backend: _withBackend ? const BackendConfig(url: backendUrl, key: 'sb_publishable_deneme') : const BackendConfig(url: '', key: ''),
  );
  late final Gateway gateway = Gateway(
    config,
    content: _withBackend ? SiteContent(config.backend, httpClient: backend.client, timeout: _timeout, now: () => now) : null,
    now: () => now,
    log: logs.add,
  );

  /// Uygulama klasörüne dosya yazar.
  void write(String path, String text) => File(p.join(root.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  /// İsteği geçide verir. [path] yüzde kodlu olabilir.
  Future<Response> send(String path, {String method = 'GET', Map<String, String> headers = const {}}) async => gateway.handle(Request(method, Uri.parse('$siteUrl$path'), headers: headers));

  /// Sayfayı açar; durumunu ve türünü denetleyip HTML'ini döndürür.
  Future<String> html(String path, {int status = 200}) async {
    final response = await send(path);
    expect(response.statusCode, status, reason: path);
    expect(response.headers['content-type'], 'text/html; charset=utf-8');
    return response.readAsString();
  }
}

/// Derlenmiş `index.html`in küçük bir örneği.
const indexHtml = '''
<!DOCTYPE html>
<html lang="tr">
<head>
  <base href="/">
  <meta charset="UTF-8">
  <title>TarımHayat • Genel başlık</title>
  <meta name="description" content="Genel açıklama.">
  <meta name="theme-color" content="#0C120E">
  <meta property="og:title" content="Genel başlık">
</head>
<body>
  <div id="splash">TarımHayat</div>
  <script>
    window.addEventListener('flutter-first-frame', function () {});
  </script>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
''';

/// `<title>` metni.
String? title(String html) => RegExp('<title>([^<]*)</title>').firstMatch(html)?[1];

/// `<meta name|property="[key]" content="…">` değeri.
String? meta(String html, String key) => RegExp('<meta (?:name|property)="${RegExp.escape(key)}" content="([^"]*)">').firstMatch(html)?[1];

/// Asıl adres.
String? canonical(String html) => RegExp('<link rel="canonical" href="([^"]*)">').firstMatch(html)?[1];

/// `<main id="seo">` içeriği.
String mainText(String html) => RegExp(r'<main id="seo">([\s\S]*)</main>').firstMatch(html)![1]!;

/// Yapısal veride [type] türündeki düğüm.
Map<String, Object?>? node(String html, String type) {
  final tag = RegExp(r'<script type="application/ld\+json">([\s\S]*?)</script>').firstMatch(html);
  if (tag == null) return null;
  final graph = ((jsonDecode(tag[1]!) as Map)['@graph'] as List).cast<Map<String, Object?>>();
  return graph.where((n) => n['@type'] == type).firstOrNull;
}

/// Deponun kök klasörü (testler nereden çalıştırılırsa çalıştırılsın).
Future<Directory> repoRoot() async {
  final library = await Isolate.resolvePackageUri(Uri.parse('package:seo_gateway/seo_gateway.dart'));
  return File.fromUri(library!).parent.parent.parent;
}

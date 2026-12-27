import 'dart:async';
import 'dart:io';

import 'package:core_domain/core_domain.dart' show AppFailure;
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';

import 'config.dart';
import 'content.dart';
import 'html.dart';
import 'memory_cache.dart';
import 'pages.dart';
import 'payload.dart';
import 'security.dart';
import 'seo_page.dart';
import 'shell.dart';
import 'site_map.dart';
import 'sitemap.dart';
import 'static_files.dart';

/// Sayfanın bellekte kaldığı süre.
const _pageTtl = Duration(minutes: 1);

/// Bulunamayan kayıt: yeni yayımlanan ilan uzun süre "yok" görünmesin.
const _missingTtl = Duration(seconds: 15);

/// Sunucu yanıt vermediyse bu süre sonunda yeniden denenir.
const _retryTtl = Duration(seconds: 5);

/// Sunucu yanıt vermezken son sağlam sayfa bu kadar süre daha kullanılır.
const _staleLimit = Duration(minutes: 10);

const _sitemapTtl = Duration(minutes: 10);

/// [Request.context] anahtarı: istekteki adres okunamıyordu, bu onun düzeltilmiş hâli.
const repairedAddress = 'seo_gateway.repaired_address';

/// Uygulama kabuğu, ona bağlı güvenlik kuralları ve okunduğu andaki dosya damgası.
typedef _Shell = ({AppShell html, String? policy, String stamp});

/// Hazır sayfa.
typedef _Page = ({Payload payload, String? canonical, bool isComplete, DateTime builtAt});

/// TarımHayat web sunucusu.
///
/// Derlenmiş uygulamayı sunar ve her adrese kendi başlığını, paylaşım etiketlerini, yapısal
/// verisini ve metnini ekler. Herkese aynı HTML gider; robotlara özel sayfa yoktur.
class Gateway {
  /// [config] ile hazırlar; uygulama derlenmemişse [ConfigException] atar.
  /// [content] verilmezse sunucuya [config] ayarlarıyla bağlanır.
  Gateway(this.config, {SiteContent? content, DateTime Function()? now, void Function(String line)? log})
      : _now = now ?? DateTime.now,
        log = log ?? stderr.writeln,
        _files = StaticFiles(config.webRoot),
        _content = content ?? (config.backend.isConfigured ? SiteContent(config.backend, now: now) : null) {
    _shell = _readShell() ?? (throw ConfigException('Derlenmiş uygulama bulunamadı: ${_index.path}\nÖnce derle: cd apps/web && flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/uretim.json'));
  }

  /// Ayarlar.
  final GatewayConfig config;

  /// Günlüğe satır yazar.
  final void Function(String line) log;

  final DateTime Function() _now;
  final StaticFiles _files;
  final SiteContent? _content;

  late _Shell _shell;
  late DateTime _checkedAt = _now();
  late final _index = File(p.join(config.webRoot, 'index.html'));
  late final _script = File(p.join(config.webRoot, 'main.dart.js'));
  late final _bootstrap = File(p.join(config.webRoot, 'flutter_bootstrap.js'));
  late final _pages = PageBuilder(siteUrl: config.siteUrl, content: _content, onFailure: _reportFailure);
  late final _cache = MemoryCache<_Page>(maxEntries: 1000, now: _now, isWeak: (page) => page.payload.status != 200 || !page.isComplete);
  late final _sitemaps = MemoryCache<Map<String, Payload>>(maxEntries: 1, now: _now);
  late final _robots = Payload.text(buildRobots(config.siteUrl), contentType: 'text/plain; charset=utf-8', cacheControl: 'public, max-age=600');
  late final _headers = securityHeaders(config.siteUrl);

  /// Büyük dosyaları ilk ziyaretçiden önce sıkıştırır.
  Future<void> warmUp() => _files.warmUp();

  /// Sunucu bağlantısını kapatır.
  Future<void> close() async => _content?.close();

  /// İsteği yanıtlar.
  Future<Response> handle(Request request) async {
    Response response;
    try {
      response = await _route(request);
    } catch (e, st) {
      // Beklenmeyen hatada bile ziyaretçi uygulamayı görür.
      log('Sayfa hazırlanamadı (${request.requestedUri.path}): $e\n$st');
      response = _html(_pages.general(status: 500)).respond(request);
    }
    return response.change(headers: _headers);
  }

  Future<Response> _route(Request request) async {
    if (request.method != 'GET' && request.method != 'HEAD') return _text(405, 'Bu adres yalnızca okunabilir.', {'allow': 'GET, HEAD'});
    if (request.context.containsKey(repairedAddress)) return _redirect(request, request.requestedUri.path);
    final segments = request.url.pathSegments;
    final query = request.url.queryParameters;

    switch (segments) {
      case ['robots.txt']:
        return _robots.respond(request);
      case ['saglik']:
        return _text(200, 'tamam');
      case ['ilanlar'] || ['ilanlar', '']:
        return _redirect(request, '/ilanlar/hayvan');
      case ['index.html']:
        return _redirect(request, '/');
      case [final name] when RegExp(r'^sitemap(-\d+)?\.xml$').hasMatch(name):
        return _sitemap(request, name);
      // `/kiralama/` → `/kiralama`
      case [...final rest, ''] when rest.isNotEmpty && PageAddress.tryParse(rest, query) != null:
        return _redirect(request, '/${rest.map(Uri.encodeComponent).join('/')}');
    }

    final address = PageAddress.tryParse(segments, query);
    if (address == null) {
      final file = await _files.find(segments);
      if (file != null) return file.respond(request);
      final looksLikeFile = segments.last.contains('.') || const {'assets', 'canvaskit', 'icons'}.contains(segments.first);
      return looksLikeFile ? _text(404, 'Dosya bulunamadı.') : (await _cached('404', () async => _pages.notFound())).payload.respond(request);
    }
    final page = await _cached(address.key, () => _pages.build(address));
    // İlan numarası, başlığı değişen ilanın eski adresi, büyük harfli üye kimliği: hepsi asıl adrese gider.
    if (page.canonical case final target? when address.isRecord && target != '/${segments.join('/')}') return _redirect(request, target);
    return page.payload.respond(request);
  }

  // ── Sayfalar ────────────────────────────────────────────────────────

  Future<_Page> _cached(String key, Future<SeoPage> Function() build) {
    _refreshShell();
    return _cache.get(key, (stale) async {
      final page = await build();
      if (!page.isComplete && stale != null && stale.isComplete && _now().difference(stale.builtAt) < _staleLimit) return (stale, _retryTtl);
      final built = (payload: _html(page), canonical: page.canonical, isComplete: page.isComplete, builtAt: _now());
      return (built, !page.isComplete ? _retryTtl : (page.status == 404 ? _missingTtl : _pageTtl));
    });
  }

  Payload _html(SeoPage page) => Payload.text(
        _shell.html.render(page, config.siteUrl),
        contentType: 'text/html; charset=utf-8',
        status: page.status,
        // Kişisel sayfa ve hata, tarayıcıda da aradaki önbellekte de saklanmaz.
        cacheControl: page.status == 200 && page.index ? alwaysRevalidate : 'no-store',
        headers: {
          'x-frame-options': 'DENY',
          'content-security-policy': ?_shell.policy,
          if (page.status >= 500) 'retry-after': '120',
        },
      );

  /// Uygulama yeniden derlendiyse yeni kabuğu kullanır (saniyede en çok bir kez bakar).
  void _refreshShell() {
    if (_now().difference(_checkedAt) < const Duration(seconds: 1)) return;
    _checkedAt = _now();
    if (_stamp() == _shell.stamp) return;
    final shell = _readShell();
    if (shell == null) return;
    _shell = shell;
    _cache.clear();
  }

  String _stamp() => [_index, _script, _bootstrap].map((f) => f.statSync()).map((s) => '${s.modified.microsecondsSinceEpoch}/${s.size}').join(' ');

  /// Kabuk; `index.html` okunamıyorsa (derleme sürüyor) `null`.
  _Shell? _readShell() {
    try {
      final stamp = _stamp();
      final html = AppShell.parse(_index.readAsStringSync());
      return (html: html, policy: _policyFor(html), stamp: stamp);
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Uygulama başka bir sunucuya göre derlendiyse kural gönderilmez: tarayıcı o sunucuyu engellerdi.
  String? _policyFor(AppShell shell) {
    if (!config.backend.isConfigured) return null;
    try {
      if (!_script.readAsStringSync().contains(config.backend.url)) {
        log('Uyarı: uygulama SUPABASE_URL değerindeki adrese göre derlenmemiş; Content-Security-Policy gönderilmeyecek.');
        return null;
      }
      final usesLocalCanvasKit = _bootstrap.readAsStringSync().contains('"useLocalCanvasKit":true');
      return contentSecurityPolicy(backendUrl: config.backend.url, scriptHashes: shell.scriptHashes, canvasKitFromGoogle: !usesLocalCanvasKit);
    } on FileSystemException {
      return null;
    }
  }

  // ── Site haritası ───────────────────────────────────────────────────

  Future<Response> _sitemap(Request request, String name) async {
    final Map<String, Payload> files;
    try {
      files = await _sitemaps.get('', (stale) async {
        try {
          return (await buildSitemaps(config.siteUrl, siteUrls(_content)), _sitemapTtl);
        } catch (e) {
          if (stale == null) rethrow;
          _reportFailure(AppFailure.from(e));
          return (stale, _retryTtl);
        }
      });
    } catch (e) {
      _reportFailure(AppFailure.from(e));
      return _text(503, 'Site haritası şu an hazırlanamıyor.', {'retry-after': '120'});
    }
    return files[name]?.respond(request) ?? _text(404, 'Dosya bulunamadı.');
  }

  // ── Ortak ───────────────────────────────────────────────────────────

  static Response _text(int status, String text, [Map<String, String> headers = const {}]) =>
      Response(status, body: '$text\n', headers: {'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store', ...headers});

  /// Kalıcı yönlendirme. Adres ileride geri değişebilir; tarayıcı bunu sorgusuz saklamasın.
  static Response _redirect(Request request, String path) {
    // `//kotu.test` başka bir siteye götürürdü.
    final local = path.replaceFirst(RegExp('^/+'), '/');
    return Response(301, headers: {'location': request.url.hasQuery ? '$local?${request.url.query}' : local, 'cache-control': alwaysRevalidate});
  }

  DateTime? _lastReport;
  var _skippedReports = 0;

  /// Sunucu kapalıyken günlük her istekte dolmasın: dakikada bir satır yazılır.
  void _reportFailure(AppFailure failure) {
    final last = _lastReport;
    if (last != null && _now().difference(last) < const Duration(minutes: 1)) {
      _skippedReports++;
      return;
    }
    log('Sunucudan içerik alınamadı: ${shorten('${failure.cause ?? failure}', 300)}${_skippedReports > 0 ? ' [$_skippedReports benzer hata yazılmadı]' : ''}');
    _lastReport = _now();
    _skippedReports = 0;
  }
}

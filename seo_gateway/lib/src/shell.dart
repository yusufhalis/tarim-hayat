import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'html.dart';
import 'seo_page.dart';

/// Betik kapalıysa açılış ekranı gizlenir ve metin okunur.
const _style = '<style>'
    '#seo{max-width:780px;margin:0 auto;padding:28px 20px 60px;color:#DCE7DF;font:16px/1.6 system-ui,"Segoe UI",sans-serif}'
    '#seo a{color:#8CF7BC}#seo img{max-width:100%;height:auto;border-radius:12px}'
    '</style><noscript><style>#splash{display:none}</style></noscript>';

/// Sayfa metninin ömrü:
///
/// * Açılırken açılış ekranının altındadır. Uygulama başlayamazsa (eski tarayıcı, yarım inen
///   betik) açılış ekranı kalkar ve metin okunur. Google da sayfayı böyle görür: her dosyanın
///   yalnızca ilk 2 MB'ını okur, `main.dart.js` 6 MB'tır
///   (developers.google.com/search/docs/crawling-indexing/googlebot).
/// * Uygulama ilk karesini çizince ekran okuyucuya, sayfa içi aramaya ve klavyeye kapanır.
/// * Ziyaretçinin ilk hareketinde (fare, dokunma, tuş, telefonu çevirme) sayfadan silinir.
///   İlk karede silinmez: arama motorları sayfayı betikler çalıştıktan SONRAKİ hâliyle dizine
///   ekler, uygulamayı çalıştırabilen bir arama motoru boş sayfa görürdü
///   (developers.google.com/search/docs/crawling-indexing/javascript/javascript-seo-basics).
const _script = '''
(function () {
  var signs = ['pointermove', 'pointerdown', 'touchstart', 'wheel', 'keydown', 'click', 'orientationchange', 'popstate'];
  var started = false;
  function remove() {
    signs.forEach(function (s) { removeEventListener(s, remove, true); });
    var text = document.getElementById('seo');
    if (text) text.remove();
  }
  function reveal(e) {
    var splash = document.getElementById('splash');
    if (!started && splash && (e.error || e.reason || e.target.tagName === 'SCRIPT')) splash.remove();
  }
  addEventListener('error', reveal, true);
  addEventListener('unhandledrejection', reveal);
  addEventListener('flutter-first-frame', function () {
    started = true;
    var text = document.getElementById('seo');
    if (!text) return;
    text.inert = true;
    text.setAttribute('aria-hidden', 'true');
    signs.forEach(function (s) { addEventListener(s, remove, { capture: true, passive: true }); });
  }, { once: true });
})();
''';

/// Derlenmiş `index.html`: genel başlık etiketleri ayıklanır, her sayfanın kendi
/// etiketleri ve metni araya yazılır.
class AppShell {
  AppShell._(this._head, this._body, this._tail, this.scriptHashes);

  /// [source] beklenen biçimde değilse [FormatException] atar.
  factory AppShell.parse(String source) {
    // Tarayıcı satır sonlarını `\n` yapar; CSP özeti de o hâliyle hesaplanır.
    final html = source.replaceAll('\r\n', '\n');
    final headEnd = html.indexOf('</head>');
    final bodyEnd = html.lastIndexOf('</body>');
    if (headEnd < 0 || bodyEnd < headEnd) throw const FormatException('index.html içinde </head> ya da </body> yok.');
    final head = _generalTags.fold(html.substring(0, headEnd), (text, tag) => text.replaceAll(tag, ''));
    return AppShell._(head, html.substring(headEnd, bodyEnd), html.substring(bodyEnd), [
      for (final m in _inlineScript.allMatches('$html<script>$_script</script>')) "'sha256-${base64.encode(sha256.convert(utf8.encode(m[1]!)).bytes)}'",
    ]);
  }

  static final _generalTags = [
    RegExp(r'<title>[^<]*</title>\s*'),
    RegExp(r'<meta\s+(?:name|property)="(?:description|robots|og:[^"]*|twitter:[^"]*)"[^>]*>\s*'),
    RegExp(r'<link\s+rel="canonical"[^>]*>\s*'),
  ];
  static final _inlineScript = RegExp(r'<script(?![^>]*\ssrc=)[^>]*>([\s\S]*?)</script>');

  final String _head;
  final String _body;
  final String _tail;

  /// Satır içi betiklerin `Content-Security-Policy` özetleri.
  final List<String> scriptHashes;

  /// [page] için tam belge; adresler [siteUrl] ile tamamlanır.
  String render(SeoPage page, String siteUrl) =>
      '$_head  ${page.headTags(siteUrl).join('\n  ')}\n  $_style\n$_body${el('main', page.body, {'id': 'seo'})}\n  <script>$_script</script>\n$_tail';
}

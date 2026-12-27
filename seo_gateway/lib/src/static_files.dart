import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'payload.dart';

const _types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.map': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.svg': 'image/svg+xml',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
  '.xml': 'application/xml; charset=utf-8',
};

/// Zaten sıkışık biçimler: gzip kazandırmaz, belleğe de alınmaz.
const _packedTypes = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.ico', '.woff', '.woff2'};

/// Tarayıcının kendisini hemen istediği büyük dosyalar; açılışta hazırlanır.
const _startupFiles = ['main.dart.js', 'flutter_bootstrap.js', 'canvaskit/chromium/canvaskit.wasm', 'canvaskit/chromium/canvaskit.js', 'canvaskit/canvaskit.wasm', 'canvaskit/canvaskit.js'];

/// Derlenmiş uygulamanın dosyaları.
///
/// Flutter dosya adlarına sürüm yazmaz: yeni sürümde `main.dart.js` aynı adresle değişir.
/// Bu yüzden betik, yazı tipi ve bildirim dosyaları her seferinde doğrulanır (değişmediyse
/// gövdesiz 304 döner); yalnızca fotoğraflar bir gün sorgusuz kullanılır.
class StaticFiles {
  /// [root]: `index.html` dosyasının bulunduğu klasör.
  StaticFiles(String root) : _root = p.normalize(p.absolute(root));

  final String _root;
  final _ready = <String, ({FileStat stat, Future<Payload> payload})>{};

  /// Sık istenen büyük dosyaları sırayla sıkıştırır.
  Future<void> warmUp() async {
    for (final file in _startupFiles) {
      await find(file.split('/'));
    }
  }

  /// Dosya; yoksa ya da yol klasörün dışına çıkıyorsa `null`.
  Future<Payload?> find(List<String> segments) async {
    if (segments.isEmpty || !segments.every(_isSafe)) return null;
    final path = p.joinAll([_root, ...segments]);
    if (!p.isWithin(_root, path)) return null;
    final stat = await FileStat.stat(path);
    if (stat.type != FileSystemEntityType.file) return null;
    // Windows büyük / küçük harf ayırmaz: `/MAIN.dart.js` ikinci bir kayıt açmasın.
    final key = p.canonicalize(path);
    var entry = _ready[key];
    if (entry == null || entry.stat.size != stat.size || entry.stat.modified != stat.modified) {
      entry = _ready[key] = (stat: stat, payload: _prepare(path, stat));
    }
    try {
      return await entry.payload;
    } on FileSystemException {
      // Dosya tam o sırada yenileniyor (yeni derleme): bir sonraki istek baştan okur.
      _ready.remove(key);
      return null;
    }
  }

  static Future<Payload> _prepare(String path, FileStat stat) async {
    final extension = p.extension(path).toLowerCase();
    final isPacked = _packedTypes.contains(extension);
    ({String tag, int length, Uint8List? packed}) read() {
      final bytes = File(path).readAsBytesSync();
      return (tag: contentTag(bytes), length: bytes.length, packed: isPacked ? null : compress(bytes, level: 9));
    }

    // 6 MB'lık betiği sıkıştırmak yarım saniye sürer; bu sırada öteki istekler beklemesin.
    final content = stat.size > 64 * 1024 ? await Isolate.run(read) : read();
    return Payload.file(
      File(path),
      contentType: _types[extension] ?? 'application/octet-stream',
      cacheControl: isPacked && !extension.startsWith('.woff') ? 'public, max-age=86400' : alwaysRevalidate,
      tag: content.tag,
      length: content.length,
      packed: content.packed,
    );
  }

  static final _unsafe = RegExp(r'[\x00-\x1f/\\:*?"<>|]|[. ]$|^\.(?!well-known$)|~\d');
  static final _device = RegExp(r'^(con|prn|aux|nul|com\d|lpt\d)(\.|$)', caseSensitive: false);

  /// Üst klasöre çıkan, gizli ya da işletim sisteminin özel saydığı ad mı? Windows gizli dosyayı
  /// kısa adıyla da açar (`LAST_B~1` → `.last_build_id`).
  static bool _isSafe(String segment) => segment.isNotEmpty && !_unsafe.hasMatch(segment) && !_device.hasMatch(segment);
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';

/// Her istekte sunucuya sorulan içerik: tarayıcı saklar ama kullanmadan önce [Payload.tag] ile doğrular.
const alwaysRevalidate = 'no-cache';

/// İçeriğin kısa özeti (`ETag`).
String contentTag(List<int> bytes) => base64Url.encode(sha256.convert(bytes).bytes.sublist(0, 15));

/// Sıkıştırır. Sıkışmayan içerikte `null` döner.
Uint8List? compress(List<int> bytes, {int level = 6}) {
  final packed = GZipCodec(level: level).encode(bytes) as Uint8List;
  return packed.length < bytes.length * 0.95 ? packed : null;
}

/// Gönderilmeye hazır içerik. Sıkıştırılmış hâli varsa bellekte tutulur, düz hâli
/// gerektiğinde ondan ya da dosyadan okunur.
class Payload {
  /// Bellekteki metin.
  factory Payload.text(String text, {required String contentType, int status = 200, String cacheControl = alwaysRevalidate, Map<String, String> headers = const {}}) {
    final bytes = utf8.encode(text);
    final packed = compress(bytes);
    // Başlıklar da özete girer: tarayıcılar güvenlik kuralını 304 yanıtından almaz, kural
    // değişince sayfa baştan inmelidir.
    return Payload._(
      status: status,
      contentType: contentType,
      cacheControl: cacheControl,
      headers: headers,
      tag: contentTag([...bytes, ...utf8.encode('$headers')]),
      length: bytes.length,
      packed: packed,
      open: () => Stream.value(packed == null ? bytes : gzip.decode(packed)),
    );
  }

  /// Diskteki dosya.
  Payload.file(File file, {required this.contentType, required this.cacheControl, required this.tag, required this.length, this.packed})
      : status = 200,
        headers = const {},
        _open = file.openRead;

  Payload._({required this.status, required this.contentType, required this.cacheControl, required this.headers, required this.tag, required this.length, required this.packed, required this._open});

  /// HTTP durumu.
  final int status;

  /// İçerik türü.
  final String contentType;

  /// `Cache-Control`.
  final String cacheControl;

  /// Bu içeriğe özgü başlıklar.
  final Map<String, String> headers;

  /// İçeriğin özeti.
  final String tag;

  /// Düz hâlinin boyu.
  final int length;

  /// Sıkıştırılmış hâli.
  final Uint8List? packed;

  final Stream<List<int>> Function() _open;

  /// [request] için yanıt: tarayıcıda aynısı varsa 304, `HEAD` isteğinde gövdesiz.
  Response respond(Request request) {
    final body = _acceptsGzip(request.headers['accept-encoding']) ? packed : null;
    final common = {
      ...headers,
      'cache-control': cacheControl,
      'etag': body == null ? '"$tag"' : '"$tag-gz"',
      if (packed != null) 'vary': 'Accept-Encoding',
    };
    if (status == 200 && _matches(request.headers['if-none-match'])) return Response.notModified(headers: common);
    return Response(
      status,
      // `HEAD`: `null` gövde content-length'i sıfırlardı.
      body: request.method == 'HEAD' ? const Stream<List<int>>.empty() : (body == null ? _open() : Stream<List<int>>.value(body)),
      headers: {
        ...common,
        'content-type': contentType,
        'content-length': '${body?.length ?? length}',
        if (body != null) 'content-encoding': 'gzip',
      },
    );
  }

  bool _matches(String? ifNoneMatch) =>
      ifNoneMatch != null && ifNoneMatch.split(',').map((x) => x.trim()).any((x) => x == '*' || RegExp(r'^(?:W/)?"([^"]*?)(?:-gz)?"$').firstMatch(x)?[1] == tag);
}

bool _acceptsGzip(String? header) {
  for (final part in (header ?? '').toLowerCase().split(',')) {
    final pieces = part.split(';').map((x) => x.trim()).toList();
    if (pieces.first != 'gzip') continue;
    final q = pieces.skip(1).where((x) => x.startsWith('q=')).firstOrNull;
    return q == null || (double.tryParse(q.substring(2)) ?? 0) > 0;
  }
  return false;
}

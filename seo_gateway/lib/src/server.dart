import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf.dart';

import 'gateway.dart';

/// Bir yanıtın en uzun süresi: en yavaş bağlantıda bile en büyük dosya iner, yarım kalan
/// istek ise sonsuza dek açık durmaz.
const _responseLimit = Duration(minutes: 15);

/// [Gateway]'i bir ağ adresinden sunar.
///
/// `shelf_io` kullanılmaz: sayfanın adresini `Host` ve `X-Forwarded-Host` başlıklarından kurar.
/// Bu başlıkları isteği gönderen yazar, içlerine yol da koyabilir; `main.dart.js` isteğine başka
/// bir dosya döndürtülür ve aradaki önbellek (Cloudflare gibi) onu herkese verirdi. Burada
/// yalnızca istek satırındaki yola bakılır.
class GatewayServer {
  GatewayServer._(this._server, this._gateway) : port = _server.port {
    _server.defaultResponseHeaders.clear();
    _server.listen(_serve);
  }

  /// Ayarlardaki ağ adresini dinlemeye başlar.
  static Future<GatewayServer> start(Gateway gateway) async => GatewayServer._(await HttpServer.bind(gateway.config.host, gateway.config.port), gateway);

  final HttpServer _server;
  final Gateway _gateway;

  /// Dinlenen port.
  final int port;

  /// Yeni bağlantı almaz; süren isteklerin bitmesini en çok [drain] kadar bekler.
  Future<void> close({Duration drain = const Duration(seconds: 10)}) async {
    await _server.close();
    final deadline = DateTime.now().add(drain);
    while (_server.connectionsInfo().active > 0 && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await _server.close(force: true);
  }

  Future<void> _serve(HttpRequest raw) async {
    final out = raw.response..deadline = _responseLimit;
    try {
      final response = await _gateway.handle(_read(raw));
      out.statusCode = response.statusCode;
      out.headers
        ..chunkedTransferEncoding = false
        ..date = DateTime.now();
      response.headersAll.forEach(out.headers.set);
      // shelf boş gövdeye "content-length: 0" yazar; 304 yanıtında bu, sayfanın kendisi boş
      // demektir ve yasaktır (RFC 9110, 8.6).
      if (response.statusCode == HttpStatus.notModified) out.headers.removeAll(HttpHeaders.contentLengthHeader);
      await out.addStream(response.read());
      await out.close();
    } on IOException {
      // Ziyaretçi sayfa inmeden ayrıldı ya da bağlantısı koptu.
    } catch (e, st) {
      _gateway.log('İstek yanıtlanamadı (${raw.uri.path}): $e\n$st');
      out.deadline = Duration.zero; // Bağlantı hemen kapanır.
    }
  }

  static Request _read(HttpRequest raw) {
    final headers = <String, List<String>>{};
    raw.headers.forEach((name, values) => headers[name] = values);
    final target = _target(raw.uri);
    final address = Uri.parse('http://gecit$target');
    if (_isReadable(address)) return Request(raw.method, address, headers: headers);
    // Uygulama, çözülemeyen bir adreste (`?q=%E7oban`) boş ekranda kalır: o harfler atılmış
    // adrese gönderilir.
    final repaired = Uri.parse('http://gecit${target.replaceAll(_nonAscii, '')}');
    return Request(raw.method, repaired, headers: headers, context: const {repairedAddress: true});
  }

  static final _nonAscii = RegExp('%[89a-f][0-9a-f]', caseSensitive: false);

  /// İstek satırındaki yol ve sorgu; varsa sunucu adı (`GET http://…/yol`) atılır.
  static String _target(Uri uri) {
    // `//ad/yol` da yoldur; `Uri` baştaki parçayı sunucu adı sanır.
    final path = uri.hasScheme || !uri.hasAuthority ? uri.path : '//${uri.authority}${uri.path}';
    return '${path.startsWith('/') ? '' : '/'}$path${uri.hasQuery ? '?${uri.query}' : ''}';
  }

  static bool _isReadable(Uri address) {
    try {
      address.pathSegments;
      address.queryParametersAll;
      return true;
    } on FormatException {
      return false;
    }
  }
}

// Geçici en küçük sürüm: Flutter Web derlemesini SPA geri dönüşüyle sunar.
// SEO ajanı bunu meta enjeksiyonu, sitemap ve önbellek başlıklarıyla genişletecek.
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_static/shelf_static.dart';

Future<void> main(List<String> args) async {
  final webRoot = args.isNotEmpty ? args[0] : '../apps/web/build/web';
  final port = args.length > 1
      ? int.parse(args[1])
      : int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;

  final staticHandler =
      createStaticHandler(webRoot, defaultDocument: 'index.html');
  final index = File('$webRoot/index.html');

  Future<Response> handler(Request request) async {
    final response = await staticHandler(request);
    final looksLikeFile = request.url.pathSegments.isNotEmpty &&
        request.url.pathSegments.last.contains('.');
    if (response.statusCode == 404 && !looksLikeFile) {
      return Response.ok(
        index.openRead(),
        headers: {
          'content-type': 'text/html; charset=utf-8',
          'cache-control': 'no-cache',
        },
      );
    }
    return response;
  }

  final server = await io.serve(handler, InternetAddress.loopbackIPv4, port);
  stdout.writeln('TarımHayat: $webRoot -> http://localhost:${server.port}');
}

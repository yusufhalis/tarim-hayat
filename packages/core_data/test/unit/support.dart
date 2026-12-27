import 'dart:convert';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

/// Ağa çıkmayan sunucu: gelen istekleri yazar, verilen yanıtları döndürür. Gerçek
/// Supabase istemcisi ve gerçek depolar bunun üstünde çalışır.
class FakeTransport {
  FakeTransport() {
    addTearDown(client.dispose);
  }

  static const url = 'http://sunucu.invalid';

  /// Veritabanı işlevinin adı ya da `/storage/…` gibi yol başlangıcı → yanıt. Değer
  /// [http.Response] ise aynen, `Exception` ise hata olarak, işlevse gövdeyle
  /// çağrılarak, değilse 200 ve JSON olarak döner.
  final replies = <String, Object?>{};

  final requests = <({String method, String path, Object? body})>[];

  late final client = SupabaseClient(url, 'anahtar', httpClient: MockClient(_answer), authOptions: const AuthClientOptions(autoRefreshToken: false));

  FileStore get files => FileStore(client);

  /// [fn] işlevine son giden gövde.
  JsonMap sent(String fn) => (requests.lastWhere((r) => r.path == fn).body! as Map).cast();

  Future<http.Response> _answer(http.Request request) async {
    final path = request.url.path.replaceFirst('/rest/v1/rpc/', '');
    Object? body = request.body;
    try {
      body = jsonDecode(request.body);
    } on FormatException {
      // Dosya yüklemesi gibi JSON olmayan gövde.
    }
    requests.add((method: request.method, path: path, body: body));
    final key = replies.keys.where((k) => k == path || k.startsWith('/') && path.startsWith(k)).firstOrNull;
    if (key == null) return http.Response('null', 200, request: request);
    var reply = replies[key];
    if (reply is Object? Function(Object? body)) reply = reply(body);
    if (reply is Exception) throw reply;
    if (reply is http.Response) return http.Response.bytes(reply.bodyBytes, reply.statusCode, headers: {'content-type': 'application/json; charset=utf-8'}, reasonPhrase: reply.reasonPhrase, request: request);
    return http.Response(jsonEncode(reply), 200, headers: {'content-type': 'application/json; charset=utf-8'}, request: request);
  }

  /// Oturum açar.
  Future<void> signIn([String id = 'uye-1']) async {
    String part(Object json) => base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final token = '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': id, 'exp': 4102444800})}.imza';
    replies['/auth/v1/token'] = {
      'access_token': token, 'token_type': 'bearer', 'expires_in': 3600, 'refresh_token': 'r', //
      'user': {'id': id, 'aud': 'authenticated', 'app_metadata': <String, dynamic>{}, 'user_metadata': <String, dynamic>{}, 'created_at': '2026-01-01T00:00:00Z'},
    };
    await client.auth.signInWithPassword(email: 'a@b.co', password: 'x');
  }
}

/// PostgREST'in hata yanıtı.
http.Response failure(int status, {required String code, required String message, String? details}) =>
    http.Response.bytes(utf8.encode(jsonEncode({'code': code, 'message': message, 'details': details, 'hint': null})), status);

/// [T] türünde, iletisi [text] içeren hata.
Matcher failsWith<T extends AppFailure>([String? text]) => throwsA(text == null ? isA<T>() : isA<T>().having((f) => f.message, 'ileti', contains(text)));

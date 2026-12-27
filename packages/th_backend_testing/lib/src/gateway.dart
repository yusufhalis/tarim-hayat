import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:postgres/postgres.dart';

import 'jwt.dart';
import 'sql.dart';

/// Hata yanıtı.
class _Reply implements Exception {
  _Reply(this.status, this.body);

  final int status;
  final Map<String, Object?> body;
}

/// Supabase geçidinin yerel karşılığı: `/rest/v1`, `/auth/v1`, `/storage/v1`,
/// `/realtime/v1`.
class Gateway {
  /// Geçidi oluşturur; [bind] ile dinlemeye başlar.
  Gateway({required this.db, required this.restPort, required this.secret, required this.sms, required this.emailAutoConfirm});

  /// Bütün telefonlara "gönderilen" kod.
  static const smsCode = '123456';

  /// Yönetici bağlantısı.
  final Connection db;

  /// PostgREST'in portu.
  final int restPort;

  /// Belirteç imza anahtarı.
  final String secret;

  /// SMS ile giriş açık mı?
  final bool sms;

  /// E-posta onayı beklemeden oturum açılsın mı?
  final bool emailAutoConfirm;

  late final HttpServer _server;
  final _http = http.Client();
  final _refresh = <String, String>{};
  final _files = <String, ({Uint8List bytes, String type})>{};

  /// "Gönderilen" e-postalar: `signup` (hesap onayı) ya da `recovery` (şifre yenileme).
  final mails = <({String email, String type, String tokenHash})>[];
  final _sockets = <WebSocket, Map<String, String?>>{};
  StreamSubscription<String>? _events;

  /// Herkese açık anahtar.
  late final String anonKey = signJwt({'role': 'anon', 'iss': 'yerel'}, secret);

  /// Adres.
  String get url => 'http://127.0.0.1:${_server.port}';

  /// [port] üzerinde dinler (0 = boş bir port).
  Future<void> bind(int port) async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server.listen((r) => unawaited(_handle(r)));
    _events = db.channels['th_realtime'].listen(_broadcast);
  }

  /// Kapatır.
  Future<void> close() async {
    await _events?.cancel();
    for (final s in _sockets.keys.toList()) {
      await s.close();
    }
    await _server.close(force: true);
    _http.close();
  }

  Future<void> _handle(HttpRequest r) async {
    final res = r.response;
    res.headers
      ..set('access-control-allow-origin', '*')
      ..set('access-control-allow-headers', '*, authorization')
      ..set('access-control-allow-methods', '*')
      ..set('access-control-expose-headers', '*');
    try {
      final path = r.uri.path;
      if (r.method == 'OPTIONS') {
        res.statusCode = 204;
      } else if (path == '/realtime/v1/websocket') {
        return await _realtime(r);
      } else if (path.startsWith('/rest/v1/')) {
        await _rest(r, path.substring('/rest/v1'.length));
      } else if (path.startsWith('/auth/v1/')) {
        await _auth(r, path.substring('/auth/v1/'.length));
      } else if (path.startsWith('/storage/v1/object')) {
        await _storage(r, path.substring('/storage/v1/object'.length));
      } else {
        res.statusCode = 404;
      }
    } on _Reply catch (e) {
      _json(res, e.body, status: e.status);
    } on Object catch (e, s) {
      stderr.writeln('geçit: ${r.method} ${r.uri} → $e\n$s');
      _json(res, {'message': '$e'}, status: 500);
    }
    try {
      await res.close();
    } on Object {
      // İstemci beklemeden kapatmış.
    }
  }

  void _json(HttpResponse res, Object? body, {int status = 200}) {
    res
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
  }

  Future<Map<String, dynamic>> _body(HttpRequest r) async {
    final text = await utf8.decodeStream(r);
    return text.isEmpty ? {} : (jsonDecode(text) as Map).cast<String, dynamic>();
  }

  Map<String, dynamic> _claims(HttpRequest r) {
    final token = (r.headers.value('authorization') ?? '').replaceFirst(RegExp('^Bearer ', caseSensitive: false), '');
    return verifyJwt(token, secret) ?? {'role': 'anon'};
  }

  // ── REST ──────────────────────────────────────────────────────────────────

  Future<void> _rest(HttpRequest r, String path) async {
    final req = http.Request(r.method, Uri.parse('http://127.0.0.1:$restPort$path${r.uri.hasQuery ? '?${r.uri.query}' : ''}'));
    r.headers.forEach((name, values) {
      if (!const {'host', 'content-length', 'connection', 'origin', 'accept-encoding'}.contains(name)) req.headers[name] = values.join(', ');
    });
    if (!(req.headers['authorization'] ?? '').contains('.')) req.headers['authorization'] = 'Bearer $anonKey';
    req.bodyBytes = await r.fold<BytesBuilder>(BytesBuilder(), (b, d) => b..add(d)).then((b) => b.takeBytes());
    final out = await _http.send(req);
    r.response.statusCode = out.statusCode;
    // Gövdesiz yanıtta parça işareti yazılmasın (bağlantı bozulur).
    if (out.statusCode == 204 || out.statusCode == 304) r.response.contentLength = 0;
    out.headers.forEach((k, v) {
      if (!const {'transfer-encoding', 'connection', 'access-control-allow-origin', 'content-length'}.contains(k)) r.response.headers.set(k, v);
    });
    await r.response.addStream(out.stream);
  }

  // ── Üyelik ────────────────────────────────────────────────────────────────

  _Reply _authError(int status, String code, String message) => _Reply(status, {'code': status, 'error_code': code, 'msg': message});

  String _hash(String password) => sha256.convert(utf8.encode('yerel:$password')).toString();

  Future<Map<String, dynamic>?> _user(String where, Object? value) async {
    final rows = await db.execute(numbered('select to_jsonb(u) from auth.users u where $where and deleted_at is null'), parameters: [value]);
    return rows.isEmpty ? null : (rows.first.first! as Map).cast<String, dynamic>();
  }

  Map<String, Object?> _userJson(Map<String, dynamic> u) => {
        'id': u['id'],
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': u['email'] ?? '',
        'phone': u['phone'] ?? '',
        'email_confirmed_at': u['email_confirmed_at'],
        'phone_confirmed_at': u['phone_confirmed_at'],
        'created_at': u['created_at'],
        'updated_at': u['updated_at'],
        'last_sign_in_at': u['last_sign_in_at'],
        'app_metadata': u['raw_app_meta_data'],
        'user_metadata': u['raw_user_meta_data'],
        'identities': [
          {'identity_id': u['id'], 'id': u['id'], 'user_id': u['id'], 'identity_data': {'sub': u['id']}, 'provider': 'email', 'created_at': u['created_at'], 'last_sign_in_at': u['created_at'], 'updated_at': u['created_at']},
        ],
      };

  Map<String, Object?> _session(Map<String, dynamic> u) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final refresh = base64Url.encode(List.generate(18, (_) => Random.secure().nextInt(256)));
    _refresh[refresh] = u['id'] as String;
    return {
      'access_token': signJwt({
        'sub': u['id'],
        'role': 'authenticated',
        'aud': 'authenticated',
        'email': u['email'] ?? '',
        'phone': u['phone'] ?? '',
        'is_anonymous': false,
        'session_id': u['id'],
        'iat': now,
        'exp': now + 3600,
      }, secret),
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': now + 3600,
      'refresh_token': refresh,
      'user': _userJson(u),
    };
  }

  Future<Map<String, dynamic>> _insertUser({String? email, String? phone, String? password, Map<dynamic, dynamic>? data, bool confirmed = true}) async {
    try {
      final rows = await db.execute(
        numbered(r'insert into auth.users (email, phone, encrypted_password, raw_user_meta_data, raw_app_meta_data, email_confirmed_at) '
          r"values ($1, $2, $3, $4::jsonb, '{}'::jsonb, case when $5::boolean then now() end) returning to_jsonb(users)"),
        parameters: [email, phone, password == null ? null : _hash(password), jsonEncode(data ?? const {}), email != null && confirmed],
      );
      return (rows.first.first! as Map).cast<String, dynamic>();
    } on ServerException catch (e) {
      stderr.writeln('geçit: kayıt tetikleyicisi → ${e.message} ${e.detail ?? ''}');
      throw _authError(500, 'unexpected_failure', 'Database error saving new user');
    }
  }

  String? _phone(Object? value) => value == null || '$value'.isEmpty ? null : '$value'.replaceAll(RegExp(r'\D'), '');

  void _mail(String email, String type) => mails.add((email: email, type: type, tokenHash: List.generate(28, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join()));

  /// E-postadaki tek kullanımlık bağlantı: hesabı onaylar ve oturum açar.
  Future<Map<String, dynamic>?> _openMail(Object? tokenHash) async {
    final i = mails.indexWhere((m) => m.tokenHash == tokenHash);
    if (i < 0) return null;
    final email = mails.removeAt(i).email;
    await db.execute(numbered(r'update auth.users set email_confirmed_at = coalesce(email_confirmed_at, now()) where email = $1'), parameters: [email]);
    return _user(r'email = $1', email);
  }

  Future<void> _auth(HttpRequest r, String action) async {
    final res = r.response;
    switch ((r.method, action)) {
      case ('GET', 'settings'):
        _json(res, {
          'external': {'email': true, 'phone': sms, 'google': false},
          'disable_signup': false,
          'mailer_autoconfirm': emailAutoConfirm,
          'phone_autoconfirm': false,
        });
      case ('POST', 'signup'):
        final b = await _body(r);
        final email = (b['email'] as String?)?.toLowerCase();
        if ('${b['password'] ?? ''}'.length < 8) throw _authError(422, 'weak_password', 'Password should be at least 8 characters.');
        if (await _user(r'email = $1', email) != null) {
          if (emailAutoConfirm) throw _authError(422, 'user_already_exists', 'User already registered');
          return _json(res, {'id': '00000000-0000-0000-0000-000000000000', 'aud': 'authenticated', 'email': email, 'created_at': DateTime.now().toIso8601String(), 'identities': <Object>[], 'app_metadata': <String, Object>{}, 'user_metadata': <String, Object>{}});
        }
        final u = await _insertUser(email: email, password: b['password'] as String?, data: b['data'] as Map?, confirmed: emailAutoConfirm);
        if (!emailAutoConfirm) _mail(email!, 'signup');
        _json(res, emailAutoConfirm ? _session(u) : _userJson(u));
      case ('POST', 'token'):
        final b = await _body(r);
        if (r.uri.queryParameters['grant_type'] == 'refresh_token') {
          final id = _refresh.remove(b['refresh_token']);
          final u = id == null ? null : await _user(r'id = $1::uuid', id);
          if (u == null) throw _authError(400, 'refresh_token_not_found', 'Invalid Refresh Token');
          return _json(res, _session(u));
        }
        final u = b['email'] != null ? await _user(r'email = $1', '${b['email']}'.toLowerCase()) : await _user(r'phone = $1', _phone(b['phone']));
        if (u == null || u['encrypted_password'] != _hash('${b['password']}')) throw _authError(400, 'invalid_credentials', 'Invalid login credentials');
        if (u['email_confirmed_at'] == null && u['phone_confirmed_at'] == null) throw _authError(400, 'email_not_confirmed', 'Email not confirmed');
        _json(res, _session(u));
      case ('POST', 'otp'):
        if (!sms) throw _authError(400, 'phone_provider_disabled', 'Unsupported phone provider');
        final b = await _body(r);
        final phone = _phone(b['phone']);
        if (await _user(r'phone = $1', phone) == null) {
          if (b['create_user'] == false) throw _authError(422, 'otp_disabled', 'Signups not allowed for otp');
          await _insertUser(phone: phone, data: b['data'] as Map?);
        }
        _json(res, <String, Object?>{});
      case ('POST', 'verify'):
        final b = await _body(r);
        if (b['token_hash'] != null) {
          final u = await _openMail(b['token_hash']);
          if (u == null) throw _authError(403, 'otp_expired', 'Email link is invalid or has expired');
          return _json(res, _session(u));
        }
        if (b['token'] != smsCode) throw _authError(403, 'otp_expired', 'Token has expired or is invalid');
        final phone = _phone(b['phone']);
        await db.execute(numbered(r'update auth.users set phone_confirmed_at = coalesce(phone_confirmed_at, now()) where phone = $1'), parameters: [phone]);
        final u = await _user(r'phone = $1', phone);
        if (u == null) throw _authError(403, 'otp_expired', 'Token has expired or is invalid');
        _json(res, _session(u));
      case ('GET', 'user') || ('PUT', 'user'):
        final id = _claims(r)['sub'];
        if (id == null) throw _authError(401, 'no_authorization', 'This endpoint requires a Bearer token');
        if (r.method == 'PUT') {
          final b = await _body(r);
          if (b['password'] != null) {
            await db.execute(numbered(r'update auth.users set encrypted_password = $2 where id = $1::uuid'), parameters: [id, _hash('${b['password']}')]);
          }
          if (b['phone'] != null) {
            if (!sms) throw _authError(400, 'phone_provider_disabled', 'Unsupported phone provider');
            await db.execute(numbered(r'update auth.users set phone = $2 where id = $1::uuid'), parameters: [id, _phone(b['phone'])]);
          }
        }
        final u = await _user(r'id = $1::uuid', id);
        if (u == null) throw _authError(403, 'user_not_found', 'User from sub claim in JWT does not exist');
        _json(res, _userJson(u));
      case ('POST', 'logout'):
        res.statusCode = 204;
      case ('POST', 'recover') || ('POST', 'resend'):
        final email = '${(await _body(r))['email'] ?? ''}'.toLowerCase();
        final u = await _user(r'email = $1', email);
        if (u != null && (action == 'recover' || u['email_confirmed_at'] == null)) _mail(email, action == 'recover' ? 'recovery' : 'signup');
        _json(res, <String, Object?>{});
      default:
        throw _authError(404, 'not_found', 'yerel geçitte yok: ${r.method} $action');
    }
  }

  // ── Dosyalar ──────────────────────────────────────────────────────────────

  _Reply _storageError(int status, String error, String message) => _Reply(400, {'statusCode': '$status', 'error': error, 'message': message});

  /// [body]'yi istek sahibinin yetkisiyle (RLS açık) çalıştırır.
  Future<T> _asUser<T>(Map<String, dynamic> claims, Future<T> Function(TxSession tx) body) => db.runTx((tx) async {
        await tx.execute(numbered(r"select set_config('request.jwt.claims', $1, true), set_config('role', $2, true)"), parameters: [jsonEncode(claims), claims['role'] ?? 'anon']);
        return body(tx);
      });

  Future<void> _storage(HttpRequest r, String path) async {
    final res = r.response;
    final parts = path.split('/').where((s) => s.isNotEmpty).map(Uri.decodeComponent).toList();
    final claims = _claims(r);

    Future<bool> visible(String bucket, String name) => _asUser(claims, (tx) async {
          return (await tx.execute(numbered(r'select 1 from storage.objects where bucket_id = $1 and name = $2'), parameters: [bucket, name])).isNotEmpty;
        });
    void send(String key) {
      final f = _files[key];
      if (f == null) throw _storageError(404, 'not_found', 'Object not found');
      res
        ..headers.contentType = ContentType.parse(f.type)
        ..headers.set('cache-control', 'max-age=3600')
        ..add(f.bytes);
    }

    switch (r.method) {
      case 'GET' when parts.first == 'public':
        final public = await db.execute(numbered(r'select 1 from storage.buckets where id = $1 and public'), parameters: [parts[1]]);
        if (public.isEmpty) throw _storageError(404, 'Bucket not found', 'Bucket not found');
        send(parts.skip(1).join('/'));
      case 'GET' when parts.first == 'sign':
        final key = parts.skip(1).join('/');
        if (verifyJwt(r.uri.queryParameters['token'] ?? '', secret)?['url'] != key) throw _storageError(400, 'InvalidJWT', 'invalid signature');
        send(key);
      case 'GET':
        final p = parts.first == 'authenticated' ? parts.skip(1).toList() : parts;
        if (!await visible(p.first, p.skip(1).join('/'))) throw _storageError(404, 'not_found', 'Object not found');
        send(p.join('/'));
      case 'POST' when parts.first == 'sign':
        final bucket = parts[1];
        final name = parts.skip(2).join('/');
        if (!await visible(bucket, name)) throw _storageError(404, 'not_found', 'Object not found');
        final expires = (await _body(r))['expiresIn'] as int? ?? 60;
        final token = signJwt({'url': '$bucket/$name', 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + expires}, secret);
        _json(res, {'signedURL': '/object/sign/$bucket/$name?token=$token'});
      case 'POST' when parts.first == 'list':
        final b = await _body(r);
        final prefix = '${b['prefix'] ?? ''}'.replaceAll(RegExp(r'^/+|/+$'), '');
        final rows = await _asUser(
          claims,
          (tx) => tx.execute(
            numbered(r"select jsonb_build_object('id', id, 'name', storage.filename(name), 'created_at', created_at, 'updated_at', updated_at, 'last_accessed_at', last_accessed_at, 'metadata', metadata) "
              r"from storage.objects where bucket_id = $1 and array_to_string(storage.foldername(name), '/') = $2 order by name limit $3 offset $4"),
            parameters: [parts[1], prefix, b['limit'] ?? 100, b['offset'] ?? 0],
          ),
        );
        _json(res, [for (final row in rows) row.first]);
      case 'DELETE' when parts.length == 1:
        final names = ((await _body(r))['prefixes'] as List).cast<String>();
        final rows = await _asUser(claims, (tx) async {
          // Satır silmeye yalnızca Depolama API'sinin açtığı bu ayarla izin verilir.
          await tx.execute("select set_config('storage.allow_delete_query', 'true', true)");
          return tx.execute(
            numbered(r"delete from storage.objects where bucket_id = $1 and name = any($2::text[]) returning jsonb_build_object('name', name, 'bucket_id', bucket_id)"),
            parameters: [parts.first, TypedValue(Type.textArray, names)],
          );
        });
        for (final row in rows) {
          _files.remove('${parts.first}/${(row.first! as Map)['name']}');
        }
        _json(res, [for (final row in rows) row.first]);
      case 'POST' || 'PUT':
        await _upload(r, parts.first, parts.skip(1).join('/'), claims);
      default:
        throw _storageError(404, 'not_found', 'yerel geçitte yok: ${r.method} $path');
    }
  }

  Future<void> _upload(HttpRequest r, String bucket, String name, Map<String, dynamic> claims) async {
    late Uint8List bytes;
    var type = 'application/octet-stream';
    final boundary = r.headers.contentType?.parameters['boundary'];
    if (boundary == null) {
      bytes = await r.fold<BytesBuilder>(BytesBuilder(), (b, d) => b..add(d)).then((b) => b.takeBytes());
      type = r.headers.contentType?.mimeType ?? type;
    } else {
      await for (final part in MimeMultipartTransformer(boundary).bind(r)) {
        final data = await part.fold<BytesBuilder>(BytesBuilder(), (b, d) => b..add(d)).then((b) => b.takeBytes());
        if ((part.headers['content-disposition'] ?? '').contains('filename')) {
          bytes = data;
          type = part.headers['content-type'] ?? type;
        }
      }
    }
    final info = await db.execute(numbered(r'select file_size_limit, allowed_mime_types from storage.buckets where id = $1'), parameters: [bucket]);
    if (info.isEmpty) throw _storageError(404, 'Bucket not found', 'Bucket not found');
    final limit = info.first[0] as int?;
    final types = (info.first[1] as List?)?.cast<String>();
    if (limit != null && bytes.length > limit) throw _storageError(413, 'Payload too large', 'The object exceeded the maximum allowed size');
    if (types != null && !types.contains(type)) throw _storageError(415, 'invalid_mime_type', 'mime type $type is not supported');
    try {
      await _asUser(
        claims,
        (tx) => tx.execute(
          numbered(r'insert into storage.objects (bucket_id, name, owner, owner_id, metadata) values ($1, $2, $3::uuid, $4, $5::jsonb)'),
          parameters: [bucket, name, claims['sub'], claims['sub'], jsonEncode({'size': bytes.length, 'mimetype': type})],
        ),
      );
    } on ServerException catch (e) {
      if (e.code == '23505') throw _storageError(409, 'Duplicate', 'The resource already exists');
      if (e.code == '42501') throw _storageError(403, 'Unauthorized', 'new row violates row-level security policy');
      rethrow;
    }
    _files['$bucket/$name'] = (bytes: bytes, type: type);
    _json(r.response, {'Id': name, 'Key': '$bucket/$name'});
  }

  // ── Canlı kanal ───────────────────────────────────────────────────────────

  Future<void> _realtime(HttpRequest r) async {
    final socket = await WebSocketTransformer.upgrade(r);
    _sockets[socket] = {};
    socket.listen(
      (raw) => unawaited(_frame(socket, jsonDecode(raw as String) as List<dynamic>)),
      onDone: () => _sockets.remove(socket),
      onError: (Object _) => _sockets.remove(socket),
    );
  }

  Future<void> _frame(WebSocket socket, List<dynamic> frame) async {
    final [joinRef, ref, topic, event, payload] = frame;
    void reply(String status, Map<String, Object?> response) => socket.add(jsonEncode([joinRef, ref, topic, 'phx_reply', {'status': status, 'response': response}]));
    switch (event) {
      case 'heartbeat':
        reply('ok', {});
      case 'phx_join':
        final name = (topic as String).replaceFirst('realtime:', '');
        final private = ((payload as Map)['config'] as Map?)?['private'] == true;
        final claims = verifyJwt('${payload['access_token'] ?? ''}', secret) ?? {'role': 'anon'};
        if (private && !await _mayRead(name, claims)) {
          return reply('error', {'reason': 'Unauthorized: You do not have permissions to read from this Channel topic: $name'});
        }
        _sockets[socket]?[topic] = joinRef as String?;
        reply('ok', {'postgres_changes': <Object>[]});
      case 'phx_leave':
        _sockets[socket]?.remove(topic);
        reply('ok', {});
    }
  }

  /// `realtime.messages` politikasını gerçek hizmet gibi dener: kanala bir satır
  /// yazar, üyenin yetkisiyle okur, geri alır.
  Future<bool> _mayRead(String topic, Map<String, dynamic> claims) async {
    var allowed = false;
    try {
      await db.runTx((tx) async {
        await tx.execute('alter table realtime.messages disable trigger th_local_notify');
        await tx.execute(numbered(r"insert into realtime.messages (topic, extension, event, private) values ($1, 'broadcast', 'deneme', true)"), parameters: [topic]);
        await tx.execute(
          numbered(r"select set_config('request.jwt.claims', $1, true), set_config('realtime.topic', $2, true), set_config('role', $3, true)"),
          parameters: [jsonEncode(claims), topic, claims['role'] ?? 'anon'],
        );
        allowed = (await tx.execute(numbered(r"select 1 from realtime.messages where topic = $1 and event = 'deneme'"), parameters: [topic])).isNotEmpty;
        await tx.rollback();
      });
    } on Object catch (e) {
      if (e is ServerException) return false;
    }
    return allowed;
  }

  void _broadcast(String raw) {
    final m = jsonDecode(raw) as Map;
    final topic = 'realtime:${m['topic']}';
    for (final e in _sockets.entries) {
      if (e.value.containsKey(topic)) {
        e.key.add(jsonEncode([null, null, topic, 'broadcast', {'type': 'broadcast', 'event': m['event'], 'payload': m['payload']}]));
      }
    }
  }
}

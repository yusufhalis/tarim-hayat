import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:postgres/postgres.dart';
import 'package:supabase/supabase.dart';

import 'gateway.dart';
import 'jwt.dart';
import 'sql.dart';

/// Test üyesi: gerçek kayıt akışından geçmiş, oturumu açık istemci.
typedef TestUser = ({String id, SupabaseClient client, String email, String? phone, String password});

/// Tek testlik backend. Bkz. [LocalBackend.start].
class LocalBackend {
  LocalBackend._(this.database, this._admin, this._postgrest, this._gateway, this._keepDatabase, this._log);

  /// Veritabanı adı.
  final String database;

  final Connection _admin;
  final Process _postgrest;
  final Gateway _gateway;
  final bool _keepDatabase;
  final StringBuffer _log;
  final _clients = <SupabaseClient>[];
  var _n = 0;

  /// SMS ile gelen kodun yerine geçen sabit kod.
  static const smsCode = Gateway.smsCode;

  /// Geçidin adresi (`SUPABASE_URL`).
  String get url => _gateway.url;

  /// "Gönderilen" onay ve şifre yenileme e-postaları.
  List<({String email, String type, String tokenHash})> get mails => _gateway.mails;

  /// Herkese açık anahtar (`SUPABASE_KEY`).
  String get anonKey => _gateway.anonKey;

  /// PostgREST günlüğü (hata ayıklama).
  String get log => _log.toString();

  /// Backend'i başlatır.
  ///
  /// Migration + tohumlar bir kez şablon veritabanına kurulur (dosyalar
  /// değişince yenilenir); her başlatma onun kopyasında çalışır. [database]
  /// verilirse o ad kullanılır, varsa yeniden oluşturulmaz ve kapanınca
  /// silinmez.
  static Future<LocalBackend> start({String? database, int port = 0, bool sms = true, bool emailAutoConfirm = true}) async {
    final repo = repoRoot();
    final name = database ?? 'th_it_${pid}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    // Aynı anda koşan test dosyaları şablonu bir kez kursun.
    final lock = await File(p.join(repo, '.devtools', 'locks', 'sablon.kilit')).open(mode: FileMode.append);
    await lock.lock(FileLock.blockingExclusive);
    try {
      final template = await _template(repo);
      final server = await _connect('postgres');
      try {
        final exists = (await server.execute(Sql.named('select 1 from pg_database where datname = @n'), parameters: {'n': name})).isNotEmpty;
        if (!exists) await server.execute('create database "$name" template "$template"');
      } finally {
        await server.close();
      }
    } finally {
      await lock.close();
    }

    final admin = await _connect(name);
    await admin.execute(_notifyFunction);
    await admin.execute('create or replace trigger th_local_notify after insert on realtime.messages for each row execute function realtime.th_local_notify()');

    const secret = 'yalnizca-yerel-test-icin-en-az-32-karakter-gizli-anahtar';
    final restPort = await _freePort();
    final log = StringBuffer();
    final postgrest = await Process.start(
      p.join(repo, '.devtools', 'postgrest', Platform.isWindows ? 'postgrest.exe' : 'postgrest'),
      const [],
      environment: {
        'PGRST_DB_URI': 'postgres://authenticator:authenticator@$_pgHost:$_pgPort/$name',
        // libpq kitaplığı PostgreSQL klasöründedir.
        'PATH': '${p.join(repo, '.devtools', 'pgsql', 'bin')}${Platform.isWindows ? ';' : ':'}${Platform.environment['PATH']}',
        'PGRST_DB_SCHEMAS': 'public',
        'PGRST_DB_ANON_ROLE': 'anon',
        'PGRST_DB_EXTRA_SEARCH_PATH': 'public,extensions',
        'PGRST_DB_MAX_ROWS': '1000',
        'PGRST_DB_POOL': '5',
        'PGRST_JWT_SECRET': secret,
        'PGRST_SERVER_HOST': '127.0.0.1',
        'PGRST_SERVER_PORT': '$restPort',
        'PGRST_LOG_LEVEL': 'error',
      },
    );
    // Windows sistem iletileri UTF-8 olmayabilir.
    const decoder = Utf8Decoder(allowMalformed: true);
    postgrest.stdout.transform(decoder).listen(log.write);
    postgrest.stderr.transform(decoder).listen(log.write);
    try {
      await _waitReady(postgrest, restPort, log);
    } on StateError {
      postgrest.kill();
      await admin.close();
      if (database == null) await _drop(name);
      rethrow;
    }

    final gateway = Gateway(db: admin, restPort: restPort, secret: secret, sms: sms, emailAutoConfirm: emailAutoConfirm);
    await gateway.bind(port);
    return LocalBackend._(name, admin, postgrest, gateway, database != null, log);
  }

  /// Oturumsuz istemci.
  SupabaseClient anonClient() {
    final client = SupabaseClient(url, anonKey, authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit));
    _clients.add(client);
    return client;
  }

  /// Üye açar (gerçek kayıt uçlarından) ve oturumlu istemcisini döndürür.
  Future<TestUser> createUser({
    String fullName = 'Deneme Üye',
    String role = 'producer',
    String? email,
    String? phone,
    int? provinceId = 25,
    int? districtId,
    Map<String, Object?> metadata = const {},
  }) async {
    final client = anonClient();
    final address = email ?? 'uye${++_n}@ornek.test';
    const password = 'Deneme1234';
    final res = await client.auth.signUp(
      email: address,
      password: password,
      data: {
        'full_name': fullName,
        'role': role,
        'phone': ?phone,
        'province_id': ?provinceId,
        'district_id': ?districtId,
        'kvkk_consent': true,
        'kvkk_version': '1',
        ...metadata,
      },
    );
    return (id: res.user!.id, client: client, email: address, phone: phone, password: password);
  }

  /// Üyeyi personel yapar (`moderator` ya da `admin`).
  Future<void> makeStaff(String userId, {String role = 'admin'}) =>
      sql(r'insert into private.staff (user_id, role) values ($1::uuid, $2) on conflict (user_id) do update set role = excluded.role', [userId, role]);

  /// Yönetici yetkisiyle SQL çalıştırır (`$1`, `$2` … parametreli).
  Future<List<List<Object?>>> sql(String query, [List<Object?> params = const []]) async =>
      (await _admin.execute(params.isEmpty ? query : numbered(query), parameters: params.isEmpty ? null : params)).map((r) => r.toList()).toList();

  /// Her şeyi kapatır; veritabanı kopyasını siler.
  Future<void> dispose() async {
    for (final c in _clients) {
      await c.dispose();
    }
    await _gateway.close();
    _postgrest.kill();
    await _postgrest.exitCode;
    await _admin.close();
    if (!_keepDatabase) await _drop(database);
  }

  static Future<void> _drop(String database) async {
    final server = await _connect('postgres');
    await server.execute('drop database if exists "$database" with (force)');
    await server.close();
  }

  static String get _pgHost => Platform.environment['PGHOST'] ?? '127.0.0.1';
  static int get _pgPort => int.parse(Platform.environment['PGPORT'] ?? '54329');

  static Future<Connection> _connect(String database) => Connection.open(
        Endpoint(host: _pgHost, port: _pgPort, database: database, username: 'postgres'),
        settings: const ConnectionSettings(sslMode: SslMode.disable, connectTimeout: Duration(seconds: 10)),
      );

  /// Deponun kökü (bulunulan klasörden yukarı doğru aranır).
  static String repoRoot() {
    var dir = Directory.current;
    while (!Directory(p.join(dir.path, 'supabase', 'migrations')).existsSync()) {
      final parent = dir.parent;
      if (parent.path == dir.path) throw StateError('Depo kökü bulunamadı (supabase/migrations yok): ${Directory.current.path}');
      dir = parent;
    }
    return dir.path;
  }

  /// Migration ve tohumların özetine bağlı şablon veritabanı.
  static Future<String> _template(String repo) async {
    final files = [
      for (final dir in ['supabase/tests/shim', 'supabase/migrations', 'supabase/seed'])
        ...Directory(p.join(repo, dir)).listSync().whereType<File>().where((f) => f.path.endsWith('.sql')),
    ]..sort((a, b) => a.path.compareTo(b.path));
    final hash = md5.convert([for (final f in files) ...f.readAsBytesSync()]).toString().substring(0, 12);
    final name = 'th_tmpl_$hash';
    final server = await _connect('postgres');
    try {
      final all = [for (final r in await server.execute("select datname from pg_database where datname like 'th_tmpl_%'")) r.first! as String];
      if (all.contains(name)) return name;
      for (final old in all) {
        await server.execute('drop database if exists "$old" with (force)');
      }
    } finally {
      await server.close();
    }
    const gitBash = r'C:\Program Files\Git\bin\bash.exe';
    final bash = Platform.isWindows && File(gitBash).existsSync() ? gitBash : 'bash';
    final res = await Process.run(bash, ['supabase/tests/run_local.sh', name, '--no-tests', '--keep', '--quiet'], workingDirectory: repo, stdoutEncoding: utf8, stderrEncoding: utf8);
    if (res.exitCode != 0) throw StateError('Şablon veritabanı kurulamadı:\n${res.stdout}\n${res.stderr}');
    return name;
  }

  static Future<int> _freePort() async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = s.port;
    await s.close();
    return port;
  }

  static Future<void> _waitReady(Process process, int port, StringBuffer log) async {
    int? exit;
    unawaited(process.exitCode.then((c) => exit = c));
    final watch = Stopwatch()..start();
    while (exit == null && watch.elapsed < const Duration(seconds: 20)) {
      try {
        final res = await http.get(Uri.parse('http://127.0.0.1:$port/provinces?select=id&limit=1'));
        if (res.statusCode == 200) return;
      } on Exception {
        // Henüz dinlemiyor.
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError('PostgREST başlamadı (çıkış kodu: ${exit ?? 'yok'}):\n$log');
  }

  static const _notifyFunction = r'''
create or replace function realtime.th_local_notify() returns trigger language plpgsql as $$
begin
  perform pg_notify('th_realtime', json_build_object('topic', new.topic, 'event', new.event, 'payload', new.payload)::text);
  return null;
end $$''';
}

/// Kullanıcı kimliğiyle imzalı belirteç (yalnızca test).
String testToken(String userId, String secret) => signJwt({'sub': userId, 'role': 'authenticated', 'aud': 'authenticated'}, secret);

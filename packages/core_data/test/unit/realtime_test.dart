// Canlı kanal, gerçek bir WebSocket sunucusuyla: sunucu geri çevirse ya da kapatsa da kanal geri gelir.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

/// Realtime 2.0 iletisi: `[katılma no, ileti no, konu, olay, yük]`.
class _Server {
  _Server(this._http) {
    _http.transform(WebSocketTransformer()).listen((socket) {
      _socket = socket;
      socket.listen((raw) {
        final [joinRef, ref, topic, event, _] = jsonDecode(raw as String) as List;
        if (event == 'phx_join') {
          _join = (joinRef: '$joinRef', topic: '$topic');
          joins++;
        }
        if (_stopped) return;
        final refused = event == 'phx_join' && refusals > 0;
        if (refused) refusals--;
        socket.add(
          jsonEncode([
            joinRef,
            ref,
            topic,
            'phx_reply',
            {
              'status': refused ? 'error' : 'ok',
              'response': refused ? {'reason': 'InvalidJWTToken: Token has expired 90 seconds ago'} : <String, Object?>{},
            },
          ]),
        );
      });
    });
  }

  static Future<_Server> start() async => _Server(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _http;
  WebSocket? _socket;
  bool _stopped = false;
  ({String joinRef, String topic})? _join;

  /// Geri çevrilecek katılma isteği sayısı.
  int refusals = 0;
  int joins = 0;

  Uri get address => Uri.parse('http://127.0.0.1:${_http.port}');

  void send(String event, Map<String, Object?> payload) => _socket!.add(jsonEncode([_join!.joinRef, null, _join!.topic, event, payload]));

  Future<void> stop() async {
    _stopped = true;
    await _socket?.close();
    await _http.close(force: true);
  }
}

void main() {
  late _Server server;
  late SupabaseClient client;
  late RealtimeHub hub;
  late List<String> seen;

  Future<void> open({int refusals = 0}) async {
    server = await _Server.start();
    server.refusals = refusals;
    client = SupabaseClient('${server.address}', 'anahtar', authOptions: const AuthClientOptions(autoRefreshToken: false));
    hub = RealtimeHub(client, 'u1', firstRetry: const Duration(milliseconds: 40));
    seen = [];
    hub.reconnected.listen((_) => seen.add('yeniden'));
    hub.events.listen((e) => seen.add('${e.name} ${e.payload['conversation_id']}'));
    addTearDown(() async {
      await hub.dispose();
      await client.dispose();
      await server.stop();
    });
  }

  /// [done] olana kadar bekler (en çok 5 sn).
  Future<void> until(bool Function() done) async {
    final watch = Stopwatch()..start();
    while (!done()) {
      if (watch.elapsed > const Duration(seconds: 5)) fail('Beklenen olmadı: $seen, ${server.joins} katılma');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  void message(String conversation) => server.send('broadcast', {
        'type': 'broadcast',
        'event': 'message.new',
        'payload': {'conversation_id': conversation},
      });

  test('ilk bağlantı haber vermez, olay dinleyene ulaşır', () async {
    await open();
    await until(() => server.joins == 1);
    message('c1');
    await until(() => seen.isNotEmpty);
    expect(seen, ['message.new c1']);
  });

  test('süresi dolmuş anahtar yüzünden geri çevrilen kanal yeniden istenir ve kaçanlar için haber verilir', () async {
    await open(refusals: 2);
    await until(() => seen.isNotEmpty);
    expect(server.joins, 3);
    message('c2');
    await until(() => seen.length == 2);
    expect(seen, ['yeniden', 'message.new c2']);
  });

  test('sunucunun kapattığı kanal yeniden açılır', () async {
    await open();
    await until(() => server.joins == 1);
    message('c3');
    await until(() => seen.isNotEmpty);
    server.send('phx_close', const {});
    await until(() => seen.length == 2);
    message('c4');
    await until(() => seen.length == 3);
    expect(seen, ['message.new c3', 'yeniden', 'message.new c4']);
  });

  test('kapatılan kanal bir daha istenmez', () async {
    await open(refusals: 100);
    await until(() => server.joins == 1);
    await hub.dispose();
    final joins = server.joins;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(server.joins, joins);
  });
}

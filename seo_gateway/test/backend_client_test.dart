import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seo_gateway/src/backend_client.dart';
import 'package:test/test.dart';

void main() {
  var now = DateTime.utc(2026, 12, 25);
  var isDown = true;
  var sent = 0;
  late BackendClient client;
  setUp(() {
    isDown = true;
    sent = 0;
    client = BackendClient(
      MockClient((request) async {
        sent++;
        return isDown ? throw http.ClientException('bağlantı kurulamadı') : http.Response('tamam', 200);
      }),
      now: () => now,
    );
  });

  Future<bool> ask() async {
    try {
      return (await client.get(Uri.parse('https://deneme.supabase.co/'))).statusCode == 200;
    } on http.ClientException {
      return false;
    }
  }

  test('art arda yanıt gelmezse ara verir, sonra yeniden dener', () async {
    for (var i = 0; i < BackendClient.maxFailures + 10; i++) {
      expect(await ask(), isFalse);
    }
    expect(sent, BackendClient.maxFailures);

    // Ara bitti ama sunucu hâlâ kapalı: tek deneme arayı yeniden başlatır.
    now = now.add(BackendClient.pause);
    await ask();
    await ask();
    expect(sent, BackendClient.maxFailures + 1);

    now = now.add(BackendClient.pause);
    isDown = false;
    expect(await ask(), isTrue);
    expect(await ask(), isTrue);
  });

  test('arada yanıt gelirse sayaç sıfırlanır', () async {
    for (var round = 0; round < 3; round++) {
      isDown = true;
      for (var i = 0; i < BackendClient.maxFailures - 1; i++) {
        await ask();
      }
      isDown = false;
      expect(await ask(), isTrue);
    }
  });

  test('hata yanıtı da yanıttır; ara verdirmez', () async {
    client = BackendClient(MockClient((_) async => http.Response('', 500)), now: () => now);
    for (var i = 0; i < 20; i++) {
      expect((await client.get(Uri.parse('https://deneme.supabase.co/'))).statusCode, 500);
    }
  });
}

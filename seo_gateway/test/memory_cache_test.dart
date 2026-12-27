import 'dart:async';

import 'package:seo_gateway/src/memory_cache.dart';
import 'package:test/test.dart';

void main() {
  var now = DateTime.utc(2026, 12, 25);
  late List<String> loaded;
  late MemoryCache<String> cache;
  setUp(() {
    loaded = [];
    cache = MemoryCache(maxEntries: 3, now: () => now, isWeak: (value) => value.startsWith('yok'));
  });

  Future<String> get(String key, {String prefix = ''}) => cache.get(key, (_) async {
        loaded.add(key);
        return ('$prefix$key', const Duration(minutes: 1));
      });

  test('süresi dolana kadar yeniden üretmez; eski değeri üreticiye verir', () async {
    await get('a');
    now = now.add(const Duration(seconds: 59));
    await get('a');
    expect(loaded, ['a']);
    now = now.add(const Duration(seconds: 1));
    String? stale;
    await cache.get('a', (old) async {
      stale = old;
      return ('yeni', const Duration(minutes: 1));
    });
    expect(stale, 'a');
    expect(await get('a'), 'yeni');
  });

  test('yer dolunca en uzun süredir istenmeyeni atar', () async {
    for (final key in ['a', 'b', 'c', 'a', 'd']) {
      await get(key);
    }
    loaded.clear();
    for (final key in ['a', 'c', 'd', 'b']) {
      await get(key);
    }
    expect(loaded, ['b']);
  });

  test('değersiz kayıtlar yalnızca birbirini atar', () async {
    await get('a');
    for (var i = 0; i < 50; i++) {
      await get('x$i', prefix: 'yok-');
    }
    loaded.clear();
    await get('a');
    expect(loaded, isEmpty);
    // Son üç değersiz kayıt da durur, öncekiler atılmıştır.
    for (final key in ['x49', 'x48', 'x47', 'x46']) {
      await get(key, prefix: 'yok-');
    }
    expect(loaded, ['x46']);
  });

  test('değersiz kayıt gerçek kayda dönüşebilir', () async {
    await get('a', prefix: 'yok-');
    now = now.add(const Duration(minutes: 2));
    expect(await get('a'), 'a');
    for (var i = 0; i < 10; i++) {
      await get('x$i', prefix: 'yok-');
    }
    loaded.clear();
    expect(await get('a'), 'a');
    expect(loaded, isEmpty);
  });

  test('üretim başarısız olursa hata herkese gider ve saklanmaz', () async {
    final gate = Completer<void>();
    Future<String> fail() => cache.get('a', (_) async {
          await gate.future;
          throw StateError('olmadı');
        });
    final both = [fail(), fail()];
    gate.complete();
    for (final result in both) {
      await expectLater(result, throwsStateError);
    }
    expect(await get('a'), 'a');
  });

  test('clear sürmekte olan üretimin sonucunu da saklamaz', () async {
    final gate = Completer<void>();
    final old = cache.get('a', (_) async {
      await gate.future;
      return ('eski', const Duration(minutes: 1));
    });
    cache.clear();
    gate.complete();
    expect(await old, 'eski');
    expect(await get('a'), 'a');
  });
}

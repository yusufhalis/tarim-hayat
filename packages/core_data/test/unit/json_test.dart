import 'package:core_data/src/backend/json.dart';
import 'package:test/test.dart';

void main() {
  const JsonMap row = {
    'metin': 'düve', 'sayi': 5, 'ondalik': 12.5, 'yazi_sayi': '14.25', 'dogru': true, 'bos': null, //
    'gun': '2026-12-25', 'ay': '2026-12', 'an': '2026-12-25T21:30:00+00:00', 'nesne': {'a': 1}, 'dizi': [1, 'b'], 'sayilar': [1, 2.5], 'nesneler': [{'id': 1}, {'id': 2}],
  };

  test('alanlar türüne göre okunur', () {
    expect([row.str('metin'), row.str('sayi'), row.integer('ondalik'), row.integer('yazi_sayi'), row.dbl('sayi'), row.dbl('yazi_sayi'), row.boolean('dogru')], ['düve', '5', 12, 14, 5.0, 14.25, true]);
    expect([row.obj('nesne'), row.strList('dizi'), row.dblList('sayilar'), row.mapList('nesneler')], [{'a': 1}, ['1', 'b'], [1.0, 2.5], [{'id': 1}, {'id': 2}]]);
    expect(row.listOf('nesneler', (j) => j.integer('id')), [1, 2]);
  });

  test('yalın tarih o günün, saatli değer yerel saatin karşılığıdır', () {
    expect(row.time('gun'), DateTime(2026, 12, 25));
    expect(row.time('ay'), DateTime(2026, 12));
    final at = row.time('an');
    expect(at.isUtc, isFalse);
    expect(at.toUtc(), DateTime.utc(2026, 12, 25, 21, 30));
  });

  test('eksik ve null alan: isteğe bağlıysa boş, zorunluysa alanın adını söyleyen hata', () {
    for (final key in ['yok', 'bos']) {
      expect([row.strOrNull(key), row.intOrNull(key), row.dblOrNull(key), row.timeOrNull(key), row.mapOrNull(key)], everyElement(isNull), reason: key);
      expect([row.mapList(key), row.strList(key), row.dblList(key)], everyElement(isEmpty), reason: key);
      expect([row.boolean(key), row.boolean(key, orElse: true)], [false, true], reason: key);
      for (final read in <Object? Function()>[() => row.str(key), () => row.integer(key), () => row.dbl(key), () => row.time(key), () => row.obj(key)]) {
        expect(read, throwsA(isA<FormatException>().having((e) => e.message, 'ileti', contains('"$key"'))), reason: key);
      }
    }
  });

  test('beklenmeyen tür uygulamayı durdurmaz', () {
    expect([row.intOrNull('metin'), row.dblOrNull('nesne'), row.timeOrNull('metin'), row.mapOrNull('metin')], everyElement(isNull));
    expect([row.boolean('metin'), row.strList('metin'), row.mapList('nesne')], [false, <String>[], <JsonMap>[]]);
  });

  test('sayfa ve akış belgeleri eksik alanla da okunur', () {
    final full = pagedFromJson({'items': [{'id': 1}], 'total': 10000, 'total_capped': true, 'page': 2, 'page_size': 20, 'yeni_alan': 'x'}, (j) => j.integer('id'));
    expect((full.items.single, full.total, full.totalCapped, full.page, full.pageSize), (1, 10000, true, 2, 20));
    final empty = pagedFromJson(const {}, (j) => j);
    expect((empty.items.length, empty.total, empty.page, empty.pageSize), (0, 0, 1, 24));
    expect(cursorPageFromJson({'items': [{'id': 1}], 'next_cursor': 42}, (j) => j).nextCursor, '42');
    expect(cursorPageFromJson(const {'next_cursor': null}, (j) => j).hasMore, isFalse);
  });

  test('gövde yardımcıları', () {
    expect(compact(const {'a': 1, 'b': null, 'c': '', 'd': false}), {'a': 1, 'c': '', 'd': false});
    expect([dateOnly(DateTime(2026, 3, 5, 23, 59)), dateOnly(null)], ['2026-03-05', null]);
  });
}

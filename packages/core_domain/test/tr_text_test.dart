import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('büyük / küçük harf Türkçe kurallarıyla çevrilir', () {
    expect('IŞIK İNEK'.trLower, 'ışık inek');
    expect('ışık inek'.trUpper, 'IŞIK İNEK');
    expect('i\u0307nek'.trLower, 'inek', reason: 'hatalı küçültülmüş İ');
    expect(['ısparta', 'izmir', '', '1a'].map(TrText.trCapitalize), ['Isparta', 'İzmir', '', '1a']);
    expect(TrText.trTitleCase('satılık SİMENTAL düve (iki-üç)'), 'Satılık Simental Düve (İki-Üç)');
  });

  test('arama ve adres için sadeleştirme', () {
    expect('  Satılık   SİMENTAL\tDüve '.trNormalized, 'satilik simental duve');
    expect('Hakkâri'.trNormalized, 'hakkari');
    expect('g\u0306'.trNormalized, 'g', reason: 'ayrışık yazılmış ğ');
    expect('Satılık Simental Düve (2 yaş) — %50!'.trSlug, 'satilik-simental-duve-2-yas-50');
    expect("Erzurum'da Oltu’nun".trSlug, 'erzurumda-oltunun');
    expect('🐄'.trSlug, '');
    expect(TrText.slugify('çok uzun bir başlık', maxLength: 10), 'cok-uzun', reason: 'sözcük ortasından kesilmez');
    expect(TrText.slugify('çok uzun bir', maxLength: 8), 'cok-uzun');
  });

  test('sıralama Türk alfabesine göredir', () {
    expect(TrText.sorted(['Zonguldak', 'Çanakkale', 'Isparta', 'İzmir', 'Iğdır', 'Bursa', 'Şırnak', 'Siirt', 'Ordu', 'Özalp']), ['Bursa', 'Çanakkale', 'Iğdır', 'Isparta', 'İzmir', 'Ordu', 'Özalp', 'Siirt', 'Şırnak', 'Zonguldak']);
    expect(TrText.compare('kar', 'Kar'), isNegative);
    expect(TrText.compare('hakkari', 'hakkâri'), isNegative);
    expect(TrText.sortedBy([(1, 'b'), (2, 'a'), (3, 'a')], (x) => x.$2), [(2, 'a'), (3, 'a'), (1, 'b')], reason: 'eşitlerin sırası korunur');
  });

  test('baş harfler', () {
    expect(['muhammet çetinkaya', 'ışık', ' ali  veli can ince ', ''].map(TrText.initials), ['MÇ', 'I', 'Aİ', '']);
  });

  test('sayıya ayrılma eki', () {
    expect({for (final n in [2021, 2023, 2024, 2026, 2029, 2020, 2030, 2040, 1990, 100, 1000, 0]) TrText.withAblative(n)},
        {"2021'den", "2023'ten", "2024'ten", "2026'dan", "2029'dan", "2020'den", "2030'dan", "2040'tan", "1990'dan", "100'den", "1000'den", "0'dan"});
  });

  group('TrSearch', () {
    const title = 'Satılık Simental Düve, New Holland römork 2019';

    test('Türkçe harf, sıra ve yazım hatasını hoş görür', () {
      for (final q in ['duve', 'DÜVE', 'düve simental', 'simantal', 'simen', 'newholland', '2019', '']) {
        expect(TrSearch.matches(q, title), isTrue, reason: q);
      }
      for (final q in ['koyun', 'düve koyun', 'dv', '2018', 'smtl']) {
        expect(TrSearch.matches(q, title), isFalse, reason: q);
      }
    });

    test('tam eşleşme yazım hatalıdan önce gelir', () {
      final scores = ['simental', 'simen', 'simantal'].map((q) => TrSearch.score(q, title)).toList();
      expect(scores, [1, inExclusiveRange(0.75, 1), closeTo(0.75, 0.01)]);
      expect(scores[1], greaterThan(scores[2]));
    });

    test('alan ağırlığı ve sözcüklere bölme', () {
      expect(TrSearch.tokenize("Erzurum'da 2 yaş • Şarole"), ['erzurumda', '2', 'yas', 'sarole']);
      expect(TrSearch.scoreFields('erzurum simental', [(title, 1), ('Erzurum / Oltu', 0.8)]), closeTo(0.9, 0.001));
      expect(TrSearch.scoreFields('ankara simental', [(title, 1), ('Erzurum / Oltu', 0.8)]), 0);
      expect(TrSearch.editDistance('ab', 'ba'), 1, reason: 'yer değiştirme tek hatadır');
      expect(TrSearch.editDistance('kitap', 'defter', max: 2), 3);
      expect(TrSearch.prefixDistance('simant', 'simental'), 1);
    });
  });
}

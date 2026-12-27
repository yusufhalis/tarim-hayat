import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('Fmt.parse', () {
    const cases = <String, num?>{
      '1.234,56': 1234.56,
      '1234.5': 1234.5,
      '-5': -5,
      '': null,
      'abc': null,
      '125.000 TL': 125000,
      '1.250': 1250, // Türkçede nokta binliktir
      '1.25': 1.25,
      '1.234.567,89': 1234567.89,
      '1,234.56': 1234.56, // İngilizce yazım
      ',5': 0.5,
      '12,': 12,
      '1 250,50': 1250.5,
      '1,5,6': null,
      '5-3': null,
      '10 000 000': 10000000,
      '1000 500': null, // iki ayrı sayı
      '12 1250': null,
      '−5': -5, // Excel ve Word'ün eksi işareti
      '100 m²': 100,
      '85K': null, // bin mi, kilo mu?
      '1,2M': null,
      '5 binlik': null,
      '12O': null, // sıfır yerine O harfi
    };
    test('yazılan sayıyı okur, okuyamadığında null döner', () {
      expect({for (final text in cases.keys) text: Fmt.parse(text)}, cases);
      expect(Fmt.parse(null), isNull);
    });

    test('0 ile başlayan ondalık binlik sanılmaz, eksi binlik okunur', () {
      expect(Fmt.parse('0.125'), 0.125);
      expect(Fmt.parse('0.500'), 0.5);
      expect(Fmt.parse('-1.250'), -1250);
    });

    test('yazıyla büyütülmüş tutar', () {
      expect({for (final text in ['85 bin', '85bin TL', '1,5 milyon', '2.5 mn', '1 milyar']) text: Fmt.parse(text)}, {'85 bin': 85000, '85bin TL': 85000, '1,5 milyon': 1500000, '2.5 mn': 2500000, '1 milyar': 1000000000});
      expect([Fmt.parse('2 adet 3 yaş'), Fmt.parse('1,25E+05')], [null, null], reason: 'hangi sayı olduğu belirsizse tahmin edilmez');
    });

    test('yazdığı sayıyı geri okur', () {
      for (final n in <num>[0, 7, 999, 1000, 128450, 12750000, 0.5, 12.75, 1234567.89, -1234567.89]) {
        expect(Fmt.parse(Fmt.number(n, decimals: 2)), n, reason: '$n');
      }
    });
  });

  test('sayılar Türkçe yazılır', () {
    expect(Fmt.number(1234567.891, decimals: 2), '1.234.567,89');
    expect(Fmt.number(3, decimals: 1), '3');
    expect(Fmt.number(3, decimals: 1, trimZeros: false), '3,0');
    expect(Fmt.number(-0.001, decimals: 2), '0', reason: 'eksi sıfır yazılmaz');
    expect(Fmt.number(double.nan), Fmt.dash);
    expect(Fmt.count(1284.6), '1.285');
    expect([950, 128500, 999999, 1200000, -1500].map(Fmt.compactCount), ['950', '128,5 Bin', '1 Mn', '1,2 Mn', '-1,5 Bin']);
    expect([Fmt.percent(12.5), Fmt.percent(-3), Fmt.percent(4.2, signed: true), Fmt.percent(0, signed: true)], ['%12,5', '-%3', '+%4,2', '%0']);
    expect(Fmt.ratingWithCount(5, 1370), '5,0 (1.370)');
  });

  test('para ve aralık', () {
    expect([125000, 12.5, 0.999].map(Fmt.price), ['125.000 TL', '12,50 TL', '1 TL']);
    expect([1250000, 125000, 650].map(Fmt.priceCompact), ['1,25 Mn TL', '125 Bin TL', '650 TL']);
    expect(Fmt.priceRange(25000, 30000), '25.000 – 30.000 TL');
    expect([Fmt.priceRange(5, 5), Fmt.priceRange(25000, null), Fmt.priceRange(null, 30000), Fmt.priceRange(null, null)], ['5 TL', '25.000 TL+', 'en çok 30.000 TL', Fmt.dash]);
  });

  test('ölçü, yaş ve süre', () {
    expect([0.01, 0.8, 0.98, 12.3, 1234.5, -1.0].map(Fmt.distanceKm), ['50 m', '800 m', '1 km', '12 km', '1.235 km', Fmt.dash]);
    expect([Fmt.weightKg(80.5), Fmt.tons(1), Fmt.liters(22.5), Fmt.hours(6000), Fmt.horsepower(110), Fmt.years(5), Fmt.heads(1200)], ['80,5 kg', '1 ton', '22,5 L', '6.000 saat', '110 HP', '5 yıl', '1.200 baş']);
    expect([0, 3, 11, 12, 18, 26].map(Fmt.ageFromMonths), ['Yeni doğan', '3 aylık', '11 aylık', '1 yaşında', '1,5 yaşında', '2 yaşında']);
    expect([-1, 3, 18, 24].map(Fmt.ageShort), ['0 ay', '3 ay', '1,5 yaş', '2 yaş']);
    expect([0, 15, 120, 2880].map(Fmt.durationMinutes), ['1 dk', '15 dk', '2 sa', '2 gün']);
  });

  group('tarih', () {
    final d = DateTime(2026, 5, 10, 14, 5);
    final now = DateTime(2026, 12, 26, 0, 30);

    test('biçimler', () {
      expect([Fmt.date(d), Fmt.dateLong(d), Fmt.dateLongWithDay(d), Fmt.dateShort(d), Fmt.monthYear(d), Fmt.time(d), Fmt.dateTime(d), Fmt.weekday(d)],
          ['10.05.2026', '10 Mayıs 2026', '10 Mayıs 2026 Pazar', '10 May', 'Mayıs 2026', '14:05', '10.05.2026 14:05', 'Pazar']);
      expect(Fmt.memberSince(DateTime(2024, 5)), "Mayıs 2024'ten beri üye");
    });

    test('göreli gün takvim gününe bakar, 24 saate değil', () {
      expect(Fmt.relativeDay(DateTime(2026, 12, 25, 23, 59), now), 'Dün');
      expect([for (final days in [0, 1, 6, 7, 29, 30, 364, 365, -1, -3]) Fmt.relativeDay(DateTime(2026, 12, 26 - days, 12), now)],
          ['Bugün', 'Dün', '6 gün önce', '1 hafta önce', '4 hafta önce', '1 ay önce', '12 ay önce', '1 yıl önce', 'Yarın', '3 gün sonra']);
    });

    test('sohbet zamanı ve son görülme', () {
      final noon = DateTime(2026, 12, 26, 12);
      DateTime before(Duration d) => noon.subtract(d);
      expect([for (final x in const [Duration(seconds: 59), Duration(minutes: 59), Duration(hours: 5), Duration(hours: 20), Duration(days: 4), Duration(days: 400)]) Fmt.relativeTime(before(x), noon)],
          ['Şimdi', '59 dk', '5 sa', 'Dün', '22 Ara', '21 Kas 2025']);
      expect([for (final x in const [Duration.zero, Duration(hours: 20), Duration(days: 4), Duration(days: 400)]) Fmt.chatDay(before(x), noon)], ['Bugün', 'Dün', '22 Aralık', '21 Kasım 2025']);
      expect([for (final x in const [Duration(minutes: 4), Duration(minutes: 5), Duration(hours: 5), Duration(hours: 20), Duration(days: 4)]) Fmt.lastSeen(before(x), noon)],
          ['Çevrim içi', '5 dk önce görüldü', '5 sa önce görüldü', 'Dün görüldü', '22 Ara tarihinde görüldü']);
      // Cihaz saati sunucunun gerisindeyse eksi süre yazılmaz.
      expect(Fmt.relativeTime(noon.add(const Duration(minutes: 3)), noon), 'Şimdi');
    });
  });

  test('telefon', () {
    for (final same in ['05321234567', '+90 532 123 45 67', '0090 532 123 45 67', '5321234567']) {
      expect(Fmt.phonePretty(same), '0532 123 45 67', reason: same);
    }
    expect(Fmt.phoneMasked('05321234567'), '0532 *** ** 67');
    expect(Fmt.phoneUri('0532 123 45 67'), 'tel:+905321234567');
    expect([Fmt.phonePretty(' 444 0 123 '), Fmt.phoneMasked('444 0 123'), Fmt.phoneUri('444 0 123')], ['444 0 123', '*** ** **', 'tel:4440123']);
  });
}

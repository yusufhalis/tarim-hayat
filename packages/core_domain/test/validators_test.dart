import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('küpe numarası tek biçime gelir; iki kez yazılan TR sorun olmaz', () {
    for (final same in ['TR2500014610', 'tr25 0001 4610', 'TR 25-0001/4610', '2500014610', 'TRTR2500014610', 'TR TR25 0001 4610']) {
      expect(Validators.normalizeEarTag(same), 'TR2500014610', reason: same);
      expect(Validators.earTag(same), isNull, reason: same);
    }
    expect(Validators.normalizeEarTag('TR 251234567890'), 'TR251234567890');
    for (final bad in ['TR', 'TR25123456', 'TR2512345678901', 'DE2500014610', 'TR25O0014610']) {
      expect(Validators.normalizeEarTag(bad), isNull, reason: bad);
      expect(Validators.earTag(bad), isNotNull, reason: bad);
    }
    expect(Validators.earTag('  '), isNull, reason: 'zorunluluk ayrı denetlenir');
    expect(Validators.prettyEarTag('TR251234567890'), 'TR 25 1234 567890');
    expect(Validators.prettyEarTag(' yok '), 'yok');
  });

  test('cep telefonu', () {
    for (final same in ['0532 111 22 33', '+90 (532) 111-22-33', '90532 111 22 33', '00905321112233', '5321112233', '0532.111.22.33']) {
      expect(Validators.normalizePhone(same), '+905321112233', reason: same);
      expect(Validators.isValidPhone(same), isTrue, reason: same);
    }
    for (final bad in ['0212 111 22 33', '532 111 22 3', '0532 111 22 33 dahili 4', '+49 532 111 22 33', '532+1112233', '']) {
      expect(Validators.normalizePhone(bad), isNull, reason: bad);
    }
    expect(Validators.phone(''), isNull);
    expect(Validators.phone('0212 111 22 33'), isNotNull);
  });

  test('e-posta', () {
    for (final ok in ['a@b.co', ' ali.veli+pazar@alt.ornek.com.tr ', "o'neil@ornek.com", '']) {
      expect(Validators.email(ok), isNull, reason: ok);
    }
    for (final bad in ['a@b', 'a..b@c.com', 'çoban@ornek.com', 'a b@c.com', '@c.com', 'a@-c.com', '${'a' * 250}@c.com']) {
      expect(Validators.email(bad), isNotNull, reason: bad);
    }
  });

  test('T.C. kimlik numarası sağlaması', () {
    expect(Validators.isValidTckn('10000000146'), isTrue);
    expect(Validators.tckn('10000000146'), isNull);
    for (final bad in ['10000000147', '00000000146', '1000000014', '1000000014a']) {
      expect(Validators.tckn(bad), isNotNull, reason: bad);
    }
  });

  test('ad soyad ve SMS kodu', () {
    expect(Validators.fullName(' Ayşe Nur Demir '), isNull);
    for (final bad in ['', 'Ayşe', 'Ayşe D', 'Ayşe Demir2']) {
      expect(Validators.fullName(bad), isNotNull, reason: bad);
    }
    expect(Validators.otp(' 123456 '), isNull);
    for (final bad in ['', '12345', '1234567', '12a456']) {
      expect(Validators.otp(bad), isNotNull, reason: bad);
    }
    expect(Validators.otp('1234', length: 4), isNull);
  });

  test('genel denetimler boş değeri geçirir, ilk hatayı döndürür', () {
    expect([Validators.minLength('', 5), Validators.min(null, 1), Validators.max(null, 1), Validators.range(null, 1, 2), Validators.positive(null)], everyElement(isNull));
    expect([Validators.required(null), Validators.required('  '), Validators.required(const <int>[]), Validators.required(const <int, int>{})], everyElement(isNotNull));
    expect([Validators.required(0), Validators.required(false), Validators.required('x')], everyElement(isNull));
    expect(Validators.minLength(' abc ', 4), contains('en az 4'));
    expect(Validators.maxLength('  abc  ', 3), isNull, reason: 'baştaki ve sondaki boşluk sayılmaz');
    expect(Validators.range(12.5, 1, 10), contains('1 ile 10'));
    expect(Validators.positive(0), isNotNull);
    expect(Validators.first([null, 'önce', 'sonra']), 'önce');
  });
}

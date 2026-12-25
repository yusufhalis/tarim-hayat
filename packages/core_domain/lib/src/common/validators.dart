/// Form doğrulayıcıları.
///
/// Her doğrulayıcı geçerliyse `null`, değilse kullanıcıya gösterilecek
/// Türkçe hata iletisini döndürür; Flutter `validator:` imzasıyla uyumludur.
///
/// ```dart
/// Validators.phone('0532 123 45 67'); // null
/// Validators.normalizePhone('0532 123 45 67'); // '+905321234567'
/// Validators.earTag('tr 12 3456 789012'); // null
/// ```
abstract final class Validators {
  static final RegExp _email = RegExp(
    r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
  );

  /// Doğrulayıcıları sırayla çalıştırır; ilk hatayı döndürür.
  ///
  /// `Validators.first([Validators.required(v), Validators.email(v)])`
  static String? first(Iterable<String?> results) {
    for (final result in results) {
      if (result != null) return result;
    }
    return null;
  }

  /// Boş bırakılamaz. [field] iletide özne olarak kullanılır
  /// (`Başlık zorunludur.`).
  static String? required(Object? value, {String field = 'Bu alan'}) {
    final empty = switch (value) {
      null => true,
      final String s => s.trim().isEmpty,
      final Iterable<Object?> i => i.isEmpty,
      final Map<Object?, Object?> m => m.isEmpty,
      _ => false,
    };
    return empty ? '$field zorunludur.' : null;
  }

  /// En az [min] karakter (kırpılmış metin üzerinden). Boş değer geçerlidir;
  /// zorunluluk için [required] ile birlikte kullanın.
  static String? minLength(String? value, int min, {String field = 'Bu alan'}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return text.length < min ? '$field en az $min karakter olmalıdır.' : null;
  }

  /// En çok [max] karakter.
  static String? maxLength(String? value, int max, {String field = 'Bu alan'}) {
    final text = value?.trim() ?? '';
    return text.length > max ? '$field en çok $max karakter olabilir.' : null;
  }

  /// En az [min] değerinde sayı. `null` geçerlidir.
  static String? min(num? value, num min, {String field = 'Değer'}) {
    if (value == null) return null;
    return value < min ? '$field en az ${_plain(min)} olmalıdır.' : null;
  }

  /// En çok [max] değerinde sayı. `null` geçerlidir.
  static String? max(num? value, num max, {String field = 'Değer'}) {
    if (value == null) return null;
    return value > max ? '$field en çok ${_plain(max)} olabilir.' : null;
  }

  /// [min] … [max] aralığında sayı. `null` geçerlidir.
  static String? range(num? value, num min, num max, {String field = 'Değer'}) {
    if (value == null) return null;
    if (value < min || value > max) {
      return '$field ${_plain(min)} ile ${_plain(max)} arasında olmalıdır.';
    }
    return null;
  }

  /// Sıfırdan büyük sayı. `null` geçerlidir.
  static String? positive(num? value, {String field = 'Değer'}) {
    if (value == null) return null;
    return value <= 0 ? '$field sıfırdan büyük olmalıdır.' : null;
  }

  /// Türkiye cep telefonu. Boş değer geçerlidir ([required] ile birleştirin).
  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return normalizePhone(value) == null
        ? 'Geçerli bir cep telefonu numarası girin (05XX XXX XX XX).'
        : null;
  }

  /// Cep telefonunu E.164 biçimine çevirir: `0532 123 45 67`,
  /// `+90 532 123 45 67`, `5321234567` → `+905321234567`.
  ///
  /// Geçerli bir Türkiye cep numarası değilse `null`.
  static String? normalizePhone(String input) {
    final trimmed = input.trim();
    if (RegExp(r'[^\d\s()+\-.]').hasMatch(trimmed)) return null;
    if (trimmed.indexOf('+') > 0) return null;
    var digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (trimmed.startsWith('+')) {
      if (!digits.startsWith('90')) return null;
      digits = digits.substring(2);
    } else if (digits.startsWith('0090')) {
      digits = digits.substring(4);
    } else if (digits.length == 12 && digits.startsWith('90')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length != 10 || !digits.startsWith('5')) return null;
    return '+90$digits';
  }

  /// Geçerli bir Türkiye cep numarası mı?
  static bool isValidPhone(String input) => normalizePhone(input) != null;

  /// E-posta adresi. Boş değer geçerlidir.
  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final valid =
        text.length <= 254 && !text.contains('..') && _email.hasMatch(text);
    return valid ? null : 'Geçerli bir e-posta adresi girin.';
  }

  /// SMS doğrulama kodu ([length] haneli).
  static String? otp(String? value, {int length = 6}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Doğrulama kodunu girin.';
    return RegExp('^\\d{$length}\$').hasMatch(text)
        ? null
        : 'Doğrulama kodu $length haneli olmalıdır.';
  }

  /// T.C. kimlik numarası sağlama toplamı doğru mu?
  ///
  /// `isValidTckn('10000000146')` → `true`
  static bool isValidTckn(String input) {
    final text = input.trim();
    if (!RegExp(r'^[1-9]\d{10}$').hasMatch(text)) return false;
    final d = [for (final unit in text.codeUnits) unit - 0x30];
    final odd = d[0] + d[2] + d[4] + d[6] + d[8];
    final even = d[1] + d[3] + d[5] + d[7];
    final tenth = ((odd * 7 - even) % 10 + 10) % 10;
    if (d[9] != tenth) return false;
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      sum += d[i];
    }
    return d[10] == sum % 10;
  }

  /// T.C. kimlik numarası. Boş değer geçerlidir.
  static String? tckn(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!RegExp(r'^\d{11}$').hasMatch(text)) {
      return 'T.C. kimlik numarası 11 haneli olmalıdır.';
    }
    return isValidTckn(text) ? null : 'T.C. kimlik numarası geçersiz.';
  }

  /// Küpe numarasını `TR` + 12 hane biçimine getirir: `tr 25 1234 567890`,
  /// `251234567890` → `TR251234567890`. Geçersizse `null`.
  static String? normalizeEarTag(String input) {
    var text = input.replaceAll(RegExp(r'[\s\-./]'), '');
    if (text.length >= 2) {
      final prefix = text.substring(0, 2);
      if (prefix == 'TR' || prefix == 'tr' || prefix == 'Tr' || prefix == 'tR') {
        text = text.substring(2);
      }
    }
    return RegExp(r'^\d{12}$').hasMatch(text) ? 'TR$text' : null;
  }

  /// Küpe numarası (TR + 12 hane). Boş değer geçerlidir.
  static String? earTag(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return normalizeEarTag(value) == null
        ? 'Küpe numarası TR ile başlayan 12 haneli olmalıdır (TR 25 1234 567890).'
        : null;
  }

  /// Küpe numarasını okunaklı yazar: `TR251234567890` →
  /// `TR 25 1234 567890`. Geçersiz girişler olduğu gibi döner.
  static String prettyEarTag(String input) {
    final normalized = normalizeEarTag(input);
    if (normalized == null) return input.trim();
    final d = normalized.substring(2);
    return 'TR ${d.substring(0, 2)} ${d.substring(2, 6)} ${d.substring(6)}';
  }

  /// Ad soyad: en az iki sözcük, her biri en az 2 harf.
  static String? fullName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Ad soyad zorunludur.';
    final words = text.split(RegExp(r'\s+'));
    if (words.length < 2 || words.any((w) => w.length < 2)) {
      return 'Adınızı ve soyadınızı girin.';
    }
    if (RegExp(r'\d').hasMatch(text)) return 'Ad soyad rakam içeremez.';
    return null;
  }

  static String _plain(num value) =>
      value == value.roundToDouble() ? value.round().toString() : '$value';
}

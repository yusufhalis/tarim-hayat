/// Türkçe sayı ve tarih biçimlendirme (paket içi; `intl` yerel verisi gerektirmez).
abstract final class ThTrFormat {
  static const List<String> months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  /// Pazartesi ile başlayan kısa gün adları.
  static const List<String> weekdaysShort = [
    'Pzt',
    'Sal',
    'Çar',
    'Per',
    'Cum',
    'Cmt',
    'Paz',
  ];

  /// Tam sayı kısmına binlik ayırıcı "." ekler: `1248` → `1.248`.
  static String groupDigits(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  /// `1234567.5` → `1.234.567,5` ([decimals] = en fazla ondalık basamak).
  ///
  /// [fixed] true ise ondalık kısım her zaman [decimals] basamaktır.
  static String number(num value, {int decimals = 0, bool fixed = false}) {
    if (value.isNaN || value.isInfinite) return '';
    final negative = value < 0;
    final text = value.abs().toStringAsFixed(decimals);
    final parts = text.split('.');
    var fraction = parts.length > 1 ? parts[1] : '';
    if (!fixed) fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
    final whole = groupDigits(parts[0]);
    final isZero = whole == '0' && fraction.replaceAll('0', '').isEmpty;
    final sign = negative && !isZero ? '-' : '';
    return fraction.isEmpty ? '$sign$whole' : '$sign$whole,$fraction';
  }

  /// `"1.234,5"` → `1234.5`; boş ya da geçersiz metin → `null`.
  static num? parseNumber(String text) {
    var cleaned = text.trim().replaceAll(RegExp(r'[\s\u00A0]'), '');
    if (cleaned.isEmpty) return null;
    cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
    if (cleaned == '-' || cleaned == '.' || cleaned == '-.') return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    if (parsed == parsed.roundToDouble() && !cleaned.contains('.')) {
      return parsed.toInt();
    }
    return parsed;
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// `gg.aa.yyyy`
  static String date(DateTime d) => '${_two(d.day)}.${_two(d.month)}.${d.year}';

  /// `Mart 2026`
  static String monthYear(DateTime d) => '${months[d.month - 1]} ${d.year}';

  /// `gg.aa.yyyy` metnini çözer; geçersizse `null`.
  static DateTime? parseDate(String text) {
    final match =
        RegExp(r'^\s*(\d{1,2})[./-](\d{1,2})[./-](\d{4})\s*$').firstMatch(text);
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    final result = DateTime(year, month, day);
    if (result.day != day || result.month != month) return null;
    return result;
  }

  /// Arama için Türkçe duyarlı sadeleştirme (İ/I/ı/i ve şapkalı harfler).
  static String fold(String input) {
    const from = 'İIıŞşĞğÜüÖöÇçÂâÎîÛû';
    const to = 'iiissgguuooccaaiiuu';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final index = from.indexOf(ch);
      buffer.write(index >= 0 ? to[index] : ch.toLowerCase());
    }
    return buffer.toString();
  }
}

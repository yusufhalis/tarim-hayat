import 'tr_text.dart';

/// Türkçe biçimlendiriciler (fiyat, sayı, mesafe, yaş, tarih, telefon).
///
/// Tümü saf işlevlerdir; `intl` yerel veri başlatması gerektirmez.
/// Tarih işlevleri verilen [DateTime] değerinin alanlarını olduğu gibi
/// kullanır — yerel saatle göstermek için çağıran taraf `toLocal()` uygular.
abstract final class Fmt {
  /// Değer yokken gösterilen çizgi.
  static const String dash = '—';

  /// Ay adları (1 = Ocak).
  static const List<String> months = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', //
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];

  /// Kısa ay adları (1 = Oca).
  static const List<String> monthsShort = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', //
    'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
  ];

  /// Gün adları (`DateTime.weekday`: 1 = Pazartesi).
  static const List<String> weekdays = [
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', //
    'Pazar',
  ];

  /// Kısa gün adları (1 = Pzt).
  static const List<String> weekdaysShort = [
    'Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz', //
  ];

  // ───────────────────────── Sayılar ─────────────────────────

  /// Binlik ayırıcı nokta, ondalık ayırıcı virgül.
  ///
  /// `number(128450)` → `128.450`, `number(12.5, decimals: 1)` → `12,5`,
  /// `number(3.0, decimals: 1)` → `3` ([trimZeros] açıkken).
  static String number(num value, {int decimals = 0, bool trimZeros = true}) {
    if (value.isNaN || value.isInfinite) return dash;
    final fixed = value.abs().toStringAsFixed(decimals);
    final dot = fixed.indexOf('.');
    final intPart = dot < 0 ? fixed : fixed.substring(0, dot);
    var fraction = dot < 0 ? '' : fixed.substring(dot + 1);
    if (trimZeros) fraction = fraction.replaceFirst(RegExp(r'0+$'), '');

    final buffer = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write('.');
      buffer.write(intPart[i]);
    }
    if (fraction.isNotEmpty) buffer..write(',')..write(fraction);
    final text = buffer.toString();
    final isZero = RegExp(r'^[0.,]+$').hasMatch(text);
    return value < 0 && !isZero ? '-$text' : text;
  }

  /// Kullanıcının yazdığı sayı: `1.250,50` → 1250.5, `24.5` → 24.5,
  /// `125.000 TL` → 125000, `85 bin` → 85000, `1,2 milyon` → 1200000.
  ///
  /// Okunamazsa ya da metinde birden çok sayı varsa (`2 adet 5.000 TL`) `null`
  /// döner; hangisinin istendiği tahmin edilmez.
  static num? parse(String? text) {
    // "125 000" ve "125'000" tek sayıdır; "1000 500" iki ayrı sayı.
    final s = TrText.trNormalize(text ?? '').replaceAll('−', '-').replaceAllMapped(RegExp(r"(?<![\d.,])\d{1,3}(?:[ ']\d{3})+(?!\d)"), (m) => m[0]!.replaceAll(RegExp("[ ']"), ''));
    final found = RegExp(r'(-?[.,]?\d[\d.,]*)(?: ?(bin|milyon|mn|milyar|mr)(?=tl|lira|[^a-z]|$))?').allMatches(s).toList();
    if (found.length != 1) return null;
    final match = found.single;
    // "5 binlik", "85K", "1,2M", "12O": kaçla çarpılacağı ya da hangi rakam olduğu belli değil.
    if (s.substring(match.end).startsWith(RegExp(' ?(bin|mily|k(?![a-z])|m(?![a-z0-9²³]))|o(?![a-z])'))) return null;
    var digits = match[1]!.replaceAll(RegExp(r'[.,]+$'), '');
    if (digits.contains(',')) {
      // Son ayırıcı ondalıktır: Türkçede virgül, İngilizce yazımda nokta.
      digits = digits.lastIndexOf('.') > digits.lastIndexOf(',') ? digits.replaceAll(',', '') : digits.replaceAll('.', '').replaceAll(',', '.');
    } else if (RegExp(r'^-?[1-9]\d{0,2}(\.\d{3})+$').hasMatch(digits)) {
      digits = digits.replaceAll('.', '');
    }
    final value = num.tryParse(digits);
    final scale = switch (match[2]) { 'bin' => 1000, 'milyon' || 'mn' => 1000000, 'milyar' || 'mr' => 1000000000, _ => 1 };
    // Yuvarlama: 1.005 × 1000 ikilik sayıda 1004.9999999999999 çıkar.
    return value == null || scale == 1 ? value : (value * scale * 100).round() / 100;
  }

  /// Adet: `count(128450)` → `128.450`.
  static String count(num value) => number(value.round());

  /// Kısaltılmış sayı: `compactCount(1200000)` → `1,2 Mn`,
  /// `compactCount(128450)` → `128,5 Bin`, `compactCount(950)` → `950`.
  static String compactCount(num value, {int decimals = 1}) =>
      _compact(value, decimals);

  /// Yüzde (Türkçe'de işaret önde): `percent(18)` → `%18`,
  /// `percent(12.5)` → `%12,5`; [signed] ile `+%4,2` / `-%3`.
  static String percent(num value, {int decimals = 1, bool signed = false}) {
    final body = '%${number(value.abs(), decimals: decimals)}';
    if (value < 0) return '-$body';
    return signed && value > 0 ? '+$body' : body;
  }

  /// Puan: `rating(4.8)` → `4,8`, `rating(5)` → `5,0`.
  static String rating(num value) =>
      number(value, decimals: 1, trimZeros: false);

  /// Puan ve yorum sayısı: `ratingWithCount(4.8, 32)` → `4,8 (32)`.
  static String ratingWithCount(num value, int count) =>
      '${rating(value)} (${Fmt.count(count)})';

  // ───────────────────────── Para ─────────────────────────

  /// Fiyat: `price(125000)` → `125.000 TL`; kuruş yalnızca varsa yazılır
  /// (`price(12.5)` → `12,50 TL`).
  static String price(num amount, {String currency = 'TL'}) {
    final hasFraction = (amount * 100).round() % 100 != 0;
    final text = hasFraction
        ? number(amount, decimals: 2, trimZeros: false)
        : number(amount.round());
    return '$text $currency';
  }

  /// Kısaltılmış fiyat: `priceCompact(1250000)` → `1,25 Mn TL`,
  /// `priceCompact(125000)` → `125 Bin TL`, `priceCompact(650)` → `650 TL`.
  static String priceCompact(num amount, {String currency = 'TL'}) =>
      '${_compact(amount, 2)} $currency';

  /// Fiyat aralığı: `priceRange(25000, 30000)` → `25.000 – 30.000 TL`.
  ///
  /// Tek ucu verilmişse `25.000 TL ve üzeri` / `30.000 TL'ye kadar`
  /// yerine yalın biçim: `25.000 TL+` / `en çok 30.000 TL`.
  static String priceRange(num? min, num? max, {String currency = 'TL'}) {
    if (min != null && max != null) {
      if (min == max) return price(min, currency: currency);
      return '${number(min.round())} – ${number(max.round())} $currency';
    }
    if (min != null) return '${number(min.round())} $currency+';
    if (max != null) return 'en çok ${number(max.round())} $currency';
    return dash;
  }

  static String _compact(num value, int decimals) {
    final abs = value.abs();
    if (abs < 1000) return number(value, decimals: abs % 1 == 0 ? 0 : decimals);
    const units = ['Bin', 'Mn', 'Mr', 'Tn'];
    var scaled = abs / 1000;
    var unit = 0;
    while (unit < units.length - 1 &&
        double.parse(scaled.toStringAsFixed(decimals)) >= 1000) {
      scaled /= 1000;
      unit++;
    }
    final sign = value < 0 ? '-' : '';
    return '$sign${number(scaled, decimals: decimals)} ${units[unit]}';
  }

  // ───────────────────────── Ölçüler ─────────────────────────

  /// Mesafe: `distanceKm(12.3)` → `12 km`, `distanceKm(0.8)` → `800 m`.
  ///
  /// 1 km altı 50 m'ye yuvarlanır (en az `50 m`).
  static String distanceKm(double km) {
    if (km.isNaN || km < 0) return dash;
    if (km < 0.975) {
      final meters = ((km * 1000) / 50).round() * 50;
      return '${meters < 50 ? 50 : meters} m';
    }
    return '${number(km.round())} km';
  }

  /// Ağırlık: `weightKg(450)` → `450 kg`, `weightKg(80.5)` → `80,5 kg`.
  static String weightKg(num kg) => '${number(kg, decimals: 1)} kg';

  /// Ton: `tons(1)` → `1 ton`, `tons(2.5)` → `2,5 ton`.
  static String tons(num value) => '${number(value, decimals: 1)} ton';

  /// Litre: `liters(25)` → `25 L`, `liters(22.5)` → `22,5 L`.
  static String liters(num value) => '${number(value, decimals: 1)} L';

  /// Çalışma saati: `hours(6000)` → `6.000 saat`.
  static String hours(num value) => '${number(value.round())} saat';

  /// Beygir gücü: `horsepower(110)` → `110 HP`.
  static String horsepower(num value) => '${number(value.round())} HP';

  /// Yıl sayısı: `years(5)` → `5 yıl`.
  static String years(int value) => '$value yıl';

  /// Hayvan yaşı (ay cinsinden): `ageFromMonths(24)` → `2 yaşında`,
  /// `3` → `3 aylık`, `18` → `1,5 yaşında`, `0` → `Yeni doğan`.
  ///
  /// 12 ay ve üzeri yarım yıla yuvarlanır.
  static String ageFromMonths(int months) {
    if (months < 1) return 'Yeni doğan';
    if (months < 12) return '$months aylık';
    final halves = (months / 6).round();
    final whole = halves ~/ 2;
    return halves.isEven ? '$whole yaşında' : '$whole,5 yaşında';
  }

  /// Hayvan yaşının kısa biçimi: `24` → `2 yaş`, `3` → `3 ay`,
  /// `18` → `1,5 yaş`.
  static String ageShort(int months) {
    if (months < 12) return '${months < 0 ? 0 : months} ay';
    final halves = (months / 6).round();
    final whole = halves ~/ 2;
    return halves.isEven ? '$whole yaş' : '$whole,5 yaş';
  }

  /// Baş sayısı: `heads(20)` → `20 baş`.
  static String heads(int value) => '${number(value)} baş';

  /// Dakika cinsinden süre: `15` → `15 dk`, `120` → `2 sa`, `2880` → `2 gün`.
  static String durationMinutes(int minutes) {
    if (minutes < 60) return '${minutes < 1 ? 1 : minutes} dk';
    if (minutes < 1440) return '${(minutes / 60).round()} sa';
    return '${(minutes / 1440).round()} gün';
  }

  // ───────────────────────── Tarih ve saat ─────────────────────────

  /// `date(DateTime(2026, 5, 10))` → `10.05.2026`.
  static String date(DateTime d) => '${_two(d.day)}.${_two(d.month)}.${d.year}';

  /// `dateLong(DateTime(2026, 5, 10))` → `10 Mayıs 2026`.
  static String dateLong(DateTime d) =>
      '${d.day} ${months[d.month - 1]} ${d.year}';

  /// `dateLongWithDay(DateTime(2026, 5, 10))` → `10 Mayıs 2026 Pazar`.
  static String dateLongWithDay(DateTime d) =>
      '${dateLong(d)} ${weekdays[d.weekday - 1]}';

  /// `dateShort(DateTime(2026, 5, 12))` → `12 May`.
  static String dateShort(DateTime d) => '${d.day} ${monthsShort[d.month - 1]}';

  /// `monthYear(DateTime(2026, 5, 10))` → `Mayıs 2026`.
  static String monthYear(DateTime d) => '${months[d.month - 1]} ${d.year}';

  /// `time(DateTime(2026, 5, 10, 14, 30))` → `14:30`.
  static String time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

  /// `dateTime(DateTime(2026, 5, 10, 14, 30))` → `10.05.2026 14:30`.
  static String dateTime(DateTime d) => '${date(d)} ${time(d)}';

  /// Gün adı: `weekday(DateTime(2026, 5, 10))` → `Pazar`.
  static String weekday(DateTime d) => weekdays[d.weekday - 1];

  /// Üyelik metni: `memberSince(DateTime(2024, 5))` →
  /// `Mayıs 2024'ten beri üye`.
  static String memberSince(DateTime d) =>
      '${months[d.month - 1]} ${TrText.withAblative(d.year)} beri üye';

  /// İlan kartlarındaki göreli gün: `Bugün`, `Dün`, `2 gün önce`,
  /// `3 hafta önce`, `2 ay önce`, `1 yıl önce`.
  ///
  /// Takvim günü farkına bakar. Gelecek tarihler için `Yarın`,
  /// `3 gün sonra` … döner.
  static String relativeDay(DateTime d, DateTime now) {
    final days = _dayNumber(now) - _dayNumber(d);
    if (days == 0) return 'Bugün';
    if (days == 1) return 'Dün';
    if (days == -1) return 'Yarın';
    final abs = days.abs();
    final suffix = days > 0 ? 'önce' : 'sonra';
    if (abs < 7) return '$abs gün $suffix';
    if (abs < 30) return '${abs ~/ 7} hafta $suffix';
    if (abs < 365) return '${abs ~/ 30} ay $suffix';
    return '${abs ~/ 365} yıl $suffix';
  }

  /// Sohbet listesi için kısa göreli zaman: `Şimdi`, `5 dk`, `2 sa`, `Dün`,
  /// `12 May`, farklı yılda `12 May 2025`.
  static String relativeTime(DateTime d, DateTime now) {
    final diff = now.difference(d);
    if (diff.inSeconds < 60) return 'Şimdi';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk';
    final days = _dayNumber(now) - _dayNumber(d);
    if (days <= 0) return '${diff.inHours} sa';
    if (days == 1) return 'Dün';
    return d.year == now.year ? dateShort(d) : '${dateShort(d)} ${d.year}';
  }

  /// Sohbet içindeki gün ayracı: `Bugün`, `Dün`, `12 Mayıs`,
  /// farklı yılda `12 Mayıs 2025`.
  static String chatDay(DateTime d, DateTime now) {
    final days = _dayNumber(now) - _dayNumber(d);
    if (days == 0) return 'Bugün';
    if (days == 1) return 'Dün';
    final dayMonth = '${d.day} ${months[d.month - 1]}';
    return d.year == now.year ? dayMonth : '$dayMonth ${d.year}';
  }

  /// "Son görülme" metni: `Çevrim içi`, `5 dk önce görüldü`,
  /// `2 sa önce görüldü`, `Dün görüldü`, `12 May tarihinde görüldü`.
  static String lastSeen(DateTime d, DateTime now) {
    final diff = now.difference(d);
    if (diff.inMinutes < 5) return 'Çevrim içi';
    final rel = relativeTime(d, now);
    if (rel == 'Dün') return 'Dün görüldü';
    if (rel.endsWith('dk') || rel.endsWith('sa')) return '$rel önce görüldü';
    return '$rel tarihinde görüldü';
  }

  // ───────────────────────── Telefon ─────────────────────────

  /// Telefonu okunaklı yazar: `phonePretty('05321234567')` →
  /// `0532 123 45 67` (`+90…` ve boşluklu girişler de kabul edilir).
  ///
  /// Tanınmayan girişler kırpılarak olduğu gibi döner.
  static String phonePretty(String phone) {
    final d = _national(phone);
    if (d == null) return phone.trim();
    return '0${d.substring(0, 3)} ${d.substring(3, 6)} '
        '${d.substring(6, 8)} ${d.substring(8)}';
  }

  /// Telefonu gizleyerek yazar: `phoneMasked('05321234567')` →
  /// `0532 *** ** 67`.
  static String phoneMasked(String phone) {
    final d = _national(phone);
    if (d == null) return '*** ** **';
    return '0${d.substring(0, 3)} *** ** ${d.substring(8)}';
  }

  /// `tel:` bağlantısı için: `phoneUri('0532 123 45 67')` →
  /// `tel:+905321234567`.
  static String phoneUri(String phone) {
    final d = _national(phone);
    return d == null ? 'tel:${phone.replaceAll(' ', '')}' : 'tel:+90$d';
  }

  /// 10 haneli ulusal numara (baştaki 0 olmadan); tanınmazsa `null`.
  static String? _national(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0090')) digits = digits.substring(4);
    if (digits.length == 12 && digits.startsWith('90')) {
      digits = digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits.length == 10 && !digits.startsWith('0') ? digits : null;
  }

  static String _two(int value) => value < 10 ? '0$value' : '$value';

  /// Takvim günü numarası (saat dilimi ve yaz saati kaymasından bağımsız).
  static int _dayNumber(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
}

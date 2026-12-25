/// Türkçe'ye duyarlı metin yardımcıları.
///
/// Dart'ın `toLowerCase` / `toUpperCase` yöntemleri yerel ayardan
/// bağımsızdır: `'I'.toLowerCase()` → `i`, `'i'.toUpperCase()` → `I` verir.
/// Türkçe arayüz metinlerinde her zaman buradaki yöntemleri kullanın.
abstract final class TrText {
  /// Türk alfabesi sırası (q, w, x yabancı sözcükler için eklenmiştir).
  static const String alphabet = 'abcçdefgğhıijklmnoöpqrsştuüvwxyz';

  static const Map<int, String> _foldMap = {
    0xE7: 'c', // ç
    0x11F: 'g', // ğ
    0x131: 'i', // ı
    0xF6: 'o', // ö
    0x15F: 's', // ş
    0xFC: 'u', // ü
    0xE2: 'a', // â
    0xEE: 'i', // î
    0xFB: 'u', // û
    0xE1: 'a', // á
    0xE0: 'a', // à
    0xE3: 'a', // ã
    0xE4: 'a', // ä
    0xE5: 'a', // å
    0xE9: 'e', // é
    0xE8: 'e', // è
    0xEA: 'e', // ê
    0xEB: 'e', // ë
    0xED: 'i', // í
    0xEC: 'i', // ì
    0xEF: 'i', // ï
    0xF3: 'o', // ó
    0xF2: 'o', // ò
    0xF4: 'o', // ô
    0xF5: 'o', // õ
    0xF8: 'o', // ø
    0xFA: 'u', // ú
    0xF9: 'u', // ù
    0xF1: 'n', // ñ
    0xFD: 'y', // ý
    0xFF: 'y', // ÿ
    0xDF: 'ss', // ß
    0xE6: 'ae', // æ
    0x161: 's', // š
    0x17E: 'z', // ž
    0x10D: 'c', // č
    0x107: 'c', // ć
    0x111: 'd', // đ
    0x2019: "'", // ’
    0x2018: "'", // ‘
    0x2BC: "'", // ʼ
    0x201C: '"', // “
    0x201D: '"', // ”
    0x2013: '-', // –
    0x2014: '-', // —
  };

  static final Map<int, int> _letterRank = {
    for (var i = 0; i < alphabet.length; i++) alphabet.codeUnitAt(i): i,
  };

  /// Türkçe küçük harfe çevirir: `I → ı`, `İ → i`.
  ///
  /// `trLower('IŞIK İNEK')` → `ışık inek`
  static String trLower(String input) {
    if (input.isEmpty) return input;
    return input
        .replaceAll('I', 'ı')
        .replaceAll('İ', 'i')
        .toLowerCase()
        // Önceden hatalı küçültülmüş "i̇" (i + birleşen nokta) kalıntısı.
        .replaceAll('i\u0307', 'i');
  }

  /// Türkçe büyük harfe çevirir: `i → İ`, `ı → I`.
  ///
  /// `trUpper('ışık inek')` → `IŞIK İNEK`
  static String trUpper(String input) {
    if (input.isEmpty) return input;
    return input.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
  }

  /// Yalnızca ilk harfi (Türkçe kurallarıyla) büyütür; gerisine dokunmaz.
  ///
  /// `trCapitalize('ısparta')` → `Isparta`, `trCapitalize('izmir')` → `İzmir`
  static String trCapitalize(String input) {
    if (input.isEmpty) return input;
    final first = String.fromCharCode(input.runes.first);
    return trUpper(first) + input.substring(first.length);
  }

  /// Her sözcüğün ilk harfini büyütür, kalanını küçültür.
  ///
  /// `trTitleCase('satılık SİMENTAL düve')` → `Satılık Simental Düve`
  static String trTitleCase(String input) {
    if (input.isEmpty) return input;
    final lower = trLower(input);
    final buffer = StringBuffer();
    var atWordStart = true;
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      if (_isWhitespace(rune) || char == '-' || char == '/' || char == '(') {
        atWordStart = true;
        buffer.write(char);
      } else if (atWordStart) {
        buffer.write(trUpper(char));
        atWordStart = false;
      } else {
        buffer.write(char);
      }
    }
    return buffer.toString();
  }

  /// Arama ve karşılaştırma için normalleştirir: Türkçe küçük harf,
  /// `ç ğ ı ö ş ü â î û` → ASCII, birleşen işaretler atılır, boşluklar
  /// teke indirilir ve baş/son boşluk kırpılır.
  ///
  /// `trNormalize('  Satılık   SİMENTAL Düve ')` → `satilik simental duve`
  static String trNormalize(String input) {
    if (input.isEmpty) return input;
    final lower = trLower(input);
    final buffer = StringBuffer();
    var pendingSpace = false;
    for (final rune in lower.runes) {
      if (_isWhitespace(rune)) {
        pendingSpace = buffer.isNotEmpty;
        continue;
      }
      // Birleşen aksan işaretleri (ayrışık yazılmış ğ, ş vb.).
      if (rune >= 0x300 && rune <= 0x36F) continue;
      if (pendingSpace) {
        buffer.write(' ');
        pendingSpace = false;
      }
      final folded = _foldMap[rune];
      if (folded != null) {
        buffer.write(folded);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// URL parçası üretir: yalnızca `a-z`, `0-9` ve `-`.
  ///
  /// `slugify('Satılık Simental Düve')` → `satilik-simental-duve`
  ///
  /// Kesme işaretleri ayırıcı sayılmaz (`Erzurum'da` → `erzurumda`).
  /// [maxLength] verilirse sözcük sınırında kısaltılır.
  static String slugify(String input, {int? maxLength}) {
    final normalized = trNormalize(input);
    final buffer = StringBuffer();
    var pendingDash = false;
    for (final unit in normalized.codeUnits) {
      final isDigit = unit >= 0x30 && unit <= 0x39;
      final isLetter = unit >= 0x61 && unit <= 0x7A;
      if (isDigit || isLetter) {
        if (pendingDash && buffer.isNotEmpty) buffer.write('-');
        pendingDash = false;
        buffer.writeCharCode(unit);
      } else if (unit == 0x27) {
        // Kesme işareti: sözcüğü bölme.
      } else {
        pendingDash = true;
      }
    }
    var slug = buffer.toString();
    if (maxLength != null && maxLength > 0 && slug.length > maxLength) {
      final cut = slug.substring(0, maxLength);
      final lastDash = cut.lastIndexOf('-');
      // Bir sonraki karakter tire ise sözcük zaten tam bitmiştir.
      final endsOnBoundary = slug.codeUnitAt(maxLength) == 0x2D;
      slug = (!endsOnBoundary && lastDash > 0) ? cut.substring(0, lastDash) : cut;
    }
    return slug;
  }

  /// Türk alfabesine göre sıralama karşılaştırması
  /// (`c < ç`, `g < ğ`, `ı < i`, `o < ö`, `s < ş`, `u < ü`).
  ///
  /// Büyük/küçük harf ve şapka (â î û) farkı yalnızca eşitlik bozucu olarak
  /// kullanılır. `List.sort(TrText.compare)` ile doğrudan kullanılabilir.
  static int compare(String a, String b) {
    final keyA = _collationKey(a);
    final keyB = _collationKey(b);
    final primary = _compareKeys(keyA, keyB);
    if (primary != 0) return primary;
    // Birincil düzeyde eşit: şapkasız ve küçük harfli olan önce gelir.
    final unitsA = a.runes.toList(growable: false);
    final unitsB = b.runes.toList(growable: false);
    final shared = unitsA.length < unitsB.length ? unitsA.length : unitsB.length;
    for (var i = 0; i < shared; i++) {
      if (unitsA[i] == unitsB[i]) continue;
      final weightA = _tieWeight(unitsA[i]);
      final weightB = _tieWeight(unitsB[i]);
      if (weightA != weightB) return weightA.compareTo(weightB);
      return unitsA[i].compareTo(unitsB[i]);
    }
    return unitsA.length.compareTo(unitsB.length);
  }

  /// [items] dizisini Türk alfabesine göre sıralanmış yeni bir liste yapar.
  static List<String> sorted(Iterable<String> items) =>
      sortedBy<String>(items, (item) => item);

  /// [items] dizisini [key] metnine göre Türk alfabesiyle sıralar.
  ///
  /// `TrText.sortedBy(provinces, (p) => p.name)`
  static List<T> sortedBy<T>(Iterable<T> items, String Function(T item) key) {
    final decorated = [
      for (final item in items) (item: item, text: key(item)),
    ];
    final keys = [for (final entry in decorated) _collationKey(entry.text)];
    final order = List<int>.generate(decorated.length, (i) => i);
    order.sort((x, y) {
      final primary = _compareKeys(keys[x], keys[y]);
      if (primary != 0) return primary;
      final tie = compare(decorated[x].text, decorated[y].text);
      return tie != 0 ? tie : x.compareTo(y);
    });
    return [for (final index in order) decorated[index].item];
  }

  /// Ad soyadın baş harfleri (en çok iki harf, Türkçe büyük).
  ///
  /// `initials('muhammet çetinkaya')` → `MÇ`, `initials('ışık')` → `I`
  static String initials(String name, {int max = 2}) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '';
    final list = words.toList(growable: false);
    final picked = list.length <= max
        ? list
        : [...list.take(max - 1), list.last];
    return picked
        .map((word) => trUpper(String.fromCharCode(word.runes.first)))
        .join();
  }

  /// Sayıdan sonra gelen ayrılma hâli eki: `2024` → `'ten`, `2026` → `'dan`.
  ///
  /// "2024'ten beri üye" gibi kalıplar için sayının okunuşuna göre
  /// ünlü/ünsüz uyumunu uygular.
  static String ablativeSuffix(int number) {
    final n = number.abs();
    // (kalın ünlü mü?, sert ünsüzle mi bitiyor?)
    final (back, hard) = _lastWordHarmony(n);
    final consonant = hard ? 't' : 'd';
    final vowel = back ? 'a' : 'e';
    return "'$consonant${vowel}n";
  }

  /// `"Mayıs 2024'ten"` gibi: sayı + ayrılma eki.
  static String withAblative(int number) => '$number${ablativeSuffix(number)}';

  static (bool back, bool hard) _lastWordHarmony(int n) {
    if (n == 0) return (true, false); // sıfır → 'dan
    final ones = n % 10;
    if (ones != 0) {
      return switch (ones) {
        1 => (false, false), // bir → 'den
        2 => (false, false), // iki → 'den
        3 => (false, true), // üç → 'ten
        4 => (false, true), // dört → 'ten
        5 => (false, true), // beş → 'ten
        6 => (true, false), // altı → 'dan
        7 => (false, false), // yedi → 'den
        8 => (false, false), // sekiz → 'den
        _ => (true, false), // dokuz → 'dan
      };
    }
    final tens = (n ~/ 10) % 10;
    if (tens != 0) {
      return switch (tens) {
        1 => (true, false), // on → 'dan
        2 => (false, false), // yirmi → 'den
        3 => (true, false), // otuz → 'dan
        4 => (true, true), // kırk → 'tan
        5 => (false, false), // elli → 'den
        6 => (true, true), // altmış → 'tan
        7 => (false, true), // yetmiş → 'ten
        8 => (false, false), // seksen → 'den
        _ => (true, false), // doksan → 'dan
      };
    }
    if ((n ~/ 100) % 10 != 0) return (false, false); // yüz → 'den
    if ((n ~/ 1000) % 1000 != 0) return (false, false); // bin → 'den
    if ((n ~/ 1000000) % 1000 != 0) return (true, false); // milyon → 'dan
    return (true, false); // milyar → 'dan
  }

  static bool _isWhitespace(int rune) =>
      rune == 0x20 ||
      (rune >= 0x09 && rune <= 0x0D) ||
      rune == 0xA0 ||
      rune == 0x1680 ||
      (rune >= 0x2000 && rune <= 0x200A) ||
      rune == 0x2028 ||
      rune == 0x2029 ||
      rune == 0x202F ||
      rune == 0x205F ||
      rune == 0x3000;

  /// Birincil sıralama anahtarı: her karakter için bir sıra numarası.
  static List<int> _collationKey(String input) {
    final lower = trLower(input);
    final key = <int>[];
    for (var rune in lower.runes) {
      if (rune >= 0x300 && rune <= 0x36F) continue;
      // Şapkalı ünlüler birincil düzeyde yalın hâlleriyle aynıdır.
      if (rune == 0xE2) rune = 0x61; // â → a
      if (rune == 0xEE) rune = 0x69; // î → i
      if (rune == 0xFB) rune = 0x75; // û → u
      if (_isWhitespace(rune)) {
        key.add(1);
      } else if (rune >= 0x30 && rune <= 0x39) {
        key.add(100 + (rune - 0x30));
      } else {
        final rank = _letterRank[rune];
        if (rank != null) {
          key.add(200 + rank);
        } else if (rune < 0x80) {
          key.add(2 + rune % 90); // noktalama: harf ve rakamlardan önce
        } else {
          key.add(1000 + rune); // diğer alfabeler: en sonda
        }
      }
    }
    return key;
  }

  static int _compareKeys(List<int> a, List<int> b) {
    final shared = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < shared; i++) {
      final diff = a[i].compareTo(b[i]);
      if (diff != 0) return diff;
    }
    return a.length.compareTo(b.length);
  }

  /// Eşitlik bozucu ağırlık: küçük/yalın < şapkalı < büyük harf.
  static int _tieWeight(int rune) {
    if (rune == 0xE2 || rune == 0xEE || rune == 0xFB) return 1;
    if (rune == 0xC2 || rune == 0xCE || rune == 0xDB) return 3;
    final char = String.fromCharCode(rune);
    return char != trLower(char) ? 2 : 0;
  }
}

/// [TrText] yöntemlerinin `String` üzerinde kısa yolları.
extension TrStringX on String {
  /// Bkz. [TrText.trLower].
  String get trLower => TrText.trLower(this);

  /// Bkz. [TrText.trUpper].
  String get trUpper => TrText.trUpper(this);

  /// Bkz. [TrText.trCapitalize].
  String get trCapitalized => TrText.trCapitalize(this);

  /// Bkz. [TrText.trNormalize].
  String get trNormalized => TrText.trNormalize(this);

  /// Bkz. [TrText.slugify].
  String get trSlug => TrText.slugify(this);
}

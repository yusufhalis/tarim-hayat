import 'dart:math' as math;

import 'tr_text.dart';

/// Yazım hatasına dayanıklı, Türkçe karakterleri katlayan metin eşleştirme.
///
/// Demo (bellek içi) arka uç ve istemci tarafı süzme için kullanılır;
/// sunucudaki arama ile aynı kullanıcı beklentisini karşılar:
///
/// * `ı/i`, `ş/s`, `ğ/g`, `ö/o`, `ü/u`, `ç/c` aynı sayılır
///   (`koc` → `Koç`).
/// * Sorgudaki her sözcük metinde bulunmalıdır; sıra önemli değildir.
/// * Uzun sözcüklerde yazım hatası hoş görülür (`simantal` → `Simental`):
///   5+ harfte 1, 9+ harfte 2 hata.
/// * Kısa sözcükler yalnızca tam ya da baştan eşleşir; böylece `ko` gibi
///   kısa sorgular her şeyi getirmez.
abstract final class TrSearch {
  /// Metni aranabilir sözcüklere böler (normalleştirilmiş, yalnızca harf ve
  /// rakam).
  ///
  /// `tokenize('Satılık Simental Düve (2 yaş)')` →
  /// `[satilik, simental, duve, 2, yas]`
  static List<String> tokenize(String input) {
    final normalized = TrText.trNormalize(input);
    if (normalized.isEmpty) return const [];
    final tokens = <String>[];
    final buffer = StringBuffer();
    void flush() {
      if (buffer.isNotEmpty) {
        tokens.add(buffer.toString());
        buffer.clear();
      }
    }

    for (final rune in normalized.runes) {
      final isDigit = rune >= 0x30 && rune <= 0x39;
      final isAsciiLetter = rune >= 0x61 && rune <= 0x7A;
      final isOtherLetter = rune > 0x7F && !_isSeparator(rune);
      if (isDigit || isAsciiLetter || isOtherLetter) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x27) {
        // Kesme işareti sözcüğü bölmez: "Erzurum'da" → "erzurumda".
      } else {
        flush();
      }
    }
    flush();
    return tokens;
  }

  /// Bir sözcük için hoş görülen yazım hatası sayısı.
  static int maxTyposFor(int tokenLength) {
    if (tokenLength >= 9) return 2;
    if (tokenLength >= 5) return 1;
    return 0;
  }

  /// [query] ile [text] arasındaki eşleşme puanı: `0` (eşleşmiyor) … `1`
  /// (tam eşleşme).
  ///
  /// Boş sorgu süzme yapmaz ve `1` döndürür.
  ///
  /// ```dart
  /// TrSearch.score('simantal', 'Satılık Simental Düve'); // ≈ 0.75
  /// TrSearch.score('düve simental', 'Satılık Simental Düve'); // 1.0
  /// TrSearch.score('ko', 'Satılık Simental Düve'); // 0
  /// ```
  static double score(String query, String text) =>
      scoreTokens(tokenize(query), tokenize(text));

  /// [query], [text] ile eşleşiyor mu?
  ///
  /// `matches('koc', 'Satılık Koç')` → `true`
  static bool matches(String query, String text) =>
      score(query, text) > 0;

  /// Önceden sözcüklere bölünmüş sorgu ve metin için puan.
  ///
  /// Çok sayıda kaydı tararken [tokenize] sonucunu saklayıp bu yöntemi
  /// çağırmak daha hızlıdır.
  static double scoreTokens(List<String> queryTokens, List<String> textTokens) {
    if (queryTokens.isEmpty) return 1;
    if (textTokens.isEmpty) return 0;
    var total = 0.0;
    for (final queryToken in queryTokens) {
      final best = _bestTokenScore(queryToken, textTokens);
      if (best <= 0) return 0;
      total += best;
    }
    var result = total / queryTokens.length;
    if (queryTokens.length > 1 && _containsPhrase(textTokens, queryTokens)) {
      result = math.min(1, result + 0.05);
    }
    return result;
  }

  /// Ağırlıklı alanlar üzerinde puan: her sorgu sözcüğü alanlardan en az
  /// birinde bulunmalıdır; başlık gibi önemli alanlara yüksek ağırlık verin.
  ///
  /// ```dart
  /// TrSearch.scoreFields('erzurum simental', [
  ///   ('Satılık Simental Düve', 1.0),
  ///   ('Erzurum / Oltu', 0.8),
  /// ]); // > 0
  /// ```
  static double scoreFields(
    String query,
    Iterable<(String text, double weight)> fields,
  ) {
    return scoreTokenFields(tokenize(query), [
      for (final (text, weight) in fields) (tokenize(text), weight),
    ]);
  }

  /// [scoreFields] yönteminin önceden sözcüklere bölünmüş alanlarla çalışan
  /// biçimi.
  static double scoreTokenFields(
    List<String> queryTokens,
    List<(List<String> tokens, double weight)> fields,
  ) {
    if (queryTokens.isEmpty) return 1;
    var total = 0.0;
    for (final queryToken in queryTokens) {
      var best = 0.0;
      for (final (tokens, weight) in fields) {
        if (tokens.isEmpty || weight <= 0) continue;
        final value = _bestTokenScore(queryToken, tokens) * weight;
        if (value > best) best = value;
      }
      if (best <= 0) return 0;
      total += best;
    }
    return math.min(1, total / queryTokens.length);
  }

  /// İki metin arasındaki düzenleme uzaklığı (ekleme, silme, değiştirme ve
  /// komşu harflerin yer değiştirmesi birer hata sayılır).
  ///
  /// [max] verilirse uzaklık bu değeri aştığında `max + 1` döner
  /// (erken çıkış).
  static int editDistance(String a, String b, {int? max}) {
    if (a == b) return 0;
    final lengthA = a.length;
    final lengthB = b.length;
    if (max != null && (lengthA - lengthB).abs() > max) return max + 1;
    if (lengthA == 0) return lengthB;
    if (lengthB == 0) return lengthA;

    var previous2 = List<int>.filled(lengthB + 1, 0);
    var previous = List<int>.generate(lengthB + 1, (j) => j);
    var current = List<int>.filled(lengthB + 1, 0);

    for (var i = 1; i <= lengthA; i++) {
      current[0] = i;
      var rowMin = current[0];
      final charA = a.codeUnitAt(i - 1);
      for (var j = 1; j <= lengthB; j++) {
        final charB = b.codeUnitAt(j - 1);
        final cost = charA == charB ? 0 : 1;
        var value = math.min(
          math.min(previous[j] + 1, current[j - 1] + 1),
          previous[j - 1] + cost,
        );
        if (i > 1 &&
            j > 1 &&
            charA == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == charB) {
          value = math.min(value, previous2[j - 2] + 1);
        }
        current[j] = value;
        if (value < rowMin) rowMin = value;
      }
      if (max != null && rowMin > max) return max + 1;
      final swap = previous2;
      previous2 = previous;
      previous = current;
      current = swap;
    }
    final result = previous[lengthB];
    return max != null && result > max ? max + 1 : result;
  }

  /// [query] ile [text] metninin herhangi bir ön eki arasındaki en küçük
  /// düzenleme uzaklığı ("yazarken ara" için: `simant` → `simental`).
  static int prefixDistance(String query, String text, {int? max}) {
    final lengthQ = query.length;
    final lengthT = text.length;
    if (lengthQ == 0) return 0;
    if (lengthT == 0) return lengthQ;

    var previous2 = List<int>.filled(lengthT + 1, 0);
    var previous = List<int>.generate(lengthT + 1, (j) => j);
    var current = List<int>.filled(lengthT + 1, 0);

    for (var i = 1; i <= lengthQ; i++) {
      current[0] = i;
      var rowMin = current[0];
      final charQ = query.codeUnitAt(i - 1);
      for (var j = 1; j <= lengthT; j++) {
        final charT = text.codeUnitAt(j - 1);
        final cost = charQ == charT ? 0 : 1;
        var value = math.min(
          math.min(previous[j] + 1, current[j - 1] + 1),
          previous[j - 1] + cost,
        );
        if (i > 1 &&
            j > 1 &&
            charQ == text.codeUnitAt(j - 2) &&
            query.codeUnitAt(i - 2) == charT) {
          value = math.min(value, previous2[j - 2] + 1);
        }
        current[j] = value;
        if (value < rowMin) rowMin = value;
      }
      if (max != null && rowMin > max) return max + 1;
      final swap = previous2;
      previous2 = previous;
      previous = current;
      current = swap;
    }
    var best = previous[0];
    for (var j = 1; j <= lengthT; j++) {
      if (previous[j] < best) best = previous[j];
    }
    return max != null && best > max ? max + 1 : best;
  }

  /// Tek bir sorgu sözcüğünün metin sözcüklerine karşı en iyi puanı.
  static double _bestTokenScore(String queryToken, List<String> textTokens) {
    var best = 0.0;
    for (var i = 0; i < textTokens.length; i++) {
      final value = _tokenScore(queryToken, textTokens[i]);
      if (value > best) best = value;
      if (best >= 1) return 1;
    }
    // Bitişik yazılmış sorgular: "newholland" → "new holland".
    if (best < 0.9 && queryToken.length >= 6) {
      for (var i = 0; i + 1 < textTokens.length; i++) {
        final joined = textTokens[i] + textTokens[i + 1];
        final value = _tokenScore(queryToken, joined) * 0.95;
        if (value > best) best = value;
      }
    }
    return best;
  }

  static double _tokenScore(String query, String token) {
    if (query == token) return 1;
    final lengthQ = query.length;
    final lengthT = token.length;
    if (lengthT > lengthQ && token.startsWith(query)) {
      return 0.85 + 0.1 * lengthQ / lengthT;
    }
    if (lengthQ >= 3 && lengthT > lengthQ && token.contains(query)) {
      return 0.6 + 0.1 * lengthQ / lengthT;
    }
    final maxTypos = maxTyposFor(lengthQ);
    // Rakam içeren sözcüklerde (yıl, fiyat, küpe no) hata hoş görülmez.
    if (maxTypos == 0 || _hasDigit(query)) return 0;
    if ((lengthQ - lengthT).abs() <= maxTypos) {
      final distance = editDistance(query, token, max: maxTypos);
      if (distance <= maxTypos) return 0.9 - 0.15 * distance;
    }
    if (lengthT > lengthQ) {
      final distance = prefixDistance(query, token, max: maxTypos);
      if (distance <= maxTypos) return 0.7 - 0.15 * distance;
    }
    return 0;
  }

  static bool _containsPhrase(List<String> textTokens, List<String> phrase) {
    if (phrase.length > textTokens.length) return false;
    for (var start = 0; start + phrase.length <= textTokens.length; start++) {
      var all = true;
      for (var k = 0; k < phrase.length; k++) {
        final isLast = k == phrase.length - 1;
        final token = textTokens[start + k];
        final matched = isLast ? token.startsWith(phrase[k]) : token == phrase[k];
        if (!matched) {
          all = false;
          break;
        }
      }
      if (all) return true;
    }
    return false;
  }

  static bool _hasDigit(String value) {
    for (final unit in value.codeUnits) {
      if (unit >= 0x30 && unit <= 0x39) return true;
    }
    return false;
  }

  static bool _isSeparator(int rune) =>
      rune == 0xA0 ||
      rune == 0xB7 || // ·
      rune == 0x2022 || // •
      rune == 0x2026 || // …
      (rune >= 0x2000 && rune <= 0x206F) || // genel noktalama
      (rune >= 0x3000 && rune <= 0x303F) ||
      rune == 0xAB || // «
      rune == 0xBB || // »
      rune == 0xB0 || // °
      rune == 0x20BA; // ₺
}

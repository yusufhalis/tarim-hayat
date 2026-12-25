// forms — ortak küçük yardımcılar (dışa aktarılmaz).
import 'package:flutter/widgets.dart';

/// Kullanıcı "hareketi azalt" tercihini açtıysa süreyi sıfırlar.
Duration thDur(BuildContext context, Duration duration) {
  return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Arama eşleştirmesi için metni sadeleştirir: Türkçe harfler ASCII
/// karşılıklarına, büyük harfler küçüğe iner ("Şanlıurfa" → "sanliurfa",
/// "IĞDIR" → "igdir"). Yalnızca karşılaştırma içindir; ekranda göstermeyin.
String thFold(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    out.writeCharCode(_foldRune(rune));
  }
  return out.toString();
}

int _foldRune(int r) {
  if (r == 0x49) return 0x69; // I → i
  if (r >= 0x41 && r <= 0x5A) return r + 32; // A–Z → a–z
  return switch (r) {
    0x130 || 0x131 => 0x69, // İ ı → i
    0xC7 || 0xE7 => 0x63, // Ç ç → c
    0x11E || 0x11F => 0x67, // Ğ ğ → g
    0xD6 || 0xF6 => 0x6F, // Ö ö → o
    0x15E || 0x15F => 0x73, // Ş ş → s
    0xDC || 0xFC => 0x75, // Ü ü → u
    0xC2 || 0xE2 => 0x61, // Â â → a
    0xCE || 0xEE => 0x69, // Î î → i
    0xDB || 0xFB => 0x75, // Û û → u
    _ => r,
  };
}

/// [query] sadeleştirilmiş hâliyle [text] içinde geçiyor mu?
bool thMatches(String text, String foldedQuery) {
  if (foldedQuery.isEmpty) return true;
  return thFold(text).contains(foldedQuery);
}

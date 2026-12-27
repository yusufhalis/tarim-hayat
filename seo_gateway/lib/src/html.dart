import 'dart:convert';

const _escape = HtmlEscape(HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true));
const _voidTags = {'br', 'img', 'link', 'meta'};

/// Kaçışlanmış HTML parçası.
///
/// Yalnızca [el] üretir; [el] de düz metni her zaman kaçışlar. Böylece
/// veritabanından gelen bir metin hiçbir yoldan etikete dönüşemez.
final class Html {
  const Html._(this._source);

  final String _source;

  @override
  String toString() => _source;
}

/// `<name …>…</name>`. [children] içindeki [Html] olduğu gibi, geri kalan her
/// şey metin olarak yazılır; `null` çocuk ve öznitelikler atlanır.
Html el(String name, [List<Object?> children = const [], Map<String, String?> attributes = const {}]) {
  final out = StringBuffer('<$name');
  attributes.forEach((key, value) {
    if (value != null) out.write(' $key="${_escape.convert(value)}"');
  });
  out.write('>');
  if (_voidTags.contains(name)) return Html._('$out');
  for (final child in children.nonNulls) {
    out.write(child is Html ? child : _escape.convert('$child'));
  }
  return Html._('$out</$name>');
}

/// Bağlantı.
Html link(String href, String text) => el('a', [text], {'href': href});

/// Düz metni paragraf ve listelere böler: boş satır yeni paragraftır, `•` ile
/// başlayan satırlar listedir.
List<Html> richText(String text) {
  final out = <Html>[];
  final lines = <Object>[];
  final items = <Html>[];
  void flush() {
    if (lines.isNotEmpty) out.add(el('p', [...lines]));
    if (items.isNotEmpty) out.add(el('ul', [...items]));
    lines.clear();
    items.clear();
  }

  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
    } else if (line.startsWith('•')) {
      if (lines.isNotEmpty) flush();
      items.add(el('li', [line.substring(1).trim()]));
    } else {
      if (items.isNotEmpty) flush();
      if (lines.isNotEmpty) lines.add(el('br'));
      lines.add(line);
    }
  }
  flush();
  return out;
}

/// Metni tek satıra indirir; [max] karakteri aşarsa sözcük sınırında keser.
String shorten(String text, int max) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (line.length <= max) return line;
  var cut = line.substring(0, max - 1);
  final space = cut.lastIndexOf(' ');
  if (space > max ~/ 2) cut = cut.substring(0, space);
  // Emoji ortadan bölünmesin, noktalama asılı kalmasın.
  return '${cut.replaceFirst(RegExp(r'[\uD800-\uDBFF]$'), '').replaceFirst(RegExp(r'[\s,;:.•–-]+$'), '')}…';
}

/// Yapısal veri etiketi. `<`, `>` ve `&` JSON kaçışıyla yazılır; içerikteki bir
/// `</script>` etiketi kapatamaz.
String jsonLdTag(List<Map<String, Object?>> graph) {
  const escapes = {'<': r'\u003c', '>': r'\u003e', '&': r'\u0026', '\u2028': r'\u2028', '\u2029': r'\u2029'};
  final json = jsonEncode({'@context': 'https://schema.org', '@graph': graph});
  return '<script type="application/ld+json">${json.replaceAllMapped(RegExp('[<>&\u2028\u2029]'), (m) => escapes[m[0]]!)}</script>';
}

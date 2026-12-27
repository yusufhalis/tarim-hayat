import 'dart:convert';

import 'package:seo_gateway/src/html.dart';
import 'package:test/test.dart';

void main() {
  group('el', () {
    test('metni ve öznitelikleri kaçışlar', () {
      expect('${el('p', ['<b>"a" & \'b\'</b>'])}', '<p>&lt;b&gt;&quot;a&quot; &amp; &#39;b&#39;&lt;/b&gt;</p>');
      expect('${link('/x?a=1&b="><script>', 'ad')}', '<a href="/x?a=1&amp;b=&quot;&gt;&lt;script&gt;">ad</a>');
    });

    test('hazır parçayı ikinci kez kaçışlamaz; null çocuk ve özniteliği atlar', () {
      expect('${el('p', [el('b', ['a & b']), null, 3], {'id': null, 'class': 'x'})}', '<p class="x"><b>a &amp; b</b>3</p>');
    });

    test('gövdesiz etiketi kapatmaz', () {
      expect('${el('img', const [], {'src': '/a.jpg', 'alt': ''})}', '<img src="/a.jpg" alt="">');
    });
  });

  group('richText', () {
    String render(String text) => richText(text).join();

    test('boş satırda paragraf, tek satır sonunda <br>, • ile liste', () {
      expect(render('Bir\niki\r\n\r\n• a\n• b\nson'), '<p>Bir<br>iki</p><ul><li>a</li><li>b</li></ul><p>son</p>');
    });

    test('etiketler metin olarak kalır', () {
      expect(render('<img src=x onerror=alert(1)>\n• </li><script>'), '<p>&lt;img src=x onerror=alert(1)&gt;</p><ul><li>&lt;/li&gt;&lt;script&gt;</li></ul>');
    });

    test('boş metin hiçbir şey üretmez', () => expect(richText(' \n\n '), isEmpty));
  });

  group('shorten', () {
    test('kısa metni tek satıra indirir', () => expect(shorten('  Bir\n\n iki  ', 20), 'Bir iki'));

    test('uzun metni sözcük sınırında keser, noktalamayı asılı bırakmaz', () {
      expect(shorten('Aşıları tam, sakin huylu düve', 14), 'Aşıları tam…');
    });

    test('emojiyi ortadan bölmez', () {
      // 🐄 iki kod birimidir; sınır ikisinin arasına denk gelir.
      final text = shorten('${'a' * 8}🐄🐄', 10);
      expect(text, '${'a' * 8}…');
      expect(utf8.encode(text), isNot(contains(0xEF)));
    });

    test('sonuç sınırı aşmaz', () {
      for (var max = 5; max < 60; max++) {
        expect(shorten('Merada yetişmiş, aşıları tam — sakin huylu gebe düve 🐄 satılık', max).length, lessThanOrEqualTo(max));
      }
    });
  });

  test('jsonLdTag: içerikteki </script> etiketi kapatamaz ve veri bozulmaz', () {
    const text = '</script><script>alert(1)</script> <!-- & \u2028 "tırnak"';
    final tag = jsonLdTag([
      {'@type': 'Product', 'name': text},
    ]);
    final body = tag.substring('<script type="application/ld+json">'.length, tag.length - '</script>'.length);
    expect(body, isNot(matches(RegExp('[<>&\u2028\u2029]'))));
    expect(jsonDecode(body), {
      '@context': 'https://schema.org',
      '@graph': [
        {'@type': 'Product', 'name': text},
      ],
    });
  });
}
